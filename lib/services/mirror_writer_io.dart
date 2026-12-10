import 'dart:io';
import 'package:path_provider/path_provider.dart';

Future<String?> writeMirrorBackupFile(String encodedJson) async {
  try {
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(
      '${dir.path}${Platform.pathSeparator}MeridianConstructions',
    );
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    final file = File(
      '${folder.path}${Platform.pathSeparator}meridian_tenders_backup.json',
    );
    await file.writeAsString(encodedJson);
    return file.path;
  } catch (_) {
    return null;
  }
}
