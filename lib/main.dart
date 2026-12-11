import 'package:flutter/material.dart';

import 'screens/home_shell.dart';
import 'state/app_controller.dart';
import 'theme/meridian_theme.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final startInBackground = args.contains('--background');
  final controller = AppController();
  await controller.initialize(startInBackground: startInBackground);
  runApp(MeridianReminderApp(controller: controller));
}

class MeridianReminderApp extends StatelessWidget {
  final AppController controller;

  const MeridianReminderApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meridian Constructions Reminder App',
      debugShowCheckedModeBanner: false,
      theme: MeridianTheme.build(),
      home: HomeShell(controller: controller),
    );
  }
}
