import 'dart:io';

import 'upload_manager.dart';

/// Convenience helper to enqueue and immediately process a CSV upload.
Future<void> enqueueAndUploadCsv({
  required String sessionId,
  required String csvPath,
  required Uri serverBaseUrl,
}) async {
  final manager = UploadManager();
  await manager.enqueueFile(
    sessionId: sessionId,
    file: File(csvPath),
    serverBaseUrl: serverBaseUrl,
  );
  await manager.processAll();
}
