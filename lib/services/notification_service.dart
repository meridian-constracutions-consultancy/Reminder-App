import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/reminder_rule.dart';
import '../models/tender_item.dart';
import 'audio_tune_service.dart';

class TriggeredAlertEvent {
  final String tenderId;
  final String ruleId;
  final String title;
  final String body;
  final DateTime triggeredAt;

  const TriggeredAlertEvent({
    required this.tenderId,
    required this.ruleId,
    required this.title,
    required this.body,
    required this.triggeredAt,
  });
}

class OfflineAlarmStatus {
  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;
  final bool backgroundTrayReady;
  final int pendingOfflineCount;
  final TargetPlatform platform;
  final bool isWeb;

  const OfflineAlarmStatus({
    required this.notificationsEnabled,
    required this.exactAlarmsEnabled,
    required this.backgroundTrayReady,
    required this.pendingOfflineCount,
    required this.platform,
    required this.isWeb,
  });

  bool get isFullyArmed =>
      !isWeb &&
      notificationsEnabled &&
      (platform != TargetPlatform.android || exactAlarmsEnabled);
}

class NotificationService {
  static const String _androidChannelId = 'meridian_alarm_default';
  static const String _androidChannelName = 'Meridian Offline Alarms';
  static const String _androidChannelDesc =
      'Offline alarm pop-ups for Meridian Constructions tenders and tasks even when the app is closed.';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final AudioTuneService _audio = AudioTuneService();

  final StreamController<TriggeredAlertEvent> _inAppAlertsController =
      StreamController<TriggeredAlertEvent>.broadcast();

  final StreamController<String> _tappedTenderIdController =
      StreamController<String>.broadcast();

  bool _initialized = false;
  bool _permissionsGranted = false;

  Stream<TriggeredAlertEvent> get inAppAlerts => _inAppAlertsController.stream;
  Stream<String> get tappedTenderIds => _tappedTenderIdController.stream;
  bool get isInitialized => _initialized;
  bool get permissionsGranted => _permissionsGranted;

  void setAudioEnabled(bool enabled) {
    _audio.setEnabled(enabled);
  }

  Future<void> previewTune({
    required NotificationTunePreset preset,
    String customTunePath = '',
    String customTuneBase64 = '',
  }) async {
    await _audio.playTune(
      preset: preset,
      customTunePath: customTunePath,
      customTuneBase64: customTuneBase64,
    );
  }

  Future<void> initialize() async {
    if (_initialized || kIsWeb) return;

    try {
      tz_data.initializeTimeZones();
      final localTzName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(localTzName));
    } catch (_) {
      // Fallback safely if timezone lookup fails in restricted environments
      try {
        tz.setLocalLocation(tz.UTC);
      } catch (_) {}
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const windowsSettings = WindowsInitializationSettings(
      appName: 'Meridian Constructions Reminder App',
      appUserModelId: 'Com.MeridianConstructions.ReminderApp',
      guid: 'a8e1c4b2-7d3e-4f91-9b2a-4e8c1d7a5f30',
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      windows: windowsSettings,
    );

    try {
      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            _tappedTenderIdController.add(payload);
          }
        },
      );
      _initialized = true;
    } catch (_) {
      // Ignore in test environments without platform channels
    }

    await requestPermissions();
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb || !_initialized) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        final notifOk =
            await androidPlugin?.requestNotificationsPermission() ?? true;
        await androidPlugin?.requestExactAlarmsPermission();
        await androidPlugin?.requestFullScreenIntentPermission();
        _permissionsGranted = notifOk;
        return notifOk;
      }
      _permissionsGranted = true;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Requests all Android permissions needed for offline alarm delivery
  /// (notifications, exact alarm clock, and lock-screen full-screen intent).
  Future<OfflineAlarmStatus> requestAllBackgroundPermissions({
    int expectedFutureCount = 0,
  }) async {
    if (!kIsWeb && _initialized && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
        await androidPlugin?.requestExactAlarmsPermission();
        await androidPlugin?.requestFullScreenIntentPermission();
      } catch (_) {}
    }
    return getOfflineAlarmStatus(expectedFutureCount: expectedFutureCount);
  }

  /// Returns live readiness status for offline background alarms.
  Future<OfflineAlarmStatus> getOfflineAlarmStatus({
    int expectedFutureCount = 0,
  }) async {
    if (kIsWeb) {
      return OfflineAlarmStatus(
        notificationsEnabled: false,
        exactAlarmsEnabled: false,
        backgroundTrayReady: false,
        pendingOfflineCount: 0,
        platform: defaultTargetPlatform,
        isWeb: true,
      );
    }

    var notificationsEnabled = _permissionsGranted;
    var exactAlarmsEnabled = true;
    var pendingCount = expectedFutureCount;

    if (_initialized && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        notificationsEnabled =
            await androidPlugin?.areNotificationsEnabled() ??
                _permissionsGranted;
        exactAlarmsEnabled =
            await androidPlugin?.canScheduleExactNotifications() ?? true;
        final pending = await _plugin.pendingNotificationRequests();
        pendingCount = pending.length;
      } catch (_) {}
    }

    _permissionsGranted = notificationsEnabled;
    return OfflineAlarmStatus(
      notificationsEnabled: notificationsEnabled,
      exactAlarmsEnabled: exactAlarmsEnabled,
      backgroundTrayReady:
          defaultTargetPlatform == TargetPlatform.windows ||
              defaultTargetPlatform == TargetPlatform.android,
      pendingOfflineCount: pendingCount,
      platform: defaultTargetPlatform,
      isWeb: false,
    );
  }

  NotificationDetails _buildDetails({
    required String title,
    required String body,
    bool urgent = true,
    NotificationTunePreset tunePreset = NotificationTunePreset.meridianBrass,
  }) {
    final hasRawSound = tunePreset.rawResourceName.isNotEmpty;
    final channelId = hasRawSound
        ? 'meridian_alarm_${tunePreset.rawResourceName}'
        : _androidChannelId;
    final channelName = hasRawSound
        ? 'Meridian Offline Alarms (${tunePreset.label})'
        : _androidChannelName;

    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: _androidChannelDesc,
      importance: Importance.max,
      priority: Priority.max,
      ticker: 'Meridian Alarm',
      sound: hasRawSound
          ? RawResourceAndroidNotificationSound(tunePreset.rawResourceName)
          : null,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      channelBypassDnd: true,
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(
        body,
        contentTitle: title,
        summaryText: 'Meridian Constructions • Offline Alarm',
      ),
      enableLights: true,
      enableVibration: true,
      fullScreenIntent: urgent || true,
      category: AndroidNotificationCategory.alarm,
    );

    final windowsDetails = WindowsNotificationDetails(
      duration: WindowsNotificationDuration.long,
      scenario: urgent
          ? WindowsNotificationScenario.alarm
          : WindowsNotificationScenario.reminder,
      subtitle: 'Meridian Constructions Reminder App',
    );

    return NotificationDetails(
      android: androidDetails,
      windows: windowsDetails,
    );
  }

  int notificationIdFor(String tenderId, String ruleId) {
    return ('$tenderId:$ruleId'.hashCode) & 0x7FFFFFFF;
  }

  String firedKeyFor(String tenderId, String ruleId, DateTime scheduledAt) {
    return '$tenderId|$ruleId|${scheduledAt.toIso8601String()}';
  }

  /// Syncs future OS-level scheduled notifications on Android / Windows.
  Future<void> syncScheduledNotifications(List<TenderItem> items) async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      return;
    }

    final now = DateTime.now();
    for (final item in items) {
      if (item.isDeleted || item.status != TenderStatus.active) continue;
      for (final rule in item.reminders) {
        if (!rule.enabled) continue;
        final fireAt = rule.scheduledDateTime(item.dueDateTime);
        if (!fireAt.isAfter(now)) continue;

        final copy = rule.buildAlertCopy(
          tenderTitle: item.title,
          dueDateTime: item.dueDateTime,
          referenceNo: item.referenceNo,
        );
        final id = notificationIdFor(item.id, rule.id);
        final tzTime = tz.TZDateTime.from(fireAt, tz.local);

        final details = _buildDetails(
          title: copy.title,
          body: copy.body,
          tunePreset: item.tunePreset,
          urgent: rule.priority == NotificationPriority.extremeHigh ||
              item.isDueTomorrowAt(fireAt) ||
              item.isDueTodayAt(fireAt),
        );

        try {
          await _plugin.zonedSchedule(
            id,
            copy.title,
            copy.body,
            tzTime,
            details,
            androidScheduleMode: AndroidScheduleMode.alarmClock,
            payload: item.id,
          );
        } catch (_) {
          // Fallback through exactAllowWhileIdle -> inexactAllowWhileIdle if alarm clock permission is denied
          if (defaultTargetPlatform == TargetPlatform.android) {
            try {
              await _plugin.zonedSchedule(
                id,
                copy.title,
                copy.body,
                tzTime,
                details,
                androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
                payload: item.id,
              );
            } catch (_) {
              try {
                await _plugin.zonedSchedule(
                  id,
                  copy.title,
                  copy.body,
                  tzTime,
                  details,
                  androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
                  payload: item.id,
                );
              } catch (_) {}
            }
          }
        }
      }
    }
  }

  /// Evaluates all active reminders against [now] and emits pop-ups for
  /// newly due reminders (including reminders missed within the last 36 hours).
  Future<List<TriggeredAlertEvent>> evaluateDueReminders({
    required List<TenderItem> items,
    required Set<String> alreadyFiredKeys,
    DateTime? referenceNow,
  }) async {
    final now = referenceNow ?? DateTime.now();
    final earliestCatchUp = now.subtract(const Duration(hours: 36));
    final triggered = <TriggeredAlertEvent>[];

    for (final item in items) {
      if (item.isDeleted || item.status != TenderStatus.active) continue;
      for (final rule in item.reminders) {
        if (!rule.enabled) continue;
        final fireAt = rule.scheduledDateTime(item.dueDateTime);
        if (fireAt.isAfter(now)) continue;
        if (fireAt.isBefore(earliestCatchUp)) continue;

        final key = firedKeyFor(item.id, rule.id, fireAt);
        if (alreadyFiredKeys.contains(key)) continue;

        alreadyFiredKeys.add(key);
        final copy = rule.buildAlertCopy(
          tenderTitle: item.title,
          dueDateTime: item.dueDateTime,
          referenceNo: item.referenceNo,
        );

        final event = TriggeredAlertEvent(
          tenderId: item.id,
          ruleId: rule.id,
          title: copy.title,
          body: copy.body,
          triggeredAt: now,
        );
        triggered.add(event);

        await showInstantPopup(
          id: notificationIdFor(item.id, rule.id),
          title: copy.title,
          body: copy.body,
          tenderId: item.id,
          tunePreset: item.tunePreset,
          customTunePath: item.customTunePath,
          customTuneBase64: item.customTuneBase64,
        );
        _inAppAlertsController.add(event);
      }
    }
    return triggered;
  }

  Future<void> showInstantPopup({
    required int id,
    required String title,
    required String body,
    String? tenderId,
    NotificationTunePreset tunePreset = NotificationTunePreset.meridianBrass,
    String customTunePath = '',
    String customTuneBase64 = '',
  }) async {
    await _audio.playTune(
      preset: tunePreset,
      customTunePath: customTunePath,
      customTuneBase64: customTuneBase64,
    );
    if (_initialized && !kIsWeb) {
      try {
        await _plugin.show(
          id,
          title,
          body,
          _buildDetails(title: title, body: body, tunePreset: tunePreset),
          payload: tenderId,
        );
      } catch (_) {}
    }
  }

  Future<void> showTestPopup({
    NotificationTunePreset tunePreset = NotificationTunePreset.meridianBrass,
    String customTunePath = '',
    String customTuneBase64 = '',
  }) async {
    final now = DateTime.now();
    const title = 'Tomorrow is the last date: NH-44 Culvert & Road Tender';
    const body =
        'Tender ID: MC/2026/T-104 • Test Pop-up from Meridian Constructions Reminder App';

    await showInstantPopup(
      id: 909091,
      title: title,
      body: body,
      tunePreset: tunePreset,
      customTunePath: customTunePath,
      customTuneBase64: customTuneBase64,
    );
    _inAppAlertsController.add(
      TriggeredAlertEvent(
        tenderId: 'test-preview',
        ruleId: 'test',
        title: title,
        body: body,
        triggeredAt: now,
      ),
    );
  }

  void dispose() {
    _audio.dispose();
    _inAppAlertsController.close();
    _tappedTenderIdController.close();
  }
}
