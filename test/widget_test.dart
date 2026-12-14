import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:meridian_reminder/main.dart';
import 'package:meridian_reminder/models/reminder_rule.dart';
import 'package:meridian_reminder/models/sync_config.dart';
import 'package:meridian_reminder/models/tender_item.dart';
import 'package:meridian_reminder/models/user_profile.dart';
import 'package:meridian_reminder/services/cloud_sync_service.dart';
import 'package:meridian_reminder/services/security_service.dart';
import 'package:meridian_reminder/state/app_controller.dart';
import 'package:meridian_reminder/widgets/tender_card.dart';
import 'package:meridian_reminder/widgets/tender_form_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Multi-slot ReminderRule generation & priority', () {
    test('generates 10 slots over 7 days with escalating auto-priorities', () {
      final due = DateTime(2026, 12, 20, 17, 0);
      final slots = ReminderRule.generateSchedule(
        dueDateTime: due,
        window: const Duration(days: 7),
        count: 10,
      );

      expect(slots.length, 10);
      expect(slots.first.scheduledDateTime(due), DateTime(2026, 12, 13, 17, 0));
      expect(slots.last.scheduledDateTime(due), DateTime(2026, 12, 20, 16, 59));
      // Early slot is Intermediate, final slot (1 min before) is Extreme High
      expect(slots.first.priority, NotificationPriority.intermediate);
      expect(slots.last.priority, NotificationPriority.extremeHigh);
    });

    test('schedules 1 day before at custom clock time with Tomorrow copy', () {
      final due = DateTime(2026, 12, 20, 17, 0);
      const rule = ReminderRule(
        id: 'r1',
        amount: 1,
        unit: ReminderOffsetUnit.days,
        notifyHour: 8,
        notifyMinute: 30,
      );

      final fireAt = rule.scheduledDateTime(due);
      expect(fireAt, DateTime(2026, 12, 19, 8, 30));

      final copy = rule.buildAlertCopy(
        tenderTitle: 'NH-44 Highway Package',
        dueDateTime: due,
        referenceNo: 'MC/2026/09',
      );
      expect(copy.title, 'Tomorrow is the last date: NH-44 Highway Package');
      expect(copy.body, contains('Tender ID: MC/2026/09'));
    });
  });

  group('Category taxonomy & lifecycle automation', () {
    test('includes 10 categories with Custom Category and annual rollover flags', () {
      expect(TenderCategory.values.length, 10);
      expect(TenderCategory.tenderReminder.isTender, isTrue);
      expect(TenderCategory.paymentReminder.isTender, isFalse);
      expect(TenderCategory.incomeTax.isAnnualAutoRollover, isTrue);
      expect(TenderCategory.softwareLicense.isAnnualAutoRollover, isTrue);
      expect(TenderCategory.paymentReminder.isAnnualAutoRollover, isFalse);

      final custom = TenderItem(
        id: 'cust-1',
        title: 'Custom Audit Task',
        category: TenderCategory.custom,
        customCategoryName: 'ISO Quality Audit',
        dueDateTime: DateTime(2026, 12, 25, 10, 0),
        reminders: const [],
        createdAt: DateTime(2026, 12, 10),
        updatedAt: DateTime(2026, 12, 10),
      );
      expect(custom.displayCategoryLabel, 'ISO Quality Audit');
    });

    test('auto-deletes normal reminders after due date and rolls tax/license to next year',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await controller.initialize();

      final due2026 = DateTime(2026, 12, 12, 17, 0);
      final slots = ReminderRule.generateSchedule(
        dueDateTime: due2026,
        window: const Duration(days: 7),
        count: 3,
      );

      // 1. Normal payment reminder
      await controller.saveTender(
        TenderItem(
          id: 'pay-1',
          title: 'Contractor Bill Payment',
          category: TenderCategory.paymentReminder,
          dueDateTime: due2026,
          reminders: slots,
          createdAt: DateTime(2026, 12, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
      );

      // 2. Tax return reminder (should auto-roll to 2027)
      await controller.saveTender(
        TenderItem(
          id: 'tax-1',
          title: 'Annual Income Tax Return',
          category: TenderCategory.incomeTax,
          dueDateTime: due2026,
          reminders: slots,
          createdAt: DateTime(2026, 12, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
      );

      // 3. Software license renewal (should auto-roll to 2027)
      await controller.saveTender(
        TenderItem(
          id: 'lic-1',
          title: 'AutoCAD License Renewal',
          category: TenderCategory.softwareLicense,
          dueDateTime: due2026,
          reminders: slots,
          createdAt: DateTime(2026, 12, 1),
          updatedAt: DateTime(2026, 12, 1),
        ),
      );

      // Simulate time passing just after 12-12-2026 17:00
      final afterDue = DateTime(2026, 12, 12, 17, 5);
      final changed = await controller.runLifecycleMaintenance(
        referenceNow: afterDue,
      );

      expect(changed, isTrue);
      // Normal payment reminder was auto-deleted
      expect(
        controller.visibleItems.any((e) => e.id == 'pay-1'),
        isFalse,
      );

      // Tax & Software License rolled forward to 12-12-2027
      final taxNext = controller.visibleItems.firstWhere((e) => e.id == 'tax-1');
      final licNext = controller.visibleItems.firstWhere((e) => e.id == 'lic-1');
      expect(taxNext.dueDateTime, DateTime(2027, 12, 12, 17, 0));
      expect(licNext.dueDateTime, DateTime(2027, 12, 12, 17, 0));
      expect(
        taxNext.reminders.first.scheduledDateTime(taxNext.dueDateTime),
        DateTime(2027, 12, 5, 17, 0),
      );
      expect(taxNext.status, TenderStatus.active);

      // Clear all reminders
      await controller.clearAllReminders();
      expect(controller.visibleItems, isEmpty);

      controller.dispose();
    });

    test('CloudSyncService merge keeps latest updatedAt and tombstones', () {
      final t0 = DateTime(2026, 12, 10, 9, 0);
      final t1 = DateTime(2026, 12, 10, 10, 0);

      final localOld = TenderItem(
        id: 'id-1',
        title: 'Old Title',
        dueDateTime: DateTime(2026, 12, 20, 17, 0),
        reminders: const [],
        createdAt: t0,
        updatedAt: t0,
      );
      final remoteNew = localOld.copyWith(
        title: 'Updated Title',
        updatedAt: t1,
      );
      final merged = CloudSyncService.mergeItems([localOld], [remoteNew]);
      expect(merged.single.title, 'Updated Title');
    });
  });

  group('SecurityService & Role-Based Profiles', () {
    test('validates strong passwords, strong 4-8 digit PINs, URLs, and sanitization', () {
      // Strong password checks (Abc@123 style)
      expect(SecurityService.validateStrongPassword('abc@123').valid, isFalse); // no leading capital
      expect(SecurityService.validateStrongPassword('Abcdefg').valid, isFalse); // no special/number
      expect(SecurityService.validateStrongPassword('Abc@123').valid, isTrue);

      // Strong PIN checks (blocks 1234, 12345678, 0000, 4321, 1212)
      expect(SecurityService.validateStrongPin('1234').valid, isFalse);
      expect(SecurityService.validateStrongPin('12345678').valid, isFalse);
      expect(SecurityService.validateStrongPin('0000').valid, isFalse);
      expect(SecurityService.validateStrongPin('87654321').valid, isFalse);
      expect(SecurityService.validateStrongPin('1212').valid, isFalse);
      expect(SecurityService.validateStrongPin('123').valid, isFalse); // too short
      expect(SecurityService.validateStrongPin('4829').valid, isTrue);
      expect(SecurityService.validateStrongPin('739152').valid, isTrue);

      final salt = SecurityService.generateSalt();
      final hash = SecurityService.hashPasscode('4829', salt);
      expect(SecurityService.isPbkdf2Hash(hash), isTrue);
      expect(hash, startsWith('pbkdf2_sha256\$10000\$'));
      expect(SecurityService.verifyPasscode('4829', salt, hash), isTrue);
      expect(SecurityService.verifyPasscode('0000', salt, hash), isFalse);

      expect(SecurityService.validateApiEndpoint('http://api.example.com').isSafe, isFalse);
      expect(SecurityService.validateApiEndpoint('https://127.0.0.1/v1').isSafe, isFalse);
      expect(SecurityService.validateApiEndpoint('https://169.254.169.254/meta').isSafe, isFalse);
      expect(SecurityService.validateApiEndpoint('https://api.example.com?token=123').isSafe, isFalse);
      expect(SecurityService.validateApiEndpoint('https://xyz.supabase.co').isSafe, isTrue);

      expect(SecurityService.validateWebsiteUrl('javascript:alert(1)').isSafe, isFalse);
      expect(SecurityService.validateWebsiteUrl('https://xn--pple-43d.com').isSafe, isFalse);
      expect(SecurityService.validateWebsiteUrl('http://eprocure.gov.in').isSafe, isFalse);
      expect(SecurityService.validateWebsiteUrl('https://eprocure.gov.in').isSafe, isTrue);

      expect(
        SecurityService.sanitizeText('Hello <script>alert(1)</script>World'),
        'Hello World',
      );
    });

    test('registers initial Admin, authenticates by Username/Mail/Mobile + PIN/Password, and enforces permissions', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await controller.initialize();

      expect(controller.needsAdminSetup, isTrue);
      expect(controller.isAuthenticated, isFalse);

      // Weak PIN 1234 rejected during setup
      final badPin = await controller.registerInitialAdmin(
        name: 'Rajesh Patel',
        username: 'rajesh',
        mobileNumber: '9876543210',
        email: 'rajesh@meridian.in',
        password: 'Abc@123',
        confirmPassword: 'Abc@123',
        pin: '1234',
      );
      expect(badPin.ok, isFalse);

      // Valid Admin registration
      final setupOk = await controller.registerInitialAdmin(
        name: 'Rajesh Patel',
        username: 'rajesh',
        mobileNumber: '9876543210',
        email: 'rajesh@meridian.in',
        password: 'Abc@123',
        confirmPassword: 'Abc@123',
        pin: '4829',
      );
      expect(setupOk.ok, isTrue);
      expect(controller.needsAdminSetup, isFalse);
      expect(controller.isAuthenticated, isTrue);

      // Admin cannot create another Admin via createCustomUser
      final badAdmin = await controller.createCustomUser(
        name: 'Extra Admin',
        username: 'extraadmin',
        mobileNumber: '9876543211',
        email: 'extra@meridian.in',
        role: UserRole.admin,
        password: 'Abc@123',
        pin: '5839',
      );
      expect(badAdmin.ok, isFalse);

      // Admin creates an item, a Manager, and a Normal User
      final adminItem = await controller.saveTender(
        TenderItem(
          id: 'admin-item',
          title: 'Admin Tender',
          dueDateTime: DateTime(2026, 12, 25, 17, 0),
          reminders: const [],
          createdAt: DateTime(2026, 12, 10),
          updatedAt: DateTime(2026, 12, 10),
        ),
      );
      final mgrRes = await controller.createCustomUser(
        name: 'Priya Nair',
        username: 'priya',
        mobileNumber: '9876543212',
        role: UserRole.manager,
        password: 'Mgr@456',
        pin: '6194',
      );
      expect(mgrRes.ok, isTrue);

      final userRes = await controller.createCustomUser(
        name: 'Site Engineer A',
        username: 'siteeng',
        mobileNumber: '9876543213',
        email: 'site@meridian.in',
        role: UserRole.normalUser,
        password: 'Usr@789',
        pin: '7391',
      );
      expect(userRes.ok, isTrue);

      // Lock & authenticate Admin via Mail ID + Password
      controller.lockSession();
      final adminLoginPwd = await controller.authenticateWithId(
        identifier: 'rajesh@meridian.in',
        secret: 'Abc@123',
        usePin: false,
      );
      expect(adminLoginPwd.ok, isTrue);

      // Switch to Manager via Mobile Number + PIN -> verify first-time reset
      controller.lockSession();
      final mgrAuth = await controller.authenticateWithId(
        identifier: '9876543212',
        secret: '6194',
        usePin: true,
      );
      expect(mgrAuth.ok, isTrue);
      expect(controller.currentUser?.mustResetCredentials, isTrue);
      final resetRes = await controller.completeFirstTimeCredentialSetup(
        newPassword: 'NewMgr@987',
        confirmPassword: 'NewMgr@987',
        newPin: '8392',
      );
      expect(resetRes.ok, isTrue);
      expect(controller.currentUser?.mustResetCredentials, isFalse);

      controller.lockSession();
      final reLogin = await controller.authenticateWithId(
        identifier: '9876543212',
        secret: '8392',
        usePin: true,
      );
      expect(reLogin.ok, isTrue);
      expect(controller.canDeleteItem, isTrue);
      expect(controller.canClearAll, isFalse);
      expect(controller.canManageUsers, isFalse);
      expect(await controller.clearAllReminders(), isFalse);

      // Switch to Normal User via Username + PIN
      controller.lockSession();
      final staffAuth = await controller.authenticateWithId(
        identifier: 'siteeng',
        secret: '7391',
        usePin: true,
      );
      expect(staffAuth.ok, isTrue);
      expect(controller.canDeleteItem, isFalse);
      expect(controller.visibleItems.any((e) => e.id == 'admin-item'), isFalse);
      expect(
        controller.canEditItem(adminItem),
        isFalse,
      );
      final ownItem = await controller.saveTender(
        TenderItem(
          id: 'staff-item',
          title: 'Site Visit Note',
          dueDateTime: DateTime(2026, 12, 26, 10, 0),
          reminders: const [],
          createdAt: DateTime(2026, 12, 10),
          updatedAt: DateTime(2026, 12, 10),
        ),
      );
      expect(controller.canEditItem(ownItem), isTrue);
      expect(await controller.deleteTender('staff-item'), isFalse);

      // Lockout after 5 failed attempts
      controller.lockSession();
      for (int i = 0; i < 5; i++) {
        await controller.authenticateWithId(
          identifier: 'rajesh',
          secret: '9999',
          usePin: true,
        );
      }
      expect(controller.isLoginLockedOut, isTrue);

      controller.dispose();
    });
  });

  group('MeridianReminderApp UI tests', () {
    testWidgets('first-time Admin setup registers, locks, and unlocks with ID + PIN',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await tester.runAsync(() => controller.initialize());

      await tester.pumpWidget(MeridianReminderApp(controller: controller));
      await tester.pumpAndSettle();

      // Shows first-time Admin registration (no starter PINs or sample passwords shown)
      expect(find.text('FIRST-TIME ADMIN PROFILE SETUP'), findsOneWidget);
      expect(find.text('Enter valid strong password'), findsOneWidget);
      expect(find.textContaining('Starter PINs'), findsNothing);
      expect(find.textContaining('Abc@123'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter Name *'),
        'Meridian Owner',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter Username *'),
        'owner',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Mobile Number *'),
        '9876543210',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Mail ID (Optional)'),
        'owner@meridian.in',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password *'),
        'Abc@123',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm Password *'),
        'Abc@123',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'PIN Lock (4 to 8 digits) *'),
        '4829',
      );

      await tester.ensureVisible(find.text('Create Admin Profile & Unlock'));
      await tester.tap(find.text('Create Admin Profile & Unlock'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      // Master Key popup opens on initial Admin creation with Copy & Esc/Close
      expect(find.text('Save Your Recovery Key'), findsOneWidget);
      final initialMasterKey = controller.pendingAdminMasterKey!;
      expect(initialMasterKey, startsWith('MCR-'));
      expect(find.text(initialMasterKey), findsOneWidget);
      await tester.tap(find.text('Copy Master Key'));
      await tester.pumpAndSettle();
      expect(find.text('Copied'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Save Your Recovery Key'), findsNothing);
      expect(controller.pendingAdminMasterKey, isNull);

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Meridian Owner • Admin'), findsOneWidget);
      expect(find.text('Create Profile'), findsNothing);
      expect(find.text('Add Employee'), findsNothing);

      // Navigate to Employee tab -> Create Profile sits in Employee banner (Add Employee removed)
      await tester.tap(find.text('Employee'));
      await tester.pumpAndSettle();
      expect(find.text('Add Employee'), findsNothing);
      expect(find.text('Create Profile'), findsOneWidget);

      await tester.tap(find.text('Create Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Add Manager Profile or Normal User Profile'), findsOneWidget);
      expect(find.text('REGISTERED PROFILES'), findsNothing);
      await tester.tap(find.text('Manager Profile').last);
      await tester.pumpAndSettle();
      expect(find.text('Manager Profile'), findsWidgets);
      expect(find.text('Normal User Profile'), findsOneWidget);
      // Close dropdown & dialog
      await tester.tap(find.text('Manager Profile').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Open My Profile dialog -> no ROLE PERMISSIONS, no API & Link Security, Sign Out button shown
      await tester.tap(find.text('Meridian Owner • Admin'));
      await tester.pumpAndSettle();
      expect(find.text('My Profile'), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
      expect(find.text('ROLE PERMISSIONS'), findsNothing);
      expect(find.text('API & Link Security'), findsNothing);
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();

      expect(find.text('SECURE ACCESS LOGIN'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter ID *'),
        'owner@meridian.in',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter PIN Lock *'),
        '4829',
      );
      await tester.tap(find.text('Unlock Meridian Reminder'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Home'), findsOneWidget);

      // Admin creates a Normal User -> Sign Out -> Normal User logs in first time -> pop-up shows
      final createRes = await controller.createCustomUser(
        name: 'Amit Site',
        username: 'amit',
        mobileNumber: '9123456780',
        role: UserRole.normalUser,
        password: 'Temp@123',
        pin: '5839',
      );
      expect(createRes.ok, isTrue);

      await tester.tap(find.byIcon(Icons.logout_rounded));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter ID *'),
        'amit',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter PIN Lock *'),
        '5839',
      );
      await tester.tap(find.text('Unlock Meridian Reminder'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      // Mandatory first-time credential reset pop-up is displayed
      expect(find.text('Create New Password & PIN'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Create New Password *'),
        'Amit@998',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm New Password *'),
        'Amit@998',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Create New PIN Lock (4 to 8 digits) *'),
        '6941',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm New PIN Lock *'),
        '6941',
      );
      await tester.tap(find.text('Save New Password & PIN'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create New Password & PIN'), findsNothing);
      expect(controller.currentUser?.mustResetCredentials, isFalse);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('desktop Home, ADD NEW REMINDER conditional fields, and Calendar',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await tester.runAsync(
        () => controller.initialize(autoAuthenticateForTest: true),
      );

      await tester.pumpWidget(MeridianReminderApp(controller: controller));
      await tester.pumpAndSettle();

      // 5 navigation tabs (Home, Employee, Dashboard, Reminder ALL list, Calendar) and clean Home toolbar
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Employee'), findsOneWidget);
      expect(find.text('Dashboard'), findsWidgets);
      expect(find.text('Reminder ALL list'), findsWidgets);
      expect(find.text('Calendar'), findsWidgets);
      expect(find.text('Offline Alarm'), findsNothing);
      expect(find.text('Cloud Sync'), findsNothing);
      expect(find.text('App Security'), findsNothing);
      expect(find.text('Test Pop-up'), findsNothing);
      expect(find.text('Load Sample Data'), findsNothing);
      expect(find.text('Alerts'), findsNothing);
      expect(find.text('Cloud & App'), findsNothing);

      // Add sample reminders via controller and open Dashboard tab
      await tester.runAsync(() => controller.loadSampleConstructionTenders());
      await tester.tap(find.text('Dashboard').first);
      await tester.pumpAndSettle();

      expect(find.text('ACTIVE REMINDERS'), findsOneWidget);
      expect(find.text('UPCOMING POP-UP SCHEDULE'), findsOneWidget);
      expect(
        find.text('NH-44 Four-Lane Widening & Culvert Package IV'),
        findsWidgets,
      );

      // Open ADD NEW REMINDER form
      await tester.ensureVisible(find.text('ADD NEW REMINDER').first);
      await tester.tap(find.text('ADD NEW REMINDER').first);
      await tester.pumpAndSettle();

      expect(find.text('Enter the Reminder Name *'), findsOneWidget);
      expect(find.text('Enter the location'), findsWidgets);
      // Tender-only fields visible when Tender category is selected
      expect(find.text('Enter tender id'), findsWidgets);
      expect(find.text('Enter the client name'), findsWidgets);

      // Switch category to Custom Category -> tender fields hide, custom category input appears
      await tester.tap(
        find.text('Tender & Deadline Related Reminder').last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom Category').last);
      await tester.pumpAndSettle();

      expect(find.text('Write Custom Category Name *'), findsOneWidget);
      expect(find.text('Enter tender id'), findsNothing);
      expect(find.text('Enter the client name'), findsNothing);

      // Verify custom notification tune section is present
      final formScrollable = find.descendant(
        of: find.byType(Dialog),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        ),
      );
      await tester.scrollUntilVisible(
        find.text('Preview'),
        250,
        scrollable: formScrollable,
      );
      expect(find.text('4. CUSTOM NOTIFICATION TUNE'), findsOneWidget);
      expect(find.text('Select Notification Tune'), findsOneWidget);
      expect(find.text('Preview'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // Navigate to Calendar and verify even a short 1280x620 window has zero overflow
      tester.view.physicalSize = const Size(1280, 620);
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('renders cleanly on mobile viewport without overflow',
        (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await tester.runAsync(() async {
        await controller.initialize(autoAuthenticateForTest: true);
        await controller.loadSampleConstructionTenders();
      });

      await tester.pumpWidget(MeridianReminderApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Reminder ALL list').last);
      await tester.pumpAndSettle();
      expect(
        find.text('Vendor & Subcontractor Milestone Payment Release'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
      expect(find.text('All Active'), findsNothing);
      expect(find.text('Completed'), findsNothing);
      expect(find.text('All Categories'), findsOneWidget);
      expect(find.text('Add'), findsNothing);

      await tester.tap(find.text('All Categories'));
      await tester.pumpAndSettle();
      expect(find.text('PART 1 · REMINDER CATEGORY'), findsOneWidget);
      expect(find.text('PART 2 · DURATION PURPOSE'), findsOneWidget);
      expect(find.text('< 2 Hours'), findsOneWidget);
      expect(find.text('< 8 Hours'), findsOneWidget);
      expect(find.text('Site Reminder'), findsOneWidget);

      await tester.ensureVisible(find.text('< 8 Hours'));
      await tester.tap(find.text('< 8 Hours'));
      await tester.pumpAndSettle();
      expect(controller.listFilter, TenderListFilter.under8Hours);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byIcon(Icons.policy_outlined).first);
      await tester.pumpAndSettle();
      expect(find.text('Privacy Policy & Terms'), findsOneWidget);
      expect(find.text('01. Information & Data We Collect'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('02. Terms & Conditions of Use'),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('02. Terms & Conditions of Use'), findsOneWidget);
      expect(find.textContaining('Effective:'), findsNothing);
      expect(find.textContaining('Data Fiduciary'), findsNothing);
      expect(find.textContaining('Encrypted Data & Privacy Compliant'), findsNothing);
      expect(find.textContaining('Confidentiality & Privacy Protection'), findsNothing);
      expect(find.textContaining('Data Storage & Encrypted Sync'), findsNothing);
      expect(find.textContaining('Platform Permissions & Purpose'), findsNothing);
      expect(find.textContaining('Retention, Deletion & Legal Compliance'), findsNothing);
      expect(find.textContaining('PBKDF2'), findsNothing);
      expect(find.textContaining('Turso'), findsNothing);
      await tester.tap(find.text('Acknowledge & Close'));
      await tester.pumpAndSettle();
      expect(find.text('Privacy Policy & Terms'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets('Privacy Policy & Terms opens cleanly on login screen before auth',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await tester.runAsync(() => controller.initialize());

      await tester.pumpWidget(MeridianReminderApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byIcon(Icons.policy_outlined));
      await tester.tap(find.byIcon(Icons.policy_outlined));
      await tester.pumpAndSettle();
      expect(find.text('Privacy Policy & Terms'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('02. Terms & Conditions of Use'),
        350,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.text('02. Terms & Conditions of Use'),
        findsOneWidget,
      );
      await tester.tap(find.text('Acknowledge & Close'));
      await tester.pumpAndSettle();
      expect(find.text('Privacy Policy & Terms'), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    testWidgets(
        'Admin Master Key recovery rotates key, Admin resets employee PIN/Password selectively, and Admin terminates DB with Password only',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await tester.runAsync(() => controller.initialize());

      final reg = await controller.registerInitialAdmin(
        name: 'Harsh Admin',
        username: 'harshadmin',
        mobileNumber: '9876543210',
        email: 'harsh@meridian.in',
        password: 'Admin@123',
        confirmPassword: 'Admin@123',
        pin: '4829',
      );
      expect(reg.ok, isTrue);
      final firstMasterKey = controller.pendingAdminMasterKey!;
      expect(firstMasterKey, startsWith('MCR-'));
      controller.clearPendingAdminMasterKey();

      final empRes = await controller.createCustomUser(
        name: 'Riya Site',
        username: 'riya',
        mobileNumber: '9876543215',
        role: UserRole.manager,
        password: 'Temp@123',
        pin: '5839',
      );
      expect(empRes.ok, isTrue);
      final empId = controller.userProfiles.last.id;

      // Riya completes initial credential setup once so neither flag is pending
      await controller.authenticateWithId(
        identifier: 'riya',
        secret: '5839',
        usePin: true,
      );
      await controller.completeFirstTimeCredentialSetup(
        newPassword: 'Riya@2026',
        confirmPassword: 'Riya@2026',
        newPin: '6731',
        confirmPin: '6731',
      );

      // Admin logs back in and resets ONLY Riya's PIN
      await controller.authenticateWithId(
        identifier: 'harshadmin',
        secret: '4829',
        usePin: true,
      );
      final resetPinRes = await controller.resetUserPin(
        userId: empId,
        newPin: '7294',
      );
      expect(resetPinRes.ok, isTrue);
      controller.lockSession();

      await tester.pumpWidget(MeridianReminderApp(controller: controller));
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'Enter ID *'), 'riya');
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter PIN Lock *'),
        '7294',
      );
      await tester.tap(find.text('Unlock Meridian Reminder'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      // Only New PIN + Confirm New PIN fields appear (not Password fields)
      expect(find.text('Create New PIN Lock'), findsOneWidget);
      expect(find.text('Create New Password *'), findsNothing);
      expect(find.text('Create New PIN Lock (4 to 8 digits) *'), findsOneWidget);
      expect(find.text('Confirm New PIN Lock *'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Create New PIN Lock (4 to 8 digits) *'),
        '8391',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm New PIN Lock *'),
        '8391',
      );
      await tester.tap(find.text('Save New PIN'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Create New PIN Lock'), findsNothing);

      // Admin resets ONLY Riya's Password -> auto-logouts Riya -> only Password fields appear
      await controller.authenticateWithId(
        identifier: 'harshadmin',
        secret: '4829',
        usePin: true,
      );
      final resetPwdRes = await controller.resetUserPassword(
        userId: empId,
        newPassword: 'TempReset@1',
      );
      expect(resetPwdRes.ok, isTrue);
      controller.lockSession();
      await tester.pumpAndSettle();

      await tester.enterText(find.widgetWithText(TextField, 'Enter ID *'), 'riya');
      await tester.tap(find.text('Password'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter Password *'),
        'TempReset@1',
      );
      await tester.tap(find.text('Unlock Meridian Reminder'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Create New Password'), findsOneWidget);
      expect(find.text('Create New PIN Lock (4 to 8 digits) *'), findsNothing);
      expect(find.text('Create New Password *'), findsOneWidget);
      expect(find.text('Confirm New Password *'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Create New Password *'),
        'RiyaPrivate@99',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm New Password *'),
        'RiyaPrivate@99',
      );
      await tester.tap(find.text('Save New Password'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Create New Password'), findsNothing);

      // Admin forgets password -> recovers via Master Key -> receives new Master Key, old invalidated
      controller.lockSession();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Forgot Password or PIN?'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Admin ID *'),
        'harshadmin',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Enter Admin Master Key *'),
        firstMasterKey,
      );
      await tester.tap(find.text('Verify Master Key'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'New Password *'),
        'Admin@999',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm New Password *'),
        'Admin@999',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'New PIN Lock (4 to 8 digits) *'),
        '6194',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Confirm New PIN Lock *'),
        '6194',
      );
      await tester.tap(find.text('Update & Generate New Key'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Save Your Recovery Key'), findsOneWidget);
      final rotatedMasterKey = controller.pendingAdminMasterKey!;
      expect(rotatedMasterKey, isNot(equals(firstMasterKey)));
      final oldCheck = await controller.verifyAdminMasterKey(
        identifier: 'harshadmin',
        masterKey: firstMasterKey,
      );
      expect(oldCheck.ok, isFalse);

      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();

      // Terminate complete database via My Profile rejects PIN / wrong password, accepts Password
      await tester.runAsync(() => controller.loadSampleConstructionTenders());
      await tester.tap(find.text('Harsh Admin • Admin'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Terminate Complete Database'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -160));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terminate Complete Database'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter Admin Password *'),
        '6194',
      );
      await tester.tap(find.text('Confirm Terminate'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Incorrect Admin password'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Enter Admin Password *'),
        'Admin@999',
      );
      await tester.tap(find.text('Confirm Terminate'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      expect(controller.userProfiles, isEmpty);
      expect(controller.visibleItems, isEmpty);
      expect(find.text('FIRST-TIME ADMIN PROFILE SETUP'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    test('Offline Alarm status reports armed offline alarm slots', () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await controller.initialize(autoAuthenticateForTest: true);
      await controller.loadSampleConstructionTenders();

      final status = await controller.getOfflineAlarmStatus();
      expect(status.pendingOfflineCount, greaterThan(0));
      controller.dispose();
    });

    testWidgets(
        'Employee list hides sensitive/extra details and clicking employee opens User Name, Mail ID, Phone Number, Profile & Delete',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await tester.runAsync(() async {
        await controller.initialize(autoAuthenticateForTest: true);
        await controller.createCustomUser(
          name: 'Ravi Engineer',
          username: 'ravi',
          mobileNumber: '9876543210',
          email: 'ravi@meridian.in',
          role: UserRole.manager,
          password: 'Ravi@123',
          pin: '5839',
        );
      });

      await tester.pumpWidget(MeridianReminderApp(controller: controller));
      await tester.pumpAndSettle();

      // Open Employee section from left sidebar directly below Home
      await tester.tap(find.text('Employee'));
      await tester.pumpAndSettle();
      expect(find.text('Employee Profiles'), findsOneWidget);
      expect(find.text('Employees (1)'), findsOneWidget);
      expect(find.text('Add Employee'), findsNothing);
      expect(find.text('Ravi Engineer'), findsOneWidget);
      // Hidden on list card: no email, no added date, no operation control, no password/PIN
      expect(find.text('ravi@meridian.in'), findsNothing);
      expect(find.textContaining('Added '), findsNothing);
      expect(find.textContaining('Operations control'), findsNothing);
      expect(find.textContaining('Ravi@123'), findsNothing);
      expect(find.textContaining('5839'), findsNothing);
      expect(find.text('Delete'), findsOneWidget);

      // Tap employee name -> opens full detail dialog without password/PIN
      await tester.tap(find.text('Ravi Engineer'));
      await tester.pumpAndSettle();
      expect(find.text('User Name'), findsOneWidget);
      expect(find.text('@ravi'), findsOneWidget);
      expect(find.text('Mail ID'), findsOneWidget);
      expect(find.text('ravi@meridian.in'), findsOneWidget);
      expect(find.text('Phone Number'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.textContaining('Ravi@123'), findsNothing);
      expect(find.textContaining('5839'), findsNothing);

      // Delete directly from detail modal
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();

      expect(find.text('Delete Employee Profile?'), findsOneWidget);
      await tester.tap(find.text('Delete Employee'));
      await tester.pumpAndSettle();

      expect(find.text('Employees (0)'), findsOneWidget);
      expect(find.text('Ravi Engineer'), findsNothing);

      // Verify responsive tablet & TV viewports render cleanly with zero overflow
      tester.view.physicalSize = const Size(768, 1024);
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(2560, 1440);
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
    });

    test('CloudSyncService syncs reminders and profiles with Render + Turso API',
        () async {
      final mockClient = MockClient((req) async {
        expect(req.headers['x-api-key'], 'render-secret-key');
        if (req.url.path == '/api/sync/status') {
          return http.Response(
            jsonEncode({
              'ok': true,
              'activeReminders': 1,
              'profiles': 2,
            }),
            200,
          );
        }
        if (req.url.path == '/api/reminders/sync') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'ok': true,
              'pushedCount': (body['items'] as List).length,
              'items': body['items'],
            }),
            200,
          );
        }
        if (req.url.path == '/api/profiles/sync') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({'ok': true, 'profiles': body['profiles']}),
            200,
          );
        }
        return http.Response('Not found', 404);
      });

      final service = CloudSyncService(client: mockClient);
      const cfg = SyncConfig(
        supabaseUrl: 'https://meridian-reminder-backend.onrender.com',
        supabaseAnonKey: 'render-secret-key',
        workspaceId: 'meridian-constructions',
      );

      final probe = await service.testConnection(cfg);
      expect(probe.ok, isTrue);
      expect(probe.message, contains('Render + Turso'));

      final item = TenderItem(
        id: 't-turso-1',
        title: 'Turso Sync Test',
        dueDateTime: DateTime(2026, 12, 22, 17, 0),
        reminders: const [],
        createdAt: DateTime(2026, 12, 10),
        updatedAt: DateTime(2026, 12, 10),
      );
      final syncRes = await service.sync([item], cfg);
      expect(syncRes.success, isTrue);
      expect(syncRes.pushedCount, 1);
      expect(syncRes.mergedItems.single.id, 't-turso-1');

      // Direct Turso pipeline mode (libsql:// URL -> https://.../v2/pipeline)
      final directTursoMock = MockClient((req) async {
        expect(req.url.toString(), 'https://mydb-meridian.turso.io/v2/pipeline');
        expect(req.headers['Authorization'], 'Bearer turso-jwt-token');
        final decoded = jsonDecode(req.body) as Map<String, dynamic>;
        final reqs = decoded['requests'] as List<dynamic>;
        return http.Response(
          jsonEncode({
            'results': [
              for (int i = 0; i < reqs.length - 1; i++)
                {
                  'type': 'ok',
                  'response': {
                    'type': 'execute',
                    'result': {
                      'cols': [],
                      'rows': [
                        [
                          {'type': 'integer', 'value': '2'}
                        ]
                      ],
                    },
                  },
                },
            ],
          }),
          200,
        );
      });
      final directService = CloudSyncService(client: directTursoMock);
      const directCfg = SyncConfig(
        supabaseUrl: 'libsql://mydb-meridian.turso.io',
        supabaseAnonKey: 'turso-jwt-token',
        workspaceId: 'meridian-constructions',
      );
      final directProbe = await directService.testConnection(directCfg);
      expect(directProbe.ok, isTrue);
      expect(directProbe.message, contains('Connected directly to Turso DB'));

      expect(
        SyncConfig.defaultBackendUrl,
        'https://reminder-app-m9rt.onrender.com',
      );
      expect(
        const SyncConfig().backendUrl,
        'https://reminder-app-m9rt.onrender.com',
      );
      final openMock = MockClient((req) async {
        if (req.url.path == '/api/config/public') {
          return http.Response(
            jsonEncode({'ok': true, 'requiresApiKey': false}),
            200,
          );
        }
        if (req.url.path == '/api/reminders/sync') {
          return http.Response(
            jsonEncode({'ok': true, 'pushedCount': 1, 'items': []}),
            200,
          );
        }
        return http.Response('Not found', 404);
      });
      final openService = CloudSyncService(client: openMock);
      final publicProbe = await openService.probePublicOrigin(
        SyncConfig.defaultBackendUrl,
      );
      expect(publicProbe.ok, isTrue);
      expect(publicProbe.requiresApiKey, isFalse);
      final openCfg = const SyncConfig().copyWith(
        allowOpenSameOrigin: !publicProbe.requiresApiKey,
      );
      expect(openCfg.isConfigured, isTrue);
      final openSync = await openService.sync([item], openCfg);
      expect(openSync.success, isTrue);
    });

    test('Persistent login rate limit locks out and auto-lock settings persist',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await controller.initialize(autoAuthenticateForTest: true);
      await controller.setAutoLockMinutes(5);
      expect(controller.autoLockMinutes, 5);

      controller.lockSession();
      for (int i = 0; i < 5; i++) {
        await controller.authenticateWithId(
          identifier: 'admin',
          secret: '9999',
          usePin: true,
        );
      }
      expect(controller.isLoginLockedOut, isTrue);

      // Simulate app restart -> rate limit lockout still persists
      controller.dispose();
      final restarted = AppController(enablePlatformServices: false);
      await restarted.initialize();
      expect(restarted.isLoginLockedOut, isTrue);
      expect(restarted.autoLockMinutes, 5);
      final blockedRes = await restarted.authenticateWithId(
        identifier: 'admin',
        secret: '4829',
        usePin: true,
      );
      expect(blockedRes.ok, isFalse);
      expect(blockedRes.message, contains('Too many failed attempts'));
      restarted.dispose();
    });

    test(
        'Session persists across reloads within 5 minutes and auto-logouts after 5 minutes idle',
        () async {
      SharedPreferences.setMockInitialValues({});
      final baseTime = DateTime(2026, 12, 11, 16, 0);

      final c1 = AppController(enablePlatformServices: false);
      await c1.initialize();
      expect(c1.autoLockMinutes, 5);

      final reg = await c1.registerInitialAdmin(
        name: 'Harsh Admin',
        username: 'harsh',
        mobileNumber: '9876543210',
        email: 'harsh@meridian.in',
        password: 'Harsh@123',
        confirmPassword: 'Harsh@123',
        pin: '4829',
      );
      expect(reg.ok, isTrue);
      c1.recordUserActivity(forcePersist: true, referenceNow: baseTime);
      c1.dispose();

      // Reload 2 minutes later -> stays logged in
      final c2 = AppController(enablePlatformServices: false);
      await c2.initialize(
        referenceNow: baseTime.add(const Duration(minutes: 2)),
      );
      expect(c2.isAuthenticated, isTrue);
      expect(c2.currentUser?.username, 'harsh');

      // Idle resume check 5 minutes later -> auto-logout
      c2.checkInactivityOnResume(
        referenceNow: baseTime.add(const Duration(minutes: 7)),
      );
      expect(c2.isAuthenticated, isFalse);
      c2.dispose();

      // Log back in, record activity, then reload after 5+ minutes of inactivity -> logged out
      final c3 = AppController(enablePlatformServices: false);
      await c3.initialize();
      await c3.authenticateWithId(
        identifier: 'harsh',
        secret: '4829',
        usePin: true,
      );
      c3.recordUserActivity(forcePersist: true, referenceNow: baseTime);
      c3.dispose();

      final c4 = AppController(enablePlatformServices: false);
      await c4.initialize(
        referenceNow: baseTime.add(const Duration(minutes: 5, seconds: 1)),
      );
      expect(c4.isAuthenticated, isFalse);
      c4.dispose();
    });

    test(
        'Indian mobile (6-9 start, 10 digits) and optional Mail ID validation rules',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await controller.initialize();

      // Reject mobile not starting with 6-9 or wrong length
      for (final badMobile in ['5876543210', '1234567890', '98765432', '98765abcde']) {
        final r = await controller.registerInitialAdmin(
          name: 'Harsh Boss',
          username: 'harshboss',
          mobileNumber: badMobile,
          password: 'Abc@123',
          confirmPassword: 'Abc@123',
          pin: '4829',
        );
        expect(r.ok, isFalse);
        expect(r.message, 'Enter correct mobile number');
      }

      // Reject invalid optional email when non-empty
      final badEmailRes = await controller.registerInitialAdmin(
        name: 'Harsh Boss',
        username: 'harshboss',
        mobileNumber: '9876543210',
        email: 'not-an-email',
        password: 'Abc@123',
        confirmPassword: 'Abc@123',
        pin: '4829',
      );
      expect(badEmailRes.ok, isFalse);
      expect(badEmailRes.message, 'Enter a valid mail id');

      // Blank email with valid 6-9 Indian mobile succeeds
      final okBlankEmail = await controller.registerInitialAdmin(
        name: 'Harsh Boss',
        username: 'harshboss',
        mobileNumber: '6876543210',
        email: '',
        password: 'Abc@123',
        confirmPassword: 'Abc@123',
        pin: '4829',
      );
      expect(okBlankEmail.ok, isTrue);
      expect(controller.currentUser?.phone, '6876543210');
      expect(controller.currentUser?.displayEmail, 'Not provided');
      controller.dispose();
    });

    testWidgets(
        'Role permissions, Manager/User isolation, Employee tab hiding & Reminder sharing',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await tester.runAsync(() async {
        await controller.initialize();
        await controller.registerInitialAdmin(
          name: 'Boss Admin',
          username: 'boss',
          mobileNumber: '9876543210',
          email: 'boss@meridian.in',
          password: 'Boss@123',
          confirmPassword: 'Boss@123',
          pin: '4829',
        );
        controller.clearPendingAdminMasterKey();

        await controller.createCustomUser(
          name: 'Maya Manager',
          username: 'maya',
          mobileNumber: '8876543210',
          email: 'maya@meridian.in',
          role: UserRole.manager,
          password: 'Maya@123',
          pin: '5839',
        );
        await controller.createCustomUser(
          name: 'Kiran User',
          username: 'kiran',
          mobileNumber: '7876543210',
          role: UserRole.normalUser,
          password: 'Kiran@123',
          pin: '6948',
        );
        await controller.createCustomUser(
          name: 'Rohan User',
          username: 'rohan',
          mobileNumber: '6876543210',
          role: UserRole.normalUser,
          password: 'Rohan@123',
          pin: '7391',
        );
      });

      final maya =
          controller.userProfiles.firstWhere((u) => u.username == 'maya');
      final kiran =
          controller.userProfiles.firstWhere((u) => u.username == 'kiran');
      final rohan =
          controller.userProfiles.firstWhere((u) => u.username == 'rohan');

      // Admin adds private Admin reminder & Admin->Kiran shared reminder
      await tester.runAsync(() async {
        await controller.saveTender(
          TenderItem(
            id: 'boss-private',
            title: 'Boss Private Audit',
            dueDateTime: DateTime(2026, 12, 28, 17, 0),
            reminders: const [],
            createdAt: DateTime(2026, 12, 10),
            updatedAt: DateTime(2026, 12, 10),
          ),
        );
        await controller.saveTender(
          TenderItem(
            id: 'boss-shared-kiran',
            title: 'Boss Assigned to Kiran',
            dueDateTime: DateTime(2026, 12, 29, 17, 0),
            visibleToUserIds: [kiran.id],
            reminders: const [],
            createdAt: DateTime(2026, 12, 10),
            updatedAt: DateTime(2026, 12, 10),
          ),
        );
      });

      // Rohan adds own reminder; Admin shares Rohan's reminder with Kiran
      late TenderItem rohanTask;
      await tester.runAsync(() async {
        await controller.authenticateWithId(
          identifier: 'rohan',
          secret: '7391',
          usePin: true,
        );
        rohanTask = await controller.saveTender(
          TenderItem(
            id: 'rohan-own',
            title: 'Rohan Site Task',
            dueDateTime: DateTime(2026, 12, 27, 11, 0),
            reminders: const [],
            createdAt: DateTime(2026, 12, 10),
            updatedAt: DateTime(2026, 12, 10),
          ),
        );
        await controller.saveTender(
          TenderItem(
            id: 'rohan-private',
            title: 'Rohan Secret Draft',
            dueDateTime: DateTime(2026, 12, 27, 15, 0),
            reminders: const [],
            createdAt: DateTime(2026, 12, 10),
            updatedAt: DateTime(2026, 12, 10),
          ),
        );

        // Switch to Admin to share Rohan Site Task with Kiran
        await controller.authenticateWithId(
          identifier: 'boss',
          secret: '4829',
          usePin: true,
        );
        await controller.saveTender(
          rohanTask.copyWith(visibleToUserIds: [kiran.id]),
        );

        // Manager completes initial setup and creates own reminder
        await controller.authenticateWithId(
          identifier: 'maya',
          secret: '5839',
          usePin: true,
        );
        await controller.completeFirstTimeCredentialSetup(
          newPassword: 'Maya@2026',
          confirmPassword: 'Maya@2026',
          newPin: '5928',
        );
        await controller.saveTender(
          TenderItem(
            id: 'maya-own',
            title: 'Maya Manager Plan',
            dueDateTime: DateTime(2026, 12, 30, 14, 0),
            reminders: const [],
            createdAt: DateTime(2026, 12, 10),
            updatedAt: DateTime(2026, 12, 10),
          ),
        );
      });

      // Manager visibility: own + Normal Users' items, NO unshared Admin items
      final mgrTitles = controller.visibleItems.map((e) => e.title).toSet();
      expect(mgrTitles.contains('Boss Private Audit'), isFalse);
      expect(mgrTitles.contains('Maya Manager Plan'), isTrue);
      expect(mgrTitles.contains('Rohan Site Task'), isTrue);
      expect(mgrTitles.contains('Rohan Secret Draft'), isTrue);
      // Manager employee directory shows Normal Users only, can reset credentials, cannot delete/add
      expect(
        controller.visibleEmployeesForCurrentUser.map((u) => u.id).toSet(),
        equals({kiran.id, rohan.id}),
      );
      expect(controller.canManageUsers, isFalse);
      expect(controller.canResetCredentialsFor(kiran), isTrue);
      final mgrReset = await controller.resetUserPin(
        userId: kiran.id,
        newPin: '8149',
      );
      expect(mgrReset.ok, isTrue);

      // Kiran (Normal User) visibility: NO Boss Private, NO Maya Plan, NO Rohan Secret Draft,
      // YES Boss Assigned to Kiran + Rohan Site Task (shared by Admin) + Kiran's own
      await tester.runAsync(() async {
        await controller.authenticateWithId(
          identifier: 'kiran',
          secret: '8149',
          usePin: true,
        );
      });
      expect(controller.canViewEmployeeDirectory, isFalse);
      final kiranTitles = controller.visibleItems.map((e) => e.title).toSet();
      expect(
        kiranTitles,
        equals({'Boss Assigned to Kiran', 'Rohan Site Task'}),
      );
      // Skip forced reset for widget check via direct flag clear check on controller
      await tester.runAsync(() async {
        await controller.completeFirstTimeCredentialSetup(
          newPassword: 'Kiran@2026',
          confirmPassword: 'Kiran@2026',
          newPin: '9274',
        );
      });

      await tester.pumpWidget(MeridianReminderApp(controller: controller));
      await tester.pumpAndSettle();

      // Normal User must NOT see the Employee tab anywhere in HomeShell
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Employee'), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Reminder ALL list'), findsOneWidget);
      expect(find.text('Calendar'), findsOneWidget);

      // Normal User cannot mark complete or delete any reminder
      expect(controller.canMarkComplete, isFalse);
      final kiranItem = controller.visibleItems
          .firstWhere((e) => e.id == 'rohan-own');
      await controller.toggleCompleted(kiranItem);
      expect(
        controller.visibleItems
            .firstWhere((e) => e.id == 'rohan-own')
            .isCompleted,
        isFalse,
      );
      expect(await controller.deleteTender('rohan-own'), isFalse);

      // Card should NOT have the Mark completed tick/circle button, and clicking Info/Edit opens detail/edit
      await tester.tap(find.text('Reminder ALL list'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);
      expect(find.text('Mark Completed'), findsNothing);

      // Manager: cannot mark complete, cannot delete another person's reminder, CAN delete own
      await tester.runAsync(() async {
        await controller.authenticateWithId(
          identifier: 'maya',
          secret: '5928',
          usePin: true,
        );
      });
      await tester.pumpAndSettle();
      expect(controller.canMarkComplete, isFalse);
      final mayaItem = controller.visibleItems
          .firstWhere((e) => e.id == 'maya-own');
      expect(controller.canDeleteTenderItem(mayaItem), isTrue);
      expect(controller.canDeleteTenderItem(rohanTask), isFalse);
      expect(await controller.deleteTender('rohan-own'), isFalse);
      await controller.toggleCompleted(mayaItem);
      expect(
        controller.visibleItems
            .firstWhere((e) => e.id == 'maya-own')
            .isCompleted,
        isFalse,
      );
      expect(await controller.deleteTender('maya-own'), isTrue);
      await tester.pumpAndSettle();

      // Permanent split-pane detail view removed; clicking Info & Edit opens View/Edit chooser
      expect(find.text('Select a Reminder'), findsNothing);
      await tester.tap(
        find
            .descendant(
              of: find.byType(TenderCard),
              matching: find.byIcon(Icons.edit_note_rounded),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('View'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);

      // Choosing View shows complete Reminder Details dialog
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();
      expect(find.text('ACTUAL DATE & TIME'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      // Choosing Edit opens TenderFormSheet edit form
      await tester.tap(
        find
            .descendant(
              of: find.byType(TenderCard),
              matching: find.byIcon(Icons.edit_note_rounded),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byType(TenderFormSheet), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      // Boss (Admin) CAN mark complete AND delete another person's reminder
      await tester.runAsync(() async {
        await controller.authenticateWithId(
          identifier: 'boss',
          secret: '4829',
          usePin: true,
        );
      });
      await tester.pumpAndSettle();
      expect(controller.canMarkComplete, isTrue);
      expect(controller.canDeleteTenderItem(rohanTask), isTrue);
      await controller.toggleCompleted(rohanTask);
      expect(
        controller.visibleItems
            .firstWhere((e) => e.id == 'rohan-own')
            .isCompleted,
        isTrue,
      );
      expect(await controller.deleteTender('rohan-own'), isTrue);

      // Maya has Manager role sanity verified as well
      expect(maya.role, UserRole.manager);
      controller.dispose();
    });

    test('Login ID and Password are strictly case-sensitive (Harsh2005 != HArsh2005)',
        () async {
      SharedPreferences.setMockInitialValues({});
      final controller = AppController(enablePlatformServices: false);
      await controller.initialize();

      final reg = await controller.registerInitialAdmin(
        name: 'Harsh Patel',
        username: 'Harsh2005',
        mobileNumber: '9876543210',
        email: 'Harsh@Meridian.in',
        password: 'Abc@123',
        confirmPassword: 'Abc@123',
        pin: '4829',
      );
      expect(reg.ok, isTrue);
      expect(controller.currentUser?.username, 'Harsh2005');

      // Wrong casing for User ID must fail
      controller.lockSession();
      final wrongCaseId = await controller.authenticateWithId(
        identifier: 'HArsh2005',
        secret: 'Abc@123',
        usePin: false,
      );
      expect(wrongCaseId.ok, isFalse);

      final lowerCaseId = await controller.authenticateWithId(
        identifier: 'harsh2005',
        secret: 'Abc@123',
        usePin: false,
      );
      expect(lowerCaseId.ok, isFalse);

      // Wrong casing for Password must fail even with exact ID
      final wrongCasePwd = await controller.authenticateWithId(
        identifier: 'Harsh2005',
        secret: 'abc@123',
        usePin: false,
      );
      expect(wrongCasePwd.ok, isFalse);

      // Exact User ID + Exact Password succeeds
      final exactLogin = await controller.authenticateWithId(
        identifier: 'Harsh2005',
        secret: 'Abc@123',
        usePin: false,
      );
      expect(exactLogin.ok, isTrue);
      controller.dispose();
    });

    test(
        'Stale device wipes local cache and does not resurrect terminated Turso workspace',
        () async {
      SharedPreferences.setMockInitialValues({});
      var serverTerminated = true;
      const serverEpoch = 'epoch-terminated-2';
      const serverTerminatedAt = '2026-12-14T10:50:00.000Z';

      final mockClient = MockClient((req) async {
        if (req.url.path.endsWith('/api/reminders/sync')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final clientEpoch = body['epochId'] as String? ?? '';
          if (serverTerminated && clientEpoch != serverEpoch) {
            return http.Response(
              jsonEncode({
                'ok': true,
                'workspaceTerminated': true,
                'epochId': serverEpoch,
                'terminatedAt': serverTerminatedAt,
                'pushedCount': 0,
                'totalCount': 0,
                'items': [],
              }),
              200,
            );
          }
        }
        if (req.url.path.endsWith('/api/profiles/sync')) {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final clientEpoch = body['epochId'] as String? ?? '';
          if (serverTerminated && clientEpoch != serverEpoch) {
            return http.Response(
              jsonEncode({
                'ok': true,
                'workspaceTerminated': true,
                'epochId': serverEpoch,
                'terminatedAt': serverTerminatedAt,
                'profiles': [],
              }),
              200,
            );
          }
        }
        return http.Response(jsonEncode({'ok': true}), 200);
      });

      final controller = AppController(
        cloudSync: CloudSyncService(client: mockClient),
        enablePlatformServices: false,
      );
      await controller.initialize(autoAuthenticateForTest: true);
      await controller.updateSyncConfig(
        const SyncConfig(
          supabaseUrl: 'https://reminder-app-m9rt.onrender.com',
          supabaseAnonKey: 'key-123',
          workspaceId: 'meridian-constructions',
        ),
      );
      await controller.saveTender(
        TenderItem(
          id: 'stale-local-1',
          title: 'Stale APK Reminder',
          dueDateTime: DateTime(2026, 12, 30, 10, 0),
          reminders: const [],
          createdAt: DateTime(2026, 12, 10),
          updatedAt: DateTime(2026, 12, 10),
        ),
      );
      expect(controller.userProfiles.isNotEmpty, isTrue);
      expect(controller.visibleItems.isNotEmpty, isTrue);

      // Sync with server that was terminated by another device (Web)
      final syncRes = await controller.syncNow();
      expect(syncRes.success, isTrue);
      expect(syncRes.workspaceTerminated, isTrue);
      expect(controller.needsAdminSetup, isTrue);
      expect(controller.userProfiles, isEmpty);
      expect(controller.visibleItems, isEmpty);
      expect(controller.syncConfig.workspaceEpochId, serverEpoch);
      controller.dispose();
    });
  });
}
