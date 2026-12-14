import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_profile.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';

/// Admin-only dialog opened from the Home page "Create Profile" button
/// to create and manage Manager and Normal User profiles.
class CreateProfileDialog extends StatefulWidget {
  final AppController controller;
  const CreateProfileDialog({super.key, required this.controller});

  static Future<void> show(BuildContext context, AppController controller) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 740),
          child: CreateProfileDialog(controller: controller),
        ),
      ),
    );
  }

  @override
  State<CreateProfileDialog> createState() => _CreateProfileDialogState();
}

class _CreateProfileDialogState extends State<CreateProfileDialog> {
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  UserRole _selectedRole = UserRole.manager;

  static const _creatableRoles = [
    UserRole.manager,
    UserRole.normalUser,
  ];

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _pwdCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        return Column(
          children: [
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
                      Icons.person_add_alt_1_rounded,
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
                          'Create Profile',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const Text(
                          'Add Manager Profile or Normal User Profile',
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
                        border: Border.all(color: MeridianColors.brassBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'NEW PROFILE DETAILS',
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
                                  controller: _nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Enter Name *',
                                    prefixIcon: Icon(Icons.badge_outlined),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _usernameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Enter Username *',
                                    prefixIcon:
                                        Icon(Icons.alternate_email_rounded),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: _mobileCtrl,
                                  keyboardType: TextInputType.phone,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(10),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Mobile Number *',
                                    hintText: 'Enter correct mobile number',
                                    prefixIcon: Icon(Icons.phone_android_rounded),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<UserRole>(
                                  value: _selectedRole,
                                  isExpanded: true,
                                  dropdownColor: MeridianColors.cardWhite,
                                  decoration: const InputDecoration(
                                    labelText: 'Profile Type',
                                  ),
                                  items: _creatableRoles
                                      .map(
                                        (r) => DropdownMenuItem(
                                          value: r,
                                          child: Row(
                                            children: [
                                              Icon(
                                                r.icon,
                                                size: 17,
                                                color: r.color,
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: Text(
                                                  r.label,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() => _selectedRole = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _emailCtrl,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Mail ID (Optional)',
                              hintText: 'Enter a valid mail id',
                              prefixIcon: Icon(Icons.mail_outline_rounded),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _pwdCtrl,
                                  obscureText: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Password *',
                                    hintText: 'Enter valid password',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _pinCtrl,
                                  obscureText: true,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(8),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'PIN Lock (4-8 digits) *',
                                    hintText: 'Enter valid strong PIN',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          ElevatedButton.icon(
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              final res = await c.createCustomUser(
                                name: _nameCtrl.text,
                                username: _usernameCtrl.text,
                                mobileNumber: _mobileCtrl.text,
                                email: _emailCtrl.text,
                                role: _selectedRole,
                                password: _pwdCtrl.text,
                                pin: _pinCtrl.text,
                              );
                              if (res.ok) {
                                _nameCtrl.clear();
                                _usernameCtrl.clear();
                                _mobileCtrl.clear();
                                _emailCtrl.clear();
                                _pwdCtrl.clear();
                                _pinCtrl.clear();
                              }
                              messenger.showSnackBar(
                                SnackBar(content: Text(res.message)),
                              );
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Create User Profile'),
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
