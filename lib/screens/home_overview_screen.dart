import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/offline_alarm_dialog.dart';

class HomeOverviewScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onAddTender;
  final VoidCallback? onCreateProfile;
  final VoidCallback onOpenDashboard;
  final VoidCallback onOpenAllList;
  final VoidCallback onOpenCalendar;

  const HomeOverviewScreen({
    super.key,
    required this.controller,
    required this.onAddTender,
    this.onCreateProfile,
    required this.onOpenDashboard,
    required this.onOpenAllList,
    required this.onOpenCalendar,
  });

  @override
  Widget build(BuildContext context) {
    final activeCount = controller.activeItems.length;
    final tomorrowCount = controller.dueTomorrowItems.length;
    final todayCount = controller.dueTodayItems.length;

    final summaryText = (tomorrowCount + todayCount) > 0
        ? '$todayCount due today • $tomorrowCount due tomorrow. Scheduled pop-up reminders are armed.'
        : 'All corporate, civil consultancy, tax, license, and tender reminders are ready.';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AnimatedReveal(
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(22),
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
                final narrow = constraints.maxWidth < 640;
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
                    const SizedBox(height: 6),
                    Text(
                      summaryText,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                );

                final actions = Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: narrow ? WrapAlignment.start : WrapAlignment.end,
                  children: [
                    if (controller.canManageUsers && onCreateProfile != null)
                      _InteractiveCreateProfileButton(onTap: onCreateProfile!),
                    OutlinedButton.icon(
                      onPressed: () =>
                          OfflineAlarmDialog.show(context, controller),
                      icon: const Icon(
                        Icons.alarm_on_rounded,
                        size: 17,
                      ),
                      label: const Text('Offline Alarm'),
                    ),
                    OutlinedButton.icon(
                      onPressed: controller.sendTestNotification,
                      icon: const Icon(
                        Icons.notifications_active_outlined,
                        size: 17,
                      ),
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
                      const SizedBox(height: 16),
                      actions,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 5, child: titleCol),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 6,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: actions,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 820;
            final cards = [
              AnimatedReveal(
                index: 1,
                child: _QuickNavCard(
                  icon: Icons.dashboard_rounded,
                  accent: MeridianColors.navyDeep,
                  title: 'Dashboard',
                  subtitle:
                      'View KPIs, Urgent Spotlight & Upcoming Pop-up Schedule ($activeCount active).',
                  onTap: onOpenDashboard,
                ),
              ),
              AnimatedReveal(
                index: 2,
                child: _QuickNavCard(
                  icon: Icons.list_alt_rounded,
                  accent: MeridianColors.brass,
                  title: 'Reminder ALL list',
                  subtitle:
                      'Search, filter by category, edit, mark complete, or manage reminders.',
                  onTap: onOpenAllList,
                ),
              ),
              AnimatedReveal(
                index: 3,
                child: _QuickNavCard(
                  icon: Icons.calendar_month_rounded,
                  accent: MeridianColors.cyanBlueprint,
                  title: 'Calendar',
                  subtitle:
                      'Click any date to inspect scheduled notifications and reminder details.',
                  onTap: onOpenCalendar,
                ),
              ),
            ];

            if (isWide) {
              return Row(
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 14),
                  Expanded(child: cards[1]),
                  const SizedBox(width: 14),
                  Expanded(child: cards[2]),
                ],
              );
            }
            return Column(
              children: [
                cards[0],
                const SizedBox(height: 12),
                cards[1],
                const SizedBox(height: 12),
                cards[2],
              ],
            );
          },
        ),
        if (controller.visibleItems.isEmpty) ...[
          const SizedBox(height: 24),
          DraftingEmptyState(
            title: 'Your Meridian Reminder Desk is Ready',
            subtitle:
                'Click ADD NEW REMINDER to schedule corporate, civil consultancy, tax, license, site visit, or tender notifications.',
            action: ElevatedButton.icon(
              onPressed: onAddTender,
              icon: const Icon(Icons.add_rounded),
              label: const Text('ADD NEW REMINDER'),
            ),
          ),
        ],
      ],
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

class _QuickNavCard extends StatefulWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _QuickNavCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  State<_QuickNavCard> createState() => _QuickNavCardState();
}

class _QuickNavCardState extends State<_QuickNavCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: MeridianColors.cardWhite,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: _hovered ? widget.accent : MeridianColors.borderSubtle,
          ),
          boxShadow: [
            BoxShadow(
              color: MeridianColors.navyDeep.withOpacity(_hovered ? 0.08 : 0.04),
              blurRadius: _hovered ? 16 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(15),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: widget.accent.withOpacity(0.11),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(widget.icon, color: widget.accent, size: 22),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    widget.subtitle,
                    style: Theme.of(context).textTheme.bodyMedium,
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
