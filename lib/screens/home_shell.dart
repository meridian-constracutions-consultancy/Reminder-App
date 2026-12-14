import 'package:flutter/material.dart';

import '../models/tender_item.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';
import '../widgets/alert_popup_dialog.dart';
import '../widgets/blueprint_graphics.dart';
import '../widgets/create_profile_dialog.dart';
import '../widgets/force_credential_reset_dialog.dart';
import '../widgets/master_key_dialog.dart';
import '../widgets/privacy_policy_dialog.dart';
import '../widgets/security_users_dialog.dart';
import '../widgets/tender_form_sheet.dart';
import 'calendar_screen.dart';
import 'dashboard_screen.dart';
import 'employees_screen.dart';
import 'home_overview_screen.dart';
import 'profile_login_screen.dart';
import 'tenders_screen.dart';

class HomeShell extends StatefulWidget {
  final AppController controller;
  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tabIndex = 0;
  String? _shownAlertId;
  bool _showingForceReset = false;
  bool _showingMasterKey = false;
  String? _shownMasterKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onControllerChanged();
    });
    widget.controller.trayService.onNewTenderRequested = () {
      if (mounted) _openTenderForm();
    };
    widget.controller.trayService.onTestNotificationRequested = () {
      widget.controller.sendTestNotification();
    };
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.controller.checkInactivityOnResume();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      widget.controller.recordUserActivity(forcePersist: true);
    }
  }

  void _onControllerChanged() {
    final user = widget.controller.currentUser;
    final masterKey = widget.controller.pendingAdminMasterKey;
    if (user != null &&
        masterKey != null &&
        !_showingMasterKey &&
        _shownMasterKey != masterKey) {
      _showingMasterKey = true;
      _shownMasterKey = masterKey;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _showingMasterKey = false;
          return;
        }
        await MasterKeyDialog.show(context, masterKey: masterKey);
        widget.controller.clearPendingAdminMasterKey();
        _showingMasterKey = false;
      });
    }

    if (user != null && user.requiresCredentialReset && !_showingForceReset) {
      _showingForceReset = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) {
          _showingForceReset = false;
          return;
        }
        await ForceCredentialResetDialog.show(context, widget.controller);
        _showingForceReset = false;
      });
    }

    final alert = widget.controller.pendingPopupAlert;
    if (alert != null &&
        _shownAlertId !=
            '${alert.tenderId}_${alert.triggeredAt.toIso8601String()}') {
      _shownAlertId =
          '${alert.tenderId}_${alert.triggeredAt.toIso8601String()}';
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog<void>(
          context: context,
          builder: (_) => AlertPopupDialog(
            event: alert,
            onViewTender: () {
              Navigator.of(context).pop();
              widget.controller.clearPendingPopupAlert();
              widget.controller.selectTender(alert.tenderId);
              setState(() => _tabIndex = 3);
            },
            onSnoozeOneHour: () {
              Navigator.of(context).pop();
              widget.controller.clearPendingPopupAlert();
              widget.controller.snoozeAlert(
                tenderId: alert.tenderId,
                delay: const Duration(hours: 1),
              );
            },
            onSnoozeTomorrow: () {
              Navigator.of(context).pop();
              widget.controller.clearPendingPopupAlert();
              widget.controller.snoozeAlert(
                tenderId: alert.tenderId,
                delay: const Duration(days: 1),
                tomorrowMorning: true,
              );
            },
            onDismiss: () {
              Navigator.of(context).pop();
              widget.controller.clearPendingPopupAlert();
            },
          ),
        );
      });
    }
  }

  Future<void> _openTenderForm([TenderItem? existing]) async {
    final cfg = widget.controller.syncConfig;
    final saved = await TenderFormSheet.show(
      context,
      existing: existing,
      defaultNotifyHour: cfg.defaultNotifyHour,
      defaultNotifyMinute: cfg.defaultNotifyMinute,
      onPreviewTune: widget.controller.previewTune,
    );
    if (saved != null) {
      await widget.controller.saveTender(saved);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              existing == null
                  ? 'Saved "${saved.title}" with ${saved.reminders.length} scheduled alert(s).'
                  : 'Updated "${saved.title}".',
            ),
          ),
        );
      }
    }
  }

  void _openTenderInRegistry(TenderItem item) {
    widget.controller.selectTender(item.id);
    setState(() => _tabIndex = 3);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        if (c.isLoading) {
          return const Scaffold(
            backgroundColor: MeridianColors.paperCanvas,
            body: Center(
              child: CircularProgressIndicator(color: MeridianColors.navyDeep),
            ),
          );
        }

        if (!c.isAuthenticated) {
          return ProfileLoginScreen(controller: c);
        }

        final pages = [
          HomeOverviewScreen(
            key: const ValueKey('home'),
            controller: c,
            onAddTender: () => _openTenderForm(),
          ),
          EmployeesScreen(
            key: const ValueKey('employees'),
            controller: c,
            onCreateProfile: c.canManageUsers
                ? () => CreateProfileDialog.show(context, c)
                : null,
          ),
          DashboardScreen(
            key: const ValueKey('dashboard'),
            controller: c,
            onAddTender: () => _openTenderForm(),
            onOpenTender: _openTenderInRegistry,
            onViewAllTenders: () => setState(() => _tabIndex = 3),
          ),
          TendersScreen(
            key: const ValueKey('all_list'),
            controller: c,
            onAddTender: () => _openTenderForm(),
            onEditTender: _openTenderForm,
          ),
          CalendarScreen(
            key: const ValueKey('calendar'),
            controller: c,
            onOpenTender: _openTenderInRegistry,
          ),
        ];

        final screenWidth = MediaQuery.sizeOf(context).width;
        final topInset = MediaQuery.paddingOf(context).top;
        final isWide = !MeridianBreakpoints.isMobile(screenWidth);
        final isExtendedRail = screenWidth >= 1080;

        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (_) => c.recordUserActivity(),
          onPointerSignal: (_) => c.recordUserActivity(),
          child: Scaffold(
          backgroundColor: MeridianColors.paperCanvas,
          appBar: PreferredSize(
            preferredSize: Size.fromHeight(68 + topInset),
            child: Container(
              decoration: BoxDecoration(
                color: MeridianColors.frostedWhite,
                border: const Border(
                  bottom: BorderSide(color: MeridianColors.borderSubtle),
                ),
                boxShadow: [
                  BoxShadow(
                    color: MeridianColors.navyDeep.withOpacity(0.03),
                    blurRadius: 12,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: SafeArea(
                bottom: false,
                child: SizedBox(
                  height: 68,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: isWide ? 22 : 14,
                    ),
                    child: Row(
                      children: [
                        const MeridianLogoMark(size: 38),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Meridian Constructions',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: MeridianColors.inkPrimary,
                                  letterSpacing: -0.25,
                                ),
                              ),
                              Text(
                                'MERIDIAN CONSTRUCTIONS REMINDER APP',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.0,
                                  color: MeridianColors.brass,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Privacy Policy',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => PrivacyPolicyDialog.show(context),
                          icon: const Icon(
                            Icons.policy_outlined,
                            color: MeridianColors.inkSecondary,
                          ),
                        ),
                        const SizedBox(width: 4),
                        InkWell(
                          onTap: () => SecurityUsersDialog.show(context, c),
                          borderRadius: BorderRadius.circular(22),
                          child: Container(
                            constraints: BoxConstraints(
                              maxWidth: isWide ? 280 : 108,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: MeridianColors.panelTint,
                              borderRadius: BorderRadius.circular(22),
                              border:
                                  Border.all(color: MeridianColors.borderSubtle),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  c.currentRole.icon,
                                  size: 16,
                                  color: c.currentRole.color,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    isWide
                                        ? '${c.currentUser!.name} • ${c.currentRole.label}'
                                        : c.currentUser!.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: MeridianColors.inkPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.verified_user_rounded,
                                  size: 14,
                                  color: MeridianColors.emeraldOk,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Sign Out',
                          onPressed: c.lockSession,
                          icon: const Icon(
                            Icons.logout_rounded,
                            color: MeridianColors.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          body: BlueprintBackdrop(
            child: Row(
              children: [
                if (isWide)
                  SafeArea(
                    top: false,
                    right: false,
                    child: NavigationRail(
                      backgroundColor: MeridianColors.frostedWhite,
                      selectedIndex: _tabIndex,
                      onDestinationSelected: (i) =>
                          setState(() => _tabIndex = i),
                      extended: isExtendedRail,
                      minExtendedWidth:
                          MeridianBreakpoints.isTvOrUltrawide(screenWidth)
                              ? 260
                              : 224,
                      indicatorColor: MeridianColors.brassSoftBg,
                      selectedIconTheme: const IconThemeData(
                        color: MeridianColors.navyDeep,
                      ),
                      unselectedIconTheme: const IconThemeData(
                        color: MeridianColors.inkMuted,
                      ),
                      selectedLabelTextStyle: const TextStyle(
                        color: MeridianColors.navyDeep,
                        fontWeight: FontWeight.w800,
                      ),
                      unselectedLabelTextStyle: const TextStyle(
                        color: MeridianColors.inkSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                      leading: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 10,
                        ),
                        child: FloatingActionButton.extended(
                          heroTag: 'rail_fab',
                          elevation: 1,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          backgroundColor: MeridianColors.navyDeep,
                          foregroundColor: Colors.white,
                          onPressed: () => _openTenderForm(),
                          icon: const Icon(Icons.add_rounded),
                          label: isExtendedRail
                              ? const Text(
                                  'ADD NEW REMINDER',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                )
                              : const SizedBox.shrink(),
                          isExtended: isExtendedRail,
                        ),
                      ),
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(Icons.home_rounded),
                          label: Text('Home'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.badge_outlined),
                          selectedIcon: Icon(Icons.badge_rounded),
                          label: Text('Employee'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(Icons.dashboard_rounded),
                          label: Text('Dashboard'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.list_alt_outlined),
                          selectedIcon: Icon(Icons.list_alt_rounded),
                          label: Text('Reminder ALL list'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.calendar_month_outlined),
                          selectedIcon: Icon(Icons.calendar_month_rounded),
                          label: Text('Calendar'),
                        ),
                      ],
                      trailing: Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 16),
                            child: isExtendedRail
                                ? OutlinedButton.icon(
                                    onPressed: () =>
                                        PrivacyPolicyDialog.show(context),
                                    icon: const Icon(
                                      Icons.policy_outlined,
                                      size: 17,
                                    ),
                                    label: const Text('Privacy Policy'),
                                  )
                                : IconButton(
                                    tooltip: 'Privacy Policy',
                                    onPressed: () =>
                                        PrivacyPolicyDialog.show(context),
                                    icon: const Icon(
                                      Icons.policy_outlined,
                                      color: MeridianColors.inkSecondary,
                                    ),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (isWide)
                  const VerticalDivider(
                    width: 1,
                    color: MeridianColors.borderSubtle,
                  ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) => FadeTransition(
                      opacity: anim,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.015, 0),
                          end: Offset.zero,
                        ).animate(anim),
                        child: child,
                      ),
                    ),
                    child: pages[_tabIndex],
                  ),
                ),
              ],
            ),
          ),
          floatingActionButton: (isWide || _tabIndex == 3)
              ? null
              : FloatingActionButton(
                  backgroundColor: MeridianColors.navyDeep,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  onPressed: () => _openTenderForm(),
                  child: const Icon(Icons.add_rounded, size: 28),
                ),
          bottomNavigationBar: isWide
              ? null
              : Container(
                  decoration: const BoxDecoration(
                    color: MeridianColors.frostedWhite,
                    border: Border(
                      top: BorderSide(color: MeridianColors.borderSubtle),
                    ),
                  ),
                  child: SafeArea(
                    top: false,
                    child: NavigationBar(
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      indicatorColor: MeridianColors.brassSoftBg,
                      selectedIndex: _tabIndex,
                      onDestinationSelected: (i) =>
                          setState(() => _tabIndex = i),
                      destinations: const [
                        NavigationDestination(
                          icon: Icon(Icons.home_outlined),
                          selectedIcon: Icon(
                            Icons.home_rounded,
                            color: MeridianColors.navyDeep,
                          ),
                          label: 'Home',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.badge_outlined),
                          selectedIcon: Icon(
                            Icons.badge_rounded,
                            color: MeridianColors.navyDeep,
                          ),
                          label: 'Employee',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.dashboard_outlined),
                          selectedIcon: Icon(
                            Icons.dashboard_rounded,
                            color: MeridianColors.navyDeep,
                          ),
                          label: 'Dashboard',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.list_alt_outlined),
                          selectedIcon: Icon(
                            Icons.list_alt_rounded,
                            color: MeridianColors.navyDeep,
                          ),
                          label: 'Reminder ALL list',
                        ),
                        NavigationDestination(
                          icon: Icon(Icons.calendar_month_outlined),
                          selectedIcon: Icon(
                            Icons.calendar_month_rounded,
                            color: MeridianColors.navyDeep,
                          ),
                          label: 'Calendar',
                        ),
                      ],
                    ),
                  ),
                ),
          ),
        );
      },
    );
  }
}
