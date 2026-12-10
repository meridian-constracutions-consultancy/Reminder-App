import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/sync_config.dart';
import '../models/tender_item.dart';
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

  static const String supabaseSetupSql = '''
-- Run this once in your Supabase SQL Editor to enable PC <-> Mobile sync:
create table if not exists public.meridian_reminders (
  id text primary key,
  workspace_id text not null,
  payload jsonb not null,
  updated_at timestamptz not null,
  deleted_at timestamptz
);

create index if not exists idx_meridian_workspace
  on public.meridian_reminders (workspace_id, updated_at desc);

alter table public.meridian_reminders enable row level security;

-- Workspace-keyed policy for company devices (replace or tighten with Auth if desired)
create policy "Meridian workspace sync"
  on public.meridian_reminders
  for all
  using (true)
  with check (true);
''';

  String _normalizedUrl(String raw) {
    var trimmed = raw.trim();
    if (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Map<String, String> _headers(SyncConfig config, {bool upsert = false}) {
    return {
      'apikey': config.supabaseAnonKey.trim(),
      'Authorization': 'Bearer ${config.supabaseAnonKey.trim()}',
      'Content-Type': 'application/json',
      if (upsert) 'Prefer': 'resolution=merge-duplicates,return=minimal',
    };
  }

  Future<({bool ok, String message})> testConnection(SyncConfig config) async {
    if (!config.isConfigured) {
      return (
        ok: false,
        message: 'Enter Supabase URL, Anon Key, and Workspace ID first.'
      );
    }
    final endpointCheck = SecurityService.validateApiEndpoint(config.supabaseUrl);
    if (!endpointCheck.isSafe) {
      return (ok: false, message: 'API Security Block: ${endpointCheck.reason}');
    }
    try {
      final base = _normalizedUrl(config.supabaseUrl);
      final uri = Uri.parse(
        '$base/rest/v1/meridian_reminders?select=id&limit=1',
      );
      final res = await _client
          .get(uri, headers: _headers(config))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return (ok: true, message: 'Connected to Supabase cloud workspace.');
      }
      return (
        ok: false,
        message: 'Supabase responded ${res.statusCode}: ${res.body}'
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

    final endpointCheck = SecurityService.validateApiEndpoint(config.supabaseUrl);
    if (!endpointCheck.isSafe) {
      return CloudSyncResult(
        success: false,
        message: 'API Security Block: ${endpointCheck.reason}',
        mergedItems: localItems,
      );
    }

    final base = _normalizedUrl(config.supabaseUrl);
    final workspace = Uri.encodeQueryComponent(config.workspaceId.trim());

    try {
      // 1. Pull all records for this company workspace
      final pullUri = Uri.parse(
        '$base/rest/v1/meridian_reminders?workspace_id=eq.$workspace&select=id,payload,updated_at,deleted_at',
      );
      final pullRes = await _client
          .get(pullUri, headers: _headers(config))
          .timeout(const Duration(seconds: 15));

      if (pullRes.statusCode < 200 || pullRes.statusCode >= 300) {
        return CloudSyncResult(
          success: false,
          message: 'Cloud pull failed (${pullRes.statusCode}): ${pullRes.body}',
          mergedItems: localItems,
        );
      }

      final rows = jsonDecode(pullRes.body) as List<dynamic>;
      final remoteItems = <TenderItem>[];
      final remoteById = <String, TenderItem>{};

      for (final row in rows.whereType<Map<String, dynamic>>()) {
        final payload = row['payload'];
        if (payload is Map<String, dynamic>) {
          final item = TenderItem.fromJson(payload);
          remoteItems.add(item);
          remoteById[item.id] = item;
        }
      }

      // 2. Merge local + remote
      final merged = mergeItems(localItems, remoteItems);

      // 3. Push items that are newer locally or missing remotely
      final toPush = merged.where((item) {
        final remote = remoteById[item.id];
        return remote == null || item.updatedAt.isAfter(remote.updatedAt);
      }).toList();

      if (toPush.isNotEmpty) {
        final pushUri = Uri.parse('$base/rest/v1/meridian_reminders');
        final body = jsonEncode(
          toPush
              .map((item) => {
                    'id': item.id,
                    'workspace_id': config.workspaceId.trim(),
                    'payload': item.toJson(),
                    'updated_at': item.updatedAt.toUtc().toIso8601String(),
                    'deleted_at': item.deletedAt?.toUtc().toIso8601String(),
                  })
              .toList(),
        );

        final pushRes = await _client
            .post(pushUri, headers: _headers(config, upsert: true), body: body)
            .timeout(const Duration(seconds: 15));

        if (pushRes.statusCode < 200 || pushRes.statusCode >= 300) {
          return CloudSyncResult(
            success: false,
            message:
                'Cloud push failed (${pushRes.statusCode}): ${pushRes.body}',
            mergedItems: merged,
          );
        }
      }

      return CloudSyncResult(
        success: true,
        message:
            'Synced ${merged.where((e) => !e.isDeleted).length} active items (${toPush.length} pushed, ${remoteItems.length} fetched).',
        mergedItems: merged,
        pushedCount: toPush.length,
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
}
