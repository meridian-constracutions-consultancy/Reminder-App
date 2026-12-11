import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/employee_directory_panel.dart';

class HomeOverviewScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback onAddTender;

  const HomeOverviewScreen({
    super.key,
    required this.controller,
    required this.onAddTender,
  });

  @override
  Widget build(BuildContext context) {
    final tomorrowCount = controller.dueTomorrowItems.length;
    final todayCount = controller.dueTodayItems.length;

    final summaryText = (tomorrowCount + todayCount) > 0
        ? '$todayCount due today • $tomorrowCount due tomorrow. Scheduled pop-up reminders are armed.'
        : 'All corporate, civil consultancy, tax, license, and tender reminders are ready.';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AnimatedReveal(
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [
                  MeridianColors.cardWhite,
                  MeridianColors.panelTint,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MeridianColors.brassBorder),
              boxShadow: [
                BoxShadow(
                  color: MeridianColors.navyDeep.withOpacity(0.05),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 640;
                final titleCol = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MERIDIAN CONSTRUCTIONS • CORPORATE & CONSULTANCY DESK',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.05,
                        color: MeridianColors.brass,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat('EEEE, dd MMMM yyyy').format(DateTime.now()),
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      summaryText,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                );

                final actions = Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  alignment: narrow ? WrapAlignment.start : WrapAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      onPressed: onAddTender,
                      icon: const Icon(Icons.add_rounded, size: 19),
                      label: const Text('ADD NEW REMINDER'),
                    ),
                  ],
                );

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleCol,
                      const SizedBox(height: 16),
                      actions,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(flex: 5, child: titleCol),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 6,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: actions,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 18),
        AnimatedReveal(
          index: 1,
          child: EmployeeDirectoryPanel(
            controller: controller,
          ),
        ),
        if (controller.visibleItems.isEmpty) ...[
          const SizedBox(height: 18),
          DraftingEmptyState(
            title: 'Your Meridian Reminder Desk is Ready',
            subtitle:
                'Click ADD NEW REMINDER to schedule corporate, civil consultancy, tax, license, site visit, or tender notifications.',
            action: ElevatedButton.icon(
              onPressed: onAddTender,
              icon: const Icon(Icons.add_rounded),
              label: const Text('ADD NEW REMINDER'),
            ),
          ),
        ],
      ],
    );
  }
}
