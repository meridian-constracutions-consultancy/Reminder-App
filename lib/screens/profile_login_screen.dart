import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/privacy_policy_dialog.dart';

class ProfileLoginScreen extends StatefulWidget {
  final AppController controller;
  const ProfileLoginScreen({super.key, required this.controller});

  @override
  State<ProfileLoginScreen> createState() => _ProfileLoginScreenState();
}

class _ProfileLoginScreenState extends State<ProfileLoginScreen> {
  // First-time Admin registration controllers
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _regPasswordCtrl = TextEditingController();
  final _confirmPasswordCtrl = TextEditingController();
  final _regPinCtrl = TextEditingController();

  // Sign-in controllers
  final _loginIdCtrl = TextEditingController();
  final _loginSecretCtrl = TextEditingController();

  bool _usePinLogin = true;
  bool _obscureSecret = true;
  bool _obscureRegPwd = true;
  bool _obscureRegPin = true;
  String? _errorMsg;
  bool _submitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _usernameCtrl.dispose();
    _mobileCtrl.dispose();
    _emailCtrl.dispose();
    _regPasswordCtrl.dispose();
    _confirmPasswordCtrl.dispose();
    _regPinCtrl.dispose();
    _loginIdCtrl.dispose();
    _loginSecretCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitAdminSetup() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorMsg = null;
    });
    final res = await widget.controller.registerInitialAdmin(
      name: _nameCtrl.text,
      username: _usernameCtrl.text,
      mobileNumber: _mobileCtrl.text,
      email: _emailCtrl.text,
      password: _regPasswordCtrl.text,
      confirmPassword: _confirmPasswordCtrl.text,
      pin: _regPinCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (!res.ok) _errorMsg = res.message;
    });
  }

  Future<void> _submitLogin() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _errorMsg = null;
    });
    final res = await widget.controller.authenticateWithId(
      identifier: _loginIdCtrl.text,
      secret: _loginSecretCtrl.text,
      usePin: _usePinLogin,
    );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (!res.ok) {
        _errorMsg = res.message;
      } else {
        _loginSecretCtrl.clear();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isSetup = widget.controller.needsAdminSetup;

    return Scaffold(
      backgroundColor: MeridianColors.paperCanvas,
      body: BlueprintBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: MeridianBreakpoints.screenPadding(
                MediaQuery.sizeOf(context).width,
              ),
              child: AnimatedReveal(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: isSetup ? 540 : 480),
                  child: SoftGlassCard(
                    padding: const EdgeInsets.all(28),
                    borderRadius: 24,
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          const MeridianLogoMark(size: 46),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Meridian Constructions',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall,
                                ),
                                Text(
                                  isSetup
                                      ? 'FIRST-TIME ADMIN PROFILE SETUP'
                                      : 'SECURE ACCESS LOGIN',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 1.0,
                                    color: MeridianColors.brass,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: MeridianColors.emeraldBg,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_user_rounded,
                                  size: 14,
                                  color: MeridianColors.emeraldOk,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Protected',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: MeridianColors.emeraldOk,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      if (isSetup)
                        _buildAdminSetupFields()
                      else
                        _buildLoginFields(),
                      const SizedBox(height: 16),
                      const Divider(
                        height: 1,
                        color: MeridianColors.borderSubtle,
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => PrivacyPolicyDialog.show(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: MeridianColors.panelTint.withOpacity(0.7),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: MeridianColors.borderSubtle,
                            ),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.policy_outlined,
                                size: 17,
                                color: MeridianColors.navyDeep,
                              ),
                              SizedBox(width: 9),
                              Expanded(
                                child: Text(
                                  'Privacy Policy & Terms and Conditions — View data usage & legal terms',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: MeridianColors.inkSecondary,
                                  ),
                                ),
                              ),
                              SizedBox(width: 6),
                              Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: MeridianColors.inkMuted,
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
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAdminSetupFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'No Admin profile is registered yet. Create your Admin profile to protect all reminders and user permissions.',
          style: TextStyle(
            fontSize: 12.5,
            color: MeridianColors.inkSecondary,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: _nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Enter Name *',
            hintText: 'Enter Name',
            prefixIcon: Icon(Icons.badge_outlined),
          ),
        ),
        const SizedBox(height: 11),
        TextField(
          controller: _usernameCtrl,
          decoration: const InputDecoration(
            labelText: 'Enter Username *',
            hintText: 'Enter Username',
            prefixIcon: Icon(Icons.alternate_email_rounded),
          ),
        ),
        const SizedBox(height: 11),
        TextField(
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
        const SizedBox(height: 11),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Mail ID (Optional)',
            hintText: 'Enter a valid mail id',
            prefixIcon: Icon(Icons.mail_outline_rounded),
          ),
        ),
        const SizedBox(height: 11),
        TextField(
          controller: _regPasswordCtrl,
          obscureText: _obscureRegPwd,
          decoration: InputDecoration(
            labelText: 'Password *',
            hintText: 'Enter valid password',
            prefixIcon: const Icon(Icons.password_rounded),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscureRegPwd = !_obscureRegPwd),
              icon: Icon(
                _obscureRegPwd
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Enter valid strong password',
          style: TextStyle(fontSize: 11, color: MeridianColors.inkMuted),
        ),
        const SizedBox(height: 11),
        TextField(
          controller: _confirmPasswordCtrl,
          obscureText: _obscureRegPwd,
          decoration: const InputDecoration(
            labelText: 'Confirm Password *',
            hintText: 'Re-enter Password',
            prefixIcon: Icon(Icons.check_circle_outline_rounded),
          ),
        ),
        const SizedBox(height: 11),
        TextField(
          controller: _regPinCtrl,
          obscureText: _obscureRegPin,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ],
          onSubmitted: (_) => _submitAdminSetup(),
          decoration: InputDecoration(
            labelText: 'PIN Lock (4 to 8 digits) *',
            hintText: 'Enter valid strong PIN',
            prefixIcon: const Icon(Icons.pin_outlined),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscureRegPin = !_obscureRegPin),
              icon: Icon(
                _obscureRegPin
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        if (_errorMsg != null) ...[
          const SizedBox(height: 12),
          _ErrorBanner(message: _errorMsg!),
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _submitting ? null : _submitAdminSetup,
          icon: const Icon(Icons.admin_panel_settings_rounded, size: 19),
          label: const Text('Create Admin Profile & Unlock'),
        ),
      ],
    );
  }

  Future<void> _openAdminRecovery() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AdminMasterKeyRecoveryDialog(
        controller: widget.controller,
      ),
    );
  }

  Widget _buildLoginFields() {
    final notice = widget.controller.authNotice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null && notice.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: MeridianColors.amberBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: MeridianColors.amberTomorrow.withOpacity(0.4),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 17,
                  color: MeridianColors.amberTomorrow,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    notice,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: MeridianColors.inkPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: _loginIdCtrl,
          decoration: const InputDecoration(
            labelText: 'Enter ID *',
            hintText: 'Enter Username, Mail ID, or Mobile Number',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text(
              'Unlock With:',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: MeridianColors.inkSecondary,
              ),
            ),
            ChoiceChip(
              selected: _usePinLogin,
              label: const Text('PIN Lock'),
              onSelected: (_) => setState(() {
                _usePinLogin = true;
                _loginSecretCtrl.clear();
                _errorMsg = null;
              }),
            ),
            ChoiceChip(
              selected: !_usePinLogin,
              label: const Text('Password'),
              onSelected: (_) => setState(() {
                _usePinLogin = false;
                _loginSecretCtrl.clear();
                _errorMsg = null;
              }),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _loginSecretCtrl,
          obscureText: _obscureSecret,
          keyboardType:
              _usePinLogin ? TextInputType.number : TextInputType.text,
          inputFormatters: _usePinLogin
              ? [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ]
              : null,
          onSubmitted: (_) => _submitLogin(),
          decoration: InputDecoration(
            labelText: _usePinLogin ? 'Enter PIN Lock *' : 'Enter Password *',
            hintText: _usePinLogin
                ? '4 to 8 digit PIN lock'
                : 'Enter your strong password',
            prefixIcon: Icon(
              _usePinLogin ? Icons.pin_outlined : Icons.lock_outline_rounded,
            ),
            suffixIcon: IconButton(
              onPressed: () =>
                  setState(() => _obscureSecret = !_obscureSecret),
              icon: Icon(
                _obscureSecret
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
        ),
        if (_errorMsg != null) ...[
          const SizedBox(height: 12),
          _ErrorBanner(message: _errorMsg!),
        ],
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _submitting ? null : _submitLogin,
          icon: const Icon(Icons.login_rounded, size: 19),
          label: const Text('Unlock Meridian Reminder'),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: _submitting ? null : _openAdminRecovery,
            icon: const Icon(Icons.vpn_key_outlined, size: 16),
            label: const Text('Forgot Password or PIN?'),
          ),
        ),
      ],
    );
  }
}

class _AdminMasterKeyRecoveryDialog extends StatefulWidget {
  final AppController controller;
  const _AdminMasterKeyRecoveryDialog({required this.controller});

  @override
  State<_AdminMasterKeyRecoveryDialog> createState() =>
      _AdminMasterKeyRecoveryDialogState();
}

class _AdminMasterKeyRecoveryDialogState
    extends State<_AdminMasterKeyRecoveryDialog> {
  final _idCtrl = TextEditingController();
  final _masterKeyCtrl = TextEditingController();
  final _newPwdCtrl = TextEditingController();
  final _confirmPwdCtrl = TextEditingController();
  final _newPinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();

  bool _keyVerified = false;
  bool _obscurePwd = true;
  bool _obscurePin = true;
  bool _working = false;
  String? _errorMsg;

  @override
  void dispose() {
    _idCtrl.dispose();
    _masterKeyCtrl.dispose();
    _newPwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    _newPinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyKey() async {
    if (_working) return;
    setState(() {
      _working = true;
      _errorMsg = null;
    });
    final res = await widget.controller.verifyAdminMasterKey(
      identifier: _idCtrl.text,
      masterKey: _masterKeyCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _working = false;
      if (res.ok) {
        _keyVerified = true;
      } else {
        _errorMsg = res.message;
      }
    });
  }

  Future<void> _submitReset() async {
    if (_working) return;
    setState(() {
      _working = true;
      _errorMsg = null;
    });
    final res = await widget.controller.resetAdminCredentialsWithMasterKey(
      identifier: _idCtrl.text,
      masterKey: _masterKeyCtrl.text,
      newPassword: _newPwdCtrl.text,
      confirmPassword: _confirmPwdCtrl.text,
      newPin: _newPinCtrl.text,
      confirmPin: _confirmPinCtrl.text,
    );
    if (!mounted) return;
    if (!res.ok) {
      setState(() {
        _working = false;
        _errorMsg = res.message;
      });
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const MeridianLogoMark(size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ADMIN MASTER KEY RECOVERY',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.0,
                              color: MeridianColors.brass,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _keyVerified
                                ? 'Create New Password & PIN'
                                : 'Forgot Password or PIN?',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed:
                          _working ? null : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  _keyVerified
                      ? 'Master Key verified. Enter your new Password and PIN Lock. Your old Master Key will be deleted and a new Master Key will be issued.'
                      : 'Only Admin profiles support Master Key recovery. If a Manager or Normal User forgot their password or PIN, ask your Admin to reset it in Employee Profiles.',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: MeridianColors.inkSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),
                if (!_keyVerified) ...[
                  TextField(
                    controller: _idCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Admin ID *',
                      hintText: 'Username, Mail ID, or Mobile Number',
                      prefixIcon: Icon(Icons.person_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _masterKeyCtrl,
                    onSubmitted: (_) => _verifyKey(),
                    decoration: const InputDecoration(
                      labelText: 'Enter Admin Master Key *',
                      hintText: 'MCR-XXXX-XXXX-XXXX-XXXX',
                      prefixIcon: Icon(Icons.vpn_key_rounded),
                    ),
                  ),
                ] else ...[
                  TextField(
                    controller: _newPwdCtrl,
                    obscureText: _obscurePwd,
                    decoration: InputDecoration(
                      labelText: 'New Password *',
                      hintText: 'Enter valid password',
                      prefixIcon: const Icon(Icons.password_rounded),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscurePwd = !_obscurePwd),
                        icon: Icon(
                          _obscurePwd
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmPwdCtrl,
                    obscureText: _obscurePwd,
                    decoration: const InputDecoration(
                      labelText: 'Confirm New Password *',
                      hintText: 'Re-enter new password',
                      prefixIcon: Icon(Icons.check_circle_outline_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _newPinCtrl,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    decoration: InputDecoration(
                      labelText: 'New PIN Lock (4 to 8 digits) *',
                      hintText: 'Enter valid strong PIN',
                      prefixIcon: const Icon(Icons.pin_outlined),
                      suffixIcon: IconButton(
                        onPressed: () =>
                            setState(() => _obscurePin = !_obscurePin),
                        icon: Icon(
                          _obscurePin
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmPinCtrl,
                    obscureText: _obscurePin,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(8),
                    ],
                    onSubmitted: (_) => _submitReset(),
                    decoration: const InputDecoration(
                      labelText: 'Confirm New PIN Lock *',
                      hintText: 'Re-enter new PIN lock',
                      prefixIcon: Icon(Icons.check_circle_outline_rounded),
                    ),
                  ),
                ],
                if (_errorMsg != null) ...[
                  const SizedBox(height: 12),
                  _ErrorBanner(message: _errorMsg!),
                ],
                const SizedBox(height: 18),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    TextButton(
                      onPressed:
                          _working ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton.icon(
                      onPressed: _working
                          ? null
                          : (_keyVerified ? _submitReset : _verifyKey),
                      icon: Icon(
                        _keyVerified
                            ? Icons.lock_reset_rounded
                            : Icons.verified_user_rounded,
                        size: 18,
                      ),
                      label: Text(
                        _keyVerified
                            ? 'Update & Generate New Key'
                            : 'Verify Master Key',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: MeridianColors.crimsonBg,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        message,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: MeridianColors.crimsonAlert,
        ),
      ),
    );
  }
}
