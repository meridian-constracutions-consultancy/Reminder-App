import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/tender_item.dart';
import '../theme/meridian_theme.dart';
import 'blueprint_graphics.dart';

class TenderDetailView extends StatelessWidget {
  final TenderItem item;
  final VoidCallback onEdit;
  final VoidCallback onToggleComplete;
  final VoidCallback onDelete;
  final bool canEdit;
  final bool canDelete;
  final bool canMarkComplete;

  const TenderDetailView({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onToggleComplete,
    required this.onDelete,
    this.canEdit = true,
    this.canDelete = true,
    this.canMarkComplete = false,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final daysLeft = item.daysRemainingFrom(now);
    final startDt = item.notificationStartDateTime;

    return Container(
      decoration: BoxDecoration(
        color: MeridianColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MeridianColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: MeridianColors.navyDeep.withOpacity(0.05),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DeadlineGauge(
                  daysRemaining: daysLeft,
                  isCompleted: item.isCompleted,
                  size: 64,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          _Badge(
                            text: item.displayCategoryLabel,
                            color: MeridianColors.cyanBlueprint,
                          ),
                          if (item.category.isAnnualAutoRollover)
                            const _Badge(
                              text: 'Auto-renews yearly',
                              color: MeridianColors.emeraldOk,
                            ),
                          if (item.category.isTender &&
                              item.referenceNo.trim().isNotEmpty)
                            _Badge(
                              text: 'Tender ID: ${item.referenceNo}',
                              color: MeridianColors.brass,
                            ),
                          if (item.visibleToUserIds.isNotEmpty)
                            _Badge(
                              text:
                                  'Shared with ${item.visibleToUserIds.length} profile${item.visibleToUserIds.length == 1 ? '' : 's'}',
                              color: MeridianColors.navyDeep,
                            ),
                          if (item.createdByName.trim().isNotEmpty)
                            _Badge(
                              text: 'By ${item.createdByName}',
                              color: MeridianColors.inkSecondary,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (canEdit)
                  ElevatedButton.icon(
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit Reminder'),
                  ),
                if (canMarkComplete)
                  OutlinedButton.icon(
                    onPressed: onToggleComplete,
                    icon: Icon(
                      item.isCompleted
                          ? Icons.replay_rounded
                          : Icons.check_circle_outline_rounded,
                      size: 17,
                      color: MeridianColors.emeraldOk,
                    ),
                    label: Text(
                      item.isCompleted ? 'Reopen Reminder' : 'Mark Completed',
                    ),
                  ),
                if (canDelete)
                  OutlinedButton.icon(
                    onPressed: onDelete,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: MeridianColors.crimsonAlert.withOpacity(0.5),
                      ),
                      foregroundColor: MeridianColors.crimsonAlert,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Delete'),
                  ),
              ],
            ),
            if (!canEdit || !canDelete)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  !canEdit
                      ? 'Read-only view: You can view shared reminder details, while only the creator or Admin can edit and only Admin can mark complete.'
                      : 'You can only delete reminders you created; only Boss (Admin) can delete other users\' reminders or mark complete.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: MeridianColors.inkMuted,
                  ),
                ),
              ),
            const SizedBox(height: 18),
            const Divider(color: MeridianColors.borderSubtle),
            const SizedBox(height: 14),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _InfoTile(
                  icon: Icons.event_available_rounded,
                  label: 'ACTUAL DATE & TIME',
                  value: DateFormat('EEE, dd MMM yyyy • hh:mm a')
                      .format(item.dueDateTime),
                ),
                _InfoTile(
                  icon: Icons.play_circle_outline_rounded,
                  label: 'NOTIFICATION START (${item.beforeWindowLabel.toUpperCase()})',
                  value: DateFormat('EEE, dd MMM yyyy • hh:mm a')
                      .format(startDt),
                ),
                _InfoTile(
                  icon: Icons.music_note_rounded,
                  label: 'NOTIFICATION TUNE',
                  value: item.tuneDisplayLabel,
                ),
                if (item.location.trim().isNotEmpty)
                  _InfoTile(
                    icon: Icons.location_on_outlined,
                    label: 'LOCATION',
                    value: item.location,
                  ),
                if (item.category.isTender &&
                    item.clientName.trim().isNotEmpty)
                  _InfoTile(
                    icon: Icons.apartment_rounded,
                    label: 'CLIENT NAME',
                    value: item.clientName,
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Icon(
                  Icons.notifications_active_rounded,
                  size: 17,
                  color: MeridianColors.brass,
                ),
                const SizedBox(width: 8),
                const Text(
                  'SCHEDULED NOTIFICATIONS',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.9,
                    color: MeridianColors.brass,
                  ),
                ),
                const Spacer(),
                Text(
                  '${item.reminders.length} time(s)',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: MeridianColors.inkSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (item.reminders.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: MeridianColors.panelTint,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: MeridianColors.borderSubtle),
                ),
                child: const Text(
                  'No scheduled notifications. Tap "Edit Reminder" to add alert times.',
                  style: TextStyle(color: MeridianColors.inkSecondary),
                ),
              )
            else
              ...List.generate(item.reminders.length, (i) {
                final rule = item.reminders[i];
                final fireAt = rule.scheduledDateTime(item.dueDateTime);
                final isPast = fireAt.isBefore(now);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: MeridianColors.panelTint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: rule.priority.color.withOpacity(0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: rule.priority.bgColor,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: Text(
                          '#${i + 1}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: rule.priority.color,
                          ),
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              DateFormat('EEE, dd MMM yyyy • hh:mm a')
                                  .format(fireAt),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isPast
                                    ? MeridianColors.inkMuted
                                    : MeridianColors.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Priority: ${rule.priority.label}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: rule.priority.color,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isPast
                              ? MeridianColors.paperSoft
                              : MeridianColors.emeraldBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isPast ? 'ELAPSED' : 'ARMED',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isPast
                                ? MeridianColors.inkMuted
                                : MeridianColors.emeraldOk,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 210, maxWidth: 320),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: MeridianColors.panelTint,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: MeridianColors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: MeridianColors.brass),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: MeridianColors.inkMuted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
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

class _Badge extends StatelessWidget {
  final String text;
  final Color color;
  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
