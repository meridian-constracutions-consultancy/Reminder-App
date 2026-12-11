import 'package:flutter/material.dart';

import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/employee_directory_panel.dart';

/// Dedicated Employee management section shown directly below Home in the
/// navigation sidebar: lists employee names, details, and profile deletion.
class EmployeesScreen extends StatelessWidget {
  final AppController controller;
  final VoidCallback? onCreateProfile;

  const EmployeesScreen({
    super.key,
    required this.controller,
    this.onCreateProfile,
  });

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        AnimatedReveal(
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [MeridianColors.cardWhite, MeridianColors.panelTint],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: MeridianColors.brassBorder),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 560;
                final headerText = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'MERIDIAN CONSTRUCTIONS • TEAM DIRECTORY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.05,
                        color: MeridianColors.brass,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Employee Profiles',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'View registered Manager & Normal User employee details or remove profiles.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                );

                final addBtn =
                    (controller.canManageUsers && onCreateProfile != null)
                        ? ElevatedButton.icon(
                            onPressed: onCreateProfile,
                            icon: const Icon(
                              Icons.person_add_alt_1_rounded,
                              size: 18,
                            ),
                            label: const Text('Create Profile'),
                          )
                        : null;

                if (narrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      headerText,
                      if (addBtn != null) ...[
                        const SizedBox(height: 14),
                        addBtn,
                      ],
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: headerText),
                    if (addBtn != null) ...[
                      const SizedBox(width: 14),
                      addBtn,
                    ],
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
            onCreateProfile: onCreateProfile,
          ),
        ),
      ],
    );
  }
}
