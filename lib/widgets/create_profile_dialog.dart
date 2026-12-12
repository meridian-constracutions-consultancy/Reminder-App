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
  final _contactCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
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
    _contactCtrl.dispose();
    _phoneCtrl.dispose();
    _pwdCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _showResetPinDialog(UserProfile target) async {
    final pinCtrl = TextEditingController();
    final res = await showDialog<({bool ok, String message})>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Reset PIN Lock for ${target.name}'),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ],
          decoration: const InputDecoration(
            labelText: 'New Strong PIN (4 to 8 digits)',
            hintText: 'Enter valid strong PIN',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final r = await widget.controller.resetUserPin(
                userId: target.id,
                newPin: pinCtrl.text,
              );
              if (mounted) Navigator.of(context).pop(r);
            },
            child: const Text('Update PIN'),
          ),
        ],
      ),
    );
    if (res != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message)),
      );
    }
  }

  Future<void> _showRenameDialog(UserProfile target) async {
    final nameCtrl = TextEditingController(text: target.name);
    final res = await showDialog<({bool ok, String message})>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Rename ${target.name}'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'New Profile Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final r = await widget.controller.renameUser(
                userId: target.id,
                newName: nameCtrl.text,
              );
              if (mounted) Navigator.of(context).pop(r);
            },
            child: const Text('Save Name'),
          ),
        ],
      ),
    );
    if (res != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res.message)),
      );
    }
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
                                  controller: _contactCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Mail ID / Mobile Number *',
                                    hintText:
                                        'Enter valid mail ID or mobile number',
                                    prefixIcon:
                                        Icon(Icons.contact_mail_outlined),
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
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone Number (Optional)',
                              hintText: 'Enter 10-15 digit phone number',
                              prefixIcon: Icon(Icons.phone_outlined),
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
                                contact: _contactCtrl.text,
                                phone: _phoneCtrl.text,
                                role: _selectedRole,
                                password: _pwdCtrl.text,
                                pin: _pinCtrl.text,
                              );
                              if (res.ok) {
                                _nameCtrl.clear();
                                _usernameCtrl.clear();
                                _contactCtrl.clear();
                                _phoneCtrl.clear();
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
                    const SizedBox(height: 18),
                    const Text(
                      'REGISTERED PROFILES',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.9,
                        color: MeridianColors.brass,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...c.userProfiles.map(
                      (u) => Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: MeridianColors.cardWhite,
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: MeridianColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Icon(u.role.icon, color: u.role.color),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    u.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: MeridianColors.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${u.role.label} • ${u.isActive ? 'Active' : 'Disabled'}',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: u.isActive
                                          ? MeridianColors.inkSecondary
                                          : MeridianColors.crimsonAlert,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Rename Profile',
                              onPressed: () => _showRenameDialog(u),
                              icon: const Icon(Icons.edit_outlined, size: 19),
                            ),
                            IconButton(
                              tooltip: 'Reset PIN',
                              onPressed: () => _showResetPinDialog(u),
                              icon: const Icon(Icons.pin_outlined, size: 19),
                            ),
                            if (!u.isPrimaryAdmin)
                              Switch(
                                value: u.isActive,
                                onChanged: (_) => c.toggleUserActive(u.id),
                              ),
                            if (!u.isPrimaryAdmin)
                              IconButton(
                                tooltip: 'Delete User',
                                onPressed: () => c.deleteCustomUser(u.id),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: MeridianColors.crimsonAlert,
                                  size: 19,
                                ),
                              ),
                          ],
                        ),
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
