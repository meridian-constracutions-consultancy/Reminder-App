import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/tender_item.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/tender_card.dart';

class DashboardScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onAddTender;
  final VoidCallback? onCreateProfile;
  final void Function(TenderItem item) onOpenTender;
  final VoidCallback onViewAllTenders;

  const DashboardScreen({
    super.key,
    required this.controller,
    required this.onAddTender,
    this.onCreateProfile,
    required this.onOpenTender,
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

    if (controller.visibleItems.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(24),
        children: [
          AnimatedReveal(
            child: _ExecutiveBanner(
              controller: controller,
              onAddTender: onAddTender,
              onCreateProfile: onCreateProfile,
            ),
          ),
          const SizedBox(height: 20),
          DraftingEmptyState(
            title: 'Your Meridian Reminder Desk is Ready',
            subtitle:
                'Add corporate, civil consultancy, bill payment, site visit, audit, or tender reminders with custom alert schedules and automatic priority levels.',
            action: Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                ElevatedButton.icon(
                  onPressed: onAddTender,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('ADD NEW REMINDER'),
                ),
                OutlinedButton.icon(
                  onPressed: controller.loadSampleConstructionTenders,
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: const Text('Load Sample Data'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 900;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            AnimatedReveal(
              index: 0,
              child: _ExecutiveBanner(
                controller: controller,
                onAddTender: onAddTender,
                onCreateProfile: onCreateProfile,
              ),
            ),
            const SizedBox(height: 18),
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
            if (isWide)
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
                        onOpenTender: onOpenTender,
                        onToggleComplete: controller.toggleCompleted,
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
                        onTestPopup: controller.sendTestNotification,
                      ),
                    ),
                  ),
                ],
              )
            else ...[
              _UrgentSection(
                urgentList: urgentList,
                activeFallback: active.take(4).toList(),
                onOpenTender: onOpenTender,
                onToggleComplete: controller.toggleCompleted,
                onViewAll: onViewAllTenders,
              ),
              const SizedBox(height: 18),
              _NextPopupsCard(
                upcomingAlerts: upcomingAlerts,
                onTestPopup: controller.sendTestNotification,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ExecutiveBanner extends StatelessWidget {
  final AppController controller;
  final VoidCallback onAddTender;
  final VoidCallback? onCreateProfile;

  const _ExecutiveBanner({
    required this.controller,
    required this.onAddTender,
    this.onCreateProfile,
  });

  @override
  Widget build(BuildContext context) {
    final tomorrowCount = controller.dueTomorrowItems.length;
    final todayCount = controller.dueTodayItems.length;
    final summaryText = (tomorrowCount + todayCount) > 0
        ? '$todayCount due today • $tomorrowCount due tomorrow. Scheduled pop-up reminders are armed.'
        : 'All corporate, civil consultancy, bill, audit, and tender reminders are ready.';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            MeridianColors.cardWhite,
            MeridianColors.panelTint,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MeridianColors.brassBorder),
        boxShadow: [
          BoxShadow(
            color: MeridianColors.navyDeep.withOpacity(0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 600;
          final titleCol = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'MERIDIAN CONSTRUCTIONS • CORPORATE & CONSULTANCY DESK',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.05,
                  color: MeridianColors.brass,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now()),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 5),
              Text(
                summaryText,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          );

          final actions = Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (controller.canManageUsers && onCreateProfile != null)
                _InteractiveCreateProfileButton(onTap: onCreateProfile!),
              OutlinedButton.icon(
                onPressed: controller.sendTestNotification,
                icon: const Icon(Icons.notifications_active_outlined, size: 17),
                label: const Text('Test Pop-up'),
              ),
              ElevatedButton.icon(
                onPressed: onAddTender,
                icon: const Icon(Icons.add_rounded, size: 19),
                label: const Text('ADD NEW REMINDER'),
              ),
            ],
          );

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                titleCol,
                const SizedBox(height: 14),
                actions,
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: titleCol),
              const SizedBox(width: 16),
              actions,
            ],
          );
        },
      ),
    );
  }
}

class _InteractiveCreateProfileButton extends StatefulWidget {
  final VoidCallback onTap;
  const _InteractiveCreateProfileButton({required this.onTap});

  @override
  State<_InteractiveCreateProfileButton> createState() =>
      _InteractiveCreateProfileButtonState();
}

class _InteractiveCreateProfileButtonState
    extends State<_InteractiveCreateProfileButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 170),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -1.5 : 0, 0),
        decoration: BoxDecoration(
          color: _hovered ? MeridianColors.brass : MeridianColors.brassSoftBg,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(
            color: _hovered ? MeridianColors.brass : MeridianColors.brassBorder,
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: MeridianColors.brass.withOpacity(0.25),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ]
              : const [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(11),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.person_add_alt_1_rounded,
                    size: 18,
                    color: _hovered ? Colors.white : MeridianColors.brass,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Create Profile',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color:
                          _hovered ? Colors.white : MeridianColors.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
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
  final void Function(TenderItem item) onOpenTender;
  final void Function(TenderItem item) onToggleComplete;
  final VoidCallback onViewAll;

  const _UrgentSection({
    required this.urgentList,
    required this.activeFallback,
    required this.onOpenTender,
    required this.onToggleComplete,
    required this.onViewAll,
  });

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
                onTap: () => onOpenTender(items[i]),
                onToggleComplete: () => onToggleComplete(items[i]),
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
  final VoidCallback onTestPopup;

  const _NextPopupsCard({
    required this.upcomingAlerts,
    required this.onTestPopup,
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
          Row(
            children: [
              const Icon(
                Icons.alarm_on_rounded,
                size: 18,
                color: MeridianColors.brass,
              ),
              const SizedBox(width: 8),
              const Expanded(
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
              TextButton(
                onPressed: onTestPopup,
                child: const Text('Test'),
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
