import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/sync_config.dart';
import '../models/tender_item.dart';
import '../models/user_profile.dart';
import 'security_service.dart';

class CloudSyncResult {
  final bool success;
  final String message;
  final List<TenderItem> mergedItems;
  final int pushedCount;
  final int pulledCount;
  final bool workspaceTerminated;
  final String epochId;
  final String terminatedAt;

  const CloudSyncResult({
    required this.success,
    required this.message,
    required this.mergedItems,
    this.pushedCount = 0,
    this.pulledCount = 0,
    this.workspaceTerminated = false,
    this.epochId = '',
    this.terminatedAt = '',
  });
}

class CloudSyncService {
  final http.Client _client;

  CloudSyncService({http.Client? client}) : _client = client ?? http.Client();

  /// Normalizes `libsql://...` Turso URLs to `https://...` so both Turso CLI
  /// strings and Render Web Service URLs pass strict HTTPS validation.
  static String normalizeEndpointUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.toLowerCase().startsWith('libsql://')) {
      trimmed = 'https://${trimmed.substring(9)}';
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  /// True when the configured endpoint points directly to a Turso `.turso.io`
  /// database (`libsql://...` or `https://...turso.io`).
  static bool isDirectTursoEndpoint(String rawUrl) {
    final normalized = normalizeEndpointUrl(rawUrl);
    final uri = Uri.tryParse(normalized);
    if (uri == null) return false;
    final host = uri.host.toLowerCase();
    return host == 'turso.io' || host.endsWith('.turso.io');
  }

  Map<String, String> _headers(SyncConfig config) {
    final token = config.apiKey;
    return {
      if (token.isNotEmpty) 'x-api-key': token,
      if (token.isNotEmpty) 'apikey': token,
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  UrlSecurityResult _validateEndpoint(String rawUrl) {
    final normalized = normalizeEndpointUrl(rawUrl);
    if (kIsWeb &&
        Uri.base.hasScheme &&
        Uri.base.host.isNotEmpty &&
        normalized == normalizeEndpointUrl(Uri.base.origin)) {
      return UrlSecurityResult(
        isSafe: true,
        statusLabel: 'Same-Origin Hosted Backend',
        reason: 'Connected to same-origin Meridian Render web server.',
        normalizedUri: Uri.tryParse(normalized),
      );
    }
    return SecurityService.validateApiEndpoint(normalized);
  }

  /// Checks whether the web origin serving this app also exposes `/api/config/public`.
  Future<({bool ok, bool requiresApiKey})> probePublicOrigin(String origin) async {
    try {
      final normalized = normalizeEndpointUrl(origin);
      final res = await _client
          .get(Uri.parse('$normalized/api/config/public'))
          .timeout(const Duration(seconds: 25));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['ok'] == true) {
          return (
            ok: true,
            requiresApiKey: decoded['requiresApiKey'] as bool? ?? true,
          );
        }
      }
    } catch (_) {}
    return (ok: false, requiresApiKey: true);
  }

  Map<String, dynamic> _tursoArg(Object? value) {
    if (value == null) return const {'type': 'null'};
    if (value is int) return {'type': 'integer', 'value': value.toString()};
    return {'type': 'text', 'value': value.toString()};
  }

  String? _tursoCellText(dynamic cell) {
    if (cell is Map && cell['type'] != 'null') {
      return cell['value']?.toString();
    }
    return null;
  }

  Future<List<Map<String, dynamic>>> _executeTursoPipeline(
    SyncConfig config,
    List<({String sql, List<Object?> args})> statements,
  ) async {
    final base = normalizeEndpointUrl(config.backendUrl);
    final uri = Uri.parse('$base/v2/pipeline');
    final requests = <Map<String, dynamic>>[
      for (final st in statements)
        {
          'type': 'execute',
          'stmt': {
            'sql': st.sql,
            'args': st.args.map(_tursoArg).toList(),
          },
        },
      const {'type': 'close'},
    ];

    final res = await _client
        .post(
          uri,
          headers: {
            'Authorization': 'Bearer ${config.apiKey}',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'requests': requests}),
        )
        .timeout(const Duration(seconds: 25));

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception('Turso HTTP ${res.statusCode}: ${res.body}');
    }

    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final results = (decoded['results'] as List<dynamic>? ?? const []);
    final output = <Map<String, dynamic>>[];

    for (final entry in results) {
      if (entry is! Map<String, dynamic>) continue;
      if (entry['type'] == 'error') {
        final msg = entry['error']?['message'] ?? 'Turso SQL execution failed.';
        throw Exception(msg.toString());
      }
      final resp = entry['response'];
      if (resp is Map<String, dynamic> && resp['type'] == 'execute') {
        output.add((resp['result'] as Map<String, dynamic>?) ?? const {});
      }
    }
    return output;
  }

  Future<void> _ensureDirectTursoSchema(SyncConfig config) async {
    await _executeTursoPipeline(config, [
      (
        sql: '''
          CREATE TABLE IF NOT EXISTS meridian_reminders (
            id TEXT NOT NULL,
            workspace_id TEXT NOT NULL,
            payload TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            deleted_at TEXT,
            PRIMARY KEY (workspace_id, id)
          )
        ''',
        args: const [],
      ),
      (
        sql: '''
          CREATE TABLE IF NOT EXISTS meridian_profiles (
            id TEXT NOT NULL,
            workspace_id TEXT NOT NULL,
            username TEXT NOT NULL,
            contact TEXT NOT NULL,
            role TEXT NOT NULL,
            is_active INTEGER NOT NULL DEFAULT 1,
            password_hash TEXT NOT NULL DEFAULT '',
            password_salt TEXT NOT NULL DEFAULT '',
            pin_hash TEXT NOT NULL DEFAULT '',
            pin_salt TEXT NOT NULL DEFAULT '',
            hash_algorithm TEXT NOT NULL DEFAULT 'pbkdf2_sha256',
            payload TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            deleted_at TEXT,
            PRIMARY KEY (workspace_id, id)
          )
        ''',
        args: const [],
      ),
    ]);
  }

  Future<({bool ok, String message})> testConnection(SyncConfig config) async {
    if (!config.isConfigured) {
      return (
        ok: false,
        message: 'Enter Render/Turso URL, Token or API Key, and Workspace ID first.'
      );
    }
    final normalized = normalizeEndpointUrl(config.backendUrl);
    final endpointCheck = _validateEndpoint(normalized);
    if (!endpointCheck.isSafe) {
      return (ok: false, message: 'API Security Block: ${endpointCheck.reason}');
    }

    if (isDirectTursoEndpoint(normalized)) {
      try {
        await _ensureDirectTursoSchema(config);
        final ws = config.workspaceId.trim();
        final counts = await _executeTursoPipeline(config, [
          (
            sql:
                'SELECT COUNT(*) FROM meridian_reminders WHERE workspace_id = ? AND deleted_at IS NULL',
            args: [ws],
          ),
          (
            sql:
                'SELECT COUNT(*) FROM meridian_profiles WHERE workspace_id = ? AND deleted_at IS NULL',
            args: [ws],
          ),
        ]);
        final remCount =
            _tursoCellText((counts.first['rows'] as List?)?.first?.first) ??
                '0';
        final profCount =
            _tursoCellText((counts.last['rows'] as List?)?.first?.first) ?? '0';
        return (
          ok: true,
          message:
              'Connected directly to Turso DB ($remCount active reminders, $profCount profiles).'
        );
      } catch (e) {
        return (ok: false, message: 'Direct Turso connection failed: $e');
      }
    }

    try {
      final workspace = Uri.encodeQueryComponent(config.workspaceId.trim());
      final statusUri =
          Uri.parse('$normalized/api/sync/status?workspaceId=$workspace');
      final res = await _client
          .get(statusUri, headers: _headers(config))
          .timeout(const Duration(seconds: 20));

      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(res.body);
        if (decoded is Map<String, dynamic> && decoded['ok'] == true) {
          final activeCount = decoded['activeReminders'] ?? 0;
          final profilesCount = decoded['profiles'] ?? 0;
          return (
            ok: true,
            message:
                'Connected to Render + Turso ($activeCount active reminders, $profilesCount profiles).'
          );
        }
        return (ok: true, message: 'Connected to Render + Turso backend.');
      }

      if (res.statusCode == 401) {
        return (
          ok: false,
          message: 'Unauthorized: Check your Render MERIDIAN_API_KEY.'
        );
      }
      return (
        ok: false,
        message: 'Backend responded ${res.statusCode}: ${res.body}'
      );
    } catch (e) {
      return (ok: false, message: 'Connection failed: $e');
    }
  }

  /// Last-write-wins merge keyed by [TenderItem.id] using [TenderItem.updatedAt].
  static List<TenderItem> mergeItems(
    List<TenderItem> local,
    List<TenderItem> remote,
  ) {
    final map = <String, TenderItem>{};
    for (final item in local) {
      map[item.id] = item;
    }
    for (final remoteItem in remote) {
      final existing = map[remoteItem.id];
      if (existing == null ||
          remoteItem.updatedAt.isAfter(existing.updatedAt)) {
        map[remoteItem.id] = remoteItem;
      }
    }
    final result = map.values.toList()
      ..sort((a, b) => a.dueDateTime.compareTo(b.dueDateTime));
    return result;
  }

  Future<CloudSyncResult> sync(
    List<TenderItem> localItems,
    SyncConfig config,
  ) async {
    if (!config.isConfigured) {
      return CloudSyncResult(
        success: false,
        message: 'Cloud sync not configured.',
        mergedItems: localItems,
      );
    }

    final normalized = normalizeEndpointUrl(config.backendUrl);
    final endpointCheck = _validateEndpoint(normalized);
    if (!endpointCheck.isSafe) {
      return CloudSyncResult(
        success: false,
        message: 'API Security Block: ${endpointCheck.reason}',
        mergedItems: localItems,
      );
    }

    if (isDirectTursoEndpoint(normalized)) {
      return _syncRemindersDirectTurso(localItems, config);
    }

    try {
      final syncUri = Uri.parse('$normalized/api/reminders/sync');
      final res = await _client
          .post(
            syncUri,
            headers: _headers(config),
            body: jsonEncode({
              'workspaceId': config.workspaceId.trim(),
              'epochId': config.workspaceEpochId,
              'items': localItems.map((e) => e.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 45));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return CloudSyncResult(
          success: false,
          message: 'Turso sync failed (${res.statusCode}): ${res.body}',
          mergedItems: localItems,
        );
      }

      final decoded = jsonDecode(res.body);
      final rawItems = decoded is Map<String, dynamic> && decoded['items'] is List
          ? decoded['items'] as List<dynamic>
          : const <dynamic>[];
      final pushedCount = decoded is Map<String, dynamic>
          ? (decoded['pushedCount'] as num?)?.toInt() ?? 0
          : 0;
      final workspaceTerminated = decoded is Map<String, dynamic> &&
          decoded['workspaceTerminated'] == true;
      final epochId = decoded is Map<String, dynamic>
          ? (decoded['epochId']?.toString() ?? '')
          : '';
      final terminatedAt = decoded is Map<String, dynamic>
          ? (decoded['terminatedAt']?.toString() ?? '')
          : '';

      final remoteItems = <TenderItem>[];
      for (final raw in rawItems.whereType<Map<String, dynamic>>()) {
        remoteItems.add(TenderItem.fromJson(raw));
      }

      final merged =
          workspaceTerminated ? remoteItems : mergeItems(localItems, remoteItems);
      return CloudSyncResult(
        success: true,
        message: workspaceTerminated
            ? 'Workspace database was terminated remotely.'
            : 'Synced ${merged.where((e) => !e.isDeleted).length} active reminders with Turso ($pushedCount pushed, ${remoteItems.length} total).',
        mergedItems: merged,
        pushedCount: pushedCount,
        pulledCount: remoteItems.length,
        workspaceTerminated: workspaceTerminated,
        epochId: epochId,
        terminatedAt: terminatedAt,
      );
    } catch (e) {
      return CloudSyncResult(
        success: false,
        message: 'Cloud sync error: $e',
        mergedItems: localItems,
      );
    }
  }

  Future<CloudSyncResult> _syncRemindersDirectTurso(
    List<TenderItem> localItems,
    SyncConfig config,
  ) async {
    try {
      await _ensureDirectTursoSchema(config);
      final ws = config.workspaceId.trim();
      final pullResults = await _executeTursoPipeline(config, [
        (
          sql:
              'SELECT id, payload FROM meridian_reminders WHERE workspace_id = ?',
          args: [ws],
        ),
      ]);

      final rows = (pullResults.first['rows'] as List<dynamic>? ?? const []);
      final remoteItems = <TenderItem>[];
      final remoteById = <String, TenderItem>{};

      for (final row in rows.whereType<List<dynamic>>()) {
        if (row.length < 2) continue;
        final payloadText = _tursoCellText(row[1]);
        if (payloadText == null) continue;
        final decoded = jsonDecode(payloadText);
        if (decoded is Map<String, dynamic>) {
          final item = TenderItem.fromJson(decoded);
          remoteItems.add(item);
          remoteById[item.id] = item;
        }
      }

      final merged = mergeItems(localItems, remoteItems);
      final toPush = merged.where((item) {
        final remote = remoteById[item.id];
        return remote == null || item.updatedAt.isAfter(remote.updatedAt);
      }).toList();

      if (toPush.isNotEmpty) {
        final upserts = toPush
            .map(
              (item) => (
                sql: '''
                  INSERT INTO meridian_reminders (id, workspace_id, payload, updated_at, deleted_at)
                  VALUES (?, ?, ?, ?, ?)
                  ON CONFLICT (workspace_id, id) DO UPDATE SET
                    payload = excluded.payload,
                    updated_at = excluded.updated_at,
                    deleted_at = excluded.deleted_at
                ''',
                args: <Object?>[
                  item.id,
                  ws,
                  jsonEncode(item.toJson()),
                  item.updatedAt.toUtc().toIso8601String(),
                  item.deletedAt?.toUtc().toIso8601String(),
                ],
              ),
            )
            .toList();
        await _executeTursoPipeline(config, upserts);
      }

      return CloudSyncResult(
        success: true,
        message:
            'Synced ${merged.where((e) => !e.isDeleted).length} active reminders directly with Turso (${toPush.length} pushed, ${remoteItems.length} pulled).',
        mergedItems: merged,
        pushedCount: toPush.length,
        pulledCount: remoteItems.length,
      );
    } catch (e) {
      return CloudSyncResult(
        success: false,
        message: 'Direct Turso sync error: $e',
        mergedItems: localItems,
      );
    }
  }

  /// Syncs Admin, Manager, and Employee profiles with Render or Direct Turso DB.
  Future<
      ({
        bool ok,
        List<UserProfile> profiles,
        String message,
        bool workspaceTerminated,
        String epochId,
        String terminatedAt,
      })> syncProfiles({
    required List<UserProfile> localProfiles,
    required SyncConfig config,
    List<String> deletedIds = const [],
  }) async {
    if (!config.isConfigured) {
      return (
        ok: false,
        profiles: localProfiles,
        message: 'Not configured.',
        workspaceTerminated: false,
        epochId: '',
        terminatedAt: '',
      );
    }
    final normalized = normalizeEndpointUrl(config.backendUrl);
    final endpointCheck = _validateEndpoint(normalized);
    if (!endpointCheck.isSafe) {
      return (
        ok: false,
        profiles: localProfiles,
        message: 'API Security Block: ${endpointCheck.reason}',
        workspaceTerminated: false,
        epochId: '',
        terminatedAt: '',
      );
    }

    if (isDirectTursoEndpoint(normalized)) {
      final direct = await _syncProfilesDirectTurso(
        localProfiles: localProfiles,
        config: config,
        deletedIds: deletedIds,
      );
      return (
        ok: direct.ok,
        profiles: direct.profiles,
        message: direct.message,
        workspaceTerminated: false,
        epochId: '',
        terminatedAt: '',
      );
    }

    try {
      final res = await _client
          .post(
            Uri.parse('$normalized/api/profiles/sync'),
            headers: _headers(config),
            body: jsonEncode({
              'workspaceId': config.workspaceId.trim(),
              'epochId': config.workspaceEpochId,
              'profiles': localProfiles.map((u) => u.toJson()).toList(),
              'deletedIds': deletedIds,
            }),
          )
          .timeout(const Duration(seconds: 45));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return (
          ok: false,
          profiles: localProfiles,
          message: 'Profile sync failed (${res.statusCode}): ${res.body}',
          workspaceTerminated: false,
          epochId: '',
          terminatedAt: '',
        );
      }

      final decoded = jsonDecode(res.body);
      final rawList =
          decoded is Map<String, dynamic> && decoded['profiles'] is List
              ? decoded['profiles'] as List<dynamic>
              : const <dynamic>[];
      final synced = rawList
          .whereType<Map<String, dynamic>>()
          .map(UserProfile.fromJson)
          .toList();
      final workspaceTerminated = decoded is Map<String, dynamic> &&
          decoded['workspaceTerminated'] == true;
      final epochId = decoded is Map<String, dynamic>
          ? (decoded['epochId']?.toString() ?? '')
          : '';
      final terminatedAt = decoded is Map<String, dynamic>
          ? (decoded['terminatedAt']?.toString() ?? '')
          : '';

      return (
        ok: true,
        profiles: workspaceTerminated
            ? synced
            : (synced.isEmpty && localProfiles.isNotEmpty
                ? localProfiles
                : synced),
        message: workspaceTerminated
            ? 'Workspace database was terminated remotely.'
            : 'Synced ${synced.length} profile(s) with Turso.',
        workspaceTerminated: workspaceTerminated,
        epochId: epochId,
        terminatedAt: terminatedAt,
      );
    } catch (e) {
      return (
        ok: false,
        profiles: localProfiles,
        message: 'Profile sync error: $e',
        workspaceTerminated: false,
        epochId: '',
        terminatedAt: '',
      );
    }
  }

  Future<({bool ok, List<UserProfile> profiles, String message})>
      _syncProfilesDirectTurso({
    required List<UserProfile> localProfiles,
    required SyncConfig config,
    List<String> deletedIds = const [],
  }) async {
    try {
      await _ensureDirectTursoSchema(config);
      final ws = config.workspaceId.trim();
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final statements = <({String sql, List<Object?> args})>[];

      for (final delId in deletedIds) {
        statements.add((
          sql: '''
            UPDATE meridian_profiles
            SET deleted_at = ?, updated_at = ?, is_active = 0
            WHERE workspace_id = ? AND id = ?
          ''',
          args: [nowIso, nowIso, ws, delId],
        ));
      }

      for (final profile in localProfiles) {
        final algo = SecurityService.isPbkdf2Hash(profile.passwordHash)
            ? 'pbkdf2_sha256'
            : 'sha256_legacy';
        statements.add((
          sql: '''
            INSERT INTO meridian_profiles
              (id, workspace_id, username, contact, role, is_active,
               password_hash, password_salt, pin_hash, pin_salt, hash_algorithm,
               payload, updated_at, deleted_at)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL)
            ON CONFLICT (workspace_id, id) DO UPDATE SET
              username = excluded.username,
              contact = excluded.contact,
              role = excluded.role,
              is_active = excluded.is_active,
              password_hash = excluded.password_hash,
              password_salt = excluded.password_salt,
              pin_hash = excluded.pin_hash,
              pin_salt = excluded.pin_salt,
              hash_algorithm = excluded.hash_algorithm,
              payload = excluded.payload,
              updated_at = excluded.updated_at
            WHERE meridian_profiles.deleted_at IS NULL
          ''',
          args: [
            profile.id,
            ws,
            profile.username,
            profile.contact,
            profile.role.name,
            profile.isActive ? 1 : 0,
            profile.passwordHash,
            profile.passwordSalt,
            profile.pinHash,
            profile.pinSalt,
            algo,
            jsonEncode(profile.toJson()),
            nowIso,
          ],
        ));
      }

      statements.add((
        sql:
            'SELECT payload FROM meridian_profiles WHERE workspace_id = ? AND deleted_at IS NULL',
        args: [ws],
      ));

      final results = await _executeTursoPipeline(config, statements);
      final lastRows =
          (results.last['rows'] as List<dynamic>? ?? const <dynamic>[]);
      final synced = <UserProfile>[];
      for (final row in lastRows.whereType<List<dynamic>>()) {
        if (row.isEmpty) continue;
        final text = _tursoCellText(row[0]);
        if (text == null) continue;
        final decoded = jsonDecode(text);
        if (decoded is Map<String, dynamic>) {
          synced.add(UserProfile.fromJson(decoded));
        }
      }

      return (
        ok: true,
        profiles: synced.isEmpty && localProfiles.isNotEmpty
            ? localProfiles
            : synced,
        message: 'Synced ${synced.length} profile(s) directly with Turso.',
      );
    } catch (e) {
      return (
        ok: false,
        profiles: localProfiles,
        message: 'Direct Turso profile sync error: $e',
      );
    }
  }

  /// Admin-only remote workspace termination (erases reminders, profiles & logs).
  Future<({bool ok, String message, String epochId, String terminatedAt})>
      terminateWorkspace({
    required SyncConfig config,
    required String adminPassword,
  }) async {
    if (!config.isConfigured) {
      return (
        ok: true,
        message: 'Local database terminated.',
        epochId: '',
        terminatedAt: '',
      );
    }
    final normalized = normalizeEndpointUrl(config.backendUrl);
    final endpointCheck = _validateEndpoint(normalized);
    if (!endpointCheck.isSafe) {
      return (
        ok: false,
        message: 'Endpoint blocked: ${endpointCheck.reason}',
        epochId: '',
        terminatedAt: '',
      );
    }

    if (isDirectTursoEndpoint(normalized)) {
      try {
        final ws = config.workspaceId.trim();
        await _executeTursoPipeline(config, [
          (sql: 'DELETE FROM meridian_reminders WHERE workspace_id = ?', args: [ws]),
          (sql: 'DELETE FROM meridian_profiles WHERE workspace_id = ?', args: [ws]),
          (sql: 'DELETE FROM meridian_login_limits WHERE identifier_key LIKE ?', args: ['$ws:%']),
          (sql: 'DELETE FROM meridian_security_logs WHERE workspace_id = ?', args: [ws]),
        ]);
        return (
          ok: true,
          message: 'Workspace database terminated cleanly.',
          epochId: '',
          terminatedAt: DateTime.now().toUtc().toIso8601String(),
        );
      } catch (e) {
        return (
          ok: false,
          message: 'Cloud termination failed: $e',
          epochId: '',
          terminatedAt: '',
        );
      }
    }

    try {
      final res = await _client
          .post(
            Uri.parse('$normalized/api/workspace/terminate'),
            headers: _headers(config),
            body: jsonEncode({
              'workspaceId': config.workspaceId.trim(),
              'adminPassword': adminPassword,
            }),
          )
          .timeout(const Duration(seconds: 60));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        final decoded = jsonDecode(res.body);
        final epochId = decoded is Map<String, dynamic>
            ? (decoded['epochId']?.toString() ?? '')
            : '';
        final terminatedAt = decoded is Map<String, dynamic>
            ? (decoded['terminatedAt']?.toString() ?? '')
            : '';
        return (
          ok: true,
          message: 'All workspace data terminated cleanly.',
          epochId: epochId,
          terminatedAt: terminatedAt,
        );
      }
      final decoded = jsonDecode(res.body);
      final msg = decoded is Map<String, dynamic>
          ? (decoded['error']?.toString() ?? 'Database termination failed.')
          : 'Database termination failed (${res.statusCode}).';
      return (ok: false, message: msg, epochId: '', terminatedAt: '');
    } catch (e) {
      return (
        ok: false,
        message: 'Cloud termination error: $e',
        epochId: '',
        terminatedAt: '',
      );
    }
  }
}
