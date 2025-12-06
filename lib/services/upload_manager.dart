import 'dart:io';

import 'package:path/path.dart' as p;

import 'chunked_uploader.dart';
import 'storage_paths.dart';
import 'upload_manifest.dart';

class UploadManager {
  final ChunkedUploader _uploader;

  UploadManager({ChunkedUploader? uploader}) : _uploader = uploader ?? ChunkedUploader();

  Future<UploadManifest> enqueueFile({
    required String sessionId,
    required File file,
    required Uri serverBaseUrl,
    int chunkSize = 2 * 1024 * 1024,
  }) async {
    return _uploader.ensureManifest(
      sessionId: sessionId,
      file: file,
      serverBaseUrl: serverBaseUrl,
      chunkSize: chunkSize,
    );
  }

  Future<List<UploadManifest>> listManifests() async {
    final uploadsDir = await StoragePaths.uploadsRoot();
    final manifests = <UploadManifest>[];
    if (!await uploadsDir.exists()) return manifests;
    await for (final entity in uploadsDir.list(recursive: true, followLinks: false)) {
      if (entity is File && entity.path.endsWith('.manifest.json')) {
        final m = await UploadManifest.load(entity);
        if (m != null) manifests.add(m);
      }
    }
    return manifests;
  }

  Future<void> processAll({Map<String, String>? headers, ProgressCallback? onProgress}) async {
    final manifests = await listManifests();
    for (final m in manifests) {
      if (m.status == UploadStatus.completed) continue;
      try {
        await _uploader.upload(m, headers: headers, onProgress: onProgress);
      } catch (_) {
        // Best-effort: mark failed but keep manifest for retry later.
        final dir = await StoragePaths.sessionDir(m.sessionId);
        final mf = await UploadManifest.manifestFile(dir, m.sessionId);
        m.status = UploadStatus.failed;
        await m.save(mf);
      }
    }
  }

  Future<void> removeCompleted() async {
    final uploadsDir = await StoragePaths.uploadsRoot();
    await for (final entity in uploadsDir.list(recursive: true)) {
      if (entity is File && entity.path.endsWith('.manifest.json')) {
        final m = await UploadManifest.load(entity);
        if (m != null && m.status == UploadStatus.completed) {
          try {
            // Remove the whole session directory if empty or only manifest exists.
            final dir = Directory(p.dirname(entity.path));
            await entity.delete();
            if (await dir.exists()) {
              final remaining = await dir.list().toList();
              if (remaining.isEmpty) {
                await dir.delete(recursive: true);
              }
            }
          } catch (_) {}
        }
      }
    }
  }
}
