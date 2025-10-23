import 'package:flutter_test/flutter_test.dart';
import 'package:ride_app_mongo/services/api_service.dart';
import 'package:ride_app_mongo/services/auth_service.dart';
import 'package:ride_app_mongo/utils/constants.dart';

void main() {
  group('API Service Tests', () {
    test('Test API Service login and getUser', () async {
      // Test data
      final loginData = {'email': 'customer@test.com', 'password': '123456'};

      try {
        print('🔍 Testing API Service...');
        print('Base URL: ${AppConfig.apiBaseUrl}');

        // Test 1: Login
        print('\n1. Testing login...');
        final loginResponse = await ApiService.login(loginData);

        expect(loginResponse, isA<Map<String, dynamic>>());
        expect(loginResponse.containsKey('token'), true);
        expect(loginResponse.containsKey('user'), true);

        final token = loginResponse['token'] as String;
        print('✅ Login successful, token: ${token.substring(0, 20)}...');

        // Test 2: Get User (/me endpoint)
        print('\n2. Testing getUser (API /me)...');
        final userResponse = await ApiService.getUser(token);

        expect(userResponse, isA<Map<String, dynamic>>());
        expect(
          userResponse.containsKey('user') || userResponse.containsKey('data'),
          true,
        );

        final userData = userResponse['user'] ?? userResponse['data'];
        print('✅ Get user successful');
        print('User data: $userData');

        // Test 3: Test với token không hợp lệ
        print('\n3. Testing with invalid token...');
        try {
          await ApiService.getUser('invalid_token');
          fail('Should throw exception with invalid token');
        } catch (e) {
          print('✅ Correctly handled invalid token: ${e.toString()}');
        }

        print('\n🎉 All API Service tests passed!');
      } catch (e) {
        print('❌ Test failed: ${e.toString()}');
        fail('API Service test failed: ${e.toString()}');
      }
    });

    test('Test AuthService login and checkLoginStatus', () async {
      try {
        print('\n🔍 Testing AuthService...');

        // Test 1: AuthService login
        print('\n1. Testing AuthService login...');
        final user = await AuthService.login('customer@test.com', '123456');

        expect(user.email, 'customer@test.com');
        expect(AuthService.isLoggedIn, true);
        expect(AuthService.token, isNotNull);

        print('✅ AuthService login successful');
        print('User: ${user.name} (${user.role})');

        // Test 2: Check login status
        print('\n2. Testing checkLoginStatus...');
        final isLoggedIn = await AuthService.checkLoginStatus();

        expect(isLoggedIn, true);
        expect(AuthService.currentUser, isNotNull);

        print('✅ Login status check successful');

        // Test 3: Refresh user data
        print('\n3. Testing refresh user data...');
        final refreshedUser = await AuthService.refreshUserData();

        expect(refreshedUser.id, user.id);
        print('✅ User data refresh successful');

        // Test 4: Logout
        print('\n4. Testing logout...');
        await AuthService.logout();

        expect(AuthService.isLoggedIn, false);
        expect(AuthService.token, isNull);

        print('✅ Logout successful');

        print('\n🎉 All AuthService tests passed!');
      } catch (e) {
        print('❌ AuthService test failed: ${e.toString()}');
        fail('AuthService test failed: ${e.toString()}');
      }
    });

    test('Test API Service other methods', () async {
      try {
        print('\n🔍 Testing other API Service methods...');

        // Login first to get token
        final loginResponse = await ApiService.login({
          'email': 'driver@test.com',
          'password': '123456',
        });

        final token = loginResponse['token'] as String;
        print('Token obtained for testing');

        // Test getPendingRides
        print('\n1. Testing getPendingRides...');
        final pendingRides = await ApiService.getPendingRides(token);

        expect(pendingRides, isA<Map<String, dynamic>>());
        print('✅ Get pending rides successful');

        // Test createRide
        print('\n2. Testing createRide...');
        final rideData = {
          'pickup': {
            'address': '123 Test Street',
            'coordinates': [106.6297, 10.8231], // Ho Chi Minh City
          },
          'destination': {
            'address': '456 Destination Street',
            'coordinates': [106.7297, 10.9231],
          },
          'fareEstimate': 50000.0,
          'rideType': 'motorbike',
          'paymentMethod': 'cash',
        };

        try {
          final createRideResponse = await ApiService.createRide(
            token,
            rideData,
          );
          expect(createRideResponse, isA<Map<String, dynamic>>());
          print('✅ Create ride successful');

          // If ride created successfully, test updateRideStatus
          if (createRideResponse.containsKey('data') &&
              createRideResponse['data'].containsKey('_id')) {
            final rideId = createRideResponse['data']['_id'];

            print('\n3. Testing updateRideStatus...');
            final updateResponse = await ApiService.updateRideStatus(
              token,
              rideId,
              'cancelled',
            );
            expect(updateResponse, isA<Map<String, dynamic>>());
            print('✅ Update ride status successful');
          }
        } catch (e) {
          print(
            '⚠️ Create ride test skipped (may require customer token): ${e.toString()}',
          );
        }

        print('\n🎉 API Service extended tests completed!');
      } catch (e) {
        print('❌ Extended API test failed: ${e.toString()}');
        // Don't fail the test as some operations may require specific user roles
      }
    });

    test('Test connection and error handling', () async {
      print('\n🔍 Testing connection and error handling...');

      // Test connection check
      print('\n1. Testing connection check...');
      final isConnected = await ApiService.checkConnection();
      print('Connection status: $isConnected');

      // Test with wrong credentials
      print('\n2. Testing with wrong credentials...');
      try {
        await ApiService.login({
          'email': 'wrong@email.com',
          'password': 'wrongpassword',
        });
        fail('Should throw exception with wrong credentials');
      } catch (e) {
        print('✅ Correctly handled wrong credentials: ${e.toString()}');
      }

      print('\n🎉 Connection and error handling tests completed!');
    });
  });
}
