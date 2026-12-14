import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_profile.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import 'blueprint_graphics.dart';

/// Employee directory panel showing clean name + profile badge rows.
/// Clicking an employee opens a dedicated detail modal with User Name,
/// Mail ID, Phone Number, Profile Type, and Delete action (never passwords/PINs).
class EmployeeDirectoryPanel extends StatelessWidget {
  final AppController controller;

  const EmployeeDirectoryPanel({
    super.key,
    required this.controller,
  });

  Future<bool> _confirmDeleteEmployee(
    BuildContext context,
    UserProfile employee,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Employee Profile?'),
        content: Text(
          'Remove ${employee.name} from Meridian? They will no longer be able to sign in.',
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

    if (confirmed != true || !context.mounted) return false;
    final res = await controller.deleteCustomUser(employee.id);
    if (!context.mounted) return res.ok;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        backgroundColor:
            res.ok ? MeridianColors.navyDeep : MeridianColors.crimsonAlert,
      ),
    );
    return res.ok;
  }

  Future<void> _openResetEmployeeDialog(
    BuildContext context,
    UserProfile employee,
  ) async {
    final resultMsg = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ResetEmployeeCredentialDialog(
        controller: controller,
        employee: employee,
      ),
    );

    if (resultMsg != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(resultMsg),
          backgroundColor: MeridianColors.navyDeep,
        ),
      );
    }
  }

  Future<void> _openEmployeeDetails(
    BuildContext context,
    UserProfile employee,
  ) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Employee Details',
      barrierColor: Colors.black.withOpacity(0.32),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, _, __) => _EmployeeDetailDialog(
        employee: employee,
        canDelete: controller.canManageUsers,
        onResetCredentials: controller.canManageUsers
            ? () => _openResetEmployeeDialog(ctx, employee)
            : null,
        onDelete: () async {
          final deleted = await _confirmDeleteEmployee(ctx, employee);
          if (deleted && ctx.mounted) {
            Navigator.of(ctx).pop();
          }
        },
      ),
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final employees = controller.userProfiles
        .where((u) => u.role != UserRole.admin)
        .toList();

    return SoftGlassCard(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: MeridianColors.panelTint,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.badge_outlined,
                  color: MeridianColors.navyDeep,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Employees (${employees.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Click an employee name to view User Name, Mail ID, Phone Number & Profile.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (employees.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: MeridianColors.paperCanvas,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: MeridianColors.borderSubtle),
              ),
              child: Text(
                controller.canManageUsers
                    ? 'No employee profiles created yet. Use "Create Profile" to add a Manager or Normal User.'
                    : 'No employee profiles registered yet.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else
            Column(
              children: [
                for (int i = 0; i < employees.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _EmployeeSummaryTile(
                    employee: employees[i],
                    canDelete: controller.canManageUsers,
                    onTap: () => _openEmployeeDetails(context, employees[i]),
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

class _EmployeeSummaryTile extends StatelessWidget {
  final UserProfile employee;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _EmployeeSummaryTile({
    required this.employee,
    required this.canDelete,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return SoftHoverCard(
      accent: employee.role.color,
      backgroundColor: MeridianColors.paperCanvas,
      borderRadius: 16,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 460;
          final mainRow = Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: employee.role.color.withOpacity(0.14),
                child: Icon(
                  employee.role.icon,
                  color: employee.role.color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      employee.name,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: MeridianColors.inkPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: employee.role.color.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        employee.role.label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: employee.role.color,
                        ),
                      ),
                    ),
                    if (!employee.isActive)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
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
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: MeridianColors.inkMuted,
                size: 22,
              ),
            ],
          );

          final deleteButton = canDelete
              ? OutlinedButton.icon(
                  onPressed: onDelete,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: MeridianColors.crimsonAlert,
                    side: BorderSide(
                      color: MeridianColors.crimsonAlert.withOpacity(0.38),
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
                mainRow,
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
            children: [
              Expanded(child: mainRow),
              if (deleteButton != null) ...[
                const SizedBox(width: 12),
                deleteButton,
              ],
            ],
          );
        },
      ),
    );
  }
}

class _EmployeeDetailDialog extends StatelessWidget {
  final UserProfile employee;
  final bool canDelete;
  final Future<void> Function()? onResetCredentials;
  final Future<void> Function() onDelete;

  const _EmployeeDetailDialog({
    required this.employee,
    required this.canDelete,
    this.onResetCredentials,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Material(
          color: Colors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 480),
            decoration: BoxDecoration(
              color: MeridianColors.cardWhite,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: MeridianColors.borderSubtle),
              boxShadow: [
                BoxShadow(
                  color: MeridianColors.navyDeep.withOpacity(0.14),
                  blurRadius: 36,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 20, 14, 16),
                  decoration: const BoxDecoration(
                    color: MeridianColors.panelTint,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(24)),
                    border: Border(
                      bottom: BorderSide(color: MeridianColors.borderSubtle),
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: employee.role.color.withOpacity(0.16),
                        child: Icon(
                          employee.role.icon,
                          color: employee.role.color,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              employee.name,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              employee.role.label,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: employee.role.color,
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
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    children: [
                      _DetailInfoRow(
                        icon: Icons.alternate_email_rounded,
                        label: 'User Name',
                        value: '@${employee.username}',
                      ),
                      const SizedBox(height: 10),
                      _DetailInfoRow(
                        icon: Icons.mail_outline_rounded,
                        label: 'Mail ID',
                        value: employee.displayEmail,
                      ),
                      const SizedBox(height: 10),
                      _DetailInfoRow(
                        icon: Icons.phone_outlined,
                        label: 'Phone Number',
                        value: employee.displayPhone,
                      ),
                      const SizedBox(height: 10),
                      _DetailInfoRow(
                        icon: employee.role.icon,
                        label: 'Profile',
                        value: employee.role.label,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: MeridianColors.borderSubtle),
                    ),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (onResetCredentials != null)
                              OutlinedButton.icon(
                                onPressed: onResetCredentials,
                                icon: const Icon(
                                  Icons.lock_reset_rounded,
                                  size: 18,
                                ),
                                label: const Text('Reset PIN / Password'),
                              ),
                            if (canDelete)
                              ElevatedButton.icon(
                                onPressed: onDelete,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MeridianColors.crimsonAlert,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                ),
                                label: const Text('Delete'),
                              ),
                          ],
                        ),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Close'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResetEmployeeCredentialDialog extends StatefulWidget {
  final AppController controller;
  final UserProfile employee;

  const _ResetEmployeeCredentialDialog({
    required this.controller,
    required this.employee,
  });

  @override
  State<_ResetEmployeeCredentialDialog> createState() =>
      _ResetEmployeeCredentialDialogState();
}

class _ResetEmployeeCredentialDialogState
    extends State<_ResetEmployeeCredentialDialog> {
  final _secretCtrl = TextEditingController();
  bool _resetPinMode = true;
  bool _obscure = true;
  bool _saving = false;
  String? _errorMsg;

  @override
  void dispose() {
    _secretCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _errorMsg = null;
    });
    final res = _resetPinMode
        ? await widget.controller.resetUserPin(
            userId: widget.employee.id,
            newPin: _secretCtrl.text,
          )
        : await widget.controller.resetUserPassword(
            userId: widget.employee.id,
            newPassword: _secretCtrl.text,
          );
    if (!mounted) return;
    if (!res.ok) {
      setState(() {
        _saving = false;
        _errorMsg = res.message;
      });
      return;
    }
    Navigator.of(context).pop(res.message);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reset Credentials · ${widget.employee.name}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Set a temporary PIN or Password so this employee can sign in and immediately create their own private credential.',
              style: TextStyle(
                fontSize: 12.5,
                color: MeridianColors.inkSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  selected: _resetPinMode,
                  label: const Text('Reset PIN'),
                  onSelected: (_) => setState(() {
                    _resetPinMode = true;
                    _secretCtrl.clear();
                    _errorMsg = null;
                  }),
                ),
                ChoiceChip(
                  selected: !_resetPinMode,
                  label: const Text('Reset Password'),
                  onSelected: (_) => setState(() {
                    _resetPinMode = false;
                    _secretCtrl.clear();
                    _errorMsg = null;
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _secretCtrl,
              obscureText: _obscure,
              keyboardType:
                  _resetPinMode ? TextInputType.number : TextInputType.text,
              inputFormatters: _resetPinMode
                  ? [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ]
                  : null,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: _resetPinMode
                    ? 'Temporary Strong PIN (4 to 8 digits) *'
                    : 'Temporary Strong Password *',
                hintText: _resetPinMode
                    ? 'Enter valid strong PIN'
                    : 'Enter valid password',
                prefixIcon: Icon(
                  _resetPinMode ? Icons.pin_outlined : Icons.password_rounded,
                ),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            if (_errorMsg != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorMsg!,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: MeridianColors.crimsonAlert,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _submit,
          icon: const Icon(Icons.lock_reset_rounded, size: 18),
          label: Text(
            _resetPinMode ? 'Save Temporary PIN' : 'Save Temporary Password',
          ),
        ),
      ],
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: MeridianColors.paperCanvas,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MeridianColors.borderSubtle),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: MeridianColors.navyMid),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: MeridianColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14.5,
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
