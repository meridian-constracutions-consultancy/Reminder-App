import 'package:flutter/material.dart';
import '../services/security_service.dart';
import '../theme/meridian_theme.dart';

enum UserRole {
  admin('Admin', Icons.admin_panel_settings_rounded, MeridianColors.navyDeep),
  manager('Manager Profile', Icons.manage_accounts_rounded, MeridianColors.brass),
  normalUser('Normal User Profile', Icons.person_rounded, MeridianColors.cyanBlueprint);

  final String label;
  final IconData icon;
  final Color color;
  const UserRole(this.label, this.icon, this.color);

  bool get canCreateReminder => true;
  bool get canEditAnyReminder =>
      this == UserRole.admin || this == UserRole.manager;
  bool get canDeleteReminder =>
      this == UserRole.admin || this == UserRole.manager;
  bool get canDeleteAnyReminder => this == UserRole.admin;
  bool get canClearAllReminders => this == UserRole.admin;
  bool get canMarkComplete => this == UserRole.admin;
  bool get canManageUsers => this == UserRole.admin;
  bool get canViewEmployeeDirectory =>
      this == UserRole.admin || this == UserRole.manager;
  bool get canResetEmployeeCredentials =>
      this == UserRole.admin || this == UserRole.manager;
  bool get canConfigureSecurity => this == UserRole.admin;

  String get permissionSummary => switch (this) {
        UserRole.admin =>
          'Full control: Create, Edit all, Mark Complete, Delete any reminder, Manage Custom Users & Security',
        UserRole.manager =>
          'Operations control: Create, Edit own & user reminders, Delete only own reminders',
        UserRole.normalUser =>
          'Standard access: Create & edit only own reminders (No Delete)',
      };

  static UserRole fromString(String value) {
    return UserRole.values.firstWhere(
      (e) => e.name == value,
      orElse: () => UserRole.normalUser,
    );
  }
}

class UserProfile {
  final String id;
  final String name;
  final String username;
  final String contact; // Mail ID or Mobile Number
  final String phone;
  final UserRole role;
  final String passwordSalt;
  final String passwordHash;
  final String pinSalt;
  final String pinHash;
  final bool isPrimaryAdmin;
  final bool isActive;
  final bool mustResetCredentials;
  final bool mustResetPassword;
  final bool mustResetPin;
  final String masterKeySalt;
  final String masterKeyHash;
  final DateTime createdAt;
  final DateTime updatedAt;

  const UserProfile({
    required this.id,
    required this.name,
    required this.username,
    required this.contact,
    this.phone = '',
    required this.role,
    required this.passwordSalt,
    required this.passwordHash,
    required this.pinSalt,
    required this.pinHash,
    this.isPrimaryAdmin = false,
    this.isActive = true,
    this.mustResetCredentials = false,
    this.mustResetPassword = false,
    this.mustResetPin = false,
    this.masterKeySalt = '',
    this.masterKeyHash = '',
    required this.createdAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  bool get requiresCredentialReset =>
      mustResetCredentials || mustResetPassword || mustResetPin;

  String get displayEmail {
    if (contact.contains('@')) return contact;
    return 'Not provided';
  }

  String get displayPhone {
    if (phone.trim().isNotEmpty) return phone.trim();
    if (!contact.contains('@') && contact.trim().isNotEmpty) {
      return contact.trim();
    }
    return 'Not provided';
  }

  bool matchesIdentifier(String rawId) {
    final q = rawId.trim().toLowerCase();
    if (q.isEmpty) return false;
    return username.trim().toLowerCase() == q ||
        contact.trim().toLowerCase() == q ||
        (phone.trim().isNotEmpty && phone.trim().toLowerCase() == q);
  }

  bool canEditItem(
    String itemCreatorId, {
    UserRole? itemCreatorRole,
  }) {
    if (role == UserRole.admin) return true;
    if (role == UserRole.manager) {
      if (itemCreatorId == id) return true;
      return itemCreatorRole == UserRole.normalUser;
    }
    return itemCreatorId.isNotEmpty && itemCreatorId == id;
  }

  bool verifyPassword(String password) =>
      SecurityService.verifyPasscode(password, passwordSalt, passwordHash);

  bool verifyPin(String pin) =>
      SecurityService.verifyPasscode(pin, pinSalt, pinHash);

  bool verifyMasterKey(String rawKey) {
    if (role != UserRole.admin || masterKeyHash.isEmpty || masterKeySalt.isEmpty) {
      return false;
    }
    return SecurityService.verifyPasscode(
      rawKey.trim().toUpperCase(),
      masterKeySalt,
      masterKeyHash,
    );
  }

  UserProfile copyWith({
    String? name,
    String? username,
    String? contact,
    String? phone,
    UserRole? role,
    String? passwordSalt,
    String? passwordHash,
    String? pinSalt,
    String? pinHash,
    bool? isActive,
    bool? mustResetCredentials,
    bool? mustResetPassword,
    bool? mustResetPin,
    String? masterKeySalt,
    String? masterKeyHash,
    DateTime? updatedAt,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      username: username ?? this.username,
      contact: contact ?? this.contact,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      passwordSalt: passwordSalt ?? this.passwordSalt,
      passwordHash: passwordHash ?? this.passwordHash,
      pinSalt: pinSalt ?? this.pinSalt,
      pinHash: pinHash ?? this.pinHash,
      isPrimaryAdmin: isPrimaryAdmin,
      isActive: isActive ?? this.isActive,
      mustResetCredentials: mustResetCredentials ?? this.mustResetCredentials,
      mustResetPassword: mustResetPassword ?? this.mustResetPassword,
      mustResetPin: mustResetPin ?? this.mustResetPin,
      masterKeySalt: masterKeySalt ?? this.masterKeySalt,
      masterKeyHash: masterKeyHash ?? this.masterKeyHash,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'contact': contact,
        'phone': phone,
        'role': role.name,
        'passwordSalt': passwordSalt,
        'passwordHash': passwordHash,
        'pinSalt': pinSalt,
        'pinHash': pinHash,
        'isPrimaryAdmin': isPrimaryAdmin,
        'isActive': isActive,
        'mustResetCredentials': mustResetCredentials,
        'mustResetPassword': mustResetPassword,
        'mustResetPin': mustResetPin,
        'masterKeySalt': masterKeySalt,
        'masterKeyHash': masterKeyHash,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.now();
    return UserProfile(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'User',
      username: json['username'] as String? ?? '',
      contact: json['contact'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      role: UserRole.fromString(json['role'] as String? ?? ''),
      passwordSalt: json['passwordSalt'] as String? ?? '',
      passwordHash: json['passwordHash'] as String? ?? '',
      pinSalt: json['pinSalt'] as String? ?? '',
      pinHash: json['pinHash'] as String? ?? '',
      isPrimaryAdmin: json['isPrimaryAdmin'] as bool? ?? false,
      isActive: json['isActive'] as bool? ?? true,
      mustResetCredentials: json['mustResetCredentials'] as bool? ?? false,
      mustResetPassword: json['mustResetPassword'] as bool? ?? false,
      mustResetPin: json['mustResetPin'] as bool? ?? false,
      masterKeySalt: json['masterKeySalt'] as String? ?? '',
      masterKeyHash: json['masterKeyHash'] as String? ?? '',
      createdAt: created,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? created,
    );
  }

  static UserProfile createSecureProfile({
    required String id,
    required String name,
    required String username,
    required String contact,
    String phone = '',
    required UserRole role,
    required String rawPassword,
    required String rawPin,
    bool isPrimaryAdmin = false,
    bool mustResetCredentials = false,
    bool mustResetPassword = false,
    bool mustResetPin = false,
    String rawMasterKey = '',
  }) {
    final pwdSalt = SecurityService.generateSalt();
    final pwdHash = SecurityService.hashPasscode(rawPassword, pwdSalt);
    final pinSalt = SecurityService.generateSalt();
    final pinHash = SecurityService.hashPasscode(rawPin, pinSalt);
    final cleanMaster = rawMasterKey.trim().toUpperCase();
    final mkSalt =
        (role == UserRole.admin && cleanMaster.isNotEmpty)
            ? SecurityService.generateSalt()
            : '';
    final mkHash =
        (role == UserRole.admin && cleanMaster.isNotEmpty)
            ? SecurityService.hashPasscode(cleanMaster, mkSalt)
            : '';
    final now = DateTime.now();
    return UserProfile(
      id: id,
      name: SecurityService.sanitizeText(name),
      username: SecurityService.sanitizeText(username).toLowerCase(),
      contact: SecurityService.sanitizeText(contact).toLowerCase(),
      phone: SecurityService.sanitizeText(phone),
      role: role,
      passwordSalt: pwdSalt,
      passwordHash: pwdHash,
      pinSalt: pinSalt,
      pinHash: pinHash,
      isPrimaryAdmin: isPrimaryAdmin,
      mustResetCredentials: mustResetCredentials,
      mustResetPassword: mustResetPassword,
      mustResetPin: mustResetPin,
      masterKeySalt: mkSalt,
      masterKeyHash: mkHash,
      createdAt: now,
      updatedAt: now,
    );
  }
}
