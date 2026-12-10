import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../theme/meridian_theme.dart';

enum ReminderOffsetUnit {
  minutes('Minutes', 'min'),
  hours('Hours', 'hr'),
  days('Days', 'd'),
  weeks('Weeks', 'wk');

  final String label;
  final String shortLabel;
  const ReminderOffsetUnit(this.label, this.shortLabel);

  static ReminderOffsetUnit fromString(String value) {
    return ReminderOffsetUnit.values.firstWhere(
      (e) => e.name == value,
      orElse: () => ReminderOffsetUnit.days,
    );
  }
}

enum NotificationPriority {
  standard('Standard', MeridianColors.cyanBlueprint, MeridianColors.cyanBg),
  intermediate('Intermediate', MeridianColors.tealIntermediate, MeridianColors.tealBg),
  high('High', MeridianColors.amberTomorrow, MeridianColors.amberBg),
  extremeHigh('Extreme High', MeridianColors.crimsonAlert, MeridianColors.crimsonBg);

  final String label;
  final Color color;
  final Color bgColor;
  const NotificationPriority(this.label, this.color, this.bgColor);

  static NotificationPriority fromString(String value) {
    return NotificationPriority.values.firstWhere(
      (e) => e.name == value,
      orElse: () => NotificationPriority.intermediate,
    );
  }

  /// Automatically assigns priority based on how close the alert fires to due date.
  static NotificationPriority autoForRemaining(Duration remaining) {
    if (remaining.inMinutes <= 180) return NotificationPriority.extremeHigh;
    if (remaining.inHours <= 36) return NotificationPriority.high;
    if (remaining.inDays <= 7) return NotificationPriority.intermediate;
    return NotificationPriority.standard;
  }
}

enum ReminderBeforePreset {
  days15('15 days before', Duration(days: 15)),
  days7('7 days before', Duration(days: 7)),
  days5('5 days before', Duration(days: 5)),
  days3('3 days before', Duration(days: 3)),
  days1('1 day before', Duration(days: 1)),
  hours12('12 hours before', Duration(hours: 12)),
  hours3('3 hours before', Duration(hours: 3)),
  hours1('1 hour before', Duration(hours: 1)),
  minutes15('15 minutes before', Duration(minutes: 15)),
  custom('Custom time & duration', Duration.zero);

  final String label;
  final Duration defaultDuration;
  const ReminderBeforePreset(this.label, this.defaultDuration);

  static ReminderBeforePreset fromMinutes(int minutes) {
    for (final preset in ReminderBeforePreset.values) {
      if (preset != ReminderBeforePreset.custom &&
          preset.defaultDuration.inMinutes == minutes) {
        return preset;
      }
    }
    return ReminderBeforePreset.custom;
  }
}

/// Defines a single scheduled pop-up notification slot for a reminder.
class ReminderRule {
  final String id;
  final int amount;
  final ReminderOffsetUnit unit;
  final int notifyHour;
  final int notifyMinute;
  final bool useExactOffsetTime;
  final bool enabled;
  final String? customNote;

  /// Explicit scheduled timestamp for multi-slot custom schedules.
  final DateTime? exactFireAt;
  final NotificationPriority priority;

  const ReminderRule({
    required this.id,
    this.amount = 1,
    this.unit = ReminderOffsetUnit.days,
    this.notifyHour = 9,
    this.notifyMinute = 0,
    this.useExactOffsetTime = false,
    this.enabled = true,
    this.customNote,
    this.exactFireAt,
    this.priority = NotificationPriority.intermediate,
  });

  /// Computes the exact local DateTime this reminder should trigger.
  DateTime scheduledDateTime(DateTime dueDateTime) {
    if (exactFireAt != null) return exactFireAt!;

    if (useExactOffsetTime ||
        unit == ReminderOffsetUnit.minutes ||
        unit == ReminderOffsetUnit.hours) {
      final duration = switch (unit) {
        ReminderOffsetUnit.minutes => Duration(minutes: amount),
        ReminderOffsetUnit.hours => Duration(hours: amount),
        ReminderOffsetUnit.days => Duration(days: amount),
        ReminderOffsetUnit.weeks => Duration(days: amount * 7),
      };
      return dueDateTime.subtract(duration);
    }

    final daysBefore = unit == ReminderOffsetUnit.weeks ? amount * 7 : amount;
    final targetDate = DateTime(
      dueDateTime.year,
      dueDateTime.month,
      dueDateTime.day,
    ).subtract(Duration(days: daysBefore));

    return DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      notifyHour,
      notifyMinute,
    );
  }

  /// Auto-generates [count] notification slots distributed between
  /// [dueDateTime - window] and [dueDateTime - 1 minute], with auto priorities.
  static List<ReminderRule> generateSchedule({
    required DateTime dueDateTime,
    required Duration window,
    required int count,
  }) {
    const uuid = Uuid();
    final safeCount = count.clamp(1, 50);
    final safeWindow = window.inMinutes < 1 ? const Duration(minutes: 15) : window;

    final startAt = dueDateTime.subtract(safeWindow);
    final endAt = dueDateTime.subtract(const Duration(minutes: 1));
    final totalSpanSeconds = endAt.difference(startAt).inSeconds;

    if (safeCount == 1 || totalSpanSeconds <= 0) {
      final remaining = dueDateTime.difference(startAt);
      return [
        ReminderRule(
          id: uuid.v4(),
          exactFireAt: startAt,
          priority: NotificationPriority.autoForRemaining(remaining),
        ),
      ];
    }

    final list = <ReminderRule>[];
    for (int i = 0; i < safeCount; i++) {
      final fraction = i / (safeCount - 1);
      final offsetSecs = (totalSpanSeconds * fraction).round();
      final fireAt = startAt.add(Duration(seconds: offsetSecs));
      // Clean to exact minute boundary
      final rounded = DateTime(
        fireAt.year,
        fireAt.month,
        fireAt.day,
        fireAt.hour,
        fireAt.minute,
      );
      final remaining = dueDateTime.difference(rounded);
      list.add(
        ReminderRule(
          id: uuid.v4(),
          exactFireAt: rounded,
          priority: NotificationPriority.autoForRemaining(remaining),
        ),
      );
    }
    return list;
  }

  String describeRule([DateTime? dueDateTime]) {
    if (exactFireAt != null) {
      return '${DateFormat('dd MMM yyyy, hh:mm a').format(exactFireAt!)} • ${priority.label}';
    }
    final timeStr = _formatClock(notifyHour, notifyMinute);
    if (amount == 0 && unit == ReminderOffsetUnit.days && !useExactOffsetTime) {
      return 'Same day at $timeStr';
    }
    if (unit == ReminderOffsetUnit.days && amount == 1 && !useExactOffsetTime) {
      return '1 day before (Tomorrow alert) at $timeStr';
    }
    final unitWord = amount == 1
        ? unit.label.substring(0, unit.label.length - 1).toLowerCase()
        : unit.label.toLowerCase();
    if (useExactOffsetTime ||
        unit == ReminderOffsetUnit.minutes ||
        unit == ReminderOffsetUnit.hours) {
      return '$amount $unitWord before due time';
    }
    return '$amount $unitWord before at $timeStr';
  }

  /// Generates clear notification title/body contextualized to the target deadline.
  ({String title, String body}) buildAlertCopy({
    required String tenderTitle,
    required DateTime dueDateTime,
    String? referenceNo,
    String? notes,
  }) {
    final dueDay = DateTime(dueDateTime.year, dueDateTime.month, dueDateTime.day);
    final fireAt = scheduledDateTime(dueDateTime);
    final fireDay = DateTime(fireAt.year, fireAt.month, fireAt.day);
    final dayDiff = dueDay.difference(fireDay).inDays;

    final String prefix;
    if (dayDiff == 1) {
      prefix = 'Tomorrow is the last date';
    } else if (dayDiff == 0) {
      prefix = 'Due TODAY (${DateFormat('hh:mm a').format(dueDateTime)})';
    } else if (dayDiff > 1) {
      prefix = 'Upcoming in $dayDiff days';
    } else {
      prefix = 'Reminder Alert';
    }

    final title = '$prefix: $tenderTitle';
    final parts = <String>[
      'Priority: ${priority.label}',
      if (referenceNo != null && referenceNo.trim().isNotEmpty)
        'Tender ID: ${referenceNo.trim()}',
      'Due: ${DateFormat('dd MMM yyyy, hh:mm a').format(dueDateTime)}',
      if (customNote != null && customNote!.trim().isNotEmpty)
        customNote!.trim(),
    ];

    return (title: title, body: parts.join(' • '));
  }

  static String _formatClock(int hour, int minute) {
    final dt = DateTime(2026, 1, 1, hour, minute);
    return DateFormat('hh:mm a').format(dt);
  }

  TimeOfDay get notifyTime => exactFireAt != null
      ? TimeOfDay(hour: exactFireAt!.hour, minute: exactFireAt!.minute)
      : TimeOfDay(hour: notifyHour, minute: notifyMinute);

  ReminderRule copyWith({
    String? id,
    int? amount,
    ReminderOffsetUnit? unit,
    int? notifyHour,
    int? notifyMinute,
    bool? useExactOffsetTime,
    bool? enabled,
    String? customNote,
    DateTime? exactFireAt,
    NotificationPriority? priority,
  }) {
    return ReminderRule(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      unit: unit ?? this.unit,
      notifyHour: notifyHour ?? this.notifyHour,
      notifyMinute: notifyMinute ?? this.notifyMinute,
      useExactOffsetTime: useExactOffsetTime ?? this.useExactOffsetTime,
      enabled: enabled ?? this.enabled,
      customNote: customNote ?? this.customNote,
      exactFireAt: exactFireAt ?? this.exactFireAt,
      priority: priority ?? this.priority,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'amount': amount,
        'unit': unit.name,
        'notifyHour': notifyHour,
        'notifyMinute': notifyMinute,
        'useExactOffsetTime': useExactOffsetTime,
        'enabled': enabled,
        'customNote': customNote,
        'exactFireAt': exactFireAt?.toIso8601String(),
        'priority': priority.name,
      };

  factory ReminderRule.fromJson(Map<String, dynamic> json) {
    return ReminderRule(
      id: json['id'] as String? ?? '',
      amount: (json['amount'] as num?)?.toInt() ?? 1,
      unit: ReminderOffsetUnit.fromString(json['unit'] as String? ?? 'days'),
      notifyHour: (json['notifyHour'] as num?)?.toInt() ?? 9,
      notifyMinute: (json['notifyMinute'] as num?)?.toInt() ?? 0,
      useExactOffsetTime: json['useExactOffsetTime'] as bool? ?? false,
      enabled: json['enabled'] as bool? ?? true,
      customNote: json['customNote'] as String?,
      exactFireAt: json['exactFireAt'] != null
          ? DateTime.tryParse(json['exactFireAt'] as String)
          : null,
      priority:
          NotificationPriority.fromString(json['priority'] as String? ?? ''),
    );
  }
}
