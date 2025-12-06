import 'package:flutter_test/flutter_test.dart';
import 'package:cardioguardian/services/auth_service.dart';

void main() {
  group('AuthService Registration Tests', () {
    setUp(() {
      // AuthService initialization would go here if needed
    });

    test('User.fromJson should handle int ID correctly', () {
      // Test case: Rails returns int ID, but Flutter expects String
      final jsonData = {
        'id': 123, // int from Rails
        'email': 'test@example.com',
        'name': 'Test User',
        'phone': '08123456789',
        'created_at': '2024-01-01T00:00:00Z',
      };

      final user = User.fromJson(jsonData);
      
      expect(user.id, equals('123')); // Should convert int to String
      expect(user.email, equals('test@example.com'));
      expect(user.name, equals('Test User'));
      expect(user.phone, equals('08123456789'));
      expect(user.createdAt, isA<DateTime>());
    });

    test('User.fromJson should handle String ID correctly', () {
      // Test case: Rails returns String ID (fallback)
      final jsonData = {
        'id': '456', // String ID
        'email': 'test2@example.com',
        'name': 'Test User 2',
        'phone': '08123456780',
        'created_at': '2024-01-02T00:00:00Z',
      };

      final user = User.fromJson(jsonData);
      
      expect(user.id, equals('456')); // Should remain String
      expect(user.email, equals('test2@example.com'));
      expect(user.name, equals('Test User 2'));
      expect(user.phone, equals('08123456780'));
    });

    test('User.fromJson should handle null values gracefully', () {
      // Test case: Minimal data from Rails
      final jsonData = {
        'id': 789,
        'email': 'minimal@example.com',
        'name': 'Minimal User',
      };

      final user = User.fromJson(jsonData);
      
      expect(user.id, equals('789'));
      expect(user.email, equals('minimal@example.com'));
      expect(user.name, equals('Minimal User'));
      expect(user.phone, isNull);
      expect(user.createdAt, isNull);
    });

    test('AuthResult should handle success state', () {
      final user = User(
        id: '1',
        email: 'test@example.com',
        name: 'Test User',
      );
      
      final result = AuthResult.success(user);
      
      expect(result.success, isTrue);
      expect(result.user, equals(user));
      expect(result.error, isNull);
    });

    test('AuthResult should handle error state', () {
      const errorMessage = 'Registration failed';
      
      final result = AuthResult.error(errorMessage);
      
      expect(result.success, isFalse);
      expect(result.user, isNull);
      expect(result.error, equals(errorMessage));
    });
  });
}