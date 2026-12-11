import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/sync_config.dart';
import '../services/cloud_sync_service.dart';
import '../state/app_controller.dart';
import '../theme/meridian_theme.dart';

/// Configures and triggers live sync between the Meridian app and either:
/// 1) A deployed Render Web Service backed by Turso, OR
/// 2) Direct Turso Database URL (`libsql://...`) + Turso Auth Token.
class CloudSyncDialog extends StatefulWidget {
  final AppController controller;
  final bool allowInitialCloudConnect;

  const CloudSyncDialog({
    super.key,
    required this.controller,
    this.allowInitialCloudConnect = false,
  });

  static Future<void> show(
    BuildContext context,
    AppController controller, {
    bool allowInitialCloudConnect = false,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => CloudSyncDialog(
        controller: controller,
        allowInitialCloudConnect: allowInitialCloudConnect,
      ),
    );
  }

  @override
  State<CloudSyncDialog> createState() => _CloudSyncDialogState();
}

class _CloudSyncDialogState extends State<CloudSyncDialog> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;
  late final TextEditingController _workspaceCtrl;
  late bool _autoSync;
  late bool _directTursoMode;
  bool _obscureKey = true;
  bool _busy = false;
  bool? _lastOk;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final cfg = widget.controller.syncConfig;
    var initialUrl = cfg.supabaseUrl;
    if (initialUrl.trim().isEmpty &&
        kIsWeb &&
        Uri.base.scheme.toLowerCase() == 'https' &&
        Uri.base.host.isNotEmpty) {
      initialUrl = Uri.base.origin;
    }

    _urlCtrl = TextEditingController(text: initialUrl);
    _keyCtrl = TextEditingController(text: cfg.supabaseAnonKey);
    _workspaceCtrl = TextEditingController(text: cfg.workspaceId);
    _autoSync = cfg.autoSync;
    _directTursoMode = CloudSyncService.isDirectTursoEndpoint(initialUrl);
    _statusMessage = widget.controller.syncStatusMessage;
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    _workspaceCtrl.dispose();
    super.dispose();
  }

  SyncConfig _draftConfig() {
    return widget.controller.syncConfig.copyWith(
      supabaseUrl: _urlCtrl.text.trim(),
      supabaseAnonKey: _keyCtrl.text.trim(),
      workspaceId: _workspaceCtrl.text.trim().isEmpty
          ? 'meridian-constructions'
          : _workspaceCtrl.text.trim(),
      autoSync: _autoSync,
    );
  }

  Future<void> _testConnection() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    final res = await widget.controller.testCloudConnection(_draftConfig());
    if (!mounted) return;
    setState(() {
      _busy = false;
      _lastOk = res.ok;
      _statusMessage = res.message;
    });
  }

  Future<void> _saveAndSync() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    await widget.controller.updateSyncConfig(_draftConfig());
    final res = await widget.controller.syncNow();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _lastOk = res.success;
      _statusMessage = res.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final cfg = widget.controller.syncConfig;
    final lastSynced = cfg.lastSyncedAt != null
        ? DateFormat('dd MMM yyyy, hh:mm a').format(cfg.lastSyncedAt!)
        : 'Not synced yet';
    final canEdit = widget.controller.canConfigureSecurity ||
        widget.allowInitialCloudConnect;

    return Dialog(
      backgroundColor: MeridianColors.cardWhite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: MeridianColors.borderSubtle),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580, maxHeight: 700),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(22, 18, 16, 16),
              decoration: const BoxDecoration(
                color: MeridianColors.panelTint,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(
                  bottom: BorderSide(color: MeridianColors.borderSubtle),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: MeridianColors.cyanBg,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(
                        color: MeridianColors.cyanBlueprint.withOpacity(0.35),
                      ),
                    ),
                    child: const Icon(
                      Icons.cloud_sync_rounded,
                      color: MeridianColors.cyanBlueprint,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cloud Sync (Render + Turso)',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Paste either your Render Web Service URL + API Key OR your Direct Turso URL + Auth Token.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: MeridianColors.paperCanvas,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: MeridianColors.borderSubtle),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            cfg.isConfigured
                                ? Icons.cloud_done_rounded
                                : Icons.cloud_off_rounded,
                            color: cfg.isConfigured
                                ? MeridianColors.emeraldOk
                                : MeridianColors.inkMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cfg.isConfigured
                                      ? (_directTursoMode
                                          ? 'Direct Turso Database Configured'
                                          : 'Render + Turso Sync Configured')
                                      : 'Local Offline Mode (Enter credentials below)',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  'Last Synced: $lastSynced',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Render Web Service'),
                          selected: !_directTursoMode,
                          onSelected: canEdit && !_busy
                              ? (_) => setState(() => _directTursoMode = false)
                              : null,
                        ),
                        ChoiceChip(
                          label: const Text('Direct Turso Database (Paste Token)'),
                          selected: _directTursoMode,
                          onSelected: canEdit && !_busy
                              ? (_) => setState(() => _directTursoMode = true)
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _urlCtrl,
                      enabled: canEdit && !_busy,
                      onChanged: (v) {
                        final isTurso =
                            CloudSyncService.isDirectTursoEndpoint(v);
                        if (isTurso != _directTursoMode) {
                          setState(() => _directTursoMode = isTurso);
                        }
                      },
                      decoration: InputDecoration(
                        labelText: _directTursoMode
                            ? 'Turso Database URL (libsql://...) *'
                            : 'Render Backend URL (HTTPS) *',
                        hintText: _directTursoMode
                            ? 'libsql://meridian-reminders-org.turso.io'
                            : 'https://meridian-reminder-backend.onrender.com',
                        prefixIcon: const Icon(Icons.link_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _keyCtrl,
                      enabled: canEdit && !_busy,
                      obscureText: _obscureKey,
                      decoration: InputDecoration(
                        labelText: _directTursoMode
                            ? 'Turso Auth Token (TURSO_AUTH_TOKEN) *'
                            : (cfg.allowOpenSameOrigin
                                ? 'Render MERIDIAN_API_KEY (Optional — Auto-Connected)'
                                : 'Render MERIDIAN_API_KEY *'),
                        hintText: _directTursoMode
                            ? 'Paste your Turso Read & Write database token'
                            : (cfg.allowOpenSameOrigin
                                ? 'Leave blank unless you set MERIDIAN_API_KEY on Render'
                                : 'Enter API secret configured on Render'),
                        prefixIcon: const Icon(Icons.vpn_key_outlined),
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _obscureKey = !_obscureKey),
                          icon: Icon(
                            _obscureKey
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _workspaceCtrl,
                      enabled: canEdit && !_busy,
                      decoration: const InputDecoration(
                        labelText: 'Company Workspace ID *',
                        hintText: 'meridian-constructions',
                        prefixIcon: Icon(Icons.business_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _autoSync,
                      onChanged: canEdit && !_busy
                          ? (v) => setState(() => _autoSync = v)
                          : null,
                      title: const Text(
                        'Auto-sync changes to Turso',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Automatically syncs reminders & employee profiles when online.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    if (_statusMessage != null && _statusMessage!.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: (_lastOk ?? true)
                              ? MeridianColors.emeraldBg
                              : MeridianColors.crimsonBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          _statusMessage!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: MeridianColors.inkPrimary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: MeridianColors.borderSubtle),
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _testConnection,
                    icon: const Icon(Icons.wifi_tethering_rounded, size: 17),
                    label: const Text('Test Connection'),
                  ),
                  ElevatedButton.icon(
                    onPressed: _busy ? null : _saveAndSync,
                    icon: const Icon(Icons.sync_rounded, size: 17),
                    label: Text(_busy ? 'Syncing...' : 'Save & Sync Now'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
