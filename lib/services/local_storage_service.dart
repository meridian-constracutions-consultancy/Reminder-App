import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/sync_config.dart';
import '../models/tender_item.dart';
import '../models/user_profile.dart';
import '../services/security_service.dart';
import 'mirror_writer_stub.dart'
    if (dart.library.io) 'mirror_writer_io.dart';

class LocalStorageService {
  static const _tendersKey = 'meridian_tenders_v1';
  static const _syncConfigKey = 'meridian_sync_config_v1';
  static const _firedKeysKey = 'meridian_fired_keys_v1';
  static const _usersKey = 'meridian_user_profiles_v2';
  static const _activeUserIdKey = 'meridian_active_user_id_v2';

  final bool enableMirrorFile;

  const LocalStorageService({this.enableMirrorFile = true});

  Future<List<TenderItem>> loadTenders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_tendersKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(TenderItem.fromJson)
        .toList();
  }

  Future<void> saveTenders(List<TenderItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(items.map((e) => e.toJson()).toList());
    await prefs.setString(_tendersKey, encoded);
    await _writeMirrorFile(encoded);
  }

  Future<SyncConfig> loadSyncConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_syncConfigKey);
    if (raw == null || raw.isEmpty) return const SyncConfig();
    return SyncConfig.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }

  Future<void> saveSyncConfig(SyncConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_syncConfigKey, jsonEncode(config.toJson()));
  }

  Future<Set<String>> loadFiredRuleKeys() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_firedKeysKey) ?? const [];
    return list.toSet();
  }

  Future<void> saveFiredRuleKeys(Set<String> keys) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = keys.length > 500
        ? keys.skip(keys.length - 500).toList()
        : keys.toList();
    await prefs.setStringList(_firedKeysKey, trimmed);
  }

  Future<List<UserProfile>> loadUserProfiles() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_usersKey);
    if (raw == null || raw.isEmpty) {
      return [];
    }
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(UserProfile.fromJson)
        .toList();
  }

  Future<void> saveUserProfiles(List<UserProfile> profiles) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _usersKey,
      jsonEncode(profiles.map((e) => e.toJson()).toList()),
    );
  }

  Future<String?> loadLastUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_activeUserIdKey);
  }

  Future<void> saveLastUserId(String? userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (userId == null) {
      await prefs.remove(_activeUserIdKey);
    } else {
      await prefs.setString(_activeUserIdKey, userId);
    }
  }

  String exportBackupJson(List<TenderItem> items) {
    final rawList =
        items.where((e) => !e.isDeleted).map((e) => e.toJson()).toList();
    final listEncoded = jsonEncode(rawList);
    final payload = {
      'app': 'Meridian Constructions Reminder App',
      'exportedAt': DateTime.now().toIso8601String(),
      'version': 1,
      'checksum': SecurityService.computePayloadSignature(listEncoded),
      'tenders': rawList,
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  List<TenderItem> parseBackupJson(String jsonText) {
    final decoded = jsonDecode(jsonText);
    if (decoded is Map<String, dynamic> && decoded['tenders'] is List) {
      final expected = decoded['checksum'] as String?;
      if (expected != null && expected.isNotEmpty) {
        final actual = SecurityService.computePayloadSignature(
          jsonEncode(decoded['tenders']),
        );
        if (expected != actual) {
          throw const FormatException(
            'Security verification failed: backup checksum mismatch.',
          );
        }
      }
      return (decoded['tenders'] as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(TenderItem.fromJson)
          .toList();
    }
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(TenderItem.fromJson)
          .toList();
    }
    throw const FormatException('Unrecognized Meridian backup format.');
  }

  Future<String?> _writeMirrorFile(String encodedJson) async {
    if (kIsWeb || !enableMirrorFile) return null;
    return writeMirrorBackupFile(encodedJson);
  }
}
