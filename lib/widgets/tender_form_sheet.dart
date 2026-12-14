import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../models/reminder_rule.dart';
import '../models/tender_item.dart';
import '../models/user_profile.dart';
import '../theme/meridian_theme.dart';

class TenderFormSheet extends StatefulWidget {
  final TenderItem? existing;
  final int defaultNotifyHour;
  final int defaultNotifyMinute;
  final List<UserProfile> shareableUsers;
  final Future<void> Function({
    required NotificationTunePreset preset,
    String customTunePath,
    String customTuneBase64,
  })? onPreviewTune;

  const TenderFormSheet({
    super.key,
    this.existing,
    required this.defaultNotifyHour,
    required this.defaultNotifyMinute,
    this.shareableUsers = const [],
    this.onPreviewTune,
  });

  static Future<TenderItem?> show(
    BuildContext context, {
    TenderItem? existing,
    required int defaultNotifyHour,
    required int defaultNotifyMinute,
    List<UserProfile> shareableUsers = const [],
    Future<void> Function({
      required NotificationTunePreset preset,
      String customTunePath,
      String customTuneBase64,
    })? onPreviewTune,
  }) {
    final isWide = MediaQuery.of(context).size.width >= 760;
    if (isWide) {
      return showDialog<TenderItem>(
        context: context,
        barrierDismissible: false,
        builder: (_) => Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 28,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740, maxHeight: 840),
            child: TenderFormSheet(
              existing: existing,
              defaultNotifyHour: defaultNotifyHour,
              defaultNotifyMinute: defaultNotifyMinute,
              shareableUsers: shareableUsers,
              onPreviewTune: onPreviewTune,
            ),
          ),
        ),
      );
    }

    return Navigator.of(context).push<TenderItem>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: MeridianColors.paperCanvas,
          body: SafeArea(
            child: TenderFormSheet(
              existing: existing,
              defaultNotifyHour: defaultNotifyHour,
              defaultNotifyMinute: defaultNotifyMinute,
              shareableUsers: shareableUsers,
              onPreviewTune: onPreviewTune,
            ),
          ),
        ),
      ),
    );
  }

  @override
  State<TenderFormSheet> createState() => _TenderFormSheetState();
}

class _TenderFormSheetState extends State<TenderFormSheet> {
  final _formKey = GlobalKey<FormState>();
  final _uuid = const Uuid();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _customCategoryCtrl;
  late final TextEditingController _tenderIdCtrl;
  late final TextEditingController _clientCtrl;
  late final TextEditingController _locationCtrl;

  // Notification schedule controllers
  late final TextEditingController _countCtrl;
  late final TextEditingController _customDaysCtrl;
  late final TextEditingController _customHoursCtrl;
  late final TextEditingController _customMinsCtrl;

  late TenderCategory _category;
  late DateTime _dueDate;
  late TimeOfDay _dueTime;
  late ReminderBeforePreset _beforePreset;
  late List<ReminderRule> _slots;
  late NotificationTunePreset _tunePreset;
  late List<String> _visibleToUserIds;
  String _customTuneName = '';
  String _customTunePath = '';
  String _customTuneBase64 = '';

  static const _quickCounts = [1, 2, 3, 5, 7, 10, 15];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final defaultDue = DateTime.now().add(const Duration(days: 7));

    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _customCategoryCtrl =
        TextEditingController(text: e?.customCategoryName ?? '');
    _tenderIdCtrl = TextEditingController(text: e?.referenceNo ?? '');
    _clientCtrl = TextEditingController(text: e?.clientName ?? '');
    _locationCtrl = TextEditingController(text: e?.location ?? '');

    _category = e?.category ?? TenderCategory.tenderReminder;
    _tunePreset = e?.tunePreset ?? NotificationTunePreset.meridianBrass;
    _visibleToUserIds = List<String>.from(e?.visibleToUserIds ?? const []);
    _customTuneName = e?.customTuneName ?? '';
    _customTunePath = e?.customTunePath ?? '';
    _customTuneBase64 = e?.customTuneBase64 ?? '';

    final baseDue = e?.dueDateTime ??
        DateTime(defaultDue.year, defaultDue.month, defaultDue.day, 17, 0);
    _dueDate = DateTime(baseDue.year, baseDue.month, baseDue.day);
    _dueTime = TimeOfDay(hour: baseDue.hour, minute: baseDue.minute);

    if (e != null) {
      _beforePreset = ReminderBeforePreset.fromMinutes(e.beforeWindowMinutes);
      final mins = e.beforeWindowMinutes;
      final d = mins ~/ 1440;
      final h = (mins % 1440) ~/ 60;
      final m = mins % 60;
      _customDaysCtrl = TextEditingController(text: '$d');
      _customHoursCtrl = TextEditingController(text: '$h');
      _customMinsCtrl = TextEditingController(text: '$m');
      _slots = List<ReminderRule>.from(e.reminders);
      _countCtrl = TextEditingController(
        text: '${_slots.isEmpty ? 1 : _slots.length}',
      );
    } else {
      _beforePreset = ReminderBeforePreset.days7;
      _customDaysCtrl = TextEditingController(text: '7');
      _customHoursCtrl = TextEditingController(text: '0');
      _customMinsCtrl = TextEditingController(text: '0');
      _countCtrl = TextEditingController(text: '3');
      _slots = ReminderRule.generateSchedule(
        dueDateTime: _combinedDueDateTime,
        window: _currentWindowDuration,
        count: 3,
      );
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _customCategoryCtrl.dispose();
    _tenderIdCtrl.dispose();
    _clientCtrl.dispose();
    _locationCtrl.dispose();
    _countCtrl.dispose();
    _customDaysCtrl.dispose();
    _customHoursCtrl.dispose();
    _customMinsCtrl.dispose();
    super.dispose();
  }

  DateTime get _combinedDueDateTime => DateTime(
        _dueDate.year,
        _dueDate.month,
        _dueDate.day,
        _dueTime.hour,
        _dueTime.minute,
      );

  Duration get _currentWindowDuration {
    if (_beforePreset != ReminderBeforePreset.custom) {
      return _beforePreset.defaultDuration;
    }
    final d = int.tryParse(_customDaysCtrl.text.trim()) ?? 0;
    final h = int.tryParse(_customHoursCtrl.text.trim()) ?? 0;
    final m = int.tryParse(_customMinsCtrl.text.trim()) ?? 0;
    final total = Duration(days: d, hours: h, minutes: m);
    return total.inMinutes < 1 ? const Duration(minutes: 15) : total;
  }

  String get _currentWindowLabel {
    if (_beforePreset != ReminderBeforePreset.custom) {
      return _beforePreset.label;
    }
    final d = int.tryParse(_customDaysCtrl.text.trim()) ?? 0;
    final h = int.tryParse(_customHoursCtrl.text.trim()) ?? 0;
    final m = int.tryParse(_customMinsCtrl.text.trim()) ?? 0;
    final parts = <String>[
      if (d > 0) '$d day${d == 1 ? '' : 's'}',
      if (h > 0) '$h hr${h == 1 ? '' : 's'}',
      if (m > 0) '$m min${m == 1 ? '' : 's'}',
    ];
    return parts.isEmpty ? '15 mins before' : '${parts.join(' ')} before';
  }

  DateTime get _notificationStartDateTime =>
      _combinedDueDateTime.subtract(_currentWindowDuration);

  void _regenerateSlots({int? explicitCount}) {
    final parsed = explicitCount ?? int.tryParse(_countCtrl.text.trim()) ?? 1;
    final safeCount = parsed.clamp(1, 50);
    setState(() {
      _slots = ReminderRule.generateSchedule(
        dueDateTime: _combinedDueDateTime,
        window: _currentWindowDuration,
        count: safeCount,
      );
    });
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      _dueDate = picked;
      _regenerateSlots();
    }
  }

  Future<void> _pickDueTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _dueTime,
    );
    if (picked != null) {
      _dueTime = picked;
      _regenerateSlots();
    }
  }

  Future<void> _editSlotDate(int index) async {
    final slot = _slots[index];
    final current = slot.scheduledDateTime(_combinedDueDateTime);
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      final updatedDt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      );
      setState(() {
        _slots[index] = slot.copyWith(
          exactFireAt: updatedDt,
          priority: NotificationPriority.autoForRemaining(
            _combinedDueDateTime.difference(updatedDt),
          ),
        );
      });
    }
  }

  Future<void> _editSlotTime(int index) async {
    final slot = _slots[index];
    final current = slot.scheduledDateTime(_combinedDueDateTime);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked != null) {
      final updatedDt = DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
      setState(() {
        _slots[index] = slot.copyWith(
          exactFireAt: updatedDt,
          priority: NotificationPriority.autoForRemaining(
            _combinedDueDateTime.difference(updatedDt),
          ),
        );
      });
    }
  }

  Future<void> _pickCustomAudioFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['mp3', 'wav', 'm4a', 'ogg'],
        withData: kIsWeb,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      String encoded = '';
      if (kIsWeb && file.bytes != null) {
        if (file.bytes!.length > 4 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Please choose an audio file under 4 MB.'),
              ),
            );
          }
          return;
        }
        encoded = base64Encode(file.bytes!);
      }
      setState(() {
        _tunePreset = NotificationTunePreset.customFile;
        _customTuneName = file.name;
        _customTunePath = kIsWeb ? '' : (file.path ?? '');
        _customTuneBase64 = encoded;
      });
      await _previewSelectedTune();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load audio file: $e')),
        );
      }
    }
  }

  Future<void> _previewSelectedTune() async {
    await widget.onPreviewTune?.call(
      preset: _tunePreset,
      customTunePath: _customTunePath,
      customTuneBase64: _customTuneBase64,
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final now = DateTime.now();
    final e = widget.existing;
    final windowMins = _currentWindowDuration.inMinutes;

    final item = TenderItem(
      id: e?.id ?? _uuid.v4(),
      title: _titleCtrl.text.trim(),
      referenceNo: _category.isTender ? _tenderIdCtrl.text.trim() : '',
      clientName: _category.isTender ? _clientCtrl.text.trim() : '',
      location: _locationCtrl.text.trim(),
      category: _category,
      customCategoryName:
          _category.isCustom ? _customCategoryCtrl.text.trim() : '',
      status: e?.status ?? TenderStatus.active,
      dueDateTime: _combinedDueDateTime,
      beforeWindowLabel: _currentWindowLabel,
      beforeWindowMinutes: windowMins,
      tunePreset: _tunePreset,
      customTuneName: _customTuneName,
      customTunePath: _customTunePath,
      customTuneBase64: _customTuneBase64,
      createdByUserId: e?.createdByUserId ?? '',
      createdByName: e?.createdByName ?? '',
      visibleToUserIds: _visibleToUserIds,
      reminders: _slots,
      createdAt: e?.createdAt ?? now,
      updatedAt: now,
    );
    Navigator.of(context).pop(item);
  }

  @override
  Widget build(BuildContext context) {
    final duePreview = _combinedDueDateTime;
    final startPreview = _notificationStartDateTime;
    final countDropdownVal = _quickCounts.contains(_slots.length)
        ? _slots.length
        : null;

    return Column(
      children: [
        // Top Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          decoration: const BoxDecoration(
            color: MeridianColors.cardWhite,
            border: Border(
              bottom: BorderSide(color: MeridianColors.borderSubtle),
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: MeridianColors.brassSoftBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MeridianColors.brassBorder),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: MeridianColors.brass,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.existing == null
                          ? 'ADD NEW REMINDER'
                          : 'EDIT REMINDER',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const Text(
                      'Meridian Constructions • Reminder Setup & Alert Schedule',
                      style: TextStyle(
                        fontSize: 12,
                        color: MeridianColors.inkSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        // Body
        Expanded(
          child: Container(
            color: MeridianColors.paperCanvas,
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const _SectionHeading('1. REMINDER DETAILS'),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _titleCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Enter the Reminder Name *',
                      hintText: 'Enter the Reminder Name',
                      prefixIcon: Icon(Icons.edit_notifications_rounded, size: 19),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Please enter the reminder name'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<TenderCategory>(
                    value: _category,
                    isExpanded: true,
                    dropdownColor: MeridianColors.cardWhite,
                    decoration: const InputDecoration(
                      labelText: 'Select Category',
                      prefixIcon: Icon(Icons.category_outlined, size: 19),
                    ),
                    items: TenderCategory.values
                        .map(
                          (cat) => DropdownMenuItem(
                            value: cat,
                            child: Row(
                              children: [
                                Icon(
                                  cat.icon,
                                  size: 17,
                                  color: MeridianColors.navyMid,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    cat.label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        setState(() => _category = v);
                      }
                    },
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _category.isCustom
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: TextFormField(
                              controller: _customCategoryCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Write Custom Category Name *',
                                hintText:
                                    'e.g., Audit Review, Equipment Service, Lease Renewal',
                                prefixIcon: Icon(Icons.tune_rounded, size: 19),
                              ),
                              validator: (v) {
                                if (_category.isCustom &&
                                    (v == null || v.trim().isEmpty)) {
                                  return 'Please enter your custom category name';
                                }
                                return null;
                              },
                            ),
                          )
                        : _category.isAnnualAutoRollover
                            ? Container(
                                margin: const EdgeInsets.only(top: 10),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: MeridianColors.emeraldBg,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: MeridianColors.emeraldOk
                                        .withOpacity(0.4),
                                  ),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(
                                      Icons.autorenew_rounded,
                                      size: 17,
                                      color: MeridianColors.emeraldOk,
                                    ),
                                    SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Auto-Rollover Enabled: After this date or completion, this reminder automatically sets itself to the same date next year.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: MeridianColors.inkPrimary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    child: _category.isTender
                        ? Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                final twoCol = constraints.maxWidth >= 500;
                                final idField = TextFormField(
                                  controller: _tenderIdCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Enter tender id',
                                    hintText: 'Enter tender id',
                                    prefixIcon: Icon(Icons.tag_rounded, size: 18),
                                  ),
                                );
                                final clientField = TextFormField(
                                  controller: _clientCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Enter the client name',
                                    hintText: 'Enter the client name',
                                    prefixIcon:
                                        Icon(Icons.apartment_rounded, size: 18),
                                  ),
                                );
                                if (twoCol) {
                                  return Row(
                                    children: [
                                      Expanded(child: idField),
                                      const SizedBox(width: 12),
                                      Expanded(child: clientField),
                                    ],
                                  );
                                }
                                return Column(
                                  children: [
                                    idField,
                                    const SizedBox(height: 12),
                                    clientField,
                                  ],
                                );
                              },
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _locationCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Enter the location',
                      hintText: 'Enter the location',
                      prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const _SectionHeading('2. REMINDER ACTUAL DATE & TIME'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _PickerTile(
                          icon: Icons.calendar_month_rounded,
                          label: 'Actual Date',
                          value: DateFormat('EEE, dd MMM yyyy').format(_dueDate),
                          onTap: _pickDueDate,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _PickerTile(
                          icon: Icons.schedule_rounded,
                          label: 'Actual Time',
                          value: _dueTime.format(context),
                          onTap: _pickDueTime,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const _SectionHeading(
                    '3. SELECT REMINDER POPUP BEFORE TIME & COUNT',
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<ReminderBeforePreset>(
                    value: _beforePreset,
                    isExpanded: true,
                    dropdownColor: MeridianColors.cardWhite,
                    decoration: const InputDecoration(
                      labelText: 'Select reminder popup before time',
                      prefixIcon: Icon(Icons.timer_outlined, size: 19),
                    ),
                    items: ReminderBeforePreset.values
                        .map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(p.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      _beforePreset = v;
                      if (v != ReminderBeforePreset.custom) {
                        final mins = v.defaultDuration.inMinutes;
                        _customDaysCtrl.text = '${mins ~/ 1440}';
                        _customHoursCtrl.text = '${(mins % 1440) ~/ 60}';
                        _customMinsCtrl.text = '${mins % 60}';
                      }
                      _regenerateSlots();
                    },
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: _beforePreset == ReminderBeforePreset.custom
                        ? Container(
                            margin: const EdgeInsets.only(top: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: MeridianColors.cardWhite,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(
                                color: MeridianColors.brassBorder,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Custom duration before actual date & time:',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: MeridianColors.inkSecondary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        controller: _customDaysCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Days',
                                        ),
                                        onChanged: (_) => _regenerateSlots(),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: _customHoursCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Hours',
                                        ),
                                        onChanged: (_) => _regenerateSlots(),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: TextField(
                                        controller: _customMinsCtrl,
                                        keyboardType: TextInputType.number,
                                        decoration: const InputDecoration(
                                          labelText: 'Minutes',
                                        ),
                                        onChanged: (_) => _regenerateSlots(),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 12),
                  // Auto-computed Start Date Preview Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: MeridianColors.brassSoftBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: MeridianColors.brassBorder),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.play_circle_outline_rounded,
                          color: MeridianColors.brass,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Notification Window: ${DateFormat('dd MMM yyyy, hh:mm a').format(startPreview)}  →  ${DateFormat('dd MMM yyyy, hh:mm a').format(duePreview)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: MeridianColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // How many times to receive notification
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: MeridianColors.cardWhite,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: MeridianColors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'How many times do you want to receive notifications?',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: MeridianColors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Enter or select the count (e.g. 10) to generate individual date, time, and priority slots between your start date and 1 minute before the reminder.',
                          style: TextStyle(
                            fontSize: 12,
                            color: MeridianColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: DropdownButtonFormField<int>(
                                value: countDropdownVal,
                                dropdownColor: MeridianColors.cardWhite,
                                decoration: const InputDecoration(
                                  labelText: 'Quick Select Times',
                                ),
                                hint: const Text('Custom count'),
                                items: _quickCounts
                                    .map(
                                      (n) => DropdownMenuItem(
                                        value: n,
                                        child: Text(
                                          '$n time${n == 1 ? '' : 's'}',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    _countCtrl.text = '$val';
                                    _regenerateSlots(explicitCount: val);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _countCtrl,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Type Times (1-50)',
                                ),
                                onChanged: (val) {
                                  final n = int.tryParse(val.trim());
                                  if (n != null && n >= 1) {
                                    _regenerateSlots(explicitCount: n);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        'SCHEDULED NOTIFICATION SLOTS (${_slots.length})',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.9,
                          color: MeridianColors.navyDeep,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: _regenerateSlots,
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                        label: const Text('Auto-Fill Times'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ...List.generate(_slots.length, (idx) {
                    final slot = _slots[idx];
                    final fireAt = slot.scheduledDateTime(duePreview);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: MeridianColors.cardWhite,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: slot.priority.color.withOpacity(0.4),
                        ),
                      ),
                      child: Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: slot.priority.bgColor,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '#${idx + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: slot.priority.color,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _editSlotDate(idx),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: MeridianColors.panelTint,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: MeridianColors.borderSubtle,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.calendar_today_rounded,
                                    size: 14,
                                    color: MeridianColors.navyMid,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    DateFormat('dd MMM yyyy').format(fireAt),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: MeridianColors.inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => _editSlotTime(idx),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: MeridianColors.panelTint,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: MeridianColors.borderSubtle,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.access_time_rounded,
                                    size: 14,
                                    color: MeridianColors.navyMid,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    DateFormat('hh:mm a').format(fireAt),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                      color: MeridianColors.inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 184,
                            child: DropdownButtonFormField<NotificationPriority>(
                              value: slot.priority,
                              isDense: true,
                              isExpanded: true,
                              dropdownColor: MeridianColors.cardWhite,
                              decoration: InputDecoration(
                                filled: true,
                                fillColor: slot.priority.bgColor,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: slot.priority.color.withOpacity(0.5),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                  borderSide: BorderSide(
                                    color: slot.priority.color.withOpacity(0.5),
                                  ),
                                ),
                              ),
                              items: NotificationPriority.values
                                  .map(
                                    (p) => DropdownMenuItem(
                                      value: p,
                                      child: Text(
                                        p.label,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: p.color,
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (p) {
                                if (p != null) {
                                  setState(() {
                                    _slots[idx] = slot.copyWith(priority: p);
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                  const SizedBox(height: 18),
                  const _SectionHeading('4. CUSTOM NOTIFICATION TUNE'),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: MeridianColors.cardWhite,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: MeridianColors.borderSubtle),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<
                                  NotificationTunePreset>(
                                value: _tunePreset,
                                isExpanded: true,
                                dropdownColor: MeridianColors.cardWhite,
                                decoration: const InputDecoration(
                                  labelText: 'Select Notification Tune',
                                  prefixIcon: Icon(
                                    Icons.music_note_rounded,
                                    size: 19,
                                  ),
                                ),
                                items: NotificationTunePreset.values
                                    .map(
                                      (t) => DropdownMenuItem(
                                        value: t,
                                        child: Text(
                                          t.label,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (val) async {
                                  if (val == null) return;
                                  setState(() => _tunePreset = val);
                                  if (val !=
                                      NotificationTunePreset.customFile) {
                                    await _previewSelectedTune();
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              onPressed: _previewSelectedTune,
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 19,
                              ),
                              label: const Text('Preview'),
                            ),
                          ],
                        ),
                        if (_tunePreset ==
                            NotificationTunePreset.customFile) ...[
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              OutlinedButton.icon(
                                onPressed: _pickCustomAudioFile,
                                icon: const Icon(
                                  Icons.upload_file_rounded,
                                  size: 18,
                                ),
                                label: const Text('Choose Audio File'),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _customTuneName.isNotEmpty
                                      ? 'Selected: $_customTuneName'
                                      : 'No custom audio file selected yet (.mp3, .wav, .m4a, .ogg)',
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: _customTuneName.isNotEmpty
                                        ? MeridianColors.emeraldOk
                                        : MeridianColors.inkSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (widget.shareableUsers.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: MeridianColors.panelTint,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: MeridianColors.borderSubtle,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.visibility_outlined,
                                size: 18,
                                color: MeridianColors.navyDeep,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'Who Can See This Reminder?',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: MeridianColors.navyDeep,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _visibleToUserIds = widget.shareableUsers
                                        .map((u) => u.id)
                                        .toList();
                                  });
                                },
                                child: const Text('All'),
                              ),
                              TextButton(
                                onPressed: () {
                                  setState(() => _visibleToUserIds.clear());
                                },
                                child: const Text('Clear'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Choose specific employee profiles who can view this reminder in addition to default role access.',
                            style: TextStyle(
                              fontSize: 12,
                              color: MeridianColors.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: widget.shareableUsers.map((user) {
                              final selected =
                                  _visibleToUserIds.contains(user.id);
                              return FilterChip(
                                selected: selected,
                                label: Text(
                                  '${user.name} (${user.role.label})',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: MeridianColors.navyDeep,
                                  ),
                                ),
                                selectedColor: MeridianColors.brassSoftBg,
                                checkmarkColor: MeridianColors.navyDeep,
                                onSelected: (checked) {
                                  setState(() {
                                    if (checked) {
                                      if (!_visibleToUserIds
                                          .contains(user.id)) {
                                        _visibleToUserIds.add(user.id);
                                      }
                                    } else {
                                      _visibleToUserIds.remove(user.id);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        // Footer Buttons
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: const BoxDecoration(
            color: MeridianColors.cardWhite,
            border: Border(
              top: BorderSide(color: MeridianColors.borderSubtle),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _submit,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(
                  widget.existing == null
                      ? 'Save & Arm Reminders'
                      : 'Update Reminder',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String text;
  const _SectionHeading(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.0,
        color: MeridianColors.brass,
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
        decoration: BoxDecoration(
          color: MeridianColors.cardWhite,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: MeridianColors.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: MeridianColors.brass),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      color: MeridianColors.inkSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: MeridianColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
