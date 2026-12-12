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
  bool get canClearAllReminders => this == UserRole.admin;
  bool get canMarkComplete => true;
  bool get canManageUsers => this == UserRole.admin;
  bool get canConfigureSecurity => this == UserRole.admin;

  String get permissionSummary => switch (this) {
        UserRole.admin =>
          'Full control: Create, Edit all, Delete, Remove All, Manage Custom Users & Security',
        UserRole.manager =>
          'Operations control: Create, Edit all, Delete individual reminders, Mark Complete',
        UserRole.normalUser =>
          'Standard access: Create own reminders, Edit only own reminders, Mark Complete (No Delete)',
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
  final DateTime createdAt;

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
    required this.createdAt,
  });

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

  bool canEditItem(String itemCreatorId) {
    if (role.canEditAnyReminder) return true;
    return itemCreatorId.isNotEmpty && itemCreatorId == id;
  }

  bool verifyPassword(String password) =>
      SecurityService.verifyPasscode(password, passwordSalt, passwordHash);

  bool verifyPin(String pin) =>
      SecurityService.verifyPasscode(pin, pinSalt, pinHash);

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
      createdAt: createdAt,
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
        'createdAt': createdAt.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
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
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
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
  }) {
    final pwdSalt = SecurityService.generateSalt();
    final pwdHash = SecurityService.hashPasscode(rawPassword, pwdSalt);
    final pinSalt = SecurityService.generateSalt();
    final pinHash = SecurityService.hashPasscode(rawPin, pinSalt);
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
      createdAt: DateTime.now(),
    );
  }
}
