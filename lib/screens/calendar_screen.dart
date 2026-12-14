import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/tender_item.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';

class CalendarScreen extends StatefulWidget {
  final AppController controller;
  final void Function(TenderItem item) onOpenTender;

  const CalendarScreen({
    super.key,
    required this.controller,
    required this.onOpenTender,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _confirmDelete(TenderItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Reminder?'),
        content: Text('Delete "${item.title}" from Meridian Reminder?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: MeridianColors.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.deleteTender(item.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final allVisible = widget.controller.visibleItems;
    final selectedDayItems = allVisible
        .where((item) => _sameDay(item.dueDateTime, _selectedDay))
        .toList();

    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final startOffset = firstOfMonth.weekday % 7;

    return SafeArea(
      top: false,
      left: true,
      right: true,
      bottom: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 920;

        final calendarCard = AnimatedReveal(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: MeridianColors.cardWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MeridianColors.borderSubtle),
              boxShadow: [
                BoxShadow(
                  color: MeridianColors.navyDeep.withOpacity(0.05),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _focusedMonth = DateTime(
                            _focusedMonth.year,
                            _focusedMonth.month - 1,
                          );
                        });
                      },
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    Expanded(
                      child: Text(
                        DateFormat('MMMM yyyy').format(_focusedMonth),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _focusedMonth = DateTime(
                            _focusedMonth.year,
                            _focusedMonth.month + 1,
                          );
                        });
                      },
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT']
                      .map(
                        (d) => Expanded(
                          child: Center(
                            child: Text(
                              d,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: MeridianColors.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: startOffset + daysInMonth,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    childAspectRatio: 1.18,
                  ),
                  itemBuilder: (context, idx) {
                    if (idx < startOffset) return const SizedBox.shrink();
                    final dayNum = idx - startOffset + 1;
                    final cellDate = DateTime(
                      _focusedMonth.year,
                      _focusedMonth.month,
                      dayNum,
                    );
                    final isSelected = _sameDay(cellDate, _selectedDay);
                    final isToday = _sameDay(cellDate, DateTime.now());
                    final dueHere = allVisible
                        .where((e) => _sameDay(e.dueDateTime, cellDate))
                        .toList();

                    return InkWell(
                      onTap: () => setState(() => _selectedDay = cellDate),
                      borderRadius: BorderRadius.circular(10),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? MeridianColors.navyDeep
                              : (dueHere.isNotEmpty
                                  ? MeridianColors.brassSoftBg
                                  : MeridianColors.panelTint),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? MeridianColors.navyDeep
                                : (isToday
                                    ? MeridianColors.brass
                                    : MeridianColors.borderSubtle),
                            width: isSelected || isToday ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$dayNum',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected || isToday
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: isSelected
                                    ? Colors.white
                                    : MeridianColors.inkPrimary,
                              ),
                            ),
                            if (dueHere.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? MeridianColors.brassLight
                                      : MeridianColors.navyDeep,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '${dueHere.length}',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w800,
                                    color: isSelected
                                        ? MeridianColors.navyDeep
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );

        final rightSideDetails = AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: Column(
            key: ValueKey(_selectedDay.toIso8601String()),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'REMINDERS ON ${DateFormat('EEE, dd MMM yyyy').format(_selectedDay).toUpperCase()}',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: MeridianColors.brass,
                ),
              ),
              const SizedBox(height: 10),
              if (selectedDayItems.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: MeridianColors.cardWhite,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: MeridianColors.borderSubtle),
                  ),
                  child: const Text(
                    'No reminders scheduled on this date. Select another date to view reminder details.',
                    style: TextStyle(color: MeridianColors.inkSecondary),
                  ),
                )
              else
                ...selectedDayItems.map(
                  (item) => _CalendarReminderDetailsCard(
                    item: item,
                    canDelete: widget.controller.canDeleteTenderItem(item),
                    onDelete: () => _confirmDelete(item),
                  ),
                ),
            ],
          ),
        );

        if (isWide) {
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth:
                    MeridianBreakpoints.maxContentWidth(constraints.maxWidth),
              ),
              child: Padding(
                padding: MeridianBreakpoints.screenPadding(constraints.maxWidth),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 6,
                      child: SingleChildScrollView(child: calendarCard),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 5,
                      child: SingleChildScrollView(child: rightSideDetails),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return ListView(
          padding: MeridianBreakpoints.screenPadding(constraints.maxWidth),
          children: [
            calendarCard,
            const SizedBox(height: 18),
            rightSideDetails,
          ],
        );
        },
      ),
    );
  }
}

/// Right-side Calendar card displaying ONLY:
/// Reminder Name, Category, Reminder Actual Date, Notification Start Date,
/// How Many Times Notification Will Fire & When, plus Delete button.
class _CalendarReminderDetailsCard extends StatelessWidget {
  final TenderItem item;
  final bool canDelete;
  final VoidCallback onDelete;

  const _CalendarReminderDetailsCard({
    required this.item,
    this.canDelete = true,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final startDt = item.notificationStartDateTime;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: MeridianColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MeridianColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: MeridianColors.navyDeep.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REMINDER NAME',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: MeridianColors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              if (canDelete)
                IconButton(
                  tooltip: 'Delete Reminder',
                  onPressed: onDelete,
                  style: IconButton.styleFrom(
                    backgroundColor: MeridianColors.crimsonBg,
                    foregroundColor: MeridianColors.crimsonAlert,
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _FieldRow(
            icon: item.category.icon,
            label: 'Category',
            value: item.category.isAnnualAutoRollover
                ? '${item.displayCategoryLabel} (Auto-renews yearly)'
                : item.displayCategoryLabel,
          ),
          const SizedBox(height: 8),
          _FieldRow(
            icon: Icons.event_available_rounded,
            label: 'Reminder Actual Date',
            value: DateFormat('EEE, dd MMM yyyy • hh:mm a')
                .format(item.dueDateTime),
          ),
          const SizedBox(height: 8),
          _FieldRow(
            icon: Icons.play_circle_outline_rounded,
            label: 'Notification Start Date (${item.beforeWindowLabel})',
            value: DateFormat('EEE, dd MMM yyyy • hh:mm a').format(startDt),
          ),
          const SizedBox(height: 12),
          const Divider(color: MeridianColors.borderSubtle),
          const SizedBox(height: 8),
          Text(
            'Notifications Received / Scheduled: ${item.reminders.length} time(s)',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: MeridianColors.navyDeep,
            ),
          ),
          const SizedBox(height: 8),
          if (item.reminders.isEmpty)
            const Text(
              'No notification slots configured.',
              style: TextStyle(fontSize: 12.5, color: MeridianColors.inkMuted),
            )
          else
            ...List.generate(item.reminders.length, (idx) {
              final rule = item.reminders[idx];
              final fireAt = rule.scheduledDateTime(item.dueDateTime);
              return Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: MeridianColors.panelTint,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(
                    color: rule.priority.color.withOpacity(0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Text(
                      '#${idx + 1}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: rule.priority.color,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        DateFormat('EEE, dd MMM yyyy • hh:mm a').format(fireAt),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: MeridianColors.inkPrimary,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: rule.priority.bgColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        rule.priority.label,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: rule.priority.color,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _FieldRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _FieldRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: MeridianColors.panelTint,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: MeridianColors.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, size: 17, color: MeridianColors.brass),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: MeridianColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: MeridianColors.inkPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
