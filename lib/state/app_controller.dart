import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../models/reminder_rule.dart';
import '../models/sync_config.dart';
import '../models/tender_item.dart';
import '../models/user_profile.dart';
import '../services/cloud_sync_service.dart';
import '../services/desktop_tray_service.dart';
import '../services/local_storage_service.dart';
import '../services/notification_service.dart';
import '../services/security_service.dart';

enum TenderListFilter {
  all('All Active'),
  under2Hours('< 2 Hours'),
  under8Hours('< 8 Hours'),
  under24Hours('< 24 Hours'),
  urgent('<= 3 Days'),
  within7Days('<= 7 Days'),
  tomorrow('Tomorrow'),
  overdue('Overdue'),
  completed('Completed');

  final String label;
  const TenderListFilter(this.label);

  bool matches(TenderItem item, DateTime now) {
    final remaining = item.dueDateTime.difference(now);
    return switch (this) {
      TenderListFilter.all => item.status == TenderStatus.active,
      TenderListFilter.under2Hours =>
        item.status == TenderStatus.active &&
            !remaining.isNegative &&
            remaining <= const Duration(hours: 2),
      TenderListFilter.under8Hours =>
        item.status == TenderStatus.active &&
            !remaining.isNegative &&
            remaining <= const Duration(hours: 8),
      TenderListFilter.under24Hours =>
        item.status == TenderStatus.active &&
            !remaining.isNegative &&
            remaining <= const Duration(hours: 24),
      TenderListFilter.urgent =>
        item.status == TenderStatus.active &&
            item.daysRemainingFrom(now) <= 3 &&
            item.daysRemainingFrom(now) >= 0,
      TenderListFilter.within7Days =>
        item.status == TenderStatus.active &&
            item.daysRemainingFrom(now) <= 7 &&
            item.daysRemainingFrom(now) >= 0,
      TenderListFilter.tomorrow =>
        item.status == TenderStatus.active && item.isDueTomorrowAt(now),
      TenderListFilter.overdue =>
        item.status == TenderStatus.active && item.isOverdueAt(now),
      TenderListFilter.completed => item.status == TenderStatus.completed,
    };
  }
}

class AppController extends ChangeNotifier {
  final LocalStorageService _storage;
  final CloudSyncService _cloudSync;
  final NotificationService _notifications;
  final DesktopTrayService _tray;
  final Uuid _uuid = const Uuid();
  final bool _enablePlatformServices;

  List<TenderItem> _allItems = [];
  Set<String> _firedRuleKeys = {};
  SyncConfig _syncConfig = const SyncConfig();

  List<UserProfile> _userProfiles = [];
  final List<String> _deletedProfileIds = [];
  UserProfile? _currentUser;
  String? _lastUserId;
  int _failedLoginAttempts = 0;
  int _lockoutCount = 0;
  DateTime? _lockoutUntil;
  int _autoLockMinutes = 5;
  DateTime? _lastActivityAt;
  DateTime? _lastPersistedActivityAt;
  List<SecurityAuditEntry> _securityAuditLogs = [];

  TenderListFilter _listFilter = TenderListFilter.all;
  TenderCategory? _categoryFilter;
  String _searchQuery = '';
  String? _selectedTenderId;

  bool _isLoading = true;
  bool _isSyncing = false;
  String? _syncStatusMessage;
  bool _lastSyncOk = true;

  Timer? _schedulerTimer;
  Timer? _idleLockTimer;
  Timer? _backgroundSyncTimer;
  StreamSubscription<TriggeredAlertEvent>? _alertSub;
  StreamSubscription<String>? _tapSub;

  TriggeredAlertEvent? _pendingPopupAlert;
  String? _pendingAdminMasterKey;
  String? _authNotice;

  AppController({
    LocalStorageService? storage,
    CloudSyncService? cloudSync,
    NotificationService? notifications,
    DesktopTrayService? tray,
    bool enablePlatformServices = true,
  })  : _storage = storage ??
            LocalStorageService(enableMirrorFile: enablePlatformServices),
        _cloudSync = cloudSync ?? CloudSyncService(),
        _notifications = notifications ?? NotificationService(),
        _tray = tray ?? DesktopTrayService(),
        _enablePlatformServices = enablePlatformServices;

  bool get isLoading => _isLoading;
  bool get isSyncing => _isSyncing;
  String? get syncStatusMessage => _syncStatusMessage;
  bool get lastSyncOk => _lastSyncOk;
  SyncConfig get syncConfig => _syncConfig;
  TenderListFilter get listFilter => _listFilter;
  TenderCategory? get categoryFilter => _categoryFilter;
  String get searchQuery => _searchQuery;
  String? get selectedTenderId => _selectedTenderId;
  TriggeredAlertEvent? get pendingPopupAlert => _pendingPopupAlert;
  String? get pendingAdminMasterKey => _pendingAdminMasterKey;
  String? get authNotice => _authNotice;
  DesktopTrayService get trayService => _tray;

  void clearPendingAdminMasterKey() {
    if (_pendingAdminMasterKey == null) return;
    _pendingAdminMasterKey = null;
    notifyListeners();
  }

  void clearAuthNotice() {
    if (_authNotice == null) return;
    _authNotice = null;
    notifyListeners();
  }

  // Security & Profile Getters
  List<UserProfile> get userProfiles => List.unmodifiable(_userProfiles);
  List<UserProfile> get activeUserProfiles =>
      _userProfiles.where((u) => u.isActive).toList();
  UserProfile? get currentUser => _currentUser;
  String? get lastUserId => _lastUserId;
  bool get isAuthenticated => _currentUser != null;
  bool get needsAdminSetup => _userProfiles.isEmpty;
  UserRole get currentRole => _currentUser?.role ?? UserRole.normalUser;
  int get failedLoginAttempts => _failedLoginAttempts;
  int get lockoutCount => _lockoutCount;
  DateTime? get lockoutUntil => _lockoutUntil;
  int get autoLockMinutes => _autoLockMinutes;
  List<SecurityAuditEntry> get securityAuditLogs =>
      List.unmodifiable(_securityAuditLogs);

  bool get isLoginLockedOut =>
      _lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!);

  UserRole? _creatorRoleForItem(TenderItem item) {
    if (item.createdByUserId.isEmpty) return null;
    for (final u in _userProfiles) {
      if (u.id == item.createdByUserId) return u.role;
    }
    return null;
  }

  bool canEditItem(TenderItem item) {
    final user = _currentUser;
    if (user == null) return false;
    return user.canEditItem(
      item.createdByUserId,
      itemCreatorRole: _creatorRoleForItem(item),
    );
  }

  bool canUserViewItem(TenderItem item) {
    if (item.isDeleted) return false;
    final user = _currentUser;
    if (user == null) return true;
    if (user.role == UserRole.admin) return true;
    if (item.createdByUserId == user.id) return true;
    if (item.visibleToUserIds.contains(user.id)) return true;
    if (user.role == UserRole.manager) {
      return _creatorRoleForItem(item) == UserRole.normalUser;
    }
    return false;
  }

  bool get canDeleteItem => _currentUser?.role.canDeleteReminder ?? false;
  bool get canMarkComplete => _currentUser?.role.canMarkComplete ?? false;
  bool get canClearAll => _currentUser?.role.canClearAllReminders ?? false;

  bool canDeleteTenderItem(TenderItem item) {
    final user = _currentUser;
    if (user == null) return false;
    if (user.role == UserRole.admin) return true;
    if (user.role == UserRole.manager) {
      return item.createdByUserId.isNotEmpty && item.createdByUserId == user.id;
    }
    return false;
  }

  bool canMarkCompleteItem(TenderItem item) => canMarkComplete;
  bool get canManageUsers => _currentUser?.role.canManageUsers ?? false;
  bool get canViewEmployeeDirectory =>
      _currentUser?.role.canViewEmployeeDirectory ?? false;
  bool get canResetEmployeeCredentials =>
      _currentUser?.role.canResetEmployeeCredentials ?? false;
  bool get canConfigureSecurity =>
      _currentUser?.role.canConfigureSecurity ?? false;

  List<UserProfile> get visibleEmployeesForCurrentUser {
    final role = currentRole;
    if (role == UserRole.admin) {
      return _userProfiles.where((u) => u.role != UserRole.admin).toList();
    }
    if (role == UserRole.manager) {
      return _userProfiles
          .where((u) => u.role == UserRole.normalUser)
          .toList();
    }
    return const [];
  }

  List<UserProfile> get shareableUsersForCurrentUser {
    final role = currentRole;
    if (role == UserRole.admin) {
      return _userProfiles
          .where((u) => u.isActive && u.role != UserRole.admin)
          .toList();
    }
    if (role == UserRole.manager) {
      return _userProfiles
          .where((u) => u.isActive && u.role == UserRole.normalUser)
          .toList();
    }
    return const [];
  }

  bool canResetCredentialsFor(UserProfile target) {
    if (currentRole == UserRole.admin) return target.role != UserRole.admin;
    if (currentRole == UserRole.manager) {
      return target.role == UserRole.normalUser;
    }
    return false;
  }

  List<TenderItem> get visibleItems => _allItems
      .where(canUserViewItem)
      .toList()
    ..sort((a, b) => a.dueDateTime.compareTo(b.dueDateTime));

  List<TenderItem> get activeItems =>
      visibleItems.where((e) => e.status == TenderStatus.active).toList();

  List<TenderItem> get filteredItems {
    final now = DateTime.now();
    final q = _searchQuery.trim().toLowerCase();

    return visibleItems.where((item) {
      if (_categoryFilter != null && item.category != _categoryFilter) {
        return false;
      }

      if (!_listFilter.matches(item, now)) return false;

      if (q.isEmpty) return true;
      return item.title.toLowerCase().contains(q) ||
          item.referenceNo.toLowerCase().contains(q) ||
          item.clientName.toLowerCase().contains(q) ||
          item.location.toLowerCase().contains(q) ||
          item.displayCategoryLabel.toLowerCase().contains(q);
    }).toList();
  }

  TenderItem? get selectedTender {
    if (_selectedTenderId == null) return null;
    for (final item in visibleItems) {
      if (item.id == _selectedTenderId) return item;
    }
    return null;
  }

  List<TenderItem> get dueTomorrowItems {
    final now = DateTime.now();
    return activeItems.where((e) => e.isDueTomorrowAt(now)).toList();
  }

  List<TenderItem> get dueTodayItems {
    final now = DateTime.now();
    return activeItems.where((e) => e.isDueTodayAt(now)).toList();
  }

  List<TenderItem> get overdueItems {
    final now = DateTime.now();
    return activeItems.where((e) => e.isOverdueAt(now)).toList();
  }

  List<TenderItem> get dueWithinSevenDays {
    final now = DateTime.now();
    return activeItems.where((e) {
      final d = e.daysRemainingFrom(now);
      return d >= 0 && d <= 7;
    }).toList();
  }

  List<({TenderItem item, ReminderRule rule, DateTime fireAt})>
      get upcomingNotifications {
    final now = DateTime.now();
    final queue = <({TenderItem item, ReminderRule rule, DateTime fireAt})>[];
    for (final item in activeItems) {
      for (final rule in item.reminders) {
        if (!rule.enabled) continue;
        final fireAt = rule.scheduledDateTime(item.dueDateTime);
        if (fireAt.isAfter(now)) {
          queue.add((item: item, rule: rule, fireAt: fireAt));
        }
      }
    }
    queue.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    return queue;
  }

  Future<void> initialize({
    bool autoAuthenticateForTest = false,
    bool startInBackground = false,
    DateTime? referenceNow,
  }) async {
    _isLoading = true;
    notifyListeners();

    _allItems = await _storage.loadTenders();
    _syncConfig = await _storage.loadSyncConfig();
    _firedRuleKeys = await _storage.loadFiredRuleKeys();
    _userProfiles = await _storage.loadUserProfiles();

    // Auto-connect APK, Windows EXE, and Web builds to the deployed Render backend
    if (_enablePlatformServices && !_syncConfig.isConfigured) {
      final candidateOrigin = _syncConfig.backendUrl.isNotEmpty
          ? _syncConfig.backendUrl
          : (kIsWeb && Uri.base.host.isNotEmpty
              ? Uri.base.origin
              : SyncConfig.defaultBackendUrl);
      final probe = await _cloudSync.probePublicOrigin(candidateOrigin);
      if (probe.ok) {
        _syncConfig = _syncConfig.copyWith(
          supabaseUrl: candidateOrigin,
          allowOpenSameOrigin: !probe.requiresApiKey,
        );
        await _storage.saveSyncConfig(_syncConfig);
      } else if (candidateOrigin == SyncConfig.defaultBackendUrl &&
          _syncConfig.apiKey.isEmpty) {
        _syncConfig = _syncConfig.copyWith(
          supabaseUrl: candidateOrigin,
          allowOpenSameOrigin: true,
        );
        await _storage.saveSyncConfig(_syncConfig);
      }
    }
    _lastUserId = await _storage.loadLastUserId();
    final rateState = await _storage.loadLoginRateLimit();
    _failedLoginAttempts = rateState.failedAttempts;
    _lockoutCount = rateState.lockoutCount;
    _lockoutUntil = rateState.lockoutUntil;
    _autoLockMinutes = await _storage.loadAutoLockMinutes();
    _securityAuditLogs = await _storage.loadSecurityAuditLogs();

    if (_syncConfig.isConfigured &&
        _syncConfig.autoSync &&
        _userProfiles.isEmpty) {
      await syncNow();
    }

    if (autoAuthenticateForTest) {
      if (_userProfiles.isEmpty) {
        final testAdmin = UserProfile.createSecureProfile(
          id: 'profile_admin',
          name: 'Meridian Admin',
          username: 'admin',
          contact: 'admin@meridian.local',
          role: UserRole.admin,
          rawPassword: 'Admin@123',
          rawPin: '4829',
          isPrimaryAdmin: true,
        );
        _userProfiles = [testAdmin];
      }
      _currentUser = _userProfiles.firstWhere(
        (u) => u.role == UserRole.admin && u.isActive,
        orElse: () => _userProfiles.first,
      );
      _lastActivityAt = referenceNow ?? DateTime.now();
    } else {
      final savedSession = await _storage.loadActiveSession();
      if (savedSession.userId != null) {
        final now = referenceNow ?? DateTime.now();
        final matchIdx = _userProfiles.indexWhere(
          (u) => u.id == savedSession.userId && u.isActive,
        );
        final matched = matchIdx >= 0 ? _userProfiles[matchIdx] : null;
        final lastAt = savedSession.lastActivityAt;
        final withinIdleLimit = matched != null &&
            (_autoLockMinutes <= 0 ||
                (lastAt != null &&
                    now.difference(lastAt) <
                        Duration(minutes: _autoLockMinutes)));
        if (withinIdleLimit) {
          _currentUser = matched;
          _lastUserId = matched.id;
          _lastActivityAt = now;
          _lastPersistedActivityAt = now;
          await _storage.saveActiveSession(
            userId: matched.id,
            lastActivityAt: now,
          );
        } else {
          await _storage.saveActiveSession(userId: null);
          if (matched != null) {
            await _recordSecurityEvent(
              eventType: 'AUTO_LOCK',
              actor: matched.name,
              detail:
                  'Session expired after $_autoLockMinutes min of inactivity.',
            );
          }
        }
      }
    }

    _notifications.setAudioEnabled(_enablePlatformServices);
    if (_enablePlatformServices) {
      await _notifications.initialize();
      await _tray.initialize(
        minimizeToTrayOnClose: _syncConfig.minimizeToTrayOnClose,
        startHidden: startInBackground,
      );
    }

    _alertSub = _notifications.inAppAlerts.listen(_handleTriggeredAlert);
    _tapSub = _notifications.tappedTenderIds.listen((tenderId) {
      selectTender(tenderId);
    });

    if (_enablePlatformServices) {
      await _notifications.syncScheduledNotifications(_allItems);
      await _checkDueReminders();

      _schedulerTimer?.cancel();
      _schedulerTimer = Timer.periodic(
        const Duration(seconds: 15),
        (_) => _checkDueReminders(),
      );

      _backgroundSyncTimer?.cancel();
      _backgroundSyncTimer = Timer.periodic(
        const Duration(minutes: 2),
        (_) {
          if (_syncConfig.isConfigured && _syncConfig.autoSync) {
            unawaited(syncNow());
          }
        },
      );
    }

    await runLifecycleMaintenance();

    _isLoading = false;
    if (activeItems.isNotEmpty) {
      _selectedTenderId = activeItems.first.id;
    }
    if (isAuthenticated) {
      _resetIdleLockTimer();
    }
    notifyListeners();

    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
  }

  /// First-time onboarding: registers the primary Admin account when no
  /// profiles exist yet. Enforces strong password and strong 4-8 digit PIN.
  Future<({bool ok, String message})> registerInitialAdmin({
    required String name,
    required String username,
    required String mobileNumber,
    String email = '',
    required String password,
    required String confirmPassword,
    required String pin,
  }) async {
    if (_userProfiles.isNotEmpty) {
      return (ok: false, message: 'Admin profile is already registered.');
    }
    final cleanName = SecurityService.sanitizeText(name);
    if (cleanName.length < 2) {
      return (ok: false, message: 'Please enter a valid Name.');
    }
    final cleanUsername = SecurityService.sanitizeText(username).trim();
    if (!RegExp(r'^[a-zA-Z0-9._-]{3,32}$').hasMatch(cleanUsername)) {
      return (
        ok: false,
        message: 'Username must be 3-32 characters (letters, numbers, . _ -).',
      );
    }
    final cleanMobile = SecurityService.sanitizeText(mobileNumber).trim();
    final mobileCheck = SecurityService.validateIndianMobile(cleanMobile);
    if (!mobileCheck.valid) {
      return (ok: false, message: mobileCheck.reason);
    }
    final cleanEmail = SecurityService.sanitizeText(email).trim();
    final emailCheck = SecurityService.validateOptionalEmail(cleanEmail);
    if (!emailCheck.valid) {
      return (ok: false, message: emailCheck.reason);
    }
    final pwdCheck = SecurityService.validateStrongPassword(password);
    if (!pwdCheck.valid) {
      return (ok: false, message: pwdCheck.reason);
    }
    if (password != confirmPassword) {
      return (ok: false, message: 'Password and Confirm Password do not match.');
    }
    final pinCheck = SecurityService.validateStrongPin(pin);
    if (!pinCheck.valid) {
      return (ok: false, message: pinCheck.reason);
    }

    final masterKey = SecurityService.generateMasterKey();
    final admin = UserProfile.createSecureProfile(
      id: 'profile_admin',
      name: cleanName,
      username: cleanUsername,
      contact: cleanEmail,
      phone: cleanMobile,
      role: UserRole.admin,
      rawPassword: password,
      rawPin: pin.trim(),
      isPrimaryAdmin: true,
      rawMasterKey: masterKey,
    );

    _userProfiles = [admin];
    _currentUser = admin;
    _lastUserId = admin.id;
    _authNotice = null;
    _pendingAdminMasterKey = masterKey;
    await _storage.saveUserProfiles(_userProfiles);
    await _storage.saveLastUserId(admin.id);
    await _persistSessionActivity(force: true);
    await _recordSecurityEvent(
      eventType: 'ADMIN_CREATED',
      actor: admin.name,
      detail: 'Primary Admin profile registered with encrypted credentials & private recovery key.',
    );
    _resetIdleLockTimer();
    notifyListeners();
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return (ok: true, message: 'Admin profile registered. Welcome, ${admin.name}!');
  }

  /// Authenticates by Username, Mail ID, or Mobile Number using either
  /// PIN Lock ([usePin] = true) or Password ([usePin] = false).
  Future<({bool ok, String message})> authenticateWithId({
    required String identifier,
    required String secret,
    bool usePin = true,
  }) async {
    if (isLoginLockedOut) {
      final secs = _lockoutUntil!.difference(DateTime.now()).inSeconds + 1;
      await _recordSecurityEvent(
        eventType: 'RATE_LIMIT_BLOCK',
        actor: SecurityService.sanitizeText(identifier),
        detail: 'Blocked login attempt during active rate-limit lockout (${secs}s remaining).',
      );
      return (
        ok: false,
        message: 'Too many failed attempts. Try again in ${secs}s.',
      );
    }

    final idCheck = SecurityService.validateIdentifier(identifier);
    if (!idCheck.valid) {
      return (ok: false, message: idCheck.reason);
    }

    if (usePin && !RegExp(r'^\d{4,8}$').hasMatch(secret.trim())) {
      return (ok: false, message: 'Enter your 4 to 8 digit PIN lock.');
    }
    if (!usePin && secret.isEmpty) {
      return (ok: false, message: 'Enter your password.');
    }

    final idx = _userProfiles.indexWhere(
      (u) => u.isActive && u.matchesIdentifier(identifier),
    );
    final profile = idx >= 0 ? _userProfiles[idx] : null;
    final verified = profile != null &&
        (usePin ? profile.verifyPin(secret.trim()) : profile.verifyPassword(secret));

    if (!verified) {
      _failedLoginAttempts++;
      if (_failedLoginAttempts >= 5) {
        _lockoutCount++;
        final lockoutSecs = _lockoutCount >= 3
            ? 600
            : (_lockoutCount == 2 ? 120 : 30);
        _lockoutUntil = DateTime.now().add(Duration(seconds: lockoutSecs));
        _failedLoginAttempts = 0;
        await _storage.saveLoginRateLimit(
          failedAttempts: _failedLoginAttempts,
          lockoutCount: _lockoutCount,
          lockoutUntil: _lockoutUntil,
        );
        await _recordSecurityEvent(
          eventType: 'LOGIN_LOCKOUT',
          actor: SecurityService.sanitizeText(identifier),
          detail: '5 failed attempts. Account locked for ${lockoutSecs}s (escalation #$_lockoutCount).',
        );
        notifyListeners();
        return (
          ok: false,
          message:
              'Security Lockout: 5 invalid attempts. Wait $lockoutSecs seconds.',
        );
      }
      await _storage.saveLoginRateLimit(
        failedAttempts: _failedLoginAttempts,
        lockoutCount: _lockoutCount,
        lockoutUntil: _lockoutUntil,
      );
      await _recordSecurityEvent(
        eventType: 'LOGIN_FAILED',
        actor: SecurityService.sanitizeText(identifier),
        detail:
            'Failed ${usePin ? 'PIN' : 'Password'} attempt ($_failedLoginAttempts/5).',
      );
      notifyListeners();
      return (
        ok: false,
        message:
            'Invalid ID or ${usePin ? 'PIN Lock' : 'Password'} (${5 - _failedLoginAttempts} attempt(s) left).',
      );
    }

    // Upgrade legacy SHA-256 secret hashes to PBKDF2-HMAC-SHA256 automatically on sign-in
    var activeProfile = profile;
    if (usePin && !SecurityService.isPbkdf2Hash(profile.pinHash)) {
      final newSalt = SecurityService.generateSalt();
      activeProfile = profile.copyWith(
        pinSalt: newSalt,
        pinHash: SecurityService.hashPasscode(secret.trim(), newSalt),
      );
    } else if (!usePin && !SecurityService.isPbkdf2Hash(profile.passwordHash)) {
      final newSalt = SecurityService.generateSalt();
      activeProfile = profile.copyWith(
        passwordSalt: newSalt,
        passwordHash: SecurityService.hashPasscode(secret, newSalt),
      );
    }
    if (!identical(activeProfile, profile) && idx >= 0) {
      _userProfiles[idx] = activeProfile;
      await _storage.saveUserProfiles(_userProfiles);
    }

    _failedLoginAttempts = 0;
    _lockoutCount = 0;
    _lockoutUntil = null;
    await _storage.saveLoginRateLimit(
      failedAttempts: 0,
      lockoutCount: 0,
      lockoutUntil: null,
    );
    _authNotice = null;
    _currentUser = activeProfile;
    _lastUserId = activeProfile.id;
    await _storage.saveLastUserId(activeProfile.id);
    await _persistSessionActivity(force: true);
    await _recordSecurityEvent(
      eventType: 'LOGIN_SUCCESS',
      actor: activeProfile.name,
      detail: 'Authenticated via ${usePin ? 'PIN Lock' : 'Password'} (${activeProfile.role.label}).',
    );
    _resetIdleLockTimer();
    notifyListeners();
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return (
      ok: true,
      message: 'Signed in as ${activeProfile.name} (${activeProfile.role.label}).',
    );
  }

  void lockSession({bool dueToInactivity = false}) {
    final prevUser = _currentUser;
    _idleLockTimer?.cancel();
    _idleLockTimer = null;
    _currentUser = null;
    _lastActivityAt = null;
    _lastPersistedActivityAt = null;
    unawaited(_storage.saveActiveSession(userId: null));
    if (dueToInactivity && prevUser != null) {
      unawaited(
        _recordSecurityEvent(
          eventType: 'AUTO_LOCK',
          actor: prevUser.name,
          detail: 'Session locked automatically after $_autoLockMinutes min of inactivity.',
        ),
      );
    }
    notifyListeners();
  }

  void recordUserActivity({bool forcePersist = false, DateTime? referenceNow}) {
    if (!isAuthenticated) return;
    _resetIdleLockTimer();
    unawaited(_persistSessionActivity(force: forcePersist, referenceNow: referenceNow));
  }

  Future<void> _persistSessionActivity({
    bool force = false,
    DateTime? referenceNow,
  }) async {
    final user = _currentUser;
    if (user == null) return;
    final now = referenceNow ?? DateTime.now();
    _lastActivityAt = now;
    if (!force &&
        _lastPersistedActivityAt != null &&
        now.difference(_lastPersistedActivityAt!).inSeconds < 10) {
      return;
    }
    _lastPersistedActivityAt = now;
    await _storage.saveActiveSession(userId: user.id, lastActivityAt: now);
  }

  void checkInactivityOnResume({DateTime? referenceNow}) {
    if (!isAuthenticated || _autoLockMinutes <= 0) return;
    final now = referenceNow ?? DateTime.now();
    final last = _lastActivityAt;
    if (last != null &&
        now.difference(last) >= Duration(minutes: _autoLockMinutes)) {
      lockSession(dueToInactivity: true);
    } else {
      recordUserActivity(forcePersist: true, referenceNow: now);
      if (_enablePlatformServices &&
          _syncConfig.isConfigured &&
          _syncConfig.autoSync) {
        unawaited(syncNow());
      }
    }
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    _autoLockMinutes = minutes;
    await _storage.saveAutoLockMinutes(minutes);
    if (minutes <= 0) {
      _idleLockTimer?.cancel();
      _idleLockTimer = null;
    } else {
      _resetIdleLockTimer();
    }
    await _recordSecurityEvent(
      eventType: 'SECURITY_POLICY',
      actor: _currentUser?.name ?? 'Admin',
      detail: minutes <= 0
          ? 'Disabled automatic idle session lock.'
          : 'Set idle session auto-lock to $minutes minute(s).',
    );
    notifyListeners();
  }

  void _resetIdleLockTimer() {
    _idleLockTimer?.cancel();
    if (!_enablePlatformServices || _autoLockMinutes <= 0 || !isAuthenticated) {
      return;
    }
    _idleLockTimer = Timer(
      Duration(minutes: _autoLockMinutes),
      () => lockSession(dueToInactivity: true),
    );
  }

  Future<void> _recordSecurityEvent({
    required String eventType,
    required String actor,
    required String detail,
  }) async {
    final entry = SecurityAuditEntry(
      eventType: eventType,
      actor: actor.isEmpty ? 'System' : actor,
      detail: detail,
      timestamp: DateTime.now(),
    );
    _securityAuditLogs = [entry, ..._securityAuditLogs];
    if (_securityAuditLogs.length > 50) {
      _securityAuditLogs = _securityAuditLogs.sublist(0, 50);
    }
    await _storage.saveSecurityAuditLogs(_securityAuditLogs);
  }

  Future<({bool ok, String message})> changeOwnPin({
    required String currentPin,
    required String newPin,
  }) async {
    final user = _currentUser;
    if (user == null) return (ok: false, message: 'Not signed in.');
    if (!user.verifyPin(currentPin.trim())) {
      return (ok: false, message: 'Current PIN is incorrect.');
    }
    final pinCheck = SecurityService.validateStrongPin(newPin);
    if (!pinCheck.valid) {
      return (ok: false, message: pinCheck.reason);
    }

    final newSalt = SecurityService.generateSalt();
    final newHash = SecurityService.hashPasscode(newPin.trim(), newSalt);
    final updated = user.copyWith(
      pinSalt: newSalt,
      pinHash: newHash,
      mustResetPin: false,
      updatedAt: DateTime.now(),
    );

    final idx = _userProfiles.indexWhere((u) => u.id == user.id);
    if (idx >= 0) {
      _userProfiles[idx] = updated;
      _currentUser = updated;
      await _storage.saveUserProfiles(_userProfiles);
      await _recordSecurityEvent(
        eventType: 'PIN_UPDATED',
        actor: updated.name,
        detail: 'Updated PIN lock securely.',
      );
      notifyListeners();
      if (_enablePlatformServices &&
          _syncConfig.isConfigured &&
          _syncConfig.autoSync) {
        unawaited(syncNow());
      }
    }
    return (ok: true, message: 'PIN lock updated securely.');
  }

  Future<({bool ok, String message})> changeOwnPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _currentUser;
    if (user == null) return (ok: false, message: 'Not signed in.');
    if (!user.verifyPassword(currentPassword)) {
      return (ok: false, message: 'Current password is incorrect.');
    }
    final pwdCheck = SecurityService.validateStrongPassword(newPassword);
    if (!pwdCheck.valid) {
      return (ok: false, message: pwdCheck.reason);
    }

    final newSalt = SecurityService.generateSalt();
    final newHash = SecurityService.hashPasscode(newPassword, newSalt);
    final updated = user.copyWith(
      passwordSalt: newSalt,
      passwordHash: newHash,
      mustResetPassword: false,
      updatedAt: DateTime.now(),
    );

    final idx = _userProfiles.indexWhere((u) => u.id == user.id);
    if (idx >= 0) {
      _userProfiles[idx] = updated;
      _currentUser = updated;
      await _storage.saveUserProfiles(_userProfiles);
      await _recordSecurityEvent(
        eventType: 'PASSWORD_UPDATED',
        actor: updated.name,
        detail: 'Updated password securely.',
      );
      notifyListeners();
      if (_enablePlatformServices &&
          _syncConfig.isConfigured &&
          _syncConfig.autoSync) {
        unawaited(syncNow());
      }
    }
    return (ok: true, message: 'Password updated securely.');
  }

  /// Verifies the Admin ID + private Master Key before allowing recovery reset.
  Future<({bool ok, String message})> verifyAdminMasterKey({
    required String identifier,
    required String masterKey,
  }) async {
    final cleanId = SecurityService.sanitizeText(identifier).trim();
    if (cleanId.isEmpty) {
      return (ok: false, message: 'Enter Admin Username, Mail ID, or Mobile Number.');
    }
    if (masterKey.trim().isEmpty) {
      return (ok: false, message: 'Enter your private Admin Master Key.');
    }
    final idx = _userProfiles.indexWhere(
      (u) => u.isActive && u.role == UserRole.admin && u.matchesIdentifier(cleanId),
    );
    if (idx < 0) {
      return (ok: false, message: 'No Admin account matches that ID.');
    }
    final admin = _userProfiles[idx];
    if (!admin.verifyMasterKey(masterKey)) {
      await _recordSecurityEvent(
        eventType: 'MASTER_KEY_FAILED',
        actor: admin.name,
        detail: 'Invalid Admin Master Key recovery attempt.',
      );
      return (ok: false, message: 'Invalid Admin Master Key.');
    }
    return (ok: true, message: 'Master Key verified. Create your new Password and PIN.');
  }

  /// Recovers Admin Password & PIN with current Master Key, invalidates the old
  /// Master Key immediately, and issues a brand-new encrypted Master Key.
  Future<({bool ok, String message, String? newMasterKey})>
      resetAdminCredentialsWithMasterKey({
    required String identifier,
    required String masterKey,
    required String newPassword,
    required String confirmPassword,
    required String newPin,
    required String confirmPin,
  }) async {
    final check = await verifyAdminMasterKey(
      identifier: identifier,
      masterKey: masterKey,
    );
    if (!check.ok) {
      return (ok: false, message: check.message, newMasterKey: null);
    }

    final pwdCheck = SecurityService.validateStrongPassword(newPassword);
    if (!pwdCheck.valid) {
      return (ok: false, message: pwdCheck.reason, newMasterKey: null);
    }
    if (newPassword != confirmPassword) {
      return (
        ok: false,
        message: 'New Password and Confirm Password do not match.',
        newMasterKey: null,
      );
    }
    final pinCheck = SecurityService.validateStrongPin(newPin);
    if (!pinCheck.valid) {
      return (ok: false, message: pinCheck.reason, newMasterKey: null);
    }
    if (newPin.trim() != confirmPin.trim()) {
      return (
        ok: false,
        message: 'New PIN and Confirm PIN do not match.',
        newMasterKey: null,
      );
    }

    final idx = _userProfiles.indexWhere(
      (u) => u.isActive && u.role == UserRole.admin && u.matchesIdentifier(identifier),
    );
    if (idx < 0) {
      return (ok: false, message: 'Admin profile not found.', newMasterKey: null);
    }

    final admin = _userProfiles[idx];
    final pwdSalt = SecurityService.generateSalt();
    final pwdHash = SecurityService.hashPasscode(newPassword, pwdSalt);
    final pinSalt = SecurityService.generateSalt();
    final pinHash = SecurityService.hashPasscode(newPin.trim(), pinSalt);
    final rotatedKey = SecurityService.generateMasterKey();
    final mkSalt = SecurityService.generateSalt();
    final mkHash = SecurityService.hashPasscode(rotatedKey, mkSalt);

    final updated = admin.copyWith(
      passwordSalt: pwdSalt,
      passwordHash: pwdHash,
      pinSalt: pinSalt,
      pinHash: pinHash,
      masterKeySalt: mkSalt,
      masterKeyHash: mkHash,
      updatedAt: DateTime.now(),
    );

    _userProfiles[idx] = updated;
    _currentUser = updated;
    _lastUserId = updated.id;
    _failedLoginAttempts = 0;
    _lockoutCount = 0;
    _lockoutUntil = null;
    _authNotice = null;
    _pendingAdminMasterKey = rotatedKey;

    await _storage.saveLoginRateLimit(
      failedAttempts: 0,
      lockoutCount: 0,
      lockoutUntil: null,
    );
    await _storage.saveUserProfiles(_userProfiles);
    await _storage.saveLastUserId(updated.id);
    await _persistSessionActivity(force: true);
    await _recordSecurityEvent(
      eventType: 'ADMIN_RECOVERY',
      actor: updated.name,
      detail: 'Admin credentials reset via Master Key and new recovery key issued.',
    );
    _resetIdleLockTimer();
    notifyListeners();
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return (
      ok: true,
      message: 'Password, PIN & Master Key updated! Save your new Master Key.',
      newMasterKey: rotatedKey,
    );
  }

  /// Mandatory first-time or Admin-triggered credential reset for Manager / Normal User.
  /// Shows only Password fields when Admin reset Password, only PIN fields when
  /// Admin reset PIN, or both on first-time employee onboarding.
  Future<({bool ok, String message})> completeFirstTimeCredentialSetup({
    String newPassword = '',
    String confirmPassword = '',
    String newPin = '',
    String? confirmPin,
  }) async {
    final user = _currentUser;
    if (user == null) return (ok: false, message: 'Not signed in.');

    final needsPwd = user.mustResetPassword ||
        (!user.mustResetPin && user.mustResetCredentials);
    final needsPin = user.mustResetPin ||
        (!user.mustResetPassword && user.mustResetCredentials);

    var updatedPwdSalt = user.passwordSalt;
    var updatedPwdHash = user.passwordHash;
    var updatedPinSalt = user.pinSalt;
    var updatedPinHash = user.pinHash;

    if (needsPwd) {
      final pwdCheck = SecurityService.validateStrongPassword(newPassword);
      if (!pwdCheck.valid) {
        return (ok: false, message: pwdCheck.reason);
      }
      if (newPassword != confirmPassword) {
        return (ok: false, message: 'Password and Confirm Password do not match.');
      }
      updatedPwdSalt = SecurityService.generateSalt();
      updatedPwdHash = SecurityService.hashPasscode(newPassword, updatedPwdSalt);
    }

    if (needsPin) {
      final pinCheck = SecurityService.validateStrongPin(newPin);
      if (!pinCheck.valid) {
        return (ok: false, message: pinCheck.reason);
      }
      if (confirmPin != null && newPin.trim() != confirmPin.trim()) {
        return (ok: false, message: 'PIN and Confirm PIN do not match.');
      }
      updatedPinSalt = SecurityService.generateSalt();
      updatedPinHash = SecurityService.hashPasscode(newPin.trim(), updatedPinSalt);
    }

    final updated = user.copyWith(
      passwordSalt: updatedPwdSalt,
      passwordHash: updatedPwdHash,
      pinSalt: updatedPinSalt,
      pinHash: updatedPinHash,
      mustResetCredentials: false,
      mustResetPassword: false,
      mustResetPin: false,
      updatedAt: DateTime.now(),
    );

    final idx = _userProfiles.indexWhere((u) => u.id == user.id);
    if (idx >= 0) {
      _userProfiles[idx] = updated;
      _currentUser = updated;
      await _storage.saveUserProfiles(_userProfiles);
      notifyListeners();
      if (_enablePlatformServices &&
          _syncConfig.isConfigured &&
          _syncConfig.autoSync) {
        unawaited(syncNow());
      }
    }
    return (
      ok: true,
      message: 'New private credentials saved! Welcome, ${updated.name}.',
    );
  }

  Future<({bool ok, String message})> createCustomUser({
    required String name,
    required String username,
    required String mobileNumber,
    String email = '',
    required UserRole role,
    required String password,
    required String pin,
  }) async {
    if (!canManageUsers) {
      return (ok: false, message: 'Permission denied: Admin required.');
    }
    if (role == UserRole.admin) {
      return (
        ok: false,
        message: 'Only Manager Profile or Normal User Profile can be created.',
      );
    }
    final cleanName = SecurityService.sanitizeText(name);
    if (cleanName.length < 2) {
      return (ok: false, message: 'Enter a valid user name.');
    }
    final cleanUsername = SecurityService.sanitizeText(username).trim();
    if (!RegExp(r'^[a-zA-Z0-9._-]{3,32}$').hasMatch(cleanUsername)) {
      return (
        ok: false,
        message: 'Username must be 3-32 characters (letters, numbers, . _ -).',
      );
    }
    final cleanMobile = SecurityService.sanitizeText(mobileNumber).trim();
    final mobileCheck = SecurityService.validateIndianMobile(cleanMobile);
    if (!mobileCheck.valid) {
      return (ok: false, message: mobileCheck.reason);
    }
    final cleanEmail = SecurityService.sanitizeText(email).trim();
    final emailCheck = SecurityService.validateOptionalEmail(cleanEmail);
    if (!emailCheck.valid) {
      return (ok: false, message: emailCheck.reason);
    }
    if (_userProfiles.any(
      (u) =>
          u.username.trim().toLowerCase() == cleanUsername.toLowerCase() ||
          u.phone.trim() == cleanMobile ||
          (cleanEmail.isNotEmpty &&
              u.contact.trim().toLowerCase() == cleanEmail.toLowerCase()),
    )) {
      return (
        ok: false,
        message: 'Username, Mail ID, or Mobile Number already exists.',
      );
    }
    final pwdCheck = SecurityService.validateStrongPassword(password);
    if (!pwdCheck.valid) {
      return (ok: false, message: pwdCheck.reason);
    }
    final pinCheck = SecurityService.validateStrongPin(pin);
    if (!pinCheck.valid) {
      return (ok: false, message: pinCheck.reason);
    }

    final created = UserProfile.createSecureProfile(
      id: 'user_${_uuid.v4()}',
      name: cleanName,
      username: cleanUsername,
      contact: cleanEmail,
      phone: cleanMobile,
      role: role,
      rawPassword: password,
      rawPin: pin.trim(),
      isPrimaryAdmin: false,
      mustResetCredentials: true,
      mustResetPassword: true,
      mustResetPin: true,
    );
    _userProfiles = [..._userProfiles, created];
    await _storage.saveUserProfiles(_userProfiles);
    await _recordSecurityEvent(
      eventType: 'EMPLOYEE_CREATED',
      actor: _currentUser?.name ?? 'Admin',
      detail: 'Created ${created.name} (${role.label}).',
    );
    notifyListeners();
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return (ok: true, message: 'Created ${created.name} (${role.label}).');
  }

  Future<({bool ok, String message})> renameUser({
    required String userId,
    required String newName,
  }) async {
    if (!canManageUsers) {
      return (ok: false, message: 'Permission denied: Admin required.');
    }
    final clean = SecurityService.sanitizeText(newName);
    if (clean.length < 2) {
      return (ok: false, message: 'Enter a valid name (2+ characters).');
    }
    final idx = _userProfiles.indexWhere((u) => u.id == userId);
    if (idx < 0) return (ok: false, message: 'User not found.');
    _userProfiles[idx] = _userProfiles[idx].copyWith(name: clean);
    if (_currentUser?.id == userId) {
      _currentUser = _userProfiles[idx];
    }
    await _storage.saveUserProfiles(_userProfiles);
    notifyListeners();
    return (ok: true, message: 'Renamed user to $clean.');
  }

  Future<({bool ok, String message})> toggleUserActive(String userId) async {
    if (!canManageUsers) {
      return (ok: false, message: 'Permission denied: Admin required.');
    }
    if (_currentUser?.id == userId) {
      return (ok: false, message: 'You cannot deactivate your own active session.');
    }
    final idx = _userProfiles.indexWhere((u) => u.id == userId);
    if (idx < 0) return (ok: false, message: 'User not found.');
    final target = _userProfiles[idx];
    if (target.isPrimaryAdmin) {
      return (ok: false, message: 'Primary Admin profile cannot be disabled.');
    }
    _userProfiles[idx] = target.copyWith(isActive: !target.isActive);
    await _storage.saveUserProfiles(_userProfiles);
    notifyListeners();
    return (
      ok: true,
      message: '${target.name} is now ${_userProfiles[idx].isActive ? 'Active' : 'Disabled'}.',
    );
  }

  Future<({bool ok, String message})> resetUserPin({
    required String userId,
    required String newPin,
  }) async {
    if (!canResetEmployeeCredentials) {
      return (ok: false, message: 'Permission denied.');
    }
    final idx = _userProfiles.indexWhere((u) => u.id == userId);
    if (idx < 0) return (ok: false, message: 'User not found.');
    if (!canResetCredentialsFor(_userProfiles[idx])) {
      return (
        ok: false,
        message: 'Permission denied: cannot reset credentials for this role.',
      );
    }
    final pinCheck = SecurityService.validateStrongPin(newPin);
    if (!pinCheck.valid) {
      return (ok: false, message: pinCheck.reason);
    }
    final newSalt = SecurityService.generateSalt();
    final newHash = SecurityService.hashPasscode(newPin.trim(), newSalt);
    _userProfiles[idx] = _userProfiles[idx].copyWith(
      pinSalt: newSalt,
      pinHash: newHash,
      mustResetPin: true,
      mustResetCredentials: true,
      updatedAt: DateTime.now(),
    );
    final targetName = _userProfiles[idx].name;
    await _storage.saveUserProfiles(_userProfiles);
    await _recordSecurityEvent(
      eventType: 'EMPLOYEE_PIN_RESET',
      actor: _currentUser?.name ?? 'Admin',
      detail: 'Admin issued temporary PIN reset for $targetName.',
    );
    if (_currentUser?.id == userId) {
      _authNotice =
          'Your PIN was updated by Admin. Sign in with your new PIN to set a private PIN.';
      lockSession();
    } else {
      notifyListeners();
    }
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return (
      ok: true,
      message:
          'Temporary PIN set for $targetName. They will set a private PIN on next sign-in.',
    );
  }

  Future<({bool ok, String message})> resetUserPassword({
    required String userId,
    required String newPassword,
  }) async {
    if (!canResetEmployeeCredentials) {
      return (ok: false, message: 'Permission denied.');
    }
    final idx = _userProfiles.indexWhere((u) => u.id == userId);
    if (idx < 0) return (ok: false, message: 'User not found.');
    if (!canResetCredentialsFor(_userProfiles[idx])) {
      return (
        ok: false,
        message: 'Permission denied: cannot reset credentials for this role.',
      );
    }
    final pwdCheck = SecurityService.validateStrongPassword(newPassword);
    if (!pwdCheck.valid) {
      return (ok: false, message: pwdCheck.reason);
    }
    final newSalt = SecurityService.generateSalt();
    final newHash = SecurityService.hashPasscode(newPassword, newSalt);
    _userProfiles[idx] = _userProfiles[idx].copyWith(
      passwordSalt: newSalt,
      passwordHash: newHash,
      mustResetPassword: true,
      mustResetCredentials: true,
      updatedAt: DateTime.now(),
    );
    final targetName = _userProfiles[idx].name;
    await _storage.saveUserProfiles(_userProfiles);
    await _recordSecurityEvent(
      eventType: 'EMPLOYEE_PWD_RESET',
      actor: _currentUser?.name ?? 'Admin',
      detail: 'Admin issued temporary Password reset for $targetName.',
    );
    if (_currentUser?.id == userId) {
      _authNotice =
          'Your password was updated by Admin. Sign in with your new password to set a private password.';
      lockSession();
    } else {
      notifyListeners();
    }
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return (
      ok: true,
      message:
          'Temporary Password set for $targetName. They will set a private Password on next sign-in.',
    );
  }

  /// Admin-only complete workspace wipe (password-only verification, never PIN).
  Future<({bool ok, String message})> terminateCompleteDatabase({
    required String adminPassword,
  }) async {
    final user = _currentUser;
    if (user == null || currentRole != UserRole.admin) {
      return (ok: false, message: 'Permission denied: Admin login required.');
    }
    if (adminPassword.isEmpty || !user.verifyPassword(adminPassword)) {
      await _recordSecurityEvent(
        eventType: 'TERMINATE_DENIED',
        actor: user.name,
        detail: 'Invalid Admin password during complete database termination.',
      );
      return (
        ok: false,
        message: 'Incorrect Admin password. Database termination cancelled.',
      );
    }

    if (_syncConfig.isConfigured) {
      final remote = await _cloudSync.terminateWorkspace(
        config: _syncConfig,
        adminPassword: adminPassword,
      );
      if (!remote.ok) {
        return (ok: false, message: remote.message);
      }
      _syncConfig = _syncConfig.copyWith(
        workspaceEpochId: remote.epochId,
        lastTerminatedAt: remote.terminatedAt,
        lastSyncedAt: DateTime.now(),
      );
      await _storage.saveSyncConfig(_syncConfig);
    }

    _idleLockTimer?.cancel();
    _idleLockTimer = null;
    _allItems = [];
    _firedRuleKeys = {};
    _userProfiles = [];
    _deletedProfileIds.clear();
    _currentUser = null;
    _lastUserId = null;
    _pendingPopupAlert = null;
    _pendingAdminMasterKey = null;
    _authNotice = null;
    _selectedTenderId = null;
    _searchQuery = '';
    _categoryFilter = null;
    _listFilter = TenderListFilter.all;
    _failedLoginAttempts = 0;
    _lockoutCount = 0;
    _lockoutUntil = null;
    _securityAuditLogs = [];

    if (_enablePlatformServices) {
      await _notifications.syncScheduledNotifications(const []);
    }
    await _storage.clearAllAppData();
    notifyListeners();
    return (
      ok: true,
      message: 'Complete database terminated. Ready to create a new Admin account.',
    );
  }

  Future<({bool ok, String message})> deleteCustomUser(String userId) async {
    if (!canManageUsers) {
      return (ok: false, message: 'Permission denied: Admin required.');
    }
    final idx = _userProfiles.indexWhere((u) => u.id == userId);
    if (idx < 0) return (ok: false, message: 'User not found.');
    if (_userProfiles[idx].isPrimaryAdmin) {
      return (ok: false, message: 'Primary Admin profile cannot be deleted.');
    }
    if (_currentUser?.id == userId) {
      return (ok: false, message: 'Cannot delete currently signed-in user.');
    }
    final removedName = _userProfiles[idx].name;
    _userProfiles.removeAt(idx);
    _deletedProfileIds.add(userId);
    await _storage.saveUserProfiles(_userProfiles);
    await _recordSecurityEvent(
      eventType: 'EMPLOYEE_DELETED',
      actor: _currentUser?.name ?? 'Admin',
      detail: 'Deleted employee profile "$removedName".',
    );
    notifyListeners();
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return (ok: true, message: 'Removed user $removedName.');
  }

  Future<void> _checkDueReminders() async {
    final triggered = await _notifications.evaluateDueReminders(
      items: visibleItems,
      alreadyFiredKeys: _firedRuleKeys,
    );
    if (triggered.isNotEmpty) {
      await _storage.saveFiredRuleKeys(_firedRuleKeys);
    }
    await runLifecycleMaintenance();
  }

  Future<bool> runLifecycleMaintenance({DateTime? referenceNow}) async {
    final now = referenceNow ?? DateTime.now();
    bool changed = false;

    for (int i = 0; i < _allItems.length; i++) {
      final item = _allItems[i];
      if (item.isDeleted) continue;

      if (item.category.isAnnualAutoRollover) {
        if (item.isCompleted || now.isAfter(item.dueDateTime)) {
          _allItems[i] = item.rollOverToNextYear(referenceNow: now);
          changed = true;
        }
      } else {
        if (now.isAfter(item.dueDateTime)) {
          _allItems[i] = item.copyWith(
            updatedAt: now,
            deletedAt: now,
          );
          if (_selectedTenderId == item.id) {
            _selectedTenderId = null;
          }
          changed = true;
        }
      }
    }

    if (changed) {
      if (_selectedTenderId == null && activeItems.isNotEmpty) {
        _selectedTenderId = activeItems.first.id;
      }
      await _persistAndReschedule();
    }
    return changed;
  }

  void _handleTriggeredAlert(TriggeredAlertEvent event) {
    _pendingPopupAlert = event;
    notifyListeners();
  }

  void clearPendingPopupAlert() {
    _pendingPopupAlert = null;
    notifyListeners();
  }

  void setListFilter(TenderListFilter filter) {
    _listFilter = filter;
    notifyListeners();
  }

  void setCategoryFilter(TenderCategory? category) {
    _categoryFilter = category;
    notifyListeners();
  }

  void applyCategoryAndDurationFilter({
    TenderCategory? category,
    TenderListFilter listFilter = TenderListFilter.all,
  }) {
    _categoryFilter = category;
    _listFilter = listFilter;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void selectTender(String? id) {
    _selectedTenderId = id;
    notifyListeners();
  }

  Future<TenderItem> saveTender(TenderItem item) async {
    final now = DateTime.now();
    final idx = _allItems.indexWhere((e) => e.id == item.id);

    if (idx >= 0 && !canEditItem(_allItems[idx]) && _currentUser != null) {
      throw StateError(
        'Permission denied: you do not have access to edit this reminder.',
      );
    }

    final allowedShareTargets = {
      for (final u in shareableUsersForCurrentUser) u.id,
    };
    final List<String> sanitizedVisibleTo;
    if (currentRole == UserRole.admin || currentRole == UserRole.manager) {
      sanitizedVisibleTo = item.visibleToUserIds
          .where((id) =>
              allowedShareTargets.contains(id) ||
              (idx >= 0 && _allItems[idx].visibleToUserIds.contains(id)))
          .toSet()
          .toList();
    } else {
      sanitizedVisibleTo = idx >= 0
          ? _allItems[idx].visibleToUserIds
          : const [];
    }

    final sanitized = item.copyWith(
      title: SecurityService.sanitizeText(item.title),
      referenceNo: SecurityService.sanitizeText(item.referenceNo),
      clientName: SecurityService.sanitizeText(item.clientName),
      location: SecurityService.sanitizeText(item.location),
      customCategoryName: SecurityService.sanitizeText(item.customCategoryName),
      visibleToUserIds: sanitizedVisibleTo,
      createdByUserId: item.createdByUserId.isNotEmpty
          ? item.createdByUserId
          : (_currentUser?.id ?? 'profile_admin'),
      createdByName: item.createdByName.isNotEmpty
          ? item.createdByName
          : (_currentUser?.name ?? 'Meridian Admin'),
      updatedAt: now,
    );

    if (idx >= 0) {
      _allItems[idx] = sanitized;
    } else {
      _allItems.add(sanitized);
    }

    _selectedTenderId = sanitized.id;
    await _persistAndReschedule();
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return sanitized;
  }

  Future<void> toggleCompleted(TenderItem item) async {
    if (_currentUser != null && !canMarkComplete) return;
    if (item.category.isAnnualAutoRollover && !item.isCompleted) {
      await _saveSystemItem(item.rollOverToNextYear());
      return;
    }
    final nextStatus = item.status == TenderStatus.completed
        ? TenderStatus.active
        : TenderStatus.completed;
    await _saveSystemItem(item.copyWith(status: nextStatus));
    await runLifecycleMaintenance();
  }

  Future<void> _saveSystemItem(TenderItem item) async {
    final idx = _allItems.indexWhere((e) => e.id == item.id);
    if (idx < 0) return;
    _allItems[idx] = item.copyWith(updatedAt: DateTime.now());
    await _persistAndReschedule();
  }

  Future<bool> deleteTender(String id) async {
    final idx = _allItems.indexWhere((e) => e.id == id);
    if (idx < 0) return false;
    if (_currentUser != null && !canDeleteTenderItem(_allItems[idx])) {
      return false;
    }
    final now = DateTime.now();
    _allItems[idx] = _allItems[idx].copyWith(
      updatedAt: now,
      deletedAt: now,
    );
    if (_selectedTenderId == id) {
      _selectedTenderId = activeItems.isNotEmpty ? activeItems.first.id : null;
    }
    await _persistAndReschedule();
    if (_enablePlatformServices &&
        _syncConfig.isConfigured &&
        _syncConfig.autoSync) {
      unawaited(syncNow());
    }
    return true;
  }

  Future<bool> clearAllReminders() async {
    if (_currentUser != null && !canClearAll) return false;
    final now = DateTime.now();
    bool changed = false;
    for (int i = 0; i < _allItems.length; i++) {
      if (!_allItems[i].isDeleted) {
        _allItems[i] = _allItems[i].copyWith(
          updatedAt: now,
          deletedAt: now,
        );
        changed = true;
      }
    }
    _selectedTenderId = null;
    if (changed) {
      await _persistAndReschedule();
      if (_syncConfig.isConfigured && _syncConfig.autoSync) {
        unawaited(syncNow());
      }
    }
    return true;
  }

  Future<void> snoozeAlert({
    required String tenderId,
    required Duration delay,
    bool tomorrowMorning = false,
  }) async {
    final idx = _allItems.indexWhere((e) => e.id == tenderId && !e.isDeleted);
    if (idx < 0) return;
    final item = _allItems[idx];

    final now = DateTime.now();
    final targetFire = tomorrowMorning
        ? DateTime(
            now.year,
            now.month,
            now.day + 1,
            _syncConfig.defaultNotifyHour,
            _syncConfig.defaultNotifyMinute,
          )
        : now.add(delay);

    final diffMinutes = item.dueDateTime.difference(targetFire).inMinutes;
    final snoozeRule = ReminderRule(
      id: 'snooze_${_uuid.v4()}',
      amount: diffMinutes < 0 ? 0 : diffMinutes,
      unit: ReminderOffsetUnit.minutes,
      useExactOffsetTime: true,
      customNote: 'Snoozed reminder',
    );

    await _saveSystemItem(
      item.copyWith(reminders: [...item.reminders, snoozeRule]),
    );
  }

  Future<void> updateSyncConfig(SyncConfig config) async {
    _syncConfig = config;
    _tray.setMinimizeToTray(config.minimizeToTrayOnClose);
    await _storage.saveSyncConfig(config);
    notifyListeners();
  }

  Future<({bool ok, String message})> testCloudConnection(
    SyncConfig config,
  ) async {
    return _cloudSync.testConnection(config);
  }

  Future<CloudSyncResult> syncNow() async {
    if (_isSyncing) {
      return CloudSyncResult(
        success: false,
        message: 'Sync already in progress.',
        mergedItems: _allItems,
      );
    }

    _isSyncing = true;
    _syncStatusMessage = 'Syncing with Render + Turso...';
    notifyListeners();

    final result = await _cloudSync.sync(_allItems, _syncConfig);
    var finalResult = result;

    if (result.success && result.workspaceTerminated) {
      final profileSync = await _cloudSync.syncProfiles(
        localProfiles: const [],
        config: _syncConfig,
      );
      final newEpoch = profileSync.epochId.isNotEmpty
          ? profileSync.epochId
          : result.epochId;
      final newTerminatedAt = profileSync.terminatedAt.isNotEmpty
          ? profileSync.terminatedAt
          : result.terminatedAt;

      _idleLockTimer?.cancel();
      _idleLockTimer = null;
      _allItems = List<TenderItem>.from(result.mergedItems);
      _firedRuleKeys = {};
      _userProfiles = profileSync.ok
          ? List<UserProfile>.from(profileSync.profiles)
          : <UserProfile>[];
      _deletedProfileIds.clear();
      _currentUser = null;
      _lastUserId = null;
      _pendingPopupAlert = null;
      _pendingAdminMasterKey = null;
      _selectedTenderId = null;
      _failedLoginAttempts = 0;
      _lockoutCount = 0;
      _lockoutUntil = null;
      _securityAuditLogs = [];
      _authNotice = _userProfiles.isEmpty
          ? 'Database was terminated by Admin. Create a new Admin profile to start fresh.'
          : 'Database was reset by Admin. Please sign in again.';

      await _storage.clearAllAppData();
      if (_allItems.isNotEmpty) {
        await _storage.saveTenders(_allItems);
      }
      if (_userProfiles.isNotEmpty) {
        await _storage.saveUserProfiles(_userProfiles);
      }
      _syncConfig = _syncConfig.copyWith(
        workspaceEpochId: newEpoch,
        lastTerminatedAt: newTerminatedAt,
        lastSyncedAt: DateTime.now(),
      );
      await _storage.saveSyncConfig(_syncConfig);
      if (_enablePlatformServices) {
        await _notifications.syncScheduledNotifications(_allItems);
      }
      _lastSyncOk = true;
      _syncStatusMessage =
          'Workspace database reset from Turso (${_userProfiles.length} profile(s), ${_allItems.where((e) => !e.isDeleted).length} reminder(s)).';
      _isSyncing = false;
      notifyListeners();
      return CloudSyncResult(
        success: true,
        message: _syncStatusMessage!,
        mergedItems: _allItems,
        workspaceTerminated: true,
        epochId: newEpoch,
        terminatedAt: newTerminatedAt,
      );
    }

    _allItems = result.mergedItems;

    if (result.success) {
      final profileSync = await _cloudSync.syncProfiles(
        localProfiles: _userProfiles,
        config: _syncConfig,
        deletedIds: List<String>.from(_deletedProfileIds),
      );
      if (profileSync.ok && profileSync.workspaceTerminated) {
        _idleLockTimer?.cancel();
        _idleLockTimer = null;
        _allItems = <TenderItem>[];
        _firedRuleKeys = {};
        _userProfiles = List<UserProfile>.from(profileSync.profiles);
        _deletedProfileIds.clear();
        _currentUser = null;
        _lastUserId = null;
        _pendingPopupAlert = null;
        _pendingAdminMasterKey = null;
        _selectedTenderId = null;
        _securityAuditLogs = [];
        _authNotice = _userProfiles.isEmpty
            ? 'Database was terminated by Admin. Create a new Admin profile to start fresh.'
            : 'Database was reset by Admin. Please sign in again.';
        await _storage.clearAllAppData();
        if (_userProfiles.isNotEmpty) {
          await _storage.saveUserProfiles(_userProfiles);
        }
        _syncConfig = _syncConfig.copyWith(
          workspaceEpochId: profileSync.epochId,
          lastTerminatedAt: profileSync.terminatedAt,
          lastSyncedAt: DateTime.now(),
        );
        await _storage.saveSyncConfig(_syncConfig);
        if (_enablePlatformServices) {
          await _notifications.syncScheduledNotifications(const []);
        }
        _lastSyncOk = true;
        _syncStatusMessage = _authNotice;
        _isSyncing = false;
        notifyListeners();
        return CloudSyncResult(
          success: true,
          message: _syncStatusMessage!,
          mergedItems: _allItems,
          workspaceTerminated: true,
          epochId: profileSync.epochId,
          terminatedAt: profileSync.terminatedAt,
        );
      }
      if (profileSync.ok) {
        if (profileSync.epochId.isNotEmpty &&
            profileSync.epochId != _syncConfig.workspaceEpochId) {
          _syncConfig = _syncConfig.copyWith(
            workspaceEpochId: profileSync.epochId,
            lastTerminatedAt: profileSync.terminatedAt,
          );
        }
        _deletedProfileIds.clear();
        _userProfiles = profileSync.profiles;
        await _storage.saveUserProfiles(_userProfiles);
        if (_currentUser != null) {
          UserProfile? matched;
          for (final u in _userProfiles) {
            if (u.id == _currentUser!.id) {
              matched = u;
              break;
            }
          }
          if (matched == null || !matched.isActive) {
            _authNotice = 'Your profile was removed or deactivated by Admin.';
            lockSession();
          } else {
            final secretsChanged =
                matched.passwordHash != _currentUser!.passwordHash ||
                    matched.pinHash != _currentUser!.pinHash ||
                    (!_currentUser!.mustResetPassword &&
                        matched.mustResetPassword) ||
                    (!_currentUser!.mustResetPin && matched.mustResetPin);
            _currentUser = matched;
            if (secretsChanged) {
              _authNotice =
                  'Your password or PIN was changed by Admin. Please sign in with your new credentials.';
              lockSession();
            }
          }
        }
        final activeRemindersCount =
            _allItems.where((e) => !e.isDeleted).length;
        finalResult = CloudSyncResult(
          success: true,
          message:
              'Synced $activeRemindersCount active reminder(s) & ${_userProfiles.length} profile(s).',
          mergedItems: _allItems,
          pushedCount: result.pushedCount,
          pulledCount: result.pulledCount,
        );
      }
    }

    _lastSyncOk = finalResult.success;
    _syncStatusMessage = finalResult.message;

    if (finalResult.success) {
      _syncConfig = _syncConfig.copyWith(lastSyncedAt: DateTime.now());
      await _storage.saveSyncConfig(_syncConfig);
      await _persistAndReschedule();
    }

    _isSyncing = false;
    notifyListeners();
    return finalResult;
  }

  Future<void> sendTestNotification({
    NotificationTunePreset tunePreset = NotificationTunePreset.meridianBrass,
    String customTunePath = '',
    String customTuneBase64 = '',
  }) async {
    await _notifications.showTestPopup(
      tunePreset: tunePreset,
      customTunePath: customTunePath,
      customTuneBase64: customTuneBase64,
    );
  }

  Future<OfflineAlarmStatus> getOfflineAlarmStatus() {
    return _notifications.getOfflineAlarmStatus(
      expectedFutureCount: upcomingNotifications.length,
    );
  }

  Future<OfflineAlarmStatus> requestBackgroundAlarmPermissions() async {
    await _notifications.requestAllBackgroundPermissions(
      expectedFutureCount: upcomingNotifications.length,
    );
    await _notifications.syncScheduledNotifications(_allItems);
    notifyListeners();
    return _notifications.getOfflineAlarmStatus(
      expectedFutureCount: upcomingNotifications.length,
    );
  }

  Future<bool> isWindowsAutoStartEnabled() => _tray.isAutoStartEnabled();

  Future<bool> setWindowsAutoStartEnabled(bool enabled) async {
    final ok = await _tray.setAutoStartEnabled(enabled);
    notifyListeners();
    return ok;
  }

  Future<void> previewTune({
    required NotificationTunePreset preset,
    String customTunePath = '',
    String customTuneBase64 = '',
  }) async {
    await _notifications.previewTune(
      preset: preset,
      customTunePath: customTunePath,
      customTuneBase64: customTuneBase64,
    );
  }

  String exportBackupJson() => _storage.exportBackupJson(_allItems);

  Future<int> importBackupJson(String jsonText) async {
    final imported = _storage.parseBackupJson(jsonText);
    _allItems = CloudSyncService.mergeItems(_allItems, imported);
    await _persistAndReschedule();
    return imported.length;
  }

  Future<void> loadSampleConstructionTenders() async {
    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 17, 0);

    final due1 = todayEnd.add(const Duration(days: 1));
    final due2 = todayEnd.add(const Duration(days: 4));
    final due3 = DateTime(now.year, now.month, now.day + 7, 11, 30);
    final creatorId = _currentUser?.id ?? 'profile_admin';
    final creatorName = _currentUser?.name ?? 'Meridian Admin';

    final samples = [
      TenderItem(
        id: _uuid.v4(),
        title: 'NH-44 Four-Lane Widening & Culvert Package IV',
        referenceNo: 'MC/NHAI/2026-108',
        clientName: 'National Highways Authority (NHAI)',
        location: 'Sector 14–22 Corridor',
        category: TenderCategory.tenderReminder,
        dueDateTime: due1,
        beforeWindowLabel: '1 day before',
        beforeWindowMinutes: const Duration(days: 1).inMinutes,
        reminders: ReminderRule.generateSchedule(
          dueDateTime: due1,
          window: const Duration(days: 1),
          count: 3,
        ),
        createdByUserId: creatorId,
        createdByName: creatorName,
        createdAt: now,
        updatedAt: now,
      ),
      TenderItem(
        id: _uuid.v4(),
        title: 'Vendor & Subcontractor Milestone Payment Release',
        location: 'Head Office — Accounts & Billing',
        category: TenderCategory.paymentReminder,
        dueDateTime: due2,
        beforeWindowLabel: '7 days before',
        beforeWindowMinutes: const Duration(days: 7).inMinutes,
        reminders: ReminderRule.generateSchedule(
          dueDateTime: due2,
          window: const Duration(days: 7),
          count: 5,
        ),
        createdByUserId: creatorId,
        createdByName: creatorName,
        createdAt: now,
        updatedAt: now,
      ),
      TenderItem(
        id: _uuid.v4(),
        title: 'Structural Drawing Signature — Metro Elevated Depot',
        location: 'West Zone Consultancy Site',
        category: TenderCategory.drawingSignature,
        dueDateTime: due3,
        beforeWindowLabel: '7 days before',
        beforeWindowMinutes: const Duration(days: 7).inMinutes,
        reminders: ReminderRule.generateSchedule(
          dueDateTime: due3,
          window: const Duration(days: 7),
          count: 4,
        ),
        createdByUserId: creatorId,
        createdByName: creatorName,
        createdAt: now,
        updatedAt: now,
      ),
    ];

    _allItems = CloudSyncService.mergeItems(_allItems, samples);
    _selectedTenderId = _allItems.first.id;
    await _persistAndReschedule();
  }

  Future<void> _persistAndReschedule() async {
    await _storage.saveTenders(_allItems);
    await _notifications.syncScheduledNotifications(visibleItems);
    notifyListeners();
  }

  @override
  void dispose() {
    _schedulerTimer?.cancel();
    _idleLockTimer?.cancel();
    _backgroundSyncTimer?.cancel();
    _alertSub?.cancel();
    _tapSub?.cancel();
    _notifications.dispose();
    _tray.dispose();
    super.dispose();
  }
}
