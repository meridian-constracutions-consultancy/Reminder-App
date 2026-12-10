import 'package:flutter/material.dart';
import '../services/notification_service.dart';
import '../theme/meridian_theme.dart';
import 'blueprint_graphics.dart';

class AlertPopupDialog extends StatelessWidget {
  final TriggeredAlertEvent event;
  final VoidCallback onViewTender;
  final VoidCallback onSnoozeOneHour;
  final VoidCallback onSnoozeTomorrow;
  final VoidCallback onDismiss;

  const AlertPopupDialog({
    super.key,
    required this.event,
    required this.onViewTender,
    required this.onSnoozeOneHour,
    required this.onSnoozeTomorrow,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isTest = event.tenderId == 'test-preview';
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                          'MERIDIAN REMINDER ALERT',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.0,
                            color: MeridianColors.brass,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isTest
                              ? 'Live Pop-up Preview'
                              : 'Scheduled Pop-up Notification',
                          style: const TextStyle(
                            fontSize: 12,
                            color: MeridianColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: MeridianColors.amberBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: MeridianColors.amberTomorrow,
                      size: 22,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: MeridianColors.panelTint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: MeridianColors.brassBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: MeridianColors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      event.body,
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: MeridianColors.inkSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                children: [
                  if (!isTest) ...[
                    OutlinedButton.icon(
                      onPressed: onSnoozeOneHour,
                      icon: const Icon(Icons.snooze_rounded, size: 16),
                      label: const Text('Snooze 1h'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onSnoozeTomorrow,
                      icon: const Icon(Icons.wb_twilight_rounded, size: 16),
                      label: const Text('Tomorrow'),
                    ),
                    ElevatedButton.icon(
                      onPressed: onViewTender,
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: const Text('Open Reminder'),
                    ),
                  ] else
                    ElevatedButton(
                      onPressed: onDismiss,
                      child: const Text('Looks Great'),
                    ),
                ],
              ),
              if (!isTest) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: onDismiss,
                    child: const Text('Dismiss'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
