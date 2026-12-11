import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';

/// Displays active Meridian app security protections: PBKDF2-HMAC-SHA256
/// database hashing, persistent login rate limiting, idle auto-lock policy,
/// and recent security audit events.
class AppSecurityDialog extends StatelessWidget {
  final AppController controller;

  const AppSecurityDialog({super.key, required this.controller});

  static Future<void> show(BuildContext context, AppController controller) {
    return showDialog<void>(
      context: context,
      builder: (_) => AppSecurityDialog(controller: controller),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final logs = controller.securityAuditLogs;
        final attemptsLeft = 5 - controller.failedLoginAttempts;

        return Dialog(
          backgroundColor: MeridianColors.cardWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: MeridianColors.borderSubtle),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 680),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(22, 18, 16, 16),
                  decoration: const BoxDecoration(
                    color: MeridianColors.panelTint,
                    borderRadius:
                        BorderRadius.vertical(top: Radius.circular(20)),
                    border: Border(
                      bottom: BorderSide(color: MeridianColors.borderSubtle),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: MeridianColors.emeraldBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: MeridianColors.emeraldOk.withOpacity(0.35),
                          ),
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: MeridianColors.emeraldOk,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Application Security Center',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Database hashing, login rate limiting & session protection.',
                              style: Theme.of(context).textTheme.bodySmall,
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
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _SecurityFeatureCard(
                          icon: Icons.enhanced_encryption_rounded,
                          accent: MeridianColors.emeraldOk,
                          title: 'PBKDF2-HMAC-SHA256 Database Hashing',
                          badge: 'Active',
                          detail:
                              'Passwords & PIN locks are hashed with 10,000 PBKDF2-HMAC-SHA256 iterations and a unique 16-byte random salt per user. Plaintext secrets are never stored locally or in Turso.',
                        ),
                        const SizedBox(height: 10),
                        _SecurityFeatureCard(
                          icon: Icons.speed_rounded,
                          accent: MeridianColors.navyDeep,
                          title: 'Brute-Force Login Rate Limiting',
                          badge: controller.isLoginLockedOut
                              ? 'Locked Out'
                              : '$attemptsLeft/5 left',
                          detail:
                              'Persistent 5-attempt limit across app restarts and on the Render API (/api/auth/login & /api/*) with escalating lockouts (30s -> 2m -> 10m).',
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: MeridianColors.paperCanvas,
                            borderRadius: BorderRadius.circular(13),
                            border:
                                Border.all(color: MeridianColors.borderSubtle),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.timer_outlined,
                                color: MeridianColors.brass,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Idle Session Auto-Lock',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: MeridianColors.inkPrimary,
                                      ),
                                    ),
                                    Text(
                                      'Automatically signs out inactive sessions.',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              DropdownButton<int>(
                                value: controller.autoLockMinutes,
                                underline: const SizedBox.shrink(),
                                items: const [
                                  DropdownMenuItem(
                                    value: 5,
                                    child: Text('5 min'),
                                  ),
                                  DropdownMenuItem(
                                    value: 15,
                                    child: Text('15 min'),
                                  ),
                                  DropdownMenuItem(
                                    value: 30,
                                    child: Text('30 min'),
                                  ),
                                  DropdownMenuItem(
                                    value: 0,
                                    child: Text('Disabled'),
                                  ),
                                ],
                                onChanged: controller.canConfigureSecurity
                                    ? (val) {
                                        if (val != null) {
                                          controller.setAutoLockMinutes(val);
                                        }
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'RECENT SECURITY AUDIT LOG (${logs.length})',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: MeridianColors.brass,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.7,
                                  ),
                        ),
                        const SizedBox(height: 8),
                        if (logs.isEmpty)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: MeridianColors.paperCanvas,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: MeridianColors.borderSubtle,
                              ),
                            ),
                            child: Text(
                              'No security events recorded yet.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          )
                        else
                          Column(
                            children: logs.take(12).map((entry) {
                              final timeText = DateFormat('dd MMM, hh:mm a')
                                  .format(entry.timestamp);
                              final isAlert =
                                  entry.eventType.contains('FAIL') ||
                                      entry.eventType.contains('LOCKOUT') ||
                                      entry.eventType.contains('BLOCK');
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 7),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isAlert
                                        ? MeridianColors.crimsonBg
                                        : MeridianColors.paperCanvas,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(
                                      color: isAlert
                                          ? MeridianColors.crimsonAlert
                                              .withOpacity(0.35)
                                          : MeridianColors.borderSubtle,
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        isAlert
                                            ? Icons.gpp_maybe_rounded
                                            : Icons.verified_outlined,
                                        size: 16,
                                        color: isAlert
                                            ? MeridianColors.crimsonAlert
                                            : MeridianColors.emeraldOk,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${entry.eventType} • ${entry.actor}',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color:
                                                    MeridianColors.inkPrimary,
                                              ),
                                            ),
                                            Text(
                                              entry.detail,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodySmall,
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        timeText,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: MeridianColors.borderSubtle),
                    ),
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Done'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SecurityFeatureCard extends StatelessWidget {
  final IconData icon;
  final Color accent;
  final String title;
  final String badge;
  final String detail;

  const _SecurityFeatureCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.badge,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: MeridianColors.paperCanvas,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: MeridianColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: MeridianColors.inkPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: accent.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(detail, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
