import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/tender_item.dart';
import '../theme/meridian_theme.dart';
import 'blueprint_graphics.dart';

class TenderCard extends StatefulWidget {
  final TenderItem item;
  final bool selected;
  final bool canEdit;
  final VoidCallback onTap;
  final VoidCallback? onOpenAction;

  const TenderCard({
    super.key,
    required this.item,
    this.selected = false,
    this.canEdit = true,
    required this.onTap,
    this.onOpenAction,
  });

  @override
  State<TenderCard> createState() => _TenderCardState();
}

class _TenderCardState extends State<TenderCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final now = DateTime.now();
    final daysLeft = item.daysRemainingFrom(now);
    final nextRem = item.nextUpcomingReminder(now);
    final highestPriority = item.highestNotificationPriority;

    final Color statusColor;
    final String statusLabel;

    if (item.isCompleted) {
      statusColor = MeridianColors.emeraldOk;
      statusLabel = 'COMPLETED';
    } else if (item.isOverdueAt(now)) {
      statusColor = MeridianColors.crimsonAlert;
      statusLabel = 'OVERDUE';
    } else if (daysLeft == 0) {
      statusColor = MeridianColors.crimsonAlert;
      statusLabel = 'DUE TODAY';
    } else if (daysLeft == 1) {
      statusColor = MeridianColors.amberTomorrow;
      statusLabel = 'TOMORROW';
    } else if (daysLeft <= 3) {
      statusColor = MeridianColors.amberTomorrow;
      statusLabel = 'IN $daysLeft DAYS';
    } else {
      statusColor = MeridianColors.cyanBlueprint;
      statusLabel = 'IN $daysLeft DAYS';
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(0, _hovered ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: widget.selected
              ? MeridianColors.panelTint
              : MeridianColors.cardWhite,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: widget.selected
                ? MeridianColors.navyDeep
                : (_hovered
                    ? MeridianColors.brass
                    : MeridianColors.borderSubtle),
            width: widget.selected ? 1.6 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: MeridianColors.navyDeep.withOpacity(
                _hovered || widget.selected ? 0.09 : 0.04,
              ),
              blurRadius: _hovered || widget.selected ? 16 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.onTap,
            borderRadius: BorderRadius.circular(15),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DeadlineGauge(
                    daysRemaining: daysLeft,
                    isCompleted: item.isCompleted,
                    size: 52,
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 7,
                          runSpacing: 5,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: statusColor.withOpacity(0.35),
                                ),
                              ),
                              child: Text(
                                statusLabel,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: statusColor,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: highestPriority.bgColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                highestPriority.label,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: highestPriority.color,
                                ),
                              ),
                            ),
                            if (item.category.isTender &&
                                item.referenceNo.trim().isNotEmpty)
                              Text(
                                item.referenceNo,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: MeridianColors.brass,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                            color: item.isCompleted
                                ? MeridianColors.inkMuted
                                : MeridianColors.inkPrimary,
                            decoration: item.isCompleted
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _MetaTag(
                              icon: Icons.event_rounded,
                              label: DateFormat('dd MMM yyyy • hh:mm a')
                                  .format(item.dueDateTime),
                            ),
                            _MetaTag(
                              icon: item.category.icon,
                              label: item.displayCategoryLabel,
                            ),
                            if (item.category.isAnnualAutoRollover)
                              const _MetaTag(
                                icon: Icons.autorenew_rounded,
                                label: 'Auto-renews yearly',
                              ),
                            if (item.location.trim().isNotEmpty)
                              _MetaTag(
                                icon: Icons.location_on_outlined,
                                label: item.location,
                              ),
                            if (item.category.isTender &&
                                item.clientName.trim().isNotEmpty)
                              _MetaTag(
                                icon: Icons.apartment_rounded,
                                label: item.clientName,
                              ),
                            if (item.visibleToUserIds.isNotEmpty)
                              _MetaTag(
                                icon: Icons.group_outlined,
                                label:
                                    'Shared (${item.visibleToUserIds.length})',
                              ),
                          ],
                        ),
                        const SizedBox(height: 7),
                        Row(
                          children: [
                            const Icon(
                              Icons.notifications_active_outlined,
                              size: 14,
                              color: MeridianColors.brass,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                nextRem != null
                                    ? '${item.reminders.length} alert(s) • Next: ${DateFormat('dd MMM, hh:mm a').format(nextRem.fireAt)}'
                                    : '${item.reminders.length} alert(s) configured (${item.beforeWindowLabel})',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: MeridianColors.inkSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    decoration: BoxDecoration(
                      color: MeridianColors.panelTint,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: MeridianColors.borderSubtle,
                      ),
                    ),
                    child: IconButton(
                      tooltip: widget.canEdit
                          ? 'Open Reminder Info & Edit'
                          : 'View Reminder Info',
                      onPressed: widget.onOpenAction ?? widget.onTap,
                      icon: Icon(
                        widget.canEdit
                            ? Icons.edit_note_rounded
                            : Icons.info_outline_rounded,
                        color: MeridianColors.navyDeep,
                        size: 21,
                      ),
                    ),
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

class _MetaTag extends StatelessWidget {
  final IconData icon;
  final String label;

  const _MetaTag({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: MeridianColors.inkMuted),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              color: MeridianColors.inkSecondary,
            ),
          ),
        ),
      ],
    );
  }
}
