import 'dart:convert';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import '../models/tender_item.dart';

/// Plays built-in Meridian notification chimes or user-selected custom audio
/// files across Chrome Web, Android, and Windows.
class AudioTuneService {
  AudioPlayer? _player;
  bool _enabled = true;

  void setEnabled(bool enabled) {
    _enabled = enabled;
  }

  Future<void> playTune({
    required NotificationTunePreset preset,
    String customTunePath = '',
    String customTuneBase64 = '',
  }) async {
    if (!_enabled) return;
    if (preset == NotificationTunePreset.systemDefault) return;

    try {
      final player = _player ??= AudioPlayer();
      await player.stop();
      if (preset == NotificationTunePreset.customFile) {
        if (kIsWeb && customTuneBase64.isNotEmpty) {
          final bytes = base64Decode(customTuneBase64);
          await player.play(BytesSource(bytes));
          return;
        }
        if (!kIsWeb && customTunePath.isNotEmpty) {
          await player.play(DeviceFileSource(customTunePath));
          return;
        }
        // Fallback to default Meridian brass chime if no custom file is attached
        await player.play(AssetSource('audio/meridian_brass_chime.wav'));
        return;
      }

      if (preset.rawResourceName.isNotEmpty) {
        await player.play(AssetSource('audio/${preset.rawResourceName}.wav'));
      }
    } catch (_) {
      // Safe no-op in headless/test environments
    }
  }

  Future<void> stop() async {
    try {
      await _player?.stop();
    } catch (_) {}
  }

  void dispose() {
    _player?.dispose();
  }
}
