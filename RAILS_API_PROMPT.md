# Prompt for AI Agent: Add Chunked Upload API to Rails App

## Context

I have an existing Rails web application that displays patient Holter monitoring data with charts. The app currently has CSV upload functionality via standard form upload. I need to **add new API endpoints** to receive large CSV files from a Flutter mobile app using chunked upload with resume capability.

**This is an enhancement to existing app** - I already have:
- Patient management
- CSV processing and charting
- Database models and views
- Standard file upload interface

**What I need to ADD:**
- 3 new API endpoints for chunked upload from mobile app
- Database tracking for upload sessions
- CSV parsing and data storage after upload completes

---

## Requirements

### API Endpoints to Implement

#### 1. POST `/api/upload/init`

Initialize a new chunked upload session.

**Request Body (JSON):**
```json
{
  "sessionId": "session-abc-123",
  "fileName": "recording_2024-11-15.csv",
  "fileSize": 52428800,
  "chunkSize": 2097152,
  "totalChunks": 25,
  "fileSha256": "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  "patientId": 42
}
```

**Response (JSON):**
```json
{
  "uploadId": "upload-xyz-789"
}
```

**What to do:**
- Create database record to track this upload session
- Link to patient and recording
- Store metadata (file size, chunks, checksum)
- Return unique uploadId for subsequent requests

---

#### 2. PUT `/api/upload/chunk`

Upload a single chunk of the file.

**Request Headers:**
```
Upload-Id: upload-xyz-789
Session-Id: session-abc-123
Chunk-Index: 0
Chunk-Size: 2097152
Chunk-Sha256: abc123def456...
Content-Type: application/octet-stream
```

**Request Body:**
Raw binary bytes (NOT JSON, NOT multipart/form-data)

**Response (JSON):**
```json
{
  "ok": true
}
```

**What to do:**
- Read raw request body using `request.body.read`
- Verify chunk size matches header
- Verify SHA256 checksum of chunk
- Save chunk to temporary storage: `tmp/uploads/<uploadId>/chunks/chunk_00000000`
- Update database to mark this chunk as received
- Make idempotent (re-uploading same chunk should work)

**IMPORTANT:** The Flutter client sends raw binary data in request body, not form-data!

---

#### 3. POST `/api/upload/complete`

Finalize the upload after all chunks received.

**Request Body (JSON):**
```json
{
  "uploadId": "upload-xyz-789",
  "sessionId": "session-abc-123"
}
```

**Response (JSON):**
```json
{
  "ok": true,
  "recordingId": 15,
  "path": "/storage/uploads/patient_42/session-abc-123.csv"
}
```

**What to do:**
1. Verify all chunks received (check against totalChunks)
2. Concatenate chunks in order to create complete CSV file
3. Verify final file SHA256 matches expected hash
4. Store complete CSV file (ActiveStorage or `storage/uploads/<patient_id>/`)
5. Trigger background job to parse CSV and store data (see Data Flow below)
6. Cleanup temporary chunks
7. Return success with recordingId

---

## Database Schema Additions

Add these models to track uploads and store parsed data:

### 1. `recordings` table (or `holter_sessions`)

Represents one Holter monitoring session for a patient.

```ruby
# Migration
create_table :recordings do |t|
  t.references :patient, null: false, foreign_key: true
  t.string :session_id, null: false, index: true  # From Flutter app
  t.datetime :start_time
  t.datetime :end_time
  t.integer :duration_seconds
  t.integer :total_samples
  t.decimal :sample_rate
  t.string :csv_file_path  # Or use ActiveStorage
  t.string :status, default: 'uploading'  # uploading, processing, completed, failed
  t.timestamps
end

# Model associations
# belongs_to :patient
# has_one :upload_session
# has_many :biopotential_samples
```

### 2. `upload_sessions` table

Tracks chunked upload progress.

```ruby
# Migration
create_table :upload_sessions do |t|
  t.references :recording, null: false, foreign_key: true
  t.string :upload_id, null: false, index: { unique: true }
  t.string :session_id, null: false
  t.string :file_name
  t.bigint :file_size
  t.integer :chunk_size
  t.integer :total_chunks
  t.string :file_sha256
  t.json :chunks_received, default: []  # Array of chunk indices received
  t.integer :chunks_received_count, default: 0
  t.string :status, default: 'pending'  # pending, uploading, completed, failed
  t.timestamps
end
```

### 3. `biopotential_samples` table (optional but recommended)

Store parsed CSV data for efficient querying and charting.

```ruby
# Migration
create_table :biopotential_samples do |t|
  t.references :recording, null: false, foreign_key: true
  t.datetime :timestamp, null: false
  t.integer :sample_value, null: false
  t.bigint :sequence_number, null: false
  t.timestamps
end

add_index :biopotential_samples, [:recording_id, :timestamp]
add_index :biopotential_samples, [:recording_id, :sequence_number]
```

**Alternative:** If recordings generate millions of samples, consider keeping only the CSV file and generating aggregated/downsampled data for charts on-demand.

---

## Data Flow

### Upload Process

```
1. Mobile app → POST /api/upload/init (with patientId, sessionId)
   ↓
   Create Recording record (status: "uploading")
   Create UploadSession record
   ↓
   Return uploadId

2. Mobile app → PUT /api/upload/chunk (repeat for each chunk)
   ↓
   Save chunk to tmp/uploads/<uploadId>/chunks/chunk_NNNNNNNN
   Update UploadSession.chunks_received array
   ↓
   Return ok: true

3. Mobile app → POST /api/upload/complete
   ↓
   Verify all chunks received
   ↓
   Concatenate chunks → final CSV file
   ↓
   Verify file SHA256
   ↓
   Store CSV file to permanent storage
   ↓
   Update Recording status → "processing"
   ↓
   Enqueue background job: ParseCsvJob.perform_later(recording_id)
   ↓
   Return ok: true

4. Background job ParseCsvJob
   ↓
   Read CSV file line by line
   ↓
   Bulk insert to biopotential_samples table
   ↓
   Update Recording status → "completed"
   ↓
   Delete temporary chunks
```

### Viewing Data

Existing charts/views can query data efficiently:

```ruby
# Controller action for chart data
def show
  @recording = Recording.find(params[:id])
  
  # Option 1: Query parsed samples from database
  @samples = @recording.biopotential_samples
                       .order(:sequence_number)
                       .limit(10000)  # Downsample if needed
  
  # Option 2: Read from CSV file directly (for full resolution)
  # csv_data = CSV.read(@recording.csv_file_path)
  
  render json: @samples
end
```

---

## CSV Format Reference

The Flutter app generates CSV files with this format:

```csv
timestamp,sample_value
2024-11-15T10:30:00.000Z,512
2024-11-15T10:30:00.004Z,528
2024-11-15T10:30:00.008Z,545
...
```

- **timestamp:** ISO 8601 format with milliseconds
- **sample_value:** Integer biopotential reading (e.g., 0-1023 for 10-bit ADC)
- Sample rate: typically 250-500 Hz (4ms or 2ms intervals)
- File size: Can be 50MB+ for 24-hour recordings

---

## Technical Implementation Details

### Chunk Storage

Store temporary chunks with zero-padded filenames for correct ordering:

```ruby
# tmp/uploads/<uploadId>/chunks/
chunk_00000000
chunk_00000001
chunk_00000002
...
chunk_00000024
```

### Chunk Concatenation

```ruby
# Pseudo-code for concatenating chunks
def assemble_file(upload_session)
  output_path = Rails.root.join('storage', 'uploads', "patient_#{recording.patient_id}", "#{session_id}.csv")
  
  File.open(output_path, 'wb') do |output|
    (0...upload_session.total_chunks).each do |i|
      chunk_path = chunk_file_path(upload_session.upload_id, i)
      output.write(File.binread(chunk_path))
    end
  end
  
  output_path
end
```

### Checksum Verification

```ruby
require 'digest'

def verify_checksum(file_path, expected_sha256)
  actual_sha256 = Digest::SHA256.file(file_path).hexdigest
  actual_sha256 == expected_sha256
end
```

### Background Job for CSV Parsing

Use ActiveJob (with Sidekiq or other backend) to avoid request timeout:

```ruby
class ParseCsvJob < ApplicationJob
  queue_as :default
  
  def perform(recording_id)
    recording = Recording.find(recording_id)
    
    samples_to_insert = []
    sequence = 0
    
    CSV.foreach(recording.csv_file_path, headers: true) do |row|
      samples_to_insert << {
        recording_id: recording.id,
        timestamp: Time.zone.parse(row['timestamp']),
        sample_value: row['sample_value'].to_i,
        sequence_number: sequence,
        created_at: Time.current,
        updated_at: Time.current
      }
      sequence += 1
      
      # Bulk insert every 10,000 rows
      if samples_to_insert.size >= 10_000
        BiopotentialSample.insert_all(samples_to_insert)
        samples_to_insert.clear
      end
    end
    
    # Insert remaining
    BiopotentialSample.insert_all(samples_to_insert) if samples_to_insert.any?
    
    # Update recording metadata
    recording.update!(
      status: 'completed',
      total_samples: sequence,
      sample_rate: calculate_sample_rate(recording)
    )
  end
end
```

**Note:** For very large files (millions of rows), consider:
- Using `activerecord-import` gem for better performance
- Or keeping only the CSV file and generating aggregated views on-demand
- Or downsampling data before storage (e.g., keep 1 sample per 10)

---

## Additional Requirements

### CORS Configuration

Enable CORS for Flutter mobile app:

```ruby
# config/initializers/cors.rb
Rails.application.config.middleware.insert_before 0, Rack::Cors do
  allow do
    origins '*'  # Or specific domain in production
    resource '/api/*',
      headers: :any,
      methods: [:get, :post, :put, :patch, :delete, :options, :head],
      expose: ['Upload-Id', 'Session-Id']
  end
end
```

### Authentication (Optional)

Add API token authentication if needed:

```ruby
# In controller
before_action :authenticate_api_token

def authenticate_api_token
  token = request.headers['Authorization']&.split(' ')&.last
  # Verify token against database or JWT
end
```

### Error Handling

Provide clear error responses:

```ruby
# Missing chunks
{ error: 'Not all chunks uploaded', received: 20, expected: 25 }

# Checksum mismatch
{ error: 'Chunk checksum mismatch', expected: 'abc...', got: 'def...' }

# File not found
{ error: 'Upload session not found' }
```

### Logging

Log upload progress for debugging:

```ruby
Rails.logger.info "Upload #{upload_id}: Received chunk #{index}/#{total_chunks}"
Rails.logger.info "Upload #{upload_id}: Completed, file size: #{file_size} bytes"
```

---

## Files to Generate

Please create these files for the Rails app:

1. **Migrations:**
   - `db/migrate/YYYYMMDDHHMMSS_create_recordings.rb`
   - `db/migrate/YYYYMMDDHHMMSS_create_upload_sessions.rb`
   - `db/migrate/YYYYMMDDHHMMSS_create_biopotential_samples.rb`

2. **Models:**
   - `app/models/recording.rb` (with associations and validations)
   - `app/models/upload_session.rb`
   - `app/models/biopotential_sample.rb`

3. **Controller:**
   - `app/controllers/api/uploads_controller.rb` (with all 3 actions)

4. **Routes:**
   - Update `config/routes.rb` to add API endpoints

5. **Background Job:**
   - `app/jobs/parse_csv_job.rb`

6. **Service Object (optional but recommended):**
   - `app/services/chunk_assembler_service.rb` (handles chunk concatenation and verification)

7. **Configuration:**
   - Update `config/initializers/cors.rb` for CORS

---

## Reference Implementation

The Node.js server currently handling uploads:
- Receives raw binary chunks (not multipart/form-data)
- Stores chunks with zero-padded filenames
- Uses crypto.createHash('sha256') for verification
- Concatenates chunks sequentially using streams

The Rails implementation should follow the same approach but adapted to Rails conventions.

---

## Testing Checklist

After implementation, verify:

- [ ] Can initialize upload and get uploadId
- [ ] Can upload chunks in order (0, 1, 2, ...)
- [ ] Can upload chunks out of order (resume scenario)
- [ ] Chunk checksum verification works
- [ ] Re-uploading same chunk is idempotent
- [ ] Complete fails if chunks missing
- [ ] Final file checksum verification works
- [ ] CSV parsing job runs successfully
- [ ] Data appears correctly in database
- [ ] Existing chart views work with new data
- [ ] Temporary chunks cleaned up after completion
- [ ] Multiple patients can upload simultaneously without conflict

---

## Performance Considerations

For production deployment:

1. **Large Files:** Files can be 50-200MB for 24-hour recordings
2. **Concurrent Uploads:** Support multiple patients uploading simultaneously
3. **Database:** Add proper indexes on recording_id, timestamp, sequence_number
4. **Storage:** Consider object storage (S3, GCS) for CSV files in production
5. **Downsampling:** For chart rendering, downsample data (show every Nth sample)
6. **Cleanup:** Implement scheduled job to clean up failed/abandoned uploads after 24 hours

---

## Success Criteria

The implementation is complete when:
- Mobile app can successfully upload large CSV files via chunked transfer
- Upload can resume if interrupted (chunks already uploaded are skipped)
- Data is properly stored and linked to correct patient
- Existing chart views display the new data correctly
- No conflicts with existing upload functionality

---

## Notes

- This is an **addition** to existing Rails app, not a replacement
- Keep existing file upload form for manual CSV uploads
- Both upload methods should result in same data structure
- Focus on production-ready code with proper error handling
- Use Rails conventions and best practices
