import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import 'storage_paths.dart';
import 'upload_manifest.dart';

typedef ProgressCallback = void Function({required int sent, required int total});

class ChunkedUploader {
  final Dio _dio;

  ChunkedUploader([Dio? dio]) : _dio = dio ?? Dio();

  Uri _initUrl(Uri base) => base.resolve('/upload/init');
  Uri _chunkUrl(Uri base) => base.resolve('/upload/chunk');
  Uri _completeUrl(Uri base) => base.resolve('/upload/complete');

  static Future<String> _sha256OfBytes(List<int> bytes) async {
    return sha256.convert(bytes).toString();
  }

  static Future<String> sha256OfFile(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  Future<UploadManifest> ensureManifest({
    required String sessionId,
    required File file,
    required Uri serverBaseUrl,
    int chunkSize = 2 * 1024 * 1024,
  }) async {
    final dir = await StoragePaths.sessionDir(sessionId);
    final manifestFile = await UploadManifest.manifestFile(dir, sessionId);
    final existing = await UploadManifest.load(manifestFile);
    if (existing != null) return existing;

    final size = await file.length();
    final totalChunks = (size / chunkSize).ceil();
    final fileHash = await sha256OfFile(file);
    final manifest = UploadManifest(
      sessionId: sessionId,
      filePath: file.path,
      fileSize: size,
      chunkSize: chunkSize,
      totalChunks: totalChunks,
      fileSha256: fileHash,
      serverBaseUrl: serverBaseUrl,
    );
    await manifest.save(manifestFile);
    return manifest;
  }

  Future<void> upload(UploadManifest manifest, {Map<String, String>? headers, ProgressCallback? onProgress}) async {
    final sessionDir = await StoragePaths.sessionDir(manifest.sessionId);
    final manifestFile = await UploadManifest.manifestFile(sessionDir, manifest.sessionId);

    // 1) Init if needed
    if (manifest.uploadId == null) {
      final initResp = await _dio.postUri(
        _initUrl(manifest.serverBaseUrl),
        data: {
          'sessionId': manifest.sessionId,
          'fileName': p.basename(manifest.filePath),
          'fileSize': manifest.fileSize,
          'chunkSize': manifest.chunkSize,
          'totalChunks': manifest.totalChunks,
          'fileSha256': manifest.fileSha256,
        },
        options: Options(headers: headers),
      );
      final uploadId = initResp.data is Map<String, dynamic>
          ? (initResp.data['uploadId'] as String)
          : (jsonDecode(initResp.data as String)['uploadId'] as String);
      manifest.uploadId = uploadId;
      manifest.status = UploadStatus.uploading;
      await manifest.save(manifestFile);
    }

    // 2) Upload remaining chunks
    final raf = await manifest.file.open();
    try {
      for (int index = 0; index < manifest.totalChunks; index++) {
        if (manifest.uploadedChunks.contains(index)) continue;

        final start = index * manifest.chunkSize;
        final endExclusive = ((index + 1) * manifest.chunkSize).clamp(0, manifest.fileSize);
        final length = endExclusive - start;

        await raf.setPosition(start);
        final bytes = await raf.read(length);
        final checksum = await _sha256OfBytes(bytes);

        await _dio.putUri(
          _chunkUrl(manifest.serverBaseUrl),
          data: Stream.fromIterable([bytes]),
          options: Options(
            headers: {
              if (headers != null) ...headers,
              'Content-Type': 'application/octet-stream',
              'Upload-Id': manifest.uploadId!,
              'Session-Id': manifest.sessionId,
              'Chunk-Index': index.toString(),
              'Chunk-Size': length.toString(),
              'Chunk-Sha256': checksum,
            },
            // Prevent Dio from trying to transform the stream
            responseType: ResponseType.json,
          ),
          onSendProgress: (sent, total) {
            if (onProgress != null) onProgress(sent: (index * manifest.chunkSize) + sent, total: manifest.fileSize);
          },
        );

        manifest.uploadedChunks.add(index);
        await manifest.save(manifestFile);
      }
    } finally {
      await raf.close();
    }

    // 3) Complete
    await _dio.postUri(
      _completeUrl(manifest.serverBaseUrl),
      data: {
        'uploadId': manifest.uploadId,
        'sessionId': manifest.sessionId,
      },
      options: Options(headers: headers),
    );

    manifest.status = UploadStatus.completed;
    await manifest.save(manifestFile);
  }
}
