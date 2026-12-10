import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/user_profile.dart';
import '../services/security_service.dart';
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
          constraints: const BoxConstraints(maxWidth: 740, maxHeight: 780),
          child: SecurityUsersDialog(controller: controller),
        ),
      ),
    );
  }

  @override
  State<SecurityUsersDialog> createState() => _SecurityUsersDialogState();
}

class _SecurityUsersDialogState extends State<SecurityUsersDialog>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  // Change PIN / Password controllers
  final _oldPinCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();
  final _oldPwdCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();

  // New Custom User controllers
  final _newUserNameCtrl = TextEditingController();
  final _newUserUsernameCtrl = TextEditingController();
  final _newUserContactCtrl = TextEditingController();
  final _newUserPwdCtrl = TextEditingController();
  final _newUserPinCtrl = TextEditingController();
  UserRole _newUserRole = UserRole.normalUser;

  // Link & API Security Tester
  final _urlCheckCtrl = TextEditingController(text: 'https://');
  UrlSecurityResult? _webCheckResult;
  UrlSecurityResult? _apiCheckResult;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: widget.controller.canManageUsers ? 3 : 2,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    _oldPinCtrl.dispose();
    _newPinCtrl.dispose();
    _oldPwdCtrl.dispose();
    _newPwdCtrl.dispose();
    _newUserNameCtrl.dispose();
    _newUserUsernameCtrl.dispose();
    _newUserContactCtrl.dispose();
    _newUserPwdCtrl.dispose();
    _newUserPinCtrl.dispose();
    _urlCheckCtrl.dispose();
    super.dispose();
  }

  void _runSecurityScan() {
    final url = _urlCheckCtrl.text;
    setState(() {
      _webCheckResult = SecurityService.validateWebsiteUrl(url);
      _apiCheckResult = SecurityService.validateApiEndpoint(url);
    });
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
        final user = c.currentUser;
        if (user == null) return const SizedBox.shrink();

        return Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 14, 0),
              decoration: const BoxDecoration(
                color: MeridianColors.cardWhite,
                border: Border(
                  bottom: BorderSide(color: MeridianColors.borderSubtle),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(user.role.icon, color: user.role.color, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Profile, Permissions & Security',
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
                        label: const Text('Switch / Lock'),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TabBar(
                    controller: _tabs,
                    labelColor: MeridianColors.navyDeep,
                    indicatorColor: MeridianColors.brass,
                    tabs: [
                      const Tab(text: 'My Profile & Permissions'),
                      const Tab(text: 'API & Link Security'),
                      if (c.canManageUsers)
                        const Tab(text: 'Custom Users (Admin)'),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: Container(
                color: MeridianColors.paperCanvas,
                child: TabBarView(
                  controller: _tabs,
                  children: [
                    _buildProfileTab(context, c, user),
                    _buildSecurityTab(context),
                    if (c.canManageUsers) _buildUsersTab(context, c),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildProfileTab(
    BuildContext context,
    AppController c,
    UserProfile user,
  ) {
    final perms = <({String label, bool allowed})>[
      (
        label: 'Create Reminders & Custom Tunes',
        allowed: user.role.canCreateReminder,
      ),
      (
        label: 'Edit Any Reminder (All Profiles)',
        allowed: user.role.canEditAnyReminder,
      ),
      (
        label: 'Edit Own Reminders Only',
        allowed: !user.role.canEditAnyReminder,
      ),
      (
        label: 'Delete Individual Reminders',
        allowed: user.role.canDeleteReminder,
      ),
      (
        label: 'Remove All Reminders at Once',
        allowed: user.role.canClearAllReminders,
      ),
      (
        label: 'Create & Manage Custom Users',
        allowed: user.role.canManageUsers,
      ),
      (
        label: 'Security & API Configuration',
        allowed: user.role.canConfigureSecurity,
      ),
    ];

    return ListView(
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
                'ROLE PERMISSIONS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: MeridianColors.brass,
                ),
              ),
              const SizedBox(height: 10),
              ...perms.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    children: [
                      Icon(
                        p.allowed
                            ? Icons.check_circle_rounded
                            : Icons.block_rounded,
                        size: 18,
                        color: p.allowed
                            ? MeridianColors.emeraldOk
                            : MeridianColors.inkMuted,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Text(
                          p.label,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: p.allowed
                                ? MeridianColors.inkPrimary
                                : MeridianColors.inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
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
                      decoration: const InputDecoration(labelText: 'Current PIN'),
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
                  messenger.showSnackBar(SnackBar(content: Text(res.message)));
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
                        labelText: 'New Password (e.g., Abc@123)',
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
                  messenger.showSnackBar(SnackBar(content: Text(res.message)));
                },
                icon: const Icon(Icons.key_rounded, size: 18),
                label: const Text('Update Password'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityTab(BuildContext context) {
    final protections = [
      (
        title: 'Strong Password & PIN Lock Policy',
        desc:
            'Passwords must start with a Capital letter + lowercase + special char + number (e.g., Abc@123). PINs must be 4-8 digits; weak/sequential PINs like 1234 or 12345678 are blocked.',
      ),
      (
        title: 'Salted SHA-256 Auth & 5-Attempt Lockout',
        desc:
            'All passwords and PIN locks are salted SHA-256 hashed with a 30s lockout after 5 failed login attempts.',
      ),
      (
        title: 'API Endpoint Security (HTTPS + SSRF Guard)',
        desc:
            'Rejects plaintext HTTP, private/loopback/cloud-metadata IPs, and URL query secrets.',
      ),
      (
        title: 'Website Link & Phishing Protection',
        desc:
            'Blocks javascript:, data:, file: schemes, embedded credentials, punycode spoofing, and raw IP links.',
      ),
      (
        title: 'Web CSP & Android Transport Hardening',
        desc:
            'Web CSP + nosniff headers enabled; Android allowBackup=false and usesCleartextTraffic=false.',
      ),
    ];

    return ListView(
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
                'WEBSITE LINK & API URL SECURITY SCANNER',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.9,
                  color: MeridianColors.brass,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _urlCheckCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Paste Website Link or API Endpoint',
                        hintText: 'https://eprocure.gov.in',
                        prefixIcon: Icon(Icons.link_rounded),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton.icon(
                    onPressed: _runSecurityScan,
                    icon: const Icon(Icons.security_rounded, size: 18),
                    label: const Text('Scan URL'),
                  ),
                ],
              ),
              if (_webCheckResult != null) ...[
                const SizedBox(height: 12),
                _ScanResultBanner(
                  title: 'Website Link Check',
                  result: _webCheckResult!,
                ),
                const SizedBox(height: 8),
                _ScanResultBanner(
                  title: 'API Endpoint Check',
                  result: _apiCheckResult!,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...protections.map(
          (p) => Container(
            margin: const EdgeInsets.only(bottom: 9),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: MeridianColors.cardWhite,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: MeridianColors.borderSubtle),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.verified_user_rounded,
                  size: 19,
                  color: MeridianColors.emeraldOk,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: MeridianColors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        p.desc,
                        style: const TextStyle(
                          fontSize: 12,
                          color: MeridianColors.inkSecondary,
                        ),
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
  }

  Widget _buildUsersTab(BuildContext context, AppController c) {
    return ListView(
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
                'ADD CUSTOM USER PROFILE (MANAGER / NORMAL USER / ADMIN)',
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
                      controller: _newUserNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Enter Name *',
                        prefixIcon: Icon(Icons.person_add_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _newUserUsernameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Enter Username *',
                        prefixIcon: Icon(Icons.alternate_email_rounded),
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
                      controller: _newUserContactCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Mail ID / Mobile Number *',
                        prefixIcon: Icon(Icons.contact_mail_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<UserRole>(
                      value: _newUserRole,
                      isExpanded: true,
                      dropdownColor: MeridianColors.cardWhite,
                      decoration: const InputDecoration(
                        labelText: 'Role & Permissions',
                      ),
                      items: UserRole.values
                          .map(
                            (r) => DropdownMenuItem(
                              value: r,
                              child: Text(
                                r.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _newUserRole = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _newUserPwdCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Strong Password (e.g., Abc@123)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _newUserPinCtrl,
                      obscureText: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(8),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Strong PIN (4-8 digits)',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final res = await c.createCustomUser(
                    name: _newUserNameCtrl.text,
                    username: _newUserUsernameCtrl.text,
                    contact: _newUserContactCtrl.text,
                    role: _newUserRole,
                    password: _newUserPwdCtrl.text,
                    pin: _newUserPinCtrl.text,
                  );
                  if (res.ok) {
                    _newUserNameCtrl.clear();
                    _newUserUsernameCtrl.clear();
                    _newUserContactCtrl.clear();
                    _newUserPwdCtrl.clear();
                    _newUserPinCtrl.clear();
                  }
                  messenger.showSnackBar(SnackBar(content: Text(res.message)));
                },
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Create User Profile'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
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
              border: Border.all(color: MeridianColors.borderSubtle),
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
                        '${u.name} (${u.role.label})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: MeridianColors.inkPrimary,
                        ),
                      ),
                      Text(
                        '@${u.username} • ${u.contact} • ${u.isActive ? 'Active' : 'Disabled'}',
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
    );
  }
}

class _ScanResultBanner extends StatelessWidget {
  final String title;
  final UrlSecurityResult result;

  const _ScanResultBanner({required this.title, required this.result});

  @override
  Widget build(BuildContext context) {
    final color =
        result.isSafe ? MeridianColors.emeraldOk : MeridianColors.crimsonAlert;
    final bg =
        result.isSafe ? MeridianColors.emeraldBg : MeridianColors.crimsonBg;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            result.isSafe ? Icons.check_circle_rounded : Icons.gpp_bad_rounded,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$title: ${result.statusLabel}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  result.reason,
                  style: const TextStyle(
                    fontSize: 12,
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
