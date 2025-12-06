import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

enum UploadStatus { pending, uploading, completed, failed }

class UploadManifest {
  final String sessionId;
  final String filePath;
  final int fileSize;
  final int chunkSize;
  final int totalChunks;
  final String fileSha256;
  String? uploadId;
  final Set<int> uploadedChunks; // zero-based indices
  UploadStatus status;
  final Uri serverBaseUrl;

  UploadManifest({
    required this.sessionId,
    required this.filePath,
    required this.fileSize,
    required this.chunkSize,
    required this.totalChunks,
    required this.fileSha256,
    required this.serverBaseUrl,
    this.uploadId,
    Set<int>? uploadedChunks,
    this.status = UploadStatus.pending,
  }) : uploadedChunks = uploadedChunks ?? <int>{};

  File get file => File(filePath);

  bool get isComplete => uploadedChunks.length >= totalChunks && status == UploadStatus.completed;

  Map<String, dynamic> toJson() => {
        'sessionId': sessionId,
        'filePath': filePath,
        'fileSize': fileSize,
        'chunkSize': chunkSize,
        'totalChunks': totalChunks,
        'fileSha256': fileSha256,
        'uploadId': uploadId,
        'uploadedChunks': uploadedChunks.toList(),
        'status': status.name,
        'serverBaseUrl': serverBaseUrl.toString(),
      };

  static UploadManifest fromJson(Map<String, dynamic> json) => UploadManifest(
        sessionId: json['sessionId'] as String,
        filePath: json['filePath'] as String,
        fileSize: json['fileSize'] as int,
        chunkSize: json['chunkSize'] as int,
        totalChunks: json['totalChunks'] as int,
        fileSha256: json['fileSha256'] as String,
        serverBaseUrl: Uri.parse(json['serverBaseUrl'] as String),
        uploadId: json['uploadId'] as String?,
        uploadedChunks: Set<int>.from((json['uploadedChunks'] as List).map((e) => e as int)),
        status: UploadStatus.values.firstWhere(
          (e) => e.name == (json['status'] as String? ?? 'pending'),
          orElse: () => UploadStatus.pending,
        ),
      );

  static String manifestFileName(String sessionId) => '$sessionId.manifest.json';

  static Future<File> manifestFile(Directory sessionDir, String sessionId) async {
    return File(p.join(sessionDir.path, manifestFileName(sessionId)));
  }

  static Future<UploadManifest?> load(File manifestFile) async {
    if (!await manifestFile.exists()) return null;
    final raw = await manifestFile.readAsString();
    final jsonMap = jsonDecode(raw) as Map<String, dynamic>;
    return fromJson(jsonMap);
  }

  Future<void> save(File manifestFile) async {
    final jsonStr = const JsonEncoder.withIndent('  ').convert(toJson());
    await manifestFile.writeAsString(jsonStr);
  }
}
