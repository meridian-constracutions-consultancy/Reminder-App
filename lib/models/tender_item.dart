import 'package:flutter/material.dart';
import 'reminder_rule.dart';

/// Categories for Meridian Constructions corporate, civil consultancy,
/// tax, travel, site, tender, and user-defined custom reminders.
enum TenderCategory {
  tenderReminder(
    'Tender & Deadline Related Reminder',
    Icons.gavel_rounded,
  ),
  siteReminder(
    'Site Reminder',
    Icons.engineering_rounded,
  ),
  paymentReminder(
    'Payment Reminder',
    Icons.payments_rounded,
  ),
  incomeTax(
    'Meridian Income Tax & Tax-Related Reminder',
    Icons.account_balance_rounded,
  ),
  travelRelated(
    'Travel-Related Reminder',
    Icons.flight_takeoff_rounded,
  ),
  softwareLicense(
    'Software License Renewal',
    Icons.verified_user_rounded,
  ),
  siteVisit(
    'Site Visit Reminder',
    Icons.location_on_rounded,
  ),
  projectDeadline(
    'Project Deadline Reminder',
    Icons.flag_rounded,
  ),
  drawingSignature(
    'Drawing Signature Reminder',
    Icons.draw_rounded,
  ),
  custom(
    'Custom Category',
    Icons.tune_rounded,
  );

  final String label;
  final IconData icon;
  const TenderCategory(this.label, this.icon);

  bool get isTender => this == TenderCategory.tenderReminder;
  bool get isCustom => this == TenderCategory.custom;

  /// Tax Return & Software License Renewal reminders automatically roll over
  /// to the same date & time next year when completed or past due.
  bool get isAnnualAutoRollover =>
      this == TenderCategory.incomeTax ||
      this == TenderCategory.softwareLicense;

  static TenderCategory fromString(String value) {
    for (final cat in TenderCategory.values) {
      if (cat.name == value) return cat;
    }
    return switch (value) {
      'tendersBidding' ||
      'tenderSubmission' ||
      'preBidMeeting' ||
      'contractAward' =>
        TenderCategory.tenderReminder,
      'siteOperations' || 'siteInspection' => TenderCategory.siteReminder,
      'financeTax' || 'emdDeadline' => TenderCategory.incomeTax,
      'paymentMilestone' ||
      'electricityBill' ||
      'waterBill' ||
      'vendorPayment' ||
      'quotationRequest' =>
        TenderCategory.paymentReminder,
      'civilConsultancy' || 'documentPrep' => TenderCategory.drawingSignature,
      'licenseUpdate' => TenderCategory.softwareLicense,
      'annualAudit' ||
      'corporateGovernance' ||
      'legalCompliance' ||
      'corporateBoard' ||
      'complianceRenewal' =>
        TenderCategory.custom,
      _ => TenderCategory.tenderReminder,
    };
  }
}

enum NotificationTunePreset {
  meridianBrass('Meridian Brass Chime (Default)', 'meridian_brass_chime'),
  executivePulse('Executive Pulse', 'executive_pulse'),
  siteAlertBell('Site Alert Bell', 'site_alert_bell'),
  softDraftingTone('Soft Drafting Tone', 'soft_drafting_tone'),
  systemDefault('System Default Sound', ''),
  customFile('Custom Audio File (.mp3 / .wav)', '');

  final String label;
  final String rawResourceName;
  const NotificationTunePreset(this.label, this.rawResourceName);

  static NotificationTunePreset fromString(String value) {
    return NotificationTunePreset.values.firstWhere(
      (e) => e.name == value,
      orElse: () => NotificationTunePreset.meridianBrass,
    );
  }
}

enum TenderStatus {
  active('Active'),
  completed('Completed'),
  archived('Archived');

  final String label;
  const TenderStatus(this.label);

  static TenderStatus fromString(String value) {
    return TenderStatus.values.firstWhere(
      (e) => e.name == value,
      orElse: () => TenderStatus.active,
    );
  }
}

class TenderItem {
  final String id;
  final String title;
  final String referenceNo;
  final String clientName;
  final String location;
  final TenderCategory category;
  final String customCategoryName;
  final TenderStatus status;
  final DateTime dueDateTime;
  final String beforeWindowLabel;
  final int beforeWindowMinutes;
  final NotificationTunePreset tunePreset;
  final String customTuneName;
  final String customTunePath;
  final String customTuneBase64;
  final List<ReminderRule> reminders;
  final String createdByUserId;
  final String createdByName;
  final List<String> visibleToUserIds;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;

  const TenderItem({
    required this.id,
    required this.title,
    this.referenceNo = '',
    this.clientName = '',
    this.location = '',
    this.category = TenderCategory.tenderReminder,
    this.customCategoryName = '',
    this.status = TenderStatus.active,
    required this.dueDateTime,
    this.beforeWindowLabel = '7 days before',
    this.beforeWindowMinutes = 10080,
    this.tunePreset = NotificationTunePreset.meridianBrass,
    this.customTuneName = '',
    this.customTunePath = '',
    this.customTuneBase64 = '',
    required this.reminders,
    this.createdByUserId = '',
    this.createdByName = '',
    this.visibleToUserIds = const [],
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
  });

  String get displayCategoryLabel =>
      category.isCustom && customCategoryName.trim().isNotEmpty
          ? customCategoryName.trim()
          : category.label;

  String get tuneDisplayLabel =>
      tunePreset == NotificationTunePreset.customFile &&
              customTuneName.trim().isNotEmpty
          ? customTuneName.trim()
          : tunePreset.label;

  bool get isDeleted => deletedAt != null;
  bool get isCompleted => status == TenderStatus.completed;

  /// Exact timestamp when notifications begin firing before [dueDateTime].
  DateTime get notificationStartDateTime =>
      dueDateTime.subtract(Duration(minutes: beforeWindowMinutes));

  NotificationPriority get highestNotificationPriority {
    if (reminders.isEmpty) return NotificationPriority.standard;
    NotificationPriority maxP = NotificationPriority.standard;
    for (final r in reminders) {
      if (r.priority.index > maxP.index) {
        maxP = r.priority;
      }
    }
    return maxP;
  }

  int daysRemainingFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDateTime.year, dueDateTime.month, dueDateTime.day);
    return dueDay.difference(today).inDays;
  }

  bool isOverdueAt(DateTime now) =>
      status == TenderStatus.active && dueDateTime.isBefore(now);

  bool isDueTomorrowAt(DateTime now) =>
      status == TenderStatus.active && daysRemainingFrom(now) == 1;

  bool isDueTodayAt(DateTime now) =>
      status == TenderStatus.active && daysRemainingFrom(now) == 0;

  ({ReminderRule rule, DateTime fireAt})? nextUpcomingReminder(DateTime now) {
    if (status != TenderStatus.active || isDeleted) return null;
    ({ReminderRule rule, DateTime fireAt})? earliest;
    for (final rule in reminders) {
      if (!rule.enabled) continue;
      final fireAt = rule.scheduledDateTime(dueDateTime);
      if (fireAt.isAfter(now)) {
        if (earliest == null || fireAt.isBefore(earliest.fireAt)) {
          earliest = (rule: rule, fireAt: fireAt);
        }
      }
    }
    return earliest;
  }

  /// Rolls an annual reminder (Tax Return or Software License Renewal) forward
  /// by 1 year (or more until after [referenceNow]), shifting every notification
  /// slot by the same number of years and resetting status to Active.
  TenderItem rollOverToNextYear({DateTime? referenceNow}) {
    final now = referenceNow ?? DateTime.now();
    var yearsToAdd = 1;
    var nextDue = _addYearsSafe(dueDateTime, yearsToAdd);
    while (!nextDue.isAfter(now)) {
      yearsToAdd++;
      nextDue = _addYearsSafe(dueDateTime, yearsToAdd);
    }

    final rolledReminders = reminders.map((rule) {
      if (rule.exactFireAt != null) {
        return rule.copyWith(
          exactFireAt: _addYearsSafe(rule.exactFireAt!, yearsToAdd),
        );
      }
      return rule;
    }).toList();

    return copyWith(
      status: TenderStatus.active,
      dueDateTime: nextDue,
      reminders: rolledReminders,
      updatedAt: now,
    );
  }

  static DateTime _addYearsSafe(DateTime dt, int years) {
    final targetYear = dt.year + years;
    final daysInTargetMonth = DateTime(targetYear, dt.month + 1, 0).day;
    final safeDay = dt.day > daysInTargetMonth ? daysInTargetMonth : dt.day;
    return DateTime(
      targetYear,
      dt.month,
      safeDay,
      dt.hour,
      dt.minute,
      dt.second,
    );
  }

  TenderItem copyWith({
    String? id,
    String? title,
    String? referenceNo,
    String? clientName,
    String? location,
    TenderCategory? category,
    String? customCategoryName,
    TenderStatus? status,
    DateTime? dueDateTime,
    String? beforeWindowLabel,
    int? beforeWindowMinutes,
    NotificationTunePreset? tunePreset,
    String? customTuneName,
    String? customTunePath,
    String? customTuneBase64,
    List<ReminderRule>? reminders,
    String? createdByUserId,
    String? createdByName,
    List<String>? visibleToUserIds,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? deletedAt,
    bool clearDeletedAt = false,
  }) {
    return TenderItem(
      id: id ?? this.id,
      title: title ?? this.title,
      referenceNo: referenceNo ?? this.referenceNo,
      clientName: clientName ?? this.clientName,
      location: location ?? this.location,
      category: category ?? this.category,
      customCategoryName: customCategoryName ?? this.customCategoryName,
      status: status ?? this.status,
      dueDateTime: dueDateTime ?? this.dueDateTime,
      beforeWindowLabel: beforeWindowLabel ?? this.beforeWindowLabel,
      beforeWindowMinutes: beforeWindowMinutes ?? this.beforeWindowMinutes,
      tunePreset: tunePreset ?? this.tunePreset,
      customTuneName: customTuneName ?? this.customTuneName,
      customTunePath: customTunePath ?? this.customTunePath,
      customTuneBase64: customTuneBase64 ?? this.customTuneBase64,
      reminders: reminders ?? this.reminders,
      createdByUserId: createdByUserId ?? this.createdByUserId,
      createdByName: createdByName ?? this.createdByName,
      visibleToUserIds: visibleToUserIds ?? this.visibleToUserIds,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: clearDeletedAt ? null : (deletedAt ?? this.deletedAt),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'referenceNo': referenceNo,
        'clientName': clientName,
        'location': location,
        'category': category.name,
        'customCategoryName': customCategoryName,
        'status': status.name,
        'dueDateTime': dueDateTime.toIso8601String(),
        'beforeWindowLabel': beforeWindowLabel,
        'beforeWindowMinutes': beforeWindowMinutes,
        'tunePreset': tunePreset.name,
        'customTuneName': customTuneName,
        'customTunePath': customTunePath,
        'customTuneBase64': customTuneBase64,
        'reminders': reminders.map((r) => r.toJson()).toList(),
        'createdByUserId': createdByUserId,
        'createdByName': createdByName,
        'visibleToUserIds': visibleToUserIds,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'deletedAt': deletedAt?.toIso8601String(),
      };

  factory TenderItem.fromJson(Map<String, dynamic> json) {
    final rawReminders = json['reminders'] as List<dynamic>? ?? const [];
    final rawCat = json['category'] as String? ?? '';
    final parsedCat = TenderCategory.fromString(rawCat);
    final rawCustomCat = (json['customCategoryName'] as String? ?? '').trim();
    final fallbackCustom =
        rawCat == 'annualAudit' && rawCustomCat.isEmpty
            ? 'Annual Audit Reminder'
            : rawCustomCat;

    return TenderItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Untitled Reminder',
      referenceNo: json['referenceNo'] as String? ?? '',
      clientName: json['clientName'] as String? ?? '',
      location: json['location'] as String? ?? '',
      category: parsedCat,
      customCategoryName: fallbackCustom,
      status: TenderStatus.fromString(json['status'] as String? ?? ''),
      dueDateTime: DateTime.tryParse(json['dueDateTime'] as String? ?? '') ??
          DateTime.now().add(const Duration(days: 1)),
      beforeWindowLabel:
          json['beforeWindowLabel'] as String? ?? '7 days before',
      beforeWindowMinutes:
          (json['beforeWindowMinutes'] as num?)?.toInt() ?? 10080,
      tunePreset: NotificationTunePreset.fromString(
          json['tunePreset'] as String? ?? ''),
      customTuneName: json['customTuneName'] as String? ?? '',
      customTunePath: json['customTunePath'] as String? ?? '',
      customTuneBase64: json['customTuneBase64'] as String? ?? '',
      reminders: rawReminders
          .whereType<Map<String, dynamic>>()
          .map(ReminderRule.fromJson)
          .toList(),
      createdByUserId: json['createdByUserId'] as String? ?? '',
      createdByName: json['createdByName'] as String? ?? '',
      visibleToUserIds: (json['visibleToUserIds'] as List<dynamic>? ?? const [])
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList(),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
          DateTime.now(),
      deletedAt: json['deletedAt'] != null
          ? DateTime.tryParse(json['deletedAt'] as String)
          : null,
    );
  }
}
