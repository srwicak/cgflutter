import express from 'express';
import fs from 'fs';
import path from 'path';
import crypto from 'crypto';
import cors from 'cors';

const app = express();
app.use(cors());
app.use(express.json({ limit: '10mb' }));

const TMP_ROOT = path.resolve('./uploads_tmp');
const OUT_ROOT = path.resolve('./uploads_completed');
fs.mkdirSync(TMP_ROOT, { recursive: true });
fs.mkdirSync(OUT_ROOT, { recursive: true });

function sha256OfFile(filePath) {
  return new Promise((resolve, reject) => {
    const hash = crypto.createHash('sha256');
    const stream = fs.createReadStream(file        Path);
    stream.on('data', (chunk) => hash.update(chunk));
    stream.on('end', () => resolve(hash.digest('hex')));
    stream.on('error', reject);
  });
}

// In-memory registry fallback (persisted in files under tmp as well)
const uploads = new Map();

app.post('/upload/init', (req, res) => {
  const { sessionId, fileName, fileSize, chunkSize, totalChunks, fileSha256 } = req.body || {};
  if (!sessionId || !fileName || !fileSize || !chunkSize || !totalChunks) {
    return res.status(400).json({ error: 'Missing fields' });
  }
  const uploadId = `${sessionId}-${Date.now()}`;
  const dir = path.join(TMP_ROOT, uploadId);
  fs.mkdirSync(dir, { recursive: true });
  const meta = { uploadId, sessionId, fileName, fileSize, chunkSize, totalChunks, fileSha256, received: new Set() };
  uploads.set(uploadId, meta);
  fs.writeFileSync(path.join(dir, 'meta.json'), JSON.stringify({ ...meta, received: [] }, null, 2));
  return res.status(201).json({ uploadId });
});

app.put('/upload/chunk', async (req, res) => {
  const uploadId = req.get('Upload-Id');
  const sessionId = req.get('Session-Id');
  const idxStr = req.get('Chunk-Index');
  const chunkSizeStr = req.get('Chunk-Size');
  const chunkSha = req.get('Chunk-Sha256');
  if (!uploadId || !idxStr || !chunkSizeStr || !sessionId) {
    return res.status(400).json({ error: 'Missing chunk headers' });
  }
  const index = parseInt(idxStr, 10);
  const expectedSize = parseInt(chunkSizeStr, 10);
  const dir = path.join(TMP_ROOT, uploadId);
  if (!fs.existsSync(dir)) return res.status(404).json({ error: 'Upload not found' });

  const chunksDir = path.join(dir, 'chunks');
  fs.mkdirSync(chunksDir, { recursive: true });

  // Accumulate raw bytes
  const chunks = [];
  let total = 0;
  for await (const chunk of req) {
    chunks.push(chunk);
    total += chunk.length;
  }
  if (total !== expectedSize) {
    return res.status(400).json({ error: 'Chunk size mismatch', expected: expectedSize, got: total });
  }
  const buf = Buffer.concat(chunks);
  if (chunkSha) {
    const sha = crypto.createHash('sha256').update(buf).digest('hex');
    if (sha !== chunkSha) return res.status(400).json({ error: 'Chunk checksum mismatch' });
  }

  const chunkPath = path.join(chunksDir, `chunk_${index.toString().padStart(8, '0')}`);
  fs.writeFileSync(chunkPath, buf);

  // Update meta
  const metaPath = path.join(dir, 'meta.json');
  const meta = JSON.parse(fs.readFileSync(metaPath, 'utf-8'));
  meta.received = Array.from(new Set([...(meta.received || []), index]));
  fs.writeFileSync(metaPath, JSON.stringify(meta, null, 2));

  return res.json({ ok: true });
});

app.post('/upload/complete', async (req, res) => {
  const { uploadId, sessionId } = req.body || {};
  if (!uploadId || !sessionId) return res.status(400).json({ error: 'Missing fields' });
  const dir = path.join(TMP_ROOT, uploadId);
  if (!fs.existsSync(dir)) return res.status(404).json({ error: 'Upload not found' });
  const metaPath = path.join(dir, 'meta.json');
  const meta = JSON.parse(fs.readFileSync(metaPath, 'utf-8'));

  // Validate all chunks present
  const received = new Set(meta.received || []);
  if (received.size !== meta.totalChunks) {
    return res.status(400).json({ error: 'Not all chunks uploaded', received: received.size, expected: meta.totalChunks });
  }

  // Concatenate
  const outName = `${sessionId}_${meta.fileName}`;
  const outPath = path.join(OUT_ROOT, outName);
  const out = fs.createWriteStream(outPath);
  for (let i = 0; i < meta.totalChunks; i++) {
    const chunkPath = path.join(dir, 'chunks', `chunk_${i.toString().padStart(8, '0')}`);
    await new Promise((resolve, reject) => {
      const r = fs.createReadStream(chunkPath);
      r.on('error', reject);
      r.on('end', resolve);
      r.pipe(out, { end: false });
    });
  }
  out.end();
  await new Promise((r) => out.on('close', r));

  // Verify final checksum if provided
  if (meta.fileSha256) {
    const finalSha = await sha256OfFile(outPath);
    if (finalSha !== meta.fileSha256) {
      return res.status(400).json({ error: 'Final checksum mismatch' });
    }
  }

  // Cleanup tmp
  fs.rmSync(dir, { recursive: true, force: true });
  return res.json({ ok: true, path: outPath });
});

const port = process.env.PORT || 3000;
app.listen(port, () => console.log(`Chunk server running on http://localhost:${port}`));
