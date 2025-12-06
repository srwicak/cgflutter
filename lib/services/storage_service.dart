import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  final FlutterSecureStorage _secureStorage;

  StorageService() : _secureStorage = const FlutterSecureStorage();

  Future<void> storeToken(String token) async {
    await _secureStorage.write(key: 'auth_token', value: token);
  }

  Future<String?> getToken() async {
    return await _secureStorage.read(key: 'auth_token');
  }

  Future<void> deleteToken() async {
    await _secureStorage.delete(key: 'auth_token');
  }

  Future<void> storeUserData(String userData) async {
    await _secureStorage.write(key: 'user_data', value: userData);
  }

  Future<String?> getUserData() async {
    return await _secureStorage.read(key: 'user_data');
  }

  Future<void> deleteUserData() async {
    await _secureStorage.delete(key: 'user_data');
  }

  Future<void> clearAll() async {
    await _secureStorage.deleteAll();
  }
}