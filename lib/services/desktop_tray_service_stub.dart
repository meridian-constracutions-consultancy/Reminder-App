import 'package:flutter/foundation.dart';

class DesktopTrayService {
  VoidCallback? onOpenRequested;
  VoidCallback? onNewTenderRequested;
  VoidCallback? onTestNotificationRequested;

  bool get isSupported => false;

  void setMinimizeToTray(bool value) {}

  Future<void> initialize({required bool minimizeToTrayOnClose}) async {}

  Future<void> showWindow() async {}

  void dispose() {}
}
