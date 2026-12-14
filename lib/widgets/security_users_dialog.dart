import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_profile.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';

class SecurityUsersDialog extends StatefulWidget {
  final AppController controller;
  const SecurityUsersDialog({super.key, required this.controller});

  static Future<void> show(BuildContext context, AppController controller) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 620),
          child: SecurityUsersDialog(controller: controller),
        ),
      ),
    );
  }

  @override
  State<SecurityUsersDialog> createState() => _SecurityUsersDialogState();
}

class _SecurityUsersDialogState extends State<SecurityUsersDialog> {
  final _oldPinCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();
  final _oldPwdCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();

  @override
  void dispose() {
    _oldPinCtrl.dispose();
    _newPinCtrl.dispose();
    _oldPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmTerminateDatabase(
    BuildContext context,
    AppController c,
  ) async {
    final terminated = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _TerminateDatabaseDialog(controller: c),
    );

    if (terminated == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final user = c.currentUser;
        if (user == null) return const SizedBox.shrink();

        return Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 14, 14),
              decoration: const BoxDecoration(
                color: MeridianColors.cardWhite,
                border: Border(
                  bottom: BorderSide(color: MeridianColors.borderSubtle),
                ),
              ),
              child: Row(
                children: [
                  Icon(user.role.icon, color: user.role.color, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My Profile',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        Text(
                          'Signed in as ${user.name} (@${user.username}) • ${user.role.label}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: MeridianColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      c.lockSession();
                    },
                    icon: const Icon(Icons.logout_rounded, size: 17),
                    label: const Text('Sign Out'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: MeridianColors.paperCanvas,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: MeridianColors.cardWhite,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: MeridianColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CHANGE MY PIN LOCK (4-8 DIGITS, STRONG)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: MeridianColors.brass,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _oldPinCtrl,
                                  obscureText: true,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(8),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Current PIN',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _newPinCtrl,
                                  obscureText: true,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(8),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'New Strong PIN (4-8 digits)',
                                    hintText: 'Enter valid strong PIN',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final res = await c.changeOwnPin(
                                currentPin: _oldPinCtrl.text,
                                newPin: _newPinCtrl.text,
                              );
                              if (res.ok) {
                                _oldPinCtrl.clear();
                                _newPinCtrl.clear();
                              }
                              messenger.showSnackBar(
                                SnackBar(content: Text(res.message)),
                              );
                            },
                            icon: const Icon(Icons.pin_outlined, size: 18),
                            label: const Text('Update PIN Lock'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: MeridianColors.cardWhite,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: MeridianColors.borderSubtle),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CHANGE MY PASSWORD',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.9,
                              color: MeridianColors.brass,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _oldPwdCtrl,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Current Password',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _newPwdCtrl,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    labelText: 'New Password',
                                    hintText: 'Enter valid password',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final res = await c.changeOwnPassword(
                                currentPassword: _oldPwdCtrl.text,
                                newPassword: _newPwdCtrl.text,
                              );
                              if (res.ok) {
                                _oldPwdCtrl.clear();
                                _newPwdCtrl.clear();
                              }
                              messenger.showSnackBar(
                                SnackBar(content: Text(res.message)),
                              );
                            },
                            icon: const Icon(Icons.key_rounded, size: 18),
                            label: const Text('Update Password'),
                          ),
                        ],
                      ),
                    ),
                    if (user.role == UserRole.admin) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: MeridianColors.crimsonBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: MeridianColors.crimsonAlert.withOpacity(0.4),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ADMIN DANGER ZONE · TERMINATE COMPLETE DATABASE',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                                color: MeridianColors.crimsonAlert,
                              ),
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Permanently erase all reminders, employee accounts, and Admin profile, then restart fresh with Create New Account. Requires Admin Password only.',
                              style: TextStyle(
                                fontSize: 12,
                                color: MeridianColors.inkSecondary,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: MeridianColors.crimsonAlert,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () =>
                                  _confirmTerminateDatabase(context, c),
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                size: 18,
                              ),
                              label: const Text('Terminate Complete Database'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _TerminateDatabaseDialog extends StatefulWidget {
  final AppController controller;
  const _TerminateDatabaseDialog({required this.controller});

  @override
  State<_TerminateDatabaseDialog> createState() =>
      _TerminateDatabaseDialogState();
}

class _TerminateDatabaseDialogState extends State<_TerminateDatabaseDialog> {
  final _pwdCtrl = TextEditingController();
  String? _errorMsg;
  bool _obscure = true;
  bool _working = false;

  @override
  void dispose() {
    _pwdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_working) return;
    setState(() {
      _working = true;
      _errorMsg = null;
    });
    final res = await widget.controller.terminateCompleteDatabase(
      adminPassword: _pwdCtrl.text,
    );
    if (!mounted) return;
    if (!res.ok) {
      setState(() {
        _working = false;
        _errorMsg = res.message;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: MeridianColors.crimsonAlert,
          ),
          SizedBox(width: 8),
          Expanded(child: Text('Terminate Complete Database?')),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'This permanently erases ALL reminders, employee profiles, and your Admin account. The app will reset fresh with Create New Account. Only Admin Password is accepted (PIN cannot terminate).',
            style: TextStyle(
              fontSize: 12.5,
              color: MeridianColors.inkSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _pwdCtrl,
            obscureText: _obscure,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Enter Admin Password *',
              hintText: 'Password only (not PIN)',
              prefixIcon: const Icon(Icons.lock_outline_rounded),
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
      actions: [
        TextButton(
          onPressed: _working ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: MeridianColors.crimsonAlert,
            foregroundColor: Colors.white,
          ),
          onPressed: _working ? null : _submit,
          icon: const Icon(Icons.delete_forever_rounded, size: 18),
          label: const Text('Confirm Terminate'),
        ),
      ],
    );
  }
}
