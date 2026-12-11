import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

/// Manages the Windows desktop window lifecycle & system tray icon so
/// scheduled pop-up reminders continue firing when minimized to tray.
class DesktopTrayService with WindowListener, TrayListener {
  bool _initialized = false;
  bool _minimizeToTrayOnClose = true;

  VoidCallback? onOpenRequested;
  VoidCallback? onNewTenderRequested;
  VoidCallback? onTestNotificationRequested;

  bool get isSupported => !kIsWeb && Platform.isWindows;

  void setMinimizeToTray(bool value) {
    _minimizeToTrayOnClose = value;
  }

  Future<void> initialize({
    required bool minimizeToTrayOnClose,
    bool startHidden = false,
  }) async {
    _minimizeToTrayOnClose = minimizeToTrayOnClose;
    if (!isSupported || _initialized) return;

    try {
      await windowManager.ensureInitialized();
      const windowOptions = WindowOptions(
        size: Size(1240, 780),
        minimumSize: Size(900, 620),
        center: true,
        title: 'Meridian Constructions Reminder App',
      );

      await windowManager.waitUntilReadyToShow(windowOptions, () async {
        if (startHidden) {
          await windowManager.hide();
        } else {
          await windowManager.show();
          await windowManager.focus();
        }
      });

      await windowManager.setPreventClose(true);
      windowManager.addListener(this);

      await _setupTray();
      _initialized = true;
    } catch (_) {
      // Safe no-op in headless/test runs
    }
  }

  static const String _runRegKey =
      r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const String _runValueName = 'MeridianConstructionsReminder';

  Future<bool> isAutoStartEnabled() async {
    if (!isSupported) return false;
    try {
      final result = await Process.run(
        'reg',
        ['query', _runRegKey, '/v', _runValueName],
      );
      return result.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  Future<bool> setAutoStartEnabled(bool enabled) async {
    if (!isSupported) return false;
    try {
      if (enabled) {
        final exe = Platform.resolvedExecutable;
        final result = await Process.run(
          'reg',
          [
            'add',
            _runRegKey,
            '/v',
            _runValueName,
            '/t',
            'REG_SZ',
            '/d',
            '"$exe" --background',
            '/f',
          ],
        );
        return result.exitCode == 0;
      } else {
        final result = await Process.run(
          'reg',
          ['delete', _runRegKey, '/v', _runValueName, '/f'],
        );
        return result.exitCode == 0;
      }
    } catch (_) {
      return false;
    }
  }

  Future<void> _setupTray() async {
    try {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      final candidates = [
        '$exeDir\\data\\flutter_assets\\windows\\runner\\resources\\app_icon.ico',
        'windows\\runner\\resources\\app_icon.ico',
      ];
      String? iconPath;
      for (final path in candidates) {
        if (File(path).existsSync()) {
          iconPath = path;
          break;
        }
      }
      if (iconPath != null) {
        await trayManager.setIcon(iconPath);
      }
      await trayManager.setToolTip('Meridian Constructions Reminder App');
      await trayManager.setContextMenu(
        Menu(
          items: [
            MenuItem(key: 'open', label: 'Open Meridian Reminder'),
            MenuItem(key: 'new', label: 'New Tender / Task Reminder'),
            MenuItem(key: 'test', label: 'Send Test Pop-up'),
            MenuItem.separator(),
            MenuItem(key: 'quit', label: 'Exit Completely'),
          ],
        ),
      );
      trayManager.addListener(this);
    } catch (_) {}
  }

  Future<void> showWindow() async {
    if (!isSupported) return;
    try {
      await windowManager.show();
      await windowManager.restore();
      await windowManager.focus();
    } catch (_) {}
  }

  @override
  void onWindowClose() async {
    if (!_minimizeToTrayOnClose) {
      await windowManager.destroy();
      return;
    }
    try {
      await windowManager.hide();
    } catch (_) {}
  }

  @override
  void onTrayIconMouseDown() {
    showWindow();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    switch (menuItem.key) {
      case 'open':
        await showWindow();
        onOpenRequested?.call();
        break;
      case 'new':
        await showWindow();
        onNewTenderRequested?.call();
        break;
      case 'test':
        onTestNotificationRequested?.call();
        break;
      case 'quit':
        await windowManager.setPreventClose(false);
        await trayManager.destroy();
        await windowManager.destroy();
        break;
    }
  }

  void dispose() {
    if (!_initialized) return;
    windowManager.removeListener(this);
    trayManager.removeListener(this);
  }
}
