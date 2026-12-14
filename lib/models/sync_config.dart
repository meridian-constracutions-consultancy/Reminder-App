class SyncConfig {
  static const String defaultBackendUrl =
      'https://reminder-app-m9rt.onrender.com';

  static const String _envBackendUrl = String.fromEnvironment(
    'MERIDIAN_API_URL',
    defaultValue: defaultBackendUrl,
  );
  static const String _envApiKey =
      String.fromEnvironment('MERIDIAN_API_KEY', defaultValue: '');

  final String supabaseUrl;
  final String supabaseAnonKey;
  final String workspaceId;
  final bool autoSync;
  final int defaultNotifyHour;
  final int defaultNotifyMinute;
  final DateTime? lastSyncedAt;
  final bool minimizeToTrayOnClose;
  final bool allowOpenSameOrigin;
  final String workspaceEpochId;
  final String lastTerminatedAt;

  const SyncConfig({
    this.supabaseUrl = _envBackendUrl,
    this.supabaseAnonKey = _envApiKey,
    this.workspaceId = 'meridian-constructions',
    this.autoSync = true,
    this.defaultNotifyHour = 9,
    this.defaultNotifyMinute = 0,
    this.lastSyncedAt,
    this.minimizeToTrayOnClose = true,
    this.allowOpenSameOrigin = false,
    this.workspaceEpochId = '',
    this.lastTerminatedAt = '',
  });

  String get backendUrl => supabaseUrl.trim();
  String get apiKey => supabaseAnonKey.trim();

  bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty &&
      (supabaseAnonKey.trim().isNotEmpty || allowOpenSameOrigin) &&
      workspaceId.trim().isNotEmpty;

  SyncConfig copyWith({
    String? supabaseUrl,
    String? supabaseAnonKey,
    String? workspaceId,
    bool? autoSync,
    int? defaultNotifyHour,
    int? defaultNotifyMinute,
    DateTime? lastSyncedAt,
    bool? minimizeToTrayOnClose,
    bool? allowOpenSameOrigin,
    String? workspaceEpochId,
    String? lastTerminatedAt,
  }) {
    return SyncConfig(
      supabaseUrl: supabaseUrl ?? this.supabaseUrl,
      supabaseAnonKey: supabaseAnonKey ?? this.supabaseAnonKey,
      workspaceId: workspaceId ?? this.workspaceId,
      autoSync: autoSync ?? this.autoSync,
      defaultNotifyHour: defaultNotifyHour ?? this.defaultNotifyHour,
      defaultNotifyMinute: defaultNotifyMinute ?? this.defaultNotifyMinute,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      minimizeToTrayOnClose:
          minimizeToTrayOnClose ?? this.minimizeToTrayOnClose,
      allowOpenSameOrigin: allowOpenSameOrigin ?? this.allowOpenSameOrigin,
      workspaceEpochId: workspaceEpochId ?? this.workspaceEpochId,
      lastTerminatedAt: lastTerminatedAt ?? this.lastTerminatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'supabaseUrl': supabaseUrl,
        'supabaseAnonKey': supabaseAnonKey,
        'workspaceId': workspaceId,
        'autoSync': autoSync,
        'defaultNotifyHour': defaultNotifyHour,
        'defaultNotifyMinute': defaultNotifyMinute,
        'lastSyncedAt': lastSyncedAt?.toIso8601String(),
        'minimizeToTrayOnClose': minimizeToTrayOnClose,
        'allowOpenSameOrigin': allowOpenSameOrigin,
        'workspaceEpochId': workspaceEpochId,
        'lastTerminatedAt': lastTerminatedAt,
      };

  factory SyncConfig.fromJson(Map<String, dynamic> json) {
    return SyncConfig(
      supabaseUrl: json['supabaseUrl'] as String? ?? '',
      supabaseAnonKey: json['supabaseAnonKey'] as String? ?? '',
      workspaceId:
          json['workspaceId'] as String? ?? 'meridian-constructions',
      autoSync: json['autoSync'] as bool? ?? true,
      defaultNotifyHour: (json['defaultNotifyHour'] as num?)?.toInt() ?? 9,
      defaultNotifyMinute: (json['defaultNotifyMinute'] as num?)?.toInt() ?? 0,
      lastSyncedAt: json['lastSyncedAt'] != null
          ? DateTime.tryParse(json['lastSyncedAt'] as String)
          : null,
      minimizeToTrayOnClose: json['minimizeToTrayOnClose'] as bool? ?? true,
      allowOpenSameOrigin: json['allowOpenSameOrigin'] as bool? ?? false,
      workspaceEpochId: json['workspaceEpochId'] as String? ?? '',
      lastTerminatedAt: json['lastTerminatedAt'] as String? ?? '',
    );
  }
}
