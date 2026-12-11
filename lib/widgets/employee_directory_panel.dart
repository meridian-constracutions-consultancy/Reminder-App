import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/user_profile.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';

/// Shared Employee Directory section displaying employee names, role/contact
/// details, Add Employee button, and confirmation-guarded profile deletion.
class EmployeeDirectoryPanel extends StatelessWidget {
  final AppController controller;
  final VoidCallback? onCreateProfile;

  const EmployeeDirectoryPanel({
    super.key,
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
                          icon: const Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 17,
                          ),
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
