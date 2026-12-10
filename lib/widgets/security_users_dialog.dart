import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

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
