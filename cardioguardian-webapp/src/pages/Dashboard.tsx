import { useState, useEffect } from 'react';
import { Users, Heart, Activity, AlertTriangle, TrendingUp, Clock, MapPin, Smartphone, LogOut } from 'lucide-react';

interface Patient {
  id: string;
  name: string;
  email: string;
  phone: string;
  lastReading: string;
  status: 'normal' | 'warning' | 'critical';
  deviceConnected: boolean;
  heartRate: number;
  bloodPressure: string;
  location: string;
}

interface SystemStats {
  totalPatients: number;
  activeDevices: number;
  criticalAlerts: number;
  normalReadings: number;
}

export default function Dashboard() {
  const [patients, setPatients] = useState<Patient[]>([]);
  const [stats, setStats] = useState<SystemStats>({
    totalPatients: 0,
    activeDevices: 0,
    criticalAlerts: 0,
    normalReadings: 0
  });
  const [loading, setLoading] = useState(true);
  const [selectedPatient, setSelectedPatient] = useState<Patient | null>(null);

  const handleLogout = () => {
    localStorage.removeItem('adminToken');
    localStorage.removeItem('adminEmail');
    window.location.href = '/login';
  };

  // Mock data for demonstration
  useEffect(() => {
    const mockPatients: Patient[] = [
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
      },
      {
        id: '4',
        name: 'Maria Gonzales',
        email: 'maria@example.com',
        phone: '+62 815-6789-0123',
        lastReading: '1 menit yang lalu',
        status: 'normal',
        deviceConnected: true,
        heartRate: 68,
        bloodPressure: '118/78',
        location: 'Medan'
      }
    ];

    setTimeout(() => {
      setPatients(mockPatients);
      setStats({
        totalPatients: mockPatients.length,
        activeDevices: mockPatients.filter(p => p.deviceConnected).length,
        criticalAlerts: mockPatients.filter(p => p.status === 'critical').length,
        normalReadings: mockPatients.filter(p => p.status === 'normal').length
      });
      setLoading(false);
    }, 1000);
  }, []);

  const getStatusColor = (status: string) => {
    switch (status) {
      case 'normal': return 'text-green-600 bg-green-100';
      case 'warning': return 'text-yellow-600 bg-yellow-100';
      case 'critical': return 'text-red-600 bg-red-100';
      default: return 'text-gray-600 bg-gray-100';
    }
  };

  const getStatusIcon = (status: string) => {
    switch (status) {
      case 'normal': return <div className="w-3 h-3 bg-green-500 rounded-full" />;
      case 'warning': return <div className="w-3 h-3 bg-yellow-500 rounded-full" />;
      case 'critical': return <div className="w-3 h-3 bg-red-500 rounded-full" />;
      default: return <div className="w-3 h-3 bg-gray-500 rounded-full" />;
    }
  };

  if (loading) {
    return (
      <div className="min-h-screen bg-gray-50 flex items-center justify-center">
        <div className="text-center">
          <div className="animate-spin rounded-full h-12 w-12 border-b-2 border-blue-600 mx-auto mb-4"></div>
          <p className="text-gray-600">Memuat data pasien...</p>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-gray-50">
      {/* Header */}
      <header className="bg-white shadow-sm border-b">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="flex justify-between items-center py-4">
            <div className="flex items-center space-x-3">
              <Heart className="h-8 w-8 text-red-500" />
              <h1 className="text-2xl font-bold text-gray-900">CardioGuardian Admin</h1>
            </div>
            <div className="flex items-center space-x-4">
              <div className="text-sm text-gray-500">
                Terakhir update: {new Date().toLocaleTimeString('id-ID')}
              </div>
              <button
                onClick={handleLogout}
                className="flex items-center space-x-2 px-3 py-2 text-sm text-gray-600 hover:text-gray-900 hover:bg-gray-100 rounded-md transition-colors"
              >
                <LogOut className="h-4 w-4" />
                <span>Keluar</span>
              </button>
              <div className="w-8 h-8 bg-blue-600 rounded-full flex items-center justify-center">
                <span className="text-white text-sm font-medium">A</span>
              </div>
            </div>
          </div>
        </div>
      </header>

      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {/* Stats Cards */}
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6 mb-8">
          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm font-medium text-gray-600">Total Pasien</p>
                <p className="text-3xl font-bold text-gray-900">{stats.totalPatients}</p>
              </div>
              <Users className="h-8 w-8 text-blue-600" />
            </div>
          </div>

          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm font-medium text-gray-600">Perangkat Aktif</p>
                <p className="text-3xl font-bold text-gray-900">{stats.activeDevices}</p>
              </div>
              <Smartphone className="h-8 w-8 text-green-600" />
            </div>
          </div>

          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm font-medium text-gray-600">Peringatan Kritis</p>
                <p className="text-3xl font-bold text-red-600">{stats.criticalAlerts}</p>
              </div>
              <AlertTriangle className="h-8 w-8 text-red-600" />
            </div>
          </div>

          <div className="bg-white rounded-lg shadow p-6">
            <div className="flex items-center justify-between">
              <div>
                <p className="text-sm font-medium text-gray-600">Pembacaan Normal</p>
                <p className="text-3xl font-bold text-gray-900">{stats.normalReadings}</p>
              </div>
              <TrendingUp className="h-8 w-8 text-green-600" />
            </div>
          </div>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
          {/* Patients List */}
          <div className="lg:col-span-2">
            <div className="bg-white rounded-lg shadow">
              <div className="px-6 py-4 border-b border-gray-200">
                <h2 className="text-lg font-semibold text-gray-900">Daftar Pasien</h2>
              </div>
              <div className="divide-y divide-gray-200">
                {patients.map((patient) => (
                  <div
                    key={patient.id}
                    className="px-6 py-4 hover:bg-gray-50 cursor-pointer transition-colors"
                    onClick={() => setSelectedPatient(patient)}
                  >
                    <div className="flex items-center justify-between">
                      <div className="flex items-center space-x-4">
                        {getStatusIcon(patient.status)}
                        <div>
                          <p className="text-sm font-medium text-gray-900">{patient.name}</p>
                          <p className="text-sm text-gray-500">{patient.email}</p>
                        </div>
                      </div>
                      <div className="text-right">
                        <p className="text-sm text-gray-900">{patient.phone}</p>
                        <p className="text-xs text-gray-500">{patient.lastReading}</p>
                      </div>
                    </div>
                    <div className="mt-3 flex items-center space-x-4">
                      <div className="flex items-center space-x-1">
                        <Activity className="h-4 w-4 text-gray-400" />
                        <span className="text-sm text-gray-600">
                          {patient.deviceConnected ? `${patient.heartRate} bpm` : 'Tidak terhubung'}
                        </span>
                      </div>
                      <div className="flex items-center space-x-1">
                        <MapPin className="h-4 w-4 text-gray-400" />
                        <span className="text-sm text-gray-600">{patient.location}</span>
                      </div>
                      <span className={`px-2 py-1 text-xs font-medium rounded-full ${getStatusColor(patient.status)}`}>
                        {patient.status === 'normal' ? 'Normal' : patient.status === 'warning' ? 'Peringatan' : 'Kritis'}
                      </span>
                    </div>
                  </div>
                ))}
              </div>
            </div>
          </div>

          {/* Patient Details */}
          <div className="lg:col-span-1">
            <div className="bg-white rounded-lg shadow">
              <div className="px-6 py-4 border-b border-gray-200">
                <h2 className="text-lg font-semibold text-gray-900">Detail Pasien</h2>
              </div>
              <div className="p-6">
                {selectedPatient ? (
                  <div className="space-y-4">
                    <div>
                      <h3 className="text-lg font-medium text-gray-900">{selectedPatient.name}</h3>
                      <p className="text-sm text-gray-500">{selectedPatient.email}</p>
                    </div>
                    
                    <div className="space-y-3">
                      <div className="flex justify-between">
                        <span className="text-sm text-gray-600">Telepon:</span>
                        <span className="text-sm font-medium">{selectedPatient.phone}</span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-sm text-gray-600">Lokasi:</span>
                        <span className="text-sm font-medium">{selectedPatient.location}</span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-sm text-gray-600">Status Perangkat:</span>
                        <span className={`text-sm font-medium ${selectedPatient.deviceConnected ? 'text-green-600' : 'text-red-600'}`}>
                          {selectedPatient.deviceConnected ? 'Terhubung' : 'Tidak Terhubung'}
                        </span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-sm text-gray-600">Denyut Jantung:</span>
                        <span className="text-sm font-medium">{selectedPatient.heartRate} bpm</span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-sm text-gray-600">Tekanan Darah:</span>
                        <span className="text-sm font-medium">{selectedPatient.bloodPressure}</span>
                      </div>
                      <div className="flex justify-between">
                        <span className="text-sm text-gray-600">Pembacaan Terakhir:</span>
                        <span className="text-sm font-medium">{selectedPatient.lastReading}</span>
                      </div>
                    </div>

                    <div className="pt-4">
                      <span className={`inline-flex items-center px-3 py-1 rounded-full text-sm font-medium ${getStatusColor(selectedPatient.status)}`}>
                        {getStatusIcon(selectedPatient.status)}
                        <span className="ml-2">
                          {selectedPatient.status === 'normal' ? 'Kondisi Normal' : 
                           selectedPatient.status === 'warning' ? 'Peringatan' : 'Kritis'}
                        </span>
                      </span>
                    </div>
                  </div>
                ) : (
                  <div className="text-center text-gray-500">
                    <Users className="h-12 w-12 mx-auto mb-3 text-gray-300" />
                    <p className="text-sm">Pilih pasien untuk melihat detail</p>
                  </div>
                )}
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}