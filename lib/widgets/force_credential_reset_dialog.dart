import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import 'blueprint_graphics.dart';

/// Mandatory security reset pop-up for Manager or Normal User accounts:
/// - If Admin reset only PIN: shows New PIN + Confirm New PIN.
/// - If Admin reset only Password: shows New Password + Confirm New Password.
/// - On initial employee login: shows both Password + Confirm and PIN + Confirm.
class ForceCredentialResetDialog extends StatefulWidget {
  final AppController controller;
  const ForceCredentialResetDialog({super.key, required this.controller});

  static Future<void> show(BuildContext context, AppController controller) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ForceCredentialResetDialog(controller: controller),
          ),
        ),
      ),
    );
  }

  @override
  State<ForceCredentialResetDialog> createState() =>
      _ForceCredentialResetDialogState();
}

class _ForceCredentialResetDialogState
    extends State<ForceCredentialResetDialog> {
  final _pwdCtrl = TextEditingController();
  final _confirmPwdCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _confirmPinCtrl = TextEditingController();

  bool _obscurePwd = true;
  bool _obscurePin = true;
  bool _saving = false;
  String? _errorMsg;

  @override
  void dispose() {
    _pwdCtrl.dispose();
    _confirmPwdCtrl.dispose();
    _pinCtrl.dispose();
    _confirmPinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _errorMsg = null;
    });
    final res = await widget.controller.completeFirstTimeCredentialSetup(
      newPassword: _pwdCtrl.text,
      confirmPassword: _confirmPwdCtrl.text,
      newPin: _pinCtrl.text,
      confirmPin: _confirmPinCtrl.text,
    );
    if (!mounted) return;
    if (!res.ok) {
      setState(() {
        _saving = false;
        _errorMsg = res.message;
      });
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(res.message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.currentUser;
    final needsPwd = user == null ||
        user.mustResetPassword ||
        (!user.mustResetPin && user.mustResetCredentials);
    final needsPin = user == null ||
        user.mustResetPin ||
        (!user.mustResetPassword && user.mustResetCredentials);

    final title = (needsPwd && needsPin)
        ? 'Create New Password & PIN'
        : (needsPin ? 'Create New PIN Lock' : 'Create New Password');
    final subtitle = (needsPwd && needsPin)
        ? 'Welcome ${user?.name ?? ''} (${user?.role.label ?? ''}). Set your own private strong Password and 4-8 digit PIN Lock.'
        : (needsPin
            ? 'Your PIN Lock was reset by Admin. Set a new private 4-8 digit PIN Lock so only you know it.'
            : 'Your Password was reset by Admin. Set a new private strong Password so only you know it.');

    return Padding(
      padding: const EdgeInsets.all(22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const MeridianLogoMark(size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PRIVATE CREDENTIAL SETUP',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.0,
                          color: MeridianColors.brass,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 12.5,
                color: MeridianColors.inkSecondary,
                height: 1.4,
              ),
            ),
            if (needsPwd) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _pwdCtrl,
                obscureText: _obscurePwd,
                decoration: InputDecoration(
                  labelText: 'Create New Password *',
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
              const SizedBox(height: 5),
              const Text(
                'Enter valid strong password',
                style: TextStyle(fontSize: 11, color: MeridianColors.inkMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPwdCtrl,
                obscureText: _obscurePwd,
                onSubmitted: needsPin ? null : (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Confirm New Password *',
                  hintText: 'Re-enter new password',
                  prefixIcon: Icon(Icons.check_circle_outline_rounded),
                ),
              ),
            ],
            if (needsPin) ...[
              const SizedBox(height: 14),
              TextField(
                controller: _pinCtrl,
                obscureText: _obscurePin,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ],
                decoration: InputDecoration(
                  labelText: 'Create New PIN Lock (4 to 8 digits) *',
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
              const SizedBox(height: 12),
              TextField(
                controller: _confirmPinCtrl,
                obscureText: _obscurePin,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(8),
                ],
                onSubmitted: (_) => _submit(),
                decoration: const InputDecoration(
                  labelText: 'Confirm New PIN Lock *',
                  hintText: 'Re-enter new PIN lock',
                  prefixIcon: Icon(Icons.check_circle_outline_rounded),
                ),
              ),
            ],
            if (_errorMsg != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: MeridianColors.crimsonBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  _errorMsg!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: MeridianColors.crimsonAlert,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(
                  onPressed: _saving
                      ? null
                      : () {
                          Navigator.of(context).pop();
                          widget.controller.lockSession();
                        },
                  child: const Text('Sign Out'),
                ),
                ElevatedButton.icon(
                  onPressed: _saving ? null : _submit,
                  icon: const Icon(Icons.verified_user_rounded, size: 18),
                  label: Text(
                    (needsPwd && needsPin)
                        ? 'Save New Password & PIN'
                        : (needsPin ? 'Save New PIN' : 'Save New Password'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
