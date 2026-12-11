import 'dart:convert';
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

  const CloudSyncResult({
    required this.success,
    required this.message,
    required this.mergedItems,
    this.pushedCount = 0,
    this.pulledCount = 0,
  });
}

class CloudSyncService {
  final http.Client _client;

  CloudSyncService({http.Client? client}) : _client = client ?? http.Client();

  String _normalizedUrl(String raw) {
    var trimmed = raw.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Map<String, String> _headers(SyncConfig config) {
    final token = config.apiKey;
    return {
      'x-api-key': token,
      'apikey': token,
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };
  }

  Future<({bool ok, String message})> testConnection(SyncConfig config) async {
    if (!config.isConfigured) {
      return (
        ok: false,
        message: 'Enter Render Backend URL, API Key, and Workspace ID first.'
      );
    }
    final endpointCheck = SecurityService.validateApiEndpoint(config.backendUrl);
    if (!endpointCheck.isSafe) {
      return (ok: false, message: 'API Security Block: ${endpointCheck.reason}');
    }

    try {
      final base = _normalizedUrl(config.backendUrl);
      final workspace = Uri.encodeQueryComponent(config.workspaceId.trim());
      final statusUri = Uri.parse('$base/api/sync/status?workspaceId=$workspace');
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
        return (ok: false, message: 'Unauthorized: Check your Render MERIDIAN_API_KEY.');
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
        message: 'Render cloud sync not configured.',
        mergedItems: localItems,
      );
    }

    final endpointCheck = SecurityService.validateApiEndpoint(config.backendUrl);
    if (!endpointCheck.isSafe) {
      return CloudSyncResult(
        success: false,
        message: 'API Security Block: ${endpointCheck.reason}',
        mergedItems: localItems,
      );
    }

    final base = _normalizedUrl(config.backendUrl);
    try {
      final syncUri = Uri.parse('$base/api/reminders/sync');
      final res = await _client
          .post(
            syncUri,
            headers: _headers(config),
            body: jsonEncode({
              'workspaceId': config.workspaceId.trim(),
              'items': localItems.map((e) => e.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 25));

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

      final remoteItems = <TenderItem>[];
      for (final raw in rawItems.whereType<Map<String, dynamic>>()) {
        remoteItems.add(TenderItem.fromJson(raw));
      }

      final merged = mergeItems(localItems, remoteItems);
      return CloudSyncResult(
        success: true,
        message:
            'Synced ${merged.where((e) => !e.isDeleted).length} active reminders with Turso ($pushedCount pushed, ${remoteItems.length} total).',
        mergedItems: merged,
        pushedCount: pushedCount,
        pulledCount: remoteItems.length,
      );
    } catch (e) {
      return CloudSyncResult(
        success: false,
        message: 'Cloud sync error: $e',
        mergedItems: localItems,
      );
    }
  }

  /// Syncs Admin, Manager, and Employee profiles with Render + Turso.
  Future<({bool ok, List<UserProfile> profiles, String message})> syncProfiles({
    required List<UserProfile> localProfiles,
    required SyncConfig config,
    List<String> deletedIds = const [],
  }) async {
    if (!config.isConfigured) {
      return (ok: false, profiles: localProfiles, message: 'Not configured.');
    }
    final endpointCheck = SecurityService.validateApiEndpoint(config.backendUrl);
    if (!endpointCheck.isSafe) {
      return (
        ok: false,
        profiles: localProfiles,
        message: 'API Security Block: ${endpointCheck.reason}',
      );
    }

    try {
      final base = _normalizedUrl(config.backendUrl);
      final res = await _client
          .post(
            Uri.parse('$base/api/profiles/sync'),
            headers: _headers(config),
            body: jsonEncode({
              'workspaceId': config.workspaceId.trim(),
              'profiles': localProfiles.map((u) => u.toJson()).toList(),
              'deletedIds': deletedIds,
            }),
          )
          .timeout(const Duration(seconds: 25));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        return (
          ok: false,
          profiles: localProfiles,
          message: 'Profile sync failed (${res.statusCode}): ${res.body}',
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

      return (
        ok: true,
        profiles: synced.isEmpty && localProfiles.isNotEmpty
            ? localProfiles
            : synced,
        message: 'Synced ${synced.length} profile(s) with Turso.',
      );
    } catch (e) {
      return (ok: false, profiles: localProfiles, message: 'Profile sync error: $e');
    }
  }
}
