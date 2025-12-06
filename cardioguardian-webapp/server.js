import express from 'express';
import cors from 'cors';
import { createServer } from 'http';
import { Server } from 'socket.io';

const app = express();
const server = createServer(app);
const io = new Server(server, {
  cors: {
    origin: "*",
    methods: ["GET", "POST"]
  }
});

// Middleware
app.use(cors());
app.use(express.json());

// Mock data
let patients = [
  {
    id: '1',
    name: 'Budi Santoso',
    email: 'budi@example.com',
    phone: '+62 812-3456-7890',
    lastReading: '2 menit yang lalu',
    status: 'normal',
    deviceConnected: true,
    heartRate: 72,
    bloodPressure: '120/80',
    location: 'Jakarta'
  },
  {
    id: '2',
    name: 'Siti Nurhaliza',
    email: 'siti@example.com',
    phone: '+62 813-4567-8901',
    lastReading: '5 menit yang lalu',
    status: 'warning',
    deviceConnected: true,
    heartRate: 95,
    bloodPressure: '140/90',
    location: 'Bandung'
  },
  {
    id: '3',
    name: 'Ahmad Rahman',
    email: 'ahmad@example.com',
    phone: '+62 814-5678-9012',
    lastReading: '1 jam yang lalu',
    status: 'critical',
    deviceConnected: false,
    heartRate: 0,
    bloodPressure: 'N/A',
    location: 'Surabaya'
  }
];

// API Routes
app.get('/api/v1/patients', (req, res) => {
  res.json({
    success: true,
    data: patients,
    timestamp: new Date().toISOString()
  });
});

app.get('/api/v1/stats', (req, res) => {
  const stats = {
    totalPatients: patients.length,
    activeDevices: patients.filter(p => p.deviceConnected).length,
    criticalAlerts: patients.filter(p => p.status === 'critical').length,
    normalReadings: patients.filter(p => p.status === 'normal').length
  };
  
  res.json({
    success: true,
    data: stats,
    timestamp: new Date().toISOString()
  });
});

app.post('/api/v1/patients/:id/reading', (req, res) => {
  const { id } = req.params;
  const { heartRate, bloodPressure, status } = req.body;
  
  const patient = patients.find(p => p.id === id);
  if (!patient) {
    return res.status(404).json({
      success: false,
      message: 'Patient not found'
    });
  }
  
  // Update patient data
  patient.heartRate = heartRate;
  patient.bloodPressure = bloodPressure;
  patient.status = status;
  patient.lastReading = 'Baru saja';
  patient.deviceConnected = true;
  
  // Emit real-time update
  io.emit('patientUpdate', patient);
  
  res.json({
    success: true,
    message: 'Reading updated successfully',
    data: patient
  });
});

// Authentication routes
app.post('/api/v1/auth/login', (req, res) => {
  const { email, password } = req.body;
  console.log('🔐 Login attempt:', { email, hasPassword: !!password });
  
  // Mock authentication - accept any credentials for demo
  if (email && password) {
    res.json({
      success: true,
      message: 'Login successful',
      data: {
        token: 'demo-jwt-token-' + Date.now(),
        user: {
          id: 'admin-1',
          email: email,
          name: 'Admin CardioGuardian'
        }
      }
    });
  } else {
    res.status(400).json({
      success: false,
      message: 'Email and password are required'
    });
  }
});

app.post('/api/v1/auth/register', (req, res) => {
  const { name, email, phone, password } = req.body;
  console.log('📝 Register attempt:', { name, email, phone, hasPassword: !!password });
  
  if (!name || !email || !phone || !password) {
    console.log('❌ Missing fields:', { name: !!name, email: !!email, phone: !!phone, password: !!password });
    return res.status(400).json({
      success: false,
      message: 'All fields are required'
    });
  }
  
  console.log('✅ Register successful for:', email);
  res.json({
    success: true,
    message: 'Registration successful',
    data: {
      id: 'user-' + Date.now(),
      name,
      email,
      phone
    }
  });
});

app.post('/api/v1/auth/forgot-password', (req, res) => {
  const { email } = req.body;
  
  if (!email) {
    return res.status(400).json({
      success: false,
      message: 'Email is required'
    });
  }
  
  res.json({
    success: true,
    message: 'Password reset link has been sent to your email'
  });
});

// Socket.io for real-time updates
io.on('connection', (socket) => {
  console.log('Client connected:', socket.id);
  
  socket.on('disconnect', () => {
    console.log('Client disconnected:', socket.id);
  });
});

// Health check
app.get('/health', (req, res) => {
  res.json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime()
  });
});

const PORT = process.env.PORT || 8080;
server.listen(PORT, '0.0.0.0', () => {
  console.log(`🚀 CardioGuardian API Server running on port ${PORT}`);
  console.log(`📡 WebSocket server ready for real-time updates`);
  console.log(`🔧 API Base URL: http://localhost:${PORT}/api/v1`);
});