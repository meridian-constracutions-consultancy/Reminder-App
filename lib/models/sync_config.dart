class SyncConfig {
  final String supabaseUrl;
  final String supabaseAnonKey;
  final String workspaceId;
  final bool autoSync;
  final int defaultNotifyHour;
  final int defaultNotifyMinute;
  final DateTime? lastSyncedAt;
  final bool minimizeToTrayOnClose;

  const SyncConfig({
    this.supabaseUrl = '',
    this.supabaseAnonKey = '',
    this.workspaceId = 'meridian-constructions',
    this.autoSync = true,
    this.defaultNotifyHour = 9,
    this.defaultNotifyMinute = 0,
    this.lastSyncedAt,
    this.minimizeToTrayOnClose = true,
  });

  bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty &&
      supabaseAnonKey.trim().isNotEmpty &&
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
    );
  }
}
