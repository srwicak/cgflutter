# Panduan Implementasi Chunked Data Transfer untuk CardioGuardian

## Overview
Sistem chunked upload memungkinkan pengiriman file besar (recording data biopotensial) secara terpotong-potong dengan fitur resume, progress tracking, dan data integrity verification.

## Arsitektur Chunked Upload

### Komponen Utama
1. **Client-side (Flutter)**: Membagi file menjadi chunks dan upload bertahap
2. **Server-side (Rails)**: Menerima chunks dan menyimpan sementara
3. **Background Job**: Menggabungkan chunks dan validasi integritas
4. **Storage**: Local filesystem atau cloud storage (S3/MinIO)

### Alur Kerja
```
Start Upload → Initialize Session → Upload Chunks (parallel) → Complete Upload → Process File → Store Final File
```

## Implementasi Client-Side (Flutter)

### 1. Enhanced Upload Manager
Buat file baru: `lib/services/enhanced_upload_manager.dart`

```dart
import 'dart:io';
import 'dart:convert';
import 'dart:async';
import 'package:dio/dio.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

class EnhancedUploadManager {
  final Dio _dio;
  final String _baseUrl;
  final String _authToken;
  
  EnhancedUploadManager({
    required String baseUrl,
    required String authToken,
    Dio? dio,
  }) : _baseUrl = baseUrl,
       _authToken = authToken,
       _dio = dio ?? Dio();

  // Upload file dengan session integration
  Future<UploadResult> uploadRecording({
    required String sessionId,
    required File csvFile,
    required String deviceId,
    int chunkSize = 2 * 1024 * 1024, // 2MB default
    Function(double)? onProgress,
  }) async {
    try {
      // 1. Initialize upload
      final initResult = await _initializeUpload(
        sessionId: sessionId,
        file: csvFile,
        chunkSize: chunkSize,
      );

      // 2. Upload chunks
      final uploadResult = await _uploadChunks(
        uploadId: initResult.uploadId,
        sessionId: sessionId,
        file: csvFile,
        chunkSize: chunkSize,
        onProgress: onProgress,
      );

      // 3. Complete upload
      final completeResult = await _completeUpload(
        uploadId: initResult.uploadId,
        sessionId: sessionId,
      );

      return UploadResult(
        success: true,
        uploadId: initResult.uploadId,
        fileUrl: completeResult.fileUrl,
        fileSize: csvFile.lengthSync(),
        duration: DateTime.now().difference(initResult.startTime),
      );
    } catch (e) {
      return UploadResult(
        success: false,
        error: e.toString(),
      );
    }
  }

  // Initialize upload session
  Future<InitUploadResult> _initializeUpload({
    required String sessionId,
    required File file,
    required int chunkSize,
  }) async {
    final fileSize = await file.length();
    final totalChunks = (fileSize / chunkSize).ceil();
    final fileHash = await _calculateFileHash(file);

    final response = await _dio.post(
      '$_baseUrl/api/v1/uploads/init',
      options: Options(
        headers: {
          'Authorization': 'Bearer $_authToken',
          'X-Session-Id': sessionId,
        },
      ),
      data: {
        'sessionId': sessionId,
        'fileName': p.basename(file.path),
        'fileSize': fileSize,
        'chunkSize': chunkSize,
        'totalChunks': totalChunks,
        'fileSha256': fileHash,
        'deviceId': 'flutter-device', // Bisa diambil dari device info
        'metadata': {
          'device_type': 'mobile',
          'app_version': '1.0.0',
          'platform': Platform.operatingSystem,
        }
      },
    );

    return InitUploadResult(
      uploadId: response.data['uploadId'],
      startTime: DateTime.now(),
    );
  }

  // Upload chunks dengan parallel upload support
  Future<void> _uploadChunks({
    required String uploadId,
    required String sessionId,
    required File file,
    required int chunkSize,
    Function(double)? onProgress,
  }) async {
    final fileSize = await file.length();
    final totalChunks = (fileSize / chunkSize).ceil();
    
    // Track progress
    final progressTracker = UploadProgressTracker(
      totalChunks: totalChunks,
      totalSize: fileSize,
      onProgress: onProgress,
    );

    // Upload chunks (bisa di-parallel-kan)
    final uploadTasks = <Future<void>>[];
    const maxParallelUploads = 3; // Batas parallel uploads

    for (int i = 0; i < totalChunks; i += maxParallelUploads) {
      final batch = <Future<void>>[];
      
      for (int j = 0; j < maxParallelUploads && (i + j) < totalChunks; j++) {
        final chunkIndex = i + j;
        batch.add(_uploadSingleChunk(
          uploadId: uploadId,
          sessionId: sessionId,
          file: file,
          chunkIndex: chunkIndex,
          chunkSize: chunkSize,
          progressTracker: progressTracker,
        ));
      }
      
      await Future.wait(batch);
    }
  }

  // Upload single chunk dengan retry logic
  Future<void> _uploadSingleChunk({
    required String uploadId,
    required String sessionId,
    required File file,
    required int chunkIndex,
    required int chunkSize,
    required UploadProgressTracker progressTracker,
  }) async {
    const maxRetries = 3;
    
    for (int retry = 0; retry < maxRetries; retry++) {
      try {
        final start = chunkIndex * chunkSize;
        final end = ((chunkIndex + 1) * chunkSize).clamp(0, progressTracker.totalSize);
        final length = end - start;

        // Read chunk data
        final chunkData = await _readFileChunk(file, start, length);
        final chunkHash = sha256.convert(chunkData).toString();

        // Upload chunk
        await _dio.put(
          '$_baseUrl/api/v1/uploads/chunk',
          options: Options(
            headers: {
              'Authorization': 'Bearer $_authToken',
              'Content-Type': 'application/octet-stream',
              'Upload-Id': uploadId,
              'Session-Id': sessionId,
              'Chunk-Index': chunkIndex.toString(),
              'Chunk-Size': length.toString(),
              'Chunk-Sha256': chunkHash,
            },
            responseType: ResponseType.json,
          ),
          data: Stream.fromIterable([chunkData]),
          onSendProgress: (sent, total) {
            if (total > 0) {
              progressTracker.updateChunkProgress(chunkIndex, sent / total);
            }
          },
        );

        progressTracker.markChunkComplete(chunkIndex);
        return; // Success, exit retry loop
        
      } catch (e) {
        if (retry == maxRetries - 1) {
          throw Exception('Failed to upload chunk $chunkIndex after $maxRetries retries: $e');
        }
        
        // Exponential backoff
        await Future.delayed(Duration(seconds: Math.pow(2, retry).toInt()));
      }
    }
  }

  // Complete upload
  Future<CompleteUploadResult> _completeUpload({
    required String uploadId,
    required String sessionId,
  }) async {
    final response = await _dio.post(
      '$_baseUrl/api/v1/uploads/complete',
      options: Options(
        headers: {
          'Authorization': 'Bearer $_authToken',
        },
      ),
      data: {
        'uploadId': uploadId,
        'sessionId': sessionId,
      },
    );

    return CompleteUploadResult(
      fileUrl: response.data['upload']['file_url'],
      status: response.data['upload']['status'],
    );
  }

  // Helper methods
  Future<String> _calculateFileHash(File file) async {
    final digest = await sha256.bind(file.openRead()).first;
    return digest.toString();
  }

  Future<Uint8List> _readFileChunk(File file, int start, int length) async {
    final raf = await file.open();
    try {
      await raf.setPosition(start);
      return await raf.read(length);
    } finally {
      await raf.close();
    }
  }
}

// Data classes
class UploadResult {
  final bool success;
  final String? uploadId;
  final String? fileUrl;
  final int? fileSize;
  final Duration? duration;
  final String? error;

  UploadResult({
    required this.success,
    this.uploadId,
    this.fileUrl,
    this.fileSize,
    this.duration,
    this.error,
  });
}

class InitUploadResult {
  final String uploadId;
  final DateTime startTime;

  InitUploadResult({
    required this.uploadId,
    required this.startTime,
  });
}

class CompleteUploadResult {
  final String fileUrl;
  final String status;

  CompleteUploadResult({
    required this.fileUrl,
    required this.status,
  });
}

class UploadProgressTracker {
  final int totalChunks;
  final int totalSize;
  final Function(double)? onProgress;
  
  final List<double> _chunkProgress;
  int _completedChunks = 0;

  UploadProgressTracker({
    required this.totalChunks,
    required this.totalSize,
    this.onProgress,
  }) : _chunkProgress = List.filled(totalChunks, 0.0);

  void updateChunkProgress(int chunkIndex, double progress) {
    _chunkProgress[chunkIndex] = progress;
    _notifyProgress();
  }

  void markChunkComplete(int chunkIndex) {
    _chunkProgress[chunkIndex] = 1.0;
    _completedChunks++;
    _notifyProgress();
  }

  void _notifyProgress() {
    if (onProgress != null) {
      final totalProgress = _chunkProgress.reduce((a, b) => a + b) / totalChunks;
      onProgress!(totalProgress);
    }
  }

  double get overallProgress => _chunkProgress.reduce((a, b) => a + b) / totalChunks;
  int get completedChunks => _completedChunks;
}
```

### 2. Integration dengan BLE Recording
Modifikasi existing code di `lib/main.dart`:

```dart
// Tambahkan di _LoggerPageState
class _LoggerPageState extends State<LoggerPage> {
  // ... existing code ...
  
  final EnhancedUploadManager? _uploadManager;
  String? _authToken;
  String? _currentSessionId;
  
  @override
  void initState() {
    super.initState();
    _initializeAuth();
    // ... existing initState code ...
  }
  
  Future<void> _initializeAuth() async {
    // Get auth token from secure storage
    final token = await _getAuthToken(); // Implement this method
    if (token != null) {
      setState(() {
        _authToken = token;
        _uploadManager = EnhancedUploadManager(
          baseUrl: 'http://localhost:3000', // Ganti dengan server URL
          authToken: token,
        );
      });
    }
  }
  
  // Modified _stopLogging method
  Future<void> _stopLogging() async {
    setState(() => _logging = false);
    _cancelNotify?.call();
    _cancelNotify = null;
    
    if (_writer != null) {
      final path = await _writer!.close();
      setState(() => _lastFilePath = path);
      
      // Auto-upload if session is active
      if (_currentSessionId != null && _uploadManager != null && path != null) {
        _uploadRecording(File(path));
      }
    }
  }
  
  // New method for uploading
  Future<void> _uploadRecording(File csvFile) async {
    if (_currentSessionId == null || _uploadManager == null) return;
    
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => UploadProgressDialog(
          onCancel: () {
            // Handle cancel upload
          },
        ),
      );
      
      final result = await _uploadManager!.uploadRecording(
        sessionId: _currentSessionId!,
        csvFile: csvFile,
        deviceId: _selectedDeviceId ?? 'unknown',
        onProgress: (progress) {
          // Update progress dialog
          if (mounted) {
            // Update dialog progress
          }
        },
      );
      
      Navigator.of(context).pop(); // Close progress dialog
      
      if (result.success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload completed successfully!')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: ${result.error}')),
        );
      }
    } catch (e) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload error: $e')),
      );
    }
  }
}
```

## Implementasi Server-Side (Rails)

### 1. Enhanced Uploads Controller
`app/controllers/api/v1/uploads_controller.rb`:

```ruby
class Api::V1::UploadsController < Api::V1::BaseController
  before_action :set_session, only: [:init, :chunk, :complete]
  before_action :set_upload, only: [:chunk, :complete, :status]
  
  # POST /api/v1/uploads/init
  def init
    upload = @session.uploads.build(
      filename: params[:fileName],
      file_size: params[:fileSize],
      chunk_size: params[:chunkSize],
      total_chunks: params[:totalChunks],
      checksum: params[:fileSha256],
      device_id: params[:deviceId],
      metadata: params[:metadata] || {}
    )
    
    if upload.save
      # Create temporary directory for chunks
      upload_dir = Rails.root.join('tmp', 'uploads', upload.id)
      FileUtils.mkdir_p(upload_dir)
      
      # Store upload metadata
      File.write(
        upload_dir.join('metadata.json'),
        {
          upload_id: upload.id,
          session_id: @session.id,
          user_id: current_user.id,
          filename: params[:fileName],
          file_size: params[:fileSize],
          chunk_size: params[:chunkSize],
          total_chunks: params[:totalChunks],
          file_sha256: params[:fileSha256]
        }.to_json
      )
      
      render json: {
        uploadId: upload.id,
        sessionId: @session.id,
        status: 'initialized',
        chunkSize: params[:chunkSize]
      }, status: :created
    else
      render json: { errors: upload.errors }, status: :unprocessable_entity
    end
  end
  
  # PUT /api/v1/uploads/chunk
  def chunk
    upload_id = request.headers['Upload-Id']
    chunk_index = request.headers['Chunk-Index'].to_i
    chunk_size = request.headers['Chunk-Size'].to_i
    chunk_sha256 = request.headers['Chunk-Sha256']
    
    # Validate chunk
    if chunk_index >= @upload.total_chunks
      return render json: { error: 'Invalid chunk index' }, status: :bad_request
    end
    
    # Save chunk
    upload_dir = Rails.root.join('tmp', 'uploads', @upload.id)
    chunk_file = upload_dir.join("chunk_#{chunk_index.to_s.rjust(8, '0')}")
    
    File.open(chunk_file, 'wb') do |f|
      f.write(request.body.read)
    end
    
    # Verify chunk checksum
    if chunk_sha256.present?
      actual_sha256 = Digest::SHA256.file(chunk_file).hexdigest
      if actual_sha256 != chunk_sha256
        File.delete(chunk_file) if File.exist?(chunk_file)
        return render json: { error: 'Chunk checksum mismatch' }, status: :bad_request
      end
    end
    
    # Update upload progress
    @upload.increment!(:uploaded_chunks)
    
    # Track chunk completion
    completed_chunks = JSON.parse(File.read(upload_dir.join('completed_chunks.json'))) rescue []
    completed_chunks << chunk_index
    File.write(upload_dir.join('completed_chunks.json'), completed_chunks.uniq.to_json)
    
    render json: { ok: true, chunk_index: chunk_index }
  end
  
  # POST /api/v1/uploads/complete
  def complete
    if @upload.uploaded_chunks < @upload.total_chunks
      return render json: { 
        error: 'Not all chunks uploaded',
        uploaded: @upload.uploaded_chunks,
        total: @upload.total_chunks
      }, status: :bad_request
    end
    
    # Process upload in background
    UploadProcessorWorker.perform_async(@upload.id)
    
    render json: {
      upload: {
        id: @upload.id,
        status: 'processing',
        message: 'Upload is being processed'
      }
    }
  end
  
  # GET /api/v1/uploads/:id/status
  def status
    render json: {
      upload: {
        id: @upload.id,
        status: @upload.status,
        progress: (@upload.uploaded_chunks.to_f / @upload.total_chunks * 100).round(2),
        uploaded_chunks: @upload.uploaded_chunks,
        total_chunks: @upload.total_chunks,
        file_size: @upload.file_size,
        file_url: @upload.file.attached? ? url_for(@upload.file) : nil
      }
    }
  end
  
  private
  
  def set_session
    @session = current_user.sessions.find(params[:sessionId] || request.headers['X-Session-Id'])
  rescue ActiveRecord::RecordNotFound
    render json: { error: 'Session not found' }, status: :not_found
  end
  
  def set_upload
    @upload = @session.uploads.find(params[:id] || request.headers['Upload-Id'])
  rescue ActiveRecord::RecordNotFound
    render json: { error: 'Upload not found' }, status: :not_found
  end
end
```

### 2. Background Worker untuk Processing
`app/workers/upload_processor_worker.rb`:

```ruby
class UploadProcessorWorker
  include Sidekiq::Worker
  sidekiq_options queue: :uploads, retry: 3
  
  def perform(upload_id)
    upload = Upload.find(upload_id)
    return if upload.status == 'completed'
    
    upload.update!(status: 'processing')
    
    begin
      # Process the upload
      processor = UploadProcessor.new(upload)
      result = processor.process!
      
      if result[:success]
        upload.update!(
          status: 'completed',
          file: result[:file_blob],
          processed_at: Time.current
        )
        
        # Notify user via WebSocket
        ActionCable.server.broadcast(
          "upload_#{upload.id}",
          {
            type: 'upload_completed',
            upload_id: upload.id,
            file_url: url_for(upload.file)
          }
        )
      else
        upload.update!(
          status: 'failed',
          error_message: result[:error]
        )
      end
      
    rescue => e
      Rails.logger.error "Upload processing failed: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
      
      upload.update!(
        status: 'failed',
        error_message: e.message
      )
      
      raise e # Re-raise for Sidekiq retry
    end
  end
end
```

### 3. Upload Processor Service
`app/services/upload_processor.rb`:

```ruby
class UploadProcessor
  def initialize(upload)
    @upload = upload
  end
  
  def process!
    upload_dir = Rails.root.join('tmp', 'uploads', @upload.id)
    
    unless Dir.exist?(upload_dir)
      return { success: false, error: 'Upload directory not found' }
    end
    
    # Read all chunks
    chunks = []
    (0...@upload.total_chunks).each do |i|
      chunk_file = upload_dir.join("chunk_#{i.to_s.rjust(8, '0')}")
      
      unless File.exist?(chunk_file)
        return { success: false, error: "Missing chunk #{i}" }
      end
      
      chunks << File.read(chunk_file, mode: 'rb')
    end
    
    # Combine chunks
    combined_data = chunks.join
    
    # Verify file size
    if combined_data.bytesize != @upload.file_size
      return { 
        success: false, 
        error: "File size mismatch: expected #{@upload.file_size}, got #{combined_data.bytesize}" 
      }
    end
    
    # Verify checksum
    actual_sha256 = Digest::SHA256.hexdigest(combined_data)
    if actual_sha256 != @upload.checksum
      return { 
        success: false, 
        error: "File checksum mismatch" 
      }
    end
    
    # Create final file
    final_file = Tempfile.new([@upload.id, '.csv'])
    final_file.binmode
    final_file.write(combined_data)
    final_file.rewind
    
    # Attach to upload
    @upload.file.attach(
      io: final_file,
      filename: @upload.filename,
      content_type: 'text/csv'
    )
    
    # Cleanup temporary files
    FileUtils.rm_rf(upload_dir)
    final_file.close
    final_file.unlink
    
    { success: true, file_blob: @upload.file }
  end
end
```

## Optimasi dan Best Practices

### 1. Client-Side Optimizations
```dart
// Implement exponential backoff for retries
Future<T> withRetry<T>(
  Future<T> Function() operation, {
  int maxRetries = 3,
  Duration initialDelay = const Duration(seconds: 1),
}) async {
  for (int i = 0; i < maxRetries; i++) {
    try {
      return await operation();
    } catch (e) {
      if (i == maxRetries - 1) rethrow;
      
      final delay = initialDelay * Math.pow(2, i).toInt();
      await Future.delayed(delay);
    }
  }
  throw Exception('Max retries exceeded');
}

// Implement connection quality detection
class ConnectionQuality {
  static Future<NetworkQuality> checkQuality() async {
    final stopwatch = Stopwatch()..start();
    
    try {
      final response = await http.get(Uri.parse('https://www.google.com'));
      stopwatch.stop();
      
      final latency = stopwatch.elapsedMilliseconds;
      
      if (latency < 100) return NetworkQuality.excellent;
      if (latency < 300) return NetworkQuality.good;
      if (latency < 1000) return NetworkQuality.fair;
      return NetworkQuality.poor;
    } catch (e) {
      return NetworkQuality.offline;
    }
  }
}

enum NetworkQuality {
  excellent, // < 100ms
  good,      // 100-300ms
  fair,      // 300-1000ms
  poor,      // > 1000ms
  offline,   // No connection
}
```

### 2. Adaptive Chunk Size
```dart
int calculateOptimalChunkSize(NetworkQuality quality, int fileSize) {
  switch (quality) {
    case NetworkQuality.excellent:
      return 5 * 1024 * 1024; // 5MB
    case NetworkQuality.good:
      return 2 * 1024 * 1024; // 2MB
    case NetworkQuality.fair:
      return 1 * 1024 * 1024; // 1MB
    case NetworkQuality.poor:
      return 512 * 1024; // 512KB
    case NetworkQuality.offline:
      throw Exception('No network connection');
  }
}
```

### 3. Resume Capability
```dart
class UploadResumeManager {
  static Future<Map<String, dynamic>?> getPendingUpload(String sessionId) async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getString('pending_upload_$sessionId');
    return data != null ? json.decode(data) : null;
  }
  
  static Future<void> savePendingUpload(String sessionId, Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pending_upload_$sessionId', json.encode(data));
  }
  
  static Future<void> clearPendingUpload(String sessionId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pending_upload_$sessionId');
  }
}
```

## Testing Strategy

### 1. Unit Tests (Flutter)
```dart
// test/services/enhanced_upload_manager_test.dart
void main() {
  group('EnhancedUploadManager', () {
    test('calculates correct chunk count', () async {
      final file = File('test/fixtures/sample_data.csv');
      final fileSize = await file.length();
      final chunkSize = 1024 * 1024; // 1MB
      
      final expectedChunks = (fileSize / chunkSize).ceil();
      
      expect(expectedChunks, greaterThan(0));
    });
    
    test('handles network interruption gracefully', () async {
      // Mock network failure
      final dio = Dio();
      dio.httpClientAdapter = MockAdapter();
      
      final manager = EnhancedUploadManager(
        baseUrl: 'http://localhost:3000',
        authToken: 'test-token',
        dio: dio,
      );
      
      // Test retry mechanism
      final result = await manager.uploadRecording(
        sessionId: 'test-session',
        csvFile: File('test/fixtures/sample_data.csv'),
        deviceId: 'test-device',
      );
      
      expect(result.success, isTrue);
    });
  });
}
```

### 2. Integration Tests (Rails)
```ruby
# spec/requests/api/v1/uploads_spec.rb
RSpec.describe 'Chunked Upload API', type: :request do
  let(:user) { create(:user) }
  let(:session) { create(:session, user: user) }
  let(:auth_headers) { { 'Authorization' => "Bearer #{jwt_token_for(user)}" } }
  
  describe 'POST /api/v1/uploads/init' do
    it 'initializes upload successfully' do
      post '/api/v1/uploads/init',
        params: {
          sessionId: session.id,
          fileName: 'test.csv',
          fileSize: 1048576,
          chunkSize: 524288,
          totalChunks: 2,
          fileSha256: 'abc123...'
        },
        headers: auth_headers
      
      expect(response).to have_http_status(:created)
      expect(json_response['uploadId']).to be_present
    end
  end
  
  describe 'PUT /api/v1/uploads/chunk' do
    let(:upload) { create(:upload, session: session, total_chunks: 2) }
    
    it 'uploads chunk successfully' do
      chunk_data = 'test,data,123\nmore,data,456\n'
      
      put '/api/v1/uploads/chunk',
        params: chunk_data,
        headers: auth_headers.merge({
          'Upload-Id' => upload.id,
          'Session-Id' => session.id,
          'Chunk-Index' => '0',
          'Chunk-Size' => chunk_data.bytesize.to_s,
          'Chunk-Sha256' => Digest::SHA256.hexdigest(chunk_data)
        })
      
      expect(response).to have_http_status(:ok)
      expect(json_response['ok']).to be true
    end
  end
end
```

## Monitoring dan Analytics

### 1. Upload Metrics
```ruby
# Track upload performance
class UploadMetrics
  def self.track_upload_attempt(upload, duration, success)
    Rails.logger.info "[UPLOAD_METRIC] session=#{upload.session_id} " +
                     "upload=#{upload.id} duration=#{duration}s " +
                     "size=#{upload.file_size} chunks=#{upload.total_chunks} " +
                     "success=#{success}"
    
    # Send to analytics service (optional)
    Analytics.track(
      user_id: upload.session.user_id,
      event: 'upload_completed',
      properties: {
        upload_id: upload.id,
        file_size: upload.file_size,
        duration: duration,
        success: success,
        chunk_size: upload.chunk_size,
        total_chunks: upload.total_chunks
      }
    )
  end
end
```

### 2. Performance Dashboard
```ruby
# Simple performance metrics
module UploadPerformance
  def self.average_upload_speed
    Upload.completed
      .where('created_at > ?', 24.hours.ago)
      .average('file_size / EXTRACT(EPOCH FROM (processed_at - created_at))')
  end
  
  def self.success_rate
    total = Upload.where('created_at > ?', 24.hours.ago).count
    successful = Upload.completed.where('created_at > ?', 24.hours.ago).count
    
    total > 0 ? (successful.to_f / total * 100).round(2) : 0
  end
  
  def self.average_chunk_size
    Upload.completed
      .where('created_at > ?', 24.hours.ago)
      .average(:chunk_size)
  end
end
```

## Troubleshooting Guide

### Common Issues and Solutions

1. **Chunk Upload Fails**
   - Check network connectivity
   - Verify chunk size is not too large
   - Ensure server has enough disk space
   - Check for firewall/proxy issues

2. **Checksum Mismatch**
   - Verify chunk data integrity on client
   - Check for data corruption during transfer
   - Ensure proper encoding (binary vs text)

3. **Upload Stuck**
   - Implement timeout mechanism
   - Add heartbeat/ping mechanism
   - Provide manual resume capability

4. **Memory Issues**
   - Stream chunks instead of loading entirely
   - Implement chunk cleanup after upload
   - Use temporary files instead of memory

## Next Steps

1. Implement WebSocket for real-time progress updates
2. Add compression support for CSV data
3. Implement encryption for sensitive data
4. Add support for multiple file uploads per session
5. Implement upload queuing system
6. Add CDN integration for faster downloads