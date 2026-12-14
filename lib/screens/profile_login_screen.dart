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
  final _contactCtrl = TextEditingController();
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
    _contactCtrl.dispose();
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
      contact: _contactCtrl.text,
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
                                  'Privacy Policy & Legal Verification — View data protection & PBKDF2 security notice',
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
          controller: _contactCtrl,
          decoration: const InputDecoration(
            labelText: 'Enter Mail ID / Mobile Number *',
            hintText: 'Enter valid mail ID or mobile number',
            prefixIcon: Icon(Icons.contact_mail_outlined),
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

  Widget _buildLoginFields() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
      ],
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
