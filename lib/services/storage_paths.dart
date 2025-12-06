import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class StoragePaths {
  StoragePaths._();

  static Future<Directory> appDataDir() async {
    final dir = await getApplicationDocumentsDirectory();
    return dir;
  }

  static Future<Directory> uploadsRoot() async {
    final base = await appDataDir();
    final uploads = Directory(p.join(base.path, 'uploads'));
    if (!await uploads.exists()) {
      await uploads.create(recursive: true);
    }
    return uploads;
  }

  static Future<Directory> sessionDir(String sessionId) async {
    final root = await uploadsRoot();
    final dir = Directory(p.join(root.path, sessionId));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }
}
