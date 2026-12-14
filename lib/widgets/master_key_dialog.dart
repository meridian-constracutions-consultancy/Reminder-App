import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/meridian_theme.dart';
import 'blueprint_graphics.dart';

/// One-time pop-up displaying the Admin's private recovery Master Key.
/// Supports one-tap Copy, Close button, and keyboard Escape (`Esc`) dismissal.
class MasterKeyDialog extends StatefulWidget {
  final String masterKey;
  final bool isRotated;

  const MasterKeyDialog({
    super.key,
    required this.masterKey,
    this.isRotated = false,
  });

  static Future<void> show(
    BuildContext context, {
    required String masterKey,
    bool isRotated = false,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => MasterKeyDialog(
        masterKey: masterKey,
        isRotated: isRotated,
      ),
    );
  }

  @override
  State<MasterKeyDialog> createState() => _MasterKeyDialogState();
}

class _MasterKeyDialogState extends State<MasterKeyDialog> {
  bool _copied = false;

  Future<void> _copyKey() async {
    setState(() => _copied = true);
    try {
      await Clipboard.setData(ClipboardData(text: widget.masterKey));
    } catch (_) {
      // Clipboard platform channel may be stubbed in headless environments.
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Master Key copied to clipboard. Store it safely.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final compact = screenWidth < 520;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Focus(
        autofocus: true,
        child: Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: compact ? 14 : 24,
            vertical: 24,
          ),
          backgroundColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Container(
              decoration: BoxDecoration(
                color: MeridianColors.cardWhite,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: MeridianColors.brassBorder, width: 1.3),
                boxShadow: [
                  BoxShadow(
                    color: MeridianColors.navyDeep.withOpacity(0.18),
                    blurRadius: 34,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              padding: EdgeInsets.all(compact ? 18 : 24),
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
                            Text(
                              widget.isRotated
                                  ? 'NEW ADMIN MASTER KEY'
                                  : 'ADMIN PRIVATE MASTER KEY',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.0,
                                color: MeridianColors.brass,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Save Your Recovery Key',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close (Esc)',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: MeridianColors.amberBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: MeridianColors.amberTomorrow.withOpacity(0.35),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.vpn_key_rounded,
                          size: 18,
                          color: MeridianColors.amberTomorrow,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Copy and store this private Master Key in a secure place. It is stored protected and will not be shown again. Only Admin can use it if Password or PIN is forgotten.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: MeridianColors.inkPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: MeridianColors.panelTint,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: MeridianColors.borderAccent),
                    ),
                    child: SelectableText(
                      widget.masterKey,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                        color: MeridianColors.navyDeep,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    alignment: WrapAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _copyKey,
                        icon: Icon(
                          _copied
                              ? Icons.check_circle_rounded
                              : Icons.copy_rounded,
                          size: 18,
                          color: _copied
                              ? MeridianColors.emeraldOk
                              : MeridianColors.navyDeep,
                        ),
                        label: Text(_copied ? 'Copied' : 'Copy Master Key'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Close'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
