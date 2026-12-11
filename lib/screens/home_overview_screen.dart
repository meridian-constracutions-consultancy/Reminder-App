import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/app_security_dialog.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/cloud_sync_dialog.dart';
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
                      onPressed: () =>
                          CloudSyncDialog.show(context, controller),
                      icon: const Icon(
                        Icons.cloud_sync_outlined,
                        size: 17,
                      ),
                      label: const Text('Cloud Sync'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          AppSecurityDialog.show(context, controller),
                      icon: const Icon(
                        Icons.verified_user_outlined,
                        size: 17,
                      ),
                      label: const Text('App Security'),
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
        const SizedBox(height: 24),
        AnimatedReveal(
          index: 4,
          child: _EmployeeDirectorySection(
            controller: controller,
            onCreateProfile: onCreateProfile,
          ),
        ),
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

class _EmployeeDirectorySection extends StatelessWidget {
  final AppController controller;
  final VoidCallback? onCreateProfile;

  const _EmployeeDirectorySection({
    required this.controller,
    this.onCreateProfile,
  });

  Future<void> _confirmDeleteEmployee(
    BuildContext context,
    UserProfile employee,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Employee Profile?'),
        content: Text(
          'Remove ${employee.name} (@${employee.username}) from Meridian? They will no longer be able to sign in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: MeridianColors.crimsonAlert,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.delete_outline_rounded, size: 17),
            label: const Text('Delete Employee'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final res = await controller.deleteCustomUser(employee.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor:
            res.ok ? MeridianColors.navyDeep : MeridianColors.crimsonAlert,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final employees = controller.userProfiles
        .where((u) => u.role != UserRole.admin)
        .toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: MeridianColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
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
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 520;
              final headerInfo = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: MeridianColors.panelTint,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: MeridianColors.borderSubtle),
                    ),
                    child: const Icon(
                      Icons.badge_outlined,
                      color: MeridianColors.navyDeep,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Employees (${employees.length})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Registered Manager & Normal User employee profiles and details.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              );

              final addBtn =
                  (controller.canManageUsers && onCreateProfile != null)
                      ? OutlinedButton.icon(
                          onPressed: onCreateProfile,
                          icon: const Icon(Icons.person_add_alt_1_rounded,
                              size: 17),
                          label: const Text('Add Employee'),
                        )
                      : null;

              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    headerInfo,
                    if (addBtn != null) ...[
                      const SizedBox(height: 12),
                      addBtn,
                    ],
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: headerInfo),
                  if (addBtn != null) ...[
                    const SizedBox(width: 12),
                    addBtn,
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          if (employees.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: MeridianColors.paperCanvas,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: MeridianColors.borderSubtle),
              ),
              child: Text(
                controller.canManageUsers
                    ? 'No employee profiles created yet. Use "Create Profile" or "Add Employee" to add a Manager or Normal User.'
                    : 'No employee profiles registered yet.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else
            Column(
              children: [
                for (int i = 0; i < employees.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _EmployeeProfileCard(
                    employee: employees[i],
                    canDelete: controller.canManageUsers,
                    onDelete: () =>
                        _confirmDeleteEmployee(context, employees[i]),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _EmployeeProfileCard extends StatelessWidget {
  final UserProfile employee;
  final bool canDelete;
  final VoidCallback onDelete;

  const _EmployeeProfileCard({
    required this.employee,
    required this.canDelete,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final createdText = DateFormat('dd MMM yyyy').format(employee.createdAt);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MeridianColors.paperCanvas,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: MeridianColors.borderSubtle),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 560;
          final details = Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: employee.role.color.withOpacity(0.12),
                child: Icon(
                  employee.role.icon,
                  color: employee.role.color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          employee.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: MeridianColors.inkPrimary,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: employee.role.color.withOpacity(0.11),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            employee.role.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: employee.role.color,
                            ),
                          ),
                        ),
                        if (!employee.isActive)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: MeridianColors.crimsonBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'Disabled',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: MeridianColors.crimsonAlert,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.alternate_email_rounded,
                              size: 14,
                              color: MeridianColors.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              employee.username,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.contact_mail_outlined,
                              size: 14,
                              color: MeridianColors.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              employee.contact,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.calendar_today_outlined,
                              size: 13,
                              color: MeridianColors.inkMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Added $createdText',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      employee.role.permissionSummary,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: MeridianColors.inkSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final deleteButton = canDelete
              ? OutlinedButton.icon(
                  onPressed: onDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MeridianColors.crimsonAlert,
                    side: BorderSide(
                      color: MeridianColors.crimsonAlert.withOpacity(0.4),
                    ),
                  ),
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  label: const Text('Delete'),
                )
              : null;

          if (narrow) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                details,
                if (deleteButton != null) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: deleteButton,
                  ),
                ],
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: details),
              if (deleteButton != null) ...[
                const SizedBox(width: 14),
                deleteButton,
              ],
            ],
          );
        },
      ),
    );
  }
}
