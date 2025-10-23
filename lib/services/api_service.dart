import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/constants.dart';

class ApiService {
  static String? _token;

  // Lấy base URL từ AppConfig.apiBaseUrl như yêu cầu trong test
  static String get _baseUrl => AppConfig.apiBaseUrl;

  static void setToken(String token) {
    _token = token;
  }

  static void clearToken() {
    _token = null;
  }

  static Map<String, String> get _headers {
    final headers = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };

    // Tự động thêm header Authorization: Bearer <token>
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }

    return headers;
  }

  // Method register(Map data)
  static Future<Map<String, dynamic>> register(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/auth/register'),
        headers: _headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi đăng ký: ${e.toString()}');
    }
  }

  // Method login(Map data)
  static Future<Map<String, dynamic>> login(Map<String, dynamic> data) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/auth/login'),
        headers: _headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi đăng nhập: ${e.toString()}');
    }
  }

  // Method getUser(token) - API /me
  static Future<Map<String, dynamic>> getUser(String token) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final response = await http.get(
        Uri.parse('$_baseUrl/auth/me'),
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy thông tin người dùng: ${e.toString()}');
    }
  }

  // Method createRide(token, data)
  static Future<Map<String, dynamic>> createRide(
    String token,
    Map<String, dynamic> data,
  ) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final response = await http.post(
        Uri.parse('$_baseUrl/rides/create'),
        headers: headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi tạo chuyến xe: ${e.toString()}');
    }
  }

  // Method getPendingRides(token)
  static Future<Map<String, dynamic>> getPendingRides(
    String token, {
    double? lat,
    double? lng,
    int radius = 5000,
    int limit = 20,
  }) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      String url = '$_baseUrl/rides/pending?limit=$limit&radius=$radius';
      if (lat != null && lng != null) {
        url += '&lat=$lat&lng=$lng';
      }

      final response = await http.get(Uri.parse(url), headers: headers);

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy danh sách chuyến xe: ${e.toString()}');
    }
  }

  // Method updateRideStatus(token, id, status)
  static Future<Map<String, dynamic>> updateRideStatus(
    String token,
    String rideId,
    String status,
  ) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      String endpoint;
      Map<String, dynamic> body = {};

      switch (status.toLowerCase()) {
        case 'accepted':
          endpoint = '$_baseUrl/rides/accept/$rideId';
          break;
        case 'in-progress':
        case 'started':
          endpoint = '$_baseUrl/rides/start/$rideId';
          break;
        case 'completed':
          endpoint = '$_baseUrl/rides/complete/$rideId';
          break;
        case 'cancelled':
          endpoint = '$_baseUrl/rides/cancel/$rideId';
          body = {'reason': 'Tài xế hủy chuyến'};
          break;
        default:
          endpoint = '$_baseUrl/rides/status/$rideId';
          body = {'status': status};
      }

      final response = await http.patch(
        Uri.parse(endpoint),
        headers: headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi cập nhật trạng thái chuyến xe: ${e.toString()}');
    }
  }

  // Các method tiện ích bổ sung
  static Future<Map<String, dynamic>> getRideDetails(
    String token,
    String rideId,
  ) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final response = await http.get(
        Uri.parse('$_baseUrl/rides/$rideId'),
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy chi tiết chuyến xe: ${e.toString()}');
    }
  }

  static Future<Map<String, dynamic>> getMyRides(
    String token, {
    String? status,
    int limit = 10,
    int page = 1,
  }) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      String url = '$_baseUrl/rides/myrides?limit=$limit&page=$page';
      if (status != null && status.isNotEmpty) {
        url += '&status=$status';
      }

      final response = await http.get(Uri.parse(url), headers: headers);

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy lịch sử chuyến xe: ${e.toString()}');
    }
  }

  static Future<Map<String, dynamic>> getDriverRides(
    String token, {
    String? status,
    int limit = 10,
    int page = 1,
  }) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      String url = '$_baseUrl/rides/driver/rides?limit=$limit&page=$page';
      if (status != null && status.isNotEmpty) {
        url += '&status=$status';
      }

      final response = await http.get(Uri.parse(url), headers: headers);

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy lịch sử chuyến xe của tài xế: ${e.toString()}');
    }
  }

  // Update user location
  static Future<Map<String, dynamic>> updateUserLocation(
    String token,
    double lat,
    double lng,
  ) async {
    return _makeRequest(
      'PUT',
      '/user/location',
      headers: _getAuthHeaders(token),
      body: {
        'latitude': lat,
        'longitude': lng,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      },
    );
  }

  // Helper method xử lý response
  static Map<String, dynamic> _handleResponse(http.Response response) {
    try {
      final Map<String, dynamic> data = jsonDecode(response.body);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return data;
      } else {
        String errorMessage =
            data['message'] ??
            data['error'] ??
            'Đã xảy ra lỗi (${response.statusCode})';
        throw Exception(errorMessage);
      }
    } catch (e) {
      if (e is Exception) {
        rethrow;
      }
      throw Exception('Lỗi parse response: ${e.toString()}');
    }
  }

  // Method kiểm tra kết nối
  static Future<bool> checkConnection() async {
    try {
      final response = await http
          .get(
            Uri.parse('$_baseUrl/health'),
            headers: {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 5));

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  // Method refresh token (nếu cần)
  static Future<Map<String, dynamic>> refreshToken(String refreshToken) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/auth/refresh'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({'refreshToken': refreshToken}),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi refresh token: ${e.toString()}');
    }
  }

  // Helper method để thực hiện request
  static Future<Map<String, dynamic>> _makeRequest(
    String method,
    String endpoint, {
    Map<String, String>? headers,
    Map<String, dynamic>? body,
  }) async {
    try {
      final Uri uri = Uri.parse('$_baseUrl$endpoint');
      http.Response response;

      switch (method.toUpperCase()) {
        case 'GET':
          response = await http.get(uri, headers: headers);
          break;
        case 'POST':
          response = await http.post(
            uri,
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          );
          break;
        case 'PUT':
          response = await http.put(
            uri,
            headers: headers,
            body: body != null ? jsonEncode(body) : null,
          );
          break;
        case 'DELETE':
          response = await http.delete(uri, headers: headers);
          break;
        default:
          throw Exception('Unsupported HTTP method: $method');
      }

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Request failed: ${e.toString()}');
    }
  }

  // Helper method để tạo auth headers
  static Map<String, String> _getAuthHeaders(String token) {
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // Generic GET method
  static Future<Map<String, dynamic>> get(String endpoint, String token) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final response = await http.get(
        Uri.parse('$_baseUrl$endpoint'),
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('GET request failed: ${e.toString()}');
    }
  }

  // Generic PATCH method
  static Future<Map<String, dynamic>> patch(
    String endpoint,
    Map<String, dynamic> data,
    String token,
  ) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final response = await http.patch(
        Uri.parse('$_baseUrl$endpoint'),
        headers: headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('PATCH request failed: ${e.toString()}');
    }
  }

  // Generic PUT method
  static Future<Map<String, dynamic>> put(
    String endpoint,
    Map<String, dynamic> data,
    String token,
  ) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final response = await http.put(
        Uri.parse('$_baseUrl$endpoint'),
        headers: headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('PUT request failed: ${e.toString()}');
    }
  }

  // Generic DELETE method
  static Future<Map<String, dynamic>> delete(
    String endpoint,
    String token,
  ) async {
    try {
      final headers = {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        'Authorization': 'Bearer $token',
      };

      final response = await http.delete(
        Uri.parse('$_baseUrl$endpoint'),
        headers: headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('DELETE request failed: ${e.toString()}');
    }
  }
}
