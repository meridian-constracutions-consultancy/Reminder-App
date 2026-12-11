import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../services/notification_service.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';

/// Displays offline background alarm readiness, OS permission grants,
/// armed offline alarm counts, and Windows tray/startup background options.
class OfflineAlarmDialog extends StatefulWidget {
  final AppController controller;

  const OfflineAlarmDialog({super.key, required this.controller});

  static Future<void> show(BuildContext context, AppController controller) {
    return showDialog<void>(
      context: context,
      builder: (_) => OfflineAlarmDialog(controller: controller),
    );
  }

  @override
  State<OfflineAlarmDialog> createState() => _OfflineAlarmDialogState();
}

class _OfflineAlarmDialogState extends State<OfflineAlarmDialog> {
  OfflineAlarmStatus? _status;
  bool _autoStartEnabled = false;
  bool _busy = false;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final status = await widget.controller.getOfflineAlarmStatus();
    final autoStart = await widget.controller.isWindowsAutoStartEnabled();
    if (!mounted) return;
    setState(() {
      _status = status;
      _autoStartEnabled = autoStart;
    });
  }

  Future<void> _grantAndroidPermissions() async {
    setState(() {
      _busy = true;
      _feedback = null;
    });
    final nextStatus =
        await widget.controller.requestBackgroundAlarmPermissions();
    if (!mounted) return;
    setState(() {
      _status = nextStatus;
      _busy = false;
      _feedback = nextStatus.isFullyArmed
          ? 'Offline alarms armed! Reminders will ring like an alarm even when the app is closed.'
          : 'Please allow Notifications and Alarms & Reminders in system settings so alarms ring while closed.';
    });
  }

  Future<void> _toggleAutoStart(bool value) async {
    setState(() => _busy = true);
    final ok = await widget.controller.setWindowsAutoStartEnabled(value);
    final refreshed = await widget.controller.isWindowsAutoStartEnabled();
    if (!mounted) return;
    setState(() {
      _autoStartEnabled = refreshed;
      _busy = false;
      _feedback = ok
          ? (value
              ? 'Enabled silent background launch at Windows sign-in.'
              : 'Disabled Windows sign-in background launch.')
          : 'Could not update Windows Startup entry.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final isAndroid = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    final isWindows = !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
    final upcomingCount = widget.controller.upcomingNotifications.length;
    final armedCount = status?.pendingOfflineCount ?? upcomingCount;

    final armedBadgeColor = status == null
        ? MeridianColors.inkMuted
        : (status.isFullyArmed
            ? MeridianColors.emeraldOk
            : MeridianColors.amberTomorrow);

    return Dialog(
      backgroundColor: MeridianColors.cardWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: MeridianColors.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 16),
              decoration: const BoxDecoration(
                color: MeridianColors.panelTint,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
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
                      color: MeridianColors.brassSoftBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: MeridianColors.brassBorder),
                    ),
                    child: const Icon(
                      Icons.alarm_on_rounded,
                      color: MeridianColors.brass,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Offline Alarm & Background Setup',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Works 100% offline even when the app is closed',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: armedBadgeColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: armedBadgeColor.withOpacity(0.35),
                      ),
                    ),
                    child: Text(
                      status == null
                          ? 'Checking...'
                          : (status.isWeb
                              ? 'Web Browser Mode'
                              : (status.isFullyArmed
                                  ? 'Offline Alarms Armed'
                                  : 'Permission Needed')),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: armedBadgeColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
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
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: MeridianColors.paperCanvas,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: MeridianColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.offline_bolt_rounded,
                            color: MeridianColors.navyMid,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$armedCount offline alarm slot(s) armed',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'All reminder dates and tunes are saved locally on your device. No internet connection is required for alarms to ring.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'ANDROID APK BACKGROUND PERMISSIONS',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: MeridianColors.brass,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                    ),
                    const SizedBox(height: 8),
                    _PermissionRow(
                      icon: Icons.notifications_active_outlined,
                      title: 'Allow Offline Pop-up Notifications',
                      subtitle:
                          'Required so Android can show reminder alerts anytime.',
                      granted: status?.notificationsEnabled ?? false,
                    ),
                    _PermissionRow(
                      icon: Icons.alarm_rounded,
                      title: 'Exact Alarm Clock Scheduling (Doze Bypass)',
                      subtitle:
                          'Uses Android AlarmClock so reminders ring on time even if the app is closed or swiped away.',
                      granted: status?.exactAlarmsEnabled ?? false,
                    ),
                    _PermissionRow(
                      icon: Icons.phonelink_lock_rounded,
                      title: 'Lock-Screen Wake & Sound Bypass',
                      subtitle:
                          'Allows urgent alarms to wake the screen and play your selected tune.',
                      granted: !kIsWeb && isAndroid
                          ? (status?.isFullyArmed ?? false)
                          : (status?.notificationsEnabled ?? false),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: MeridianColors.amberBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: MeridianColors.amberTomorrow.withOpacity(0.35),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.battery_saver_rounded,
                            color: MeridianColors.amberTomorrow,
                            size: 19,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Tip for Xiaomi / Vivo / Oppo / Samsung phones: In Phone Settings -> Apps -> Meridian Constructions -> Battery, choose "Unrestricted" (or enable Autostart) so the system never blocks closed-app alarms.',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: MeridianColors.inkPrimary),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isAndroid) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _busy ? null : _grantAndroidPermissions,
                          icon: const Icon(Icons.verified_user_rounded),
                          label: const Text(
                            'Allow Background & Alarm Permissions',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text(
                      'WINDOWS PC BACKGROUND SERVICE',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: MeridianColors.brass,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.7,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: MeridianColors.paperCanvas,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: MeridianColors.borderSubtle),
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            value:
                                widget.controller.syncConfig.minimizeToTrayOnClose,
                            onChanged: isWindows && !_busy
                                ? (v) async {
                                    await widget.controller.updateSyncConfig(
                                      widget.controller.syncConfig.copyWith(
                                        minimizeToTrayOnClose: v,
                                      ),
                                    );
                                    if (mounted) setState(() {});
                                  }
                                : null,
                            title: const Text(
                              'Keep running in System Tray when closed',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: const Text(
                              'Closing the window hides to tray so offline alarms still ring.',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            value: _autoStartEnabled,
                            onChanged:
                                isWindows && !_busy ? _toggleAutoStart : null,
                            title: const Text(
                              'Start silently in background at PC login',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              isWindows
                                  ? 'Launches Meridian automatically in the tray when Windows boots.'
                                  : 'Available when running the Windows Desktop app.',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_feedback != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: MeridianColors.emeraldBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _feedback!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: MeridianColors.inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: MeridianColors.borderSubtle),
                ),
              ),
              child: Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.controller.sendTestNotification,
                    icon: const Icon(Icons.notifications_active_outlined, size: 17),
                    label: const Text('Test Alarm Pop-up'),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;

  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor =
        granted ? MeridianColors.emeraldOk : MeridianColors.amberTomorrow;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: MeridianColors.paperCanvas,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: MeridianColors.borderSubtle),
        ),
        child: Row(
          children: [
            Icon(icon, color: MeridianColors.navyMid, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: MeridianColors.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              granted
                  ? Icons.check_circle_rounded
                  : Icons.pending_actions_rounded,
              color: badgeColor,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
