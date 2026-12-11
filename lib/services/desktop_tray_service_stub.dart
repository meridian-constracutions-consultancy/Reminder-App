import 'package:flutter/foundation.dart';

class DesktopTrayService {
  VoidCallback? onOpenRequested;
  VoidCallback? onNewTenderRequested;
  VoidCallback? onTestNotificationRequested;

  bool get isSupported => false;

  void setMinimizeToTray(bool value) {}

  Future<void> initialize({
    required bool minimizeToTrayOnClose,
    bool startHidden = false,
  }) async {}

  Future<bool> isAutoStartEnabled() async => false;

  Future<bool> setAutoStartEnabled(bool enabled) async => false;

  Future<void> showWindow() async {}

  void dispose() {}
}
