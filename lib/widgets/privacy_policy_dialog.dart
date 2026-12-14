import 'package:flutter/material.dart';

import '../theme/meridian_theme.dart';
import 'blueprint_graphics.dart';

class PrivacyPolicyDialog extends StatefulWidget {
  const PrivacyPolicyDialog({super.key});

  static const String effectiveDate = 'December 14, 2026';
  static const String publicPolicyUrl =
      'https://reminder-app-m9rt.onrender.com/privacy-policy';

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const PrivacyPolicyDialog(),
    );
  }

  @override
  State<PrivacyPolicyDialog> createState() => _PrivacyPolicyDialogState();
}

class _PrivacyPolicyDialogState extends State<PrivacyPolicyDialog> {
  final ScrollController _scrollCtrl = ScrollController();

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final isCompact = screen.width < 600;
    final dialogWidth = isCompact ? screen.width - 24 : 720.0;
    final maxDialogHeight = (screen.height * 0.86).clamp(320.0, 780.0);

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isCompact ? 12 : 24,
        vertical: 20,
      ),
      backgroundColor: Colors.transparent,
      child: SizedBox(
        width: dialogWidth,
        height: maxDialogHeight,
        child: Container(
          decoration: BoxDecoration(
            color: MeridianColors.cardWhite,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: MeridianColors.borderAccent),
            boxShadow: [
              BoxShadow(
                color: MeridianColors.navyDeep.withOpacity(0.18),
                blurRadius: 34,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Column(
              children: [
                _buildHeader(context, isCompact),
                Expanded(
                  child: Scrollbar(
                    controller: _scrollCtrl,
                    thumbVisibility: true,
                    child: ListView(
                      controller: _scrollCtrl,
                      padding: EdgeInsets.fromLTRB(
                        isCompact ? 16 : 24,
                        18,
                        isCompact ? 16 : 24,
                        20,
                      ),
                      children: [
                        _buildComplianceBanner(),
                        const SizedBox(height: 16),
                        const _PolicySectionCard(
                          number: '01',
                          icon: Icons.folder_shared_outlined,
                          accentColor: MeridianColors.navyDeep,
                          title: 'Information & Data We Collect',
                          items: [
                            'Account Identity Data: Full Name, Username, Mail ID or Mobile Number, and Assigned Role (Admin, Manager Profile, or Normal User) strictly for authenticated workspace access.',
                            'Reminder & Consultancy Records: Reminder Title, Optional Tender ID and Client Name (when Tender category is selected), Location/Site, Category or Custom Category label, Scheduled Due Dates, Notification Intervals, and Audio Tune preference.',
                            'Access Activity Logs: Sign-in timestamps and session lock activity stored strictly for workspace safety and authorized record verification.',
                          ],
                        ),
                        const SizedBox(height: 12),
                        const _PolicySectionCard(
                          number: '02',
                          icon: Icons.enhanced_encryption_outlined,
                          accentColor: MeridianColors.emeraldOk,
                          title: 'Confidentiality & Privacy Protection',
                          items: [
                            'Private Passwords, PINs & Recovery Keys: User passwords, PIN locks, and recovery keys remain strictly private and are never shown in plaintext inside Employee directories or public screens.',
                            'Protected Storage: Account credentials and workspace data are protected at rest and protected against unauthorized access.',
                            'Zero Tracking or Data Sale: We collect zero advertising identifiers, zero behavioral tracking cookies, zero background GPS location, and we never sell or share your data with third parties.',
                          ],
                        ),
                        const SizedBox(height: 12),
                        const _PolicySectionCard(
                          number: '03',
                          icon: Icons.cloud_done_outlined,
                          accentColor: MeridianColors.cyanBlueprint,
                          title: 'Data Storage & Encrypted Sync',
                          items: [
                            'Local Device Storage: Reminder schedules and profile settings are saved on your Android, Windows, or Browser device so offline alarms and alerts work reliably without internet.',
                            'Encrypted Transfer: Multi-device workspace sync transfers records securely over encrypted HTTPS connections for Meridian Constructions.',
                          ],
                        ),
                        const SizedBox(height: 12),
                        const _PolicySectionCard(
                          number: '04',
                          icon: Icons.phonelink_lock_outlined,
                          accentColor: MeridianColors.brass,
                          title: 'Platform Permissions & Purpose (APK, EXE & Web)',
                          items: [
                            'Notifications, Alarms & Startup Permissions (Android / Windows): Used strictly to deliver scheduled pop-up reminders and offline alarms on time.',
                            'Network Access: Used exclusively to synchronize reminders and team profiles across Android APK, Windows Desktop EXE, and Web.',
                            'Optional File Selection: Accessed only when you manually select a custom notification sound.',
                          ],
                        ),
                        const SizedBox(height: 12),
                        const _PolicySectionCard(
                          number: '05',
                          icon: Icons.gavel_rounded,
                          accentColor: MeridianColors.tealIntermediate,
                          title: 'Retention, Deletion & Legal Compliance',
                          items: [
                            'Automated Retention: Completed standard reminders automatically clear after their due date, while recurring tax and license reminders roll forward annually.',
                            'User & Admin Rights: Authorized Admins and profile holders may update or delete reminders, remove employee profiles, or terminate the complete workspace database anytime.',
                            'Regulatory Compliance: Maintained in accordance with applicable data privacy laws including India\'s Digital Personal Data Protection Act, 2023 (DPDP Act).',
                          ],
                        ),
                        const SizedBox(height: 12),
                        const _PolicySectionCard(
                          number: '06',
                          icon: Icons.description_outlined,
                          accentColor: MeridianColors.navyMid,
                          title: 'Terms & Conditions of Use',
                          items: [
                            'Authorized Corporate Use: Intended for business, tender, civil consultancy, and personal reminder scheduling within Meridian Constructions.',
                            'Credential Responsibility: Each user is responsible for safeguarding their own password, PIN, recovery credentials, and keeping notification permissions enabled on their device.',
                            'Workspace Governance: Administrators manage team access, issue temporary employee credential resets, and hold exclusive password-verified authority to terminate the complete database.',
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isCompact ? 16 : 24,
                    vertical: 14,
                  ),
                  decoration: const BoxDecoration(
                    color: MeridianColors.panelTint,
                    border: Border(
                      top: BorderSide(color: MeridianColors.borderSubtle),
                    ),
                  ),
                  child: isCompact
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Text(
                              'Applies to Android APK, Windows EXE & Web Portal',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: MeridianColors.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(
                                Icons.verified_user_rounded,
                                size: 18,
                              ),
                              label: const Text('Acknowledge & Close'),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Applies to Android APK, Windows Desktop EXE & Web Portal',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: MeridianColors.inkSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            ElevatedButton.icon(
                              onPressed: () => Navigator.of(context).pop(),
                              icon: const Icon(
                                Icons.verified_user_rounded,
                                size: 18,
                              ),
                              label: const Text('Acknowledge & Close'),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isCompact) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        isCompact ? 16 : 24,
        18,
        isCompact ? 12 : 18,
        16,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [MeridianColors.navyDeep, MeridianColors.navyMid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Row(
        children: [
          const MeridianLogoMark(size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'MERIDIAN CONSTRUCTIONS · PRIVACY & TERMS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: MeridianColors.brassLight,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Privacy Policy & Terms',
                  style: TextStyle(
                    fontSize: isCompact ? 16 : 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildComplianceBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [MeridianColors.brassSoftBg, MeridianColors.panelTint],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: MeridianColors.brassBorder),
      ),
      child: const Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _LegalChip(
            icon: Icons.verified_rounded,
            label: 'Effective: ${PrivacyPolicyDialog.effectiveDate}',
            color: MeridianColors.navyDeep,
          ),
          _LegalChip(
            icon: Icons.business_rounded,
            label: 'Data Fiduciary: Meridian Constructions',
            color: MeridianColors.brass,
          ),
          _LegalChip(
            icon: Icons.security_rounded,
            label: 'Encrypted Data & Privacy Compliant',
            color: MeridianColors.emeraldOk,
          ),
        ],
      ),
    );
  }
}

class _LegalChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _LegalChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: MeridianColors.cardWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicySectionCard extends StatelessWidget {
  final String number;
  final IconData icon;
  final Color accentColor;
  final String title;
  final List<String> items;

  const _PolicySectionCard({
    required this.number,
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: MeridianColors.paperCanvas.withOpacity(0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: MeridianColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: accentColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '$number. $title',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: MeridianColors.inkPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...items.map(
            (text) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      text,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: MeridianColors.inkSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
