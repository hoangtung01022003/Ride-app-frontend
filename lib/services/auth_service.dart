import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';
import '../models/user.dart';
import '../utils/constants.dart';
import 'api_service.dart';

class AuthService {
  static User? _currentUser;
  static String? _token;

  static User? get currentUser => _currentUser;
  static String? get token => _token;
  static bool get isLoggedIn => _token != null && _currentUser != null;

  // Đăng nhập - sử dụng ApiService.login(Map data)
  static Future<User> login(String email, String password) async {
    try {
      final data = {'email': email, 'password': password};

      final response = await ApiService.login(data);

      // Truy cập token và user từ response.data
      final responseData = response['data'] ?? response;
      _token = responseData['token'];
      _currentUser = User.fromJson(responseData['user']);

      // Lưu vào SharedPreferences
      await _saveToStorage();

      // Set token cho API service
      ApiService.setToken(_token!);

      return _currentUser!;
    } catch (e) {
      throw Exception('Đăng nhập thất bại: ${e.toString()}');
    }
  }

  // Đăng ký - sử dụng ApiService.register(Map data)
  static Future<User> register({
    required String name,
    required String email,
    required String password,
    required String phone,
    required String role,
    VehicleInfo? vehicleInfo,
  }) async {
    try {
      final data = <String, dynamic>{
        'name': name,
        'email': email,
        'password': password,
        'phone': phone,
        'role': role,
      };

      if (vehicleInfo != null) {
        data['vehicleInfo'] = vehicleInfo.toJson();
      }

      final response = await ApiService.register(data);

      // Truy cập token và user từ response.data
      final responseData = response['data'] ?? response;
      _token = responseData['token'];
      _currentUser = User.fromJson(responseData['user']);

      // Lưu vào SharedPreferences
      await _saveToStorage();

      // Set token cho API service
      ApiService.setToken(_token!);

      return _currentUser!;
    } catch (e) {
      throw Exception('Đăng ký thất bại: ${e.toString()}');
    }
  }

  // Đăng xuất
  static Future<void> logout() async {
    _token = null;
    _currentUser = null;

    // Xóa khỏi SharedPreferences
    await _clearStorage();

    // Clear token từ API service
    ApiService.clearToken();
  }

  // Kiểm tra trạng thái đăng nhập - sử dụng ApiService.getUser(token)
  static Future<bool> checkLoginStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      _token = prefs.getString(AppConstants.tokenKey);
      final userJson = prefs.getString(AppConstants.userKey);

      if (_token != null && userJson != null) {
        _currentUser = User.fromJson(jsonDecode(userJson));
        ApiService.setToken(_token!);

        // Validate token bằng cách gọi API /me
        try {
          final response = await ApiService.getUser(_token!);
          final responseData = response['data'] ?? response;
          _currentUser = User.fromJson(responseData['user'] ?? responseData);
          await _saveToStorage(); // Update user data
          return true;
        } catch (e) {
          // Token không hợp lệ, đăng xuất
          await logout();
          return false;
        }
      }

      return false;
    } catch (e) {
      return false;
    }
  }

  // Cập nhật thông tin user
  static Future<void> updateUser(User user) async {
    _currentUser = user;
    await _saveToStorage();
  }

  // Lấy thông tin user mới nhất từ server
  static Future<User> refreshUserData() async {
    if (_token == null) {
      throw Exception('Chưa đăng nhập');
    }

    try {
      final response = await ApiService.getUser(_token!);
      final responseData = response['data'] ?? response;
      _currentUser = User.fromJson(responseData['user'] ?? responseData);
      await _saveToStorage();
      return _currentUser!;
    } catch (e) {
      throw Exception('Lỗi refresh user data: ${e.toString()}');
    }
  }

  // Lưu dữ liệu vào SharedPreferences
  static Future<void> _saveToStorage() async {
    if (_token == null || _currentUser == null) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.tokenKey, _token!);
    await prefs.setString(
      AppConstants.userKey,
      jsonEncode(_currentUser!.toJson()),
    );
    await prefs.setString(AppConstants.roleKey, _currentUser!.role);
  }

  // Xóa dữ liệu khỏi SharedPreferences
  static Future<void> _clearStorage() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.tokenKey);
    await prefs.remove(AppConstants.userKey);
    await prefs.remove(AppConstants.roleKey);
  }

  // Kiểm tra kết nối với server
  static Future<bool> checkServerConnection() async {
    try {
      return await ApiService.checkConnection();
    } catch (e) {
      return false;
    }
  }

  // Refresh token (có thể implement sau)
  static Future<bool> refreshToken() async {
    // TODO: Implement refresh token logic
    return false;
  }

  // Lấy vị trí hiện tại của user
  static Future<Map<String, dynamic>?> getCurrentUserLocation() async {
    try {
      // Kiểm tra quyền truy cập location
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Dịch vụ vị trí chưa được bật');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Quyền truy cập vị trí bị từ chối');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Quyền truy cập vị trí bị từ chối vĩnh viễn');
      }

      // Lấy vị trí hiện tại
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      );

      return {
        'lat': position.latitude,
        'lng': position.longitude,
        'accuracy': position.accuracy,
        'timestamp':
            position.timestamp?.millisecondsSinceEpoch ??
            DateTime.now().millisecondsSinceEpoch,
      };
    } catch (e) {
      print('Error getting user location: $e');
      // Fallback về vị trí mặc định (Đà Nẵng) nếu không lấy được vị trí
      return {
        'lat': 16.047079,
        'lng': 108.206230,
        'accuracy': 100.0,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'isDefault': true, // Flag để biết đây là vị trí mặc định
      };
    }
  }

  // Cập nhật vị trí user lên server (tùy chọn)
  static Future<bool> updateUserLocation(double lat, double lng) async {
    if (_token == null) return false;

    try {
      await ApiService.updateUserLocation(_token!, lat, lng);
      return true;
    } catch (e) {
      print('Error updating user location: $e');
      return false;
    }
  }
}
