import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/tender_item.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/tender_card.dart';

/// Dedicated Dashboard section holding all KPI metrics, Urgent Spotlight,
/// and Upcoming Pop-up Schedule.
class DashboardScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onAddTender;
  final void Function(TenderItem item) onOpenTender;
  final void Function(TenderItem item)? onEditTender;
  final VoidCallback onViewAllTenders;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onAddTender,
    required this.onOpenTender,
    this.onEditTender,
    required this.onViewAllTenders,
  });

  @override
  Widget build(BuildContext context) {
    final active = controller.activeItems;
    final tomorrow = controller.dueTomorrowItems;
    final today = controller.dueTodayItems;
    final overdue = controller.overdueItems;
    final week = controller.dueWithinSevenDays;
    final upcomingAlerts = controller.upcomingNotifications.take(6).toList();
    final urgentList = [...overdue, ...today, ...tomorrow];

    return SafeArea(
      top: false,
      left: true,
      right: true,
      bottom: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 900;
          final maxW = MeridianBreakpoints.maxContentWidth(constraints.maxWidth);
          return ListView(
            padding: MeridianBreakpoints.screenPadding(constraints.maxWidth),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
            AnimatedReveal(
              index: 0,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'MERIDIAN CONSTRUCTIONS • ANALYTICS & ALERTS',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: MeridianColors.brass,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Dashboard',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    onPressed: onAddTender,
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text('ADD NEW REMINDER'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: isWide ? 4 : 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: isWide ? 2.15 : 1.75,
              children: [
                AnimatedReveal(
                  index: 1,
                  child: _KpiCard(
                    label: 'ACTIVE REMINDERS',
                    value: '${active.length}',
                    icon: Icons.notifications_active_rounded,
                    accent: MeridianColors.cyanBlueprint,
                  ),
                ),
                AnimatedReveal(
                  index: 2,
                  child: _KpiCard(
                    label: 'DUE TOMORROW',
                    value: '${tomorrow.length}',
                    icon: Icons.notification_important_rounded,
                    accent: MeridianColors.amberTomorrow,
                  ),
                ),
                AnimatedReveal(
                  index: 3,
                  child: _KpiCard(
                    label: 'NEXT 7 DAYS',
                    value: '${week.length}',
                    icon: Icons.date_range_rounded,
                    accent: MeridianColors.brass,
                  ),
                ),
                AnimatedReveal(
                  index: 4,
                  child: _KpiCard(
                    label: 'OVERDUE',
                    value: '${overdue.length}',
                    icon: Icons.warning_amber_rounded,
                    accent: overdue.isEmpty
                        ? MeridianColors.emeraldOk
                        : MeridianColors.crimsonAlert,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            if (controller.visibleItems.isEmpty)
              DraftingEmptyState(
                title: 'No Reminders Scheduled Yet',
                subtitle:
                    'Add a reminder to populate Urgent Spotlight and Upcoming Pop-up Schedule.',
                action: ElevatedButton.icon(
                  onPressed: onAddTender,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('ADD NEW REMINDER'),
                ),
              )
            else if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 6,
                    child: AnimatedReveal(
                      index: 5,
                      child: _UrgentSection(
                        urgentList: urgentList,
                        activeFallback: active.take(4).toList(),
                        controller: controller,
                        onOpenTender: onOpenTender,
                        onEditTender: onEditTender,
                        onViewAll: onViewAllTenders,
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    flex: 4,
                    child: AnimatedReveal(
                      index: 6,
                      child: _NextPopupsCard(
                        upcomingAlerts: upcomingAlerts,
                      ),
                    ),
                  ),
                ],
              )
            else ...[
              _UrgentSection(
                urgentList: urgentList,
                activeFallback: active.take(4).toList(),
                controller: controller,
                onOpenTender: onOpenTender,
                onEditTender: onEditTender,
                onViewAll: onViewAllTenders,
              ),
              const SizedBox(height: 18),
              _NextPopupsCard(
                upcomingAlerts: upcomingAlerts,
              ),
            ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color accent;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        color: MeridianColors.cardWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MeridianColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: MeridianColors.navyDeep.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: accent.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: accent,
                    height: 1.05,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: MeridianColors.inkSecondary,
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

class _UrgentSection extends StatelessWidget {
  final List<TenderItem> urgentList;
  final List<TenderItem> activeFallback;
  final AppController controller;
  final void Function(TenderItem item) onOpenTender;
  final void Function(TenderItem item)? onEditTender;
  final VoidCallback onViewAll;

  const _UrgentSection({
    required this.urgentList,
    required this.activeFallback,
    required this.controller,
    required this.onOpenTender,
    this.onEditTender,
    required this.onViewAll,
  });

  Future<void> _showDashboardCardChooser(
    BuildContext context,
    TenderItem item,
  ) async {
    final canEdit = controller.canEditItem(item);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: MeridianColors.inkPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogCtx).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(dialogCtx).pop();
                    onOpenTender(item);
                  },
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: const Text('View'),
                ),
                if (canEdit && onEditTender != null) ...[
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(dialogCtx).pop();
                      onEditTender!(item);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final items = urgentList.isNotEmpty ? urgentList : activeFallback;
    final heading = urgentList.isNotEmpty
        ? 'URGENT SPOTLIGHT (OVERDUE / TODAY / TOMORROW)'
        : 'UPCOMING REMINDERS';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                heading,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.85,
                  color: MeridianColors.brass,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              onPressed: onViewAll,
              child: const Text('Reminder ALL list →'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ...List.generate(
          items.length,
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnimatedReveal(
              index: i,
              child: TenderCard(
                item: items[i],
                canEdit: controller.canEditItem(items[i]),
                onTap: () => _showDashboardCardChooser(context, items[i]),
                onOpenAction: () => _showDashboardCardChooser(context, items[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NextPopupsCard extends StatelessWidget {
  final List<dynamic> upcomingAlerts;

  const _NextPopupsCard({
    required this.upcomingAlerts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: MeridianColors.cardWhite,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: MeridianColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: MeridianColors.navyDeep.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.alarm_on_rounded,
                size: 18,
                color: MeridianColors.brass,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'UPCOMING POP-UP SCHEDULE',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.85,
                    color: MeridianColors.brass,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (upcomingAlerts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Text(
                'No upcoming pop-ups queued. Create a reminder to schedule alerts.',
                style: TextStyle(
                  color: MeridianColors.inkSecondary,
                  fontSize: 13,
                ),
              ),
            )
          else
            ...upcomingAlerts.map((entry) {
              final TenderItem item = entry.item as TenderItem;
              final DateTime fireAt = entry.fireAt as DateTime;
              final rule = entry.rule;
              return Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: MeridianColors.panelTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MeridianColors.borderSubtle),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 36,
                      decoration: BoxDecoration(
                        color: rule.priority.color as Color,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: MeridianColors.inkPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${DateFormat('EEE, dd MMM • hh:mm a').format(fireAt)} • ${rule.priority.label}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: rule.priority.color as Color,
                            ),
                          ),
                        ],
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
