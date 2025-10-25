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

  // Cache để giảm API calls và ImageReader buffer overflow
  static final Map<String, dynamic> _cache = {};
  static final Map<String, DateTime> _cacheTimestamps = {};
  static const int _cacheTimeout = 30; // 30 seconds cache

  static bool _isCacheValid(String key) {
    final timestamp = _cacheTimestamps[key];
    if (timestamp == null) return false;
    return DateTime.now().difference(timestamp).inSeconds < _cacheTimeout;
  }

  static T? _getFromCache<T>(String key) {
    if (_isCacheValid(key)) {
      return _cache[key] as T?;
    }
    return null;
  }

  static void _setCache(String key, dynamic value) {
    _cache[key] = value;
    _cacheTimestamps[key] = DateTime.now();

    // Cleanup old cache entries to prevent memory leaks
    if (_cache.length > AppConfig.maxCacheSize) {
      final oldestKey =
          _cacheTimestamps.entries
              .reduce((a, b) => a.value.isBefore(b.value) ? a : b)
              .key;
      _cache.remove(oldestKey);
      _cacheTimestamps.remove(oldestKey);
    }
  }

  static void clearCache() {
    _cache.clear();
    _cacheTimestamps.clear();
  }

  // ================ AUTH METHODS ================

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

  // ================ RIDE METHODS - CHỈ 4 METHODS THEO BACKEND ================

  // 1. POST /api/rides/estimate-fare
  static Future<Map<String, dynamic>> estimateFare(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/rides/estimate-fare'),
        headers: _headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi tính giá ước tính: ${e.toString()}');
    }
  }

  // 2. POST /api/rides/create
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

  // 3. GET /api/rides/pending
  static Future<Map<String, dynamic>> getPendingRides({
    double? lat,
    double? lng,
    int radius = 5000,
    int limit = 20,
  }) async {
    try {
      String url = '$_baseUrl/rides/pending?limit=$limit&radius=$radius';
      if (lat != null && lng != null) {
        url += '&lat=$lat&lng=$lng';
      }

      print('🔍 [API] Calling getPendingRides: $url');
      print('🔍 [API] Headers: ${_headers.keys.toList()}');
      print('🔍 [API] Token exists: ${_token != null}');

      final response = await http.get(Uri.parse(url), headers: _headers);

      print('🔍 [API] Response status: ${response.statusCode}');
      print(
        '🔍 [API] Response body preview: ${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}...',
      );

      return _handleResponse(response);
    } catch (e) {
      print('❌ [API] getPendingRides error: $e');
      throw Exception('Lỗi lấy danh sách chuyến xe: ${e.toString()}');
    }
  }

  // 4. PATCH /api/rides/accept/:id
  static Future<Map<String, dynamic>> acceptRide(String rideId) async {
    try {
      final response = await http.patch(
        Uri.parse('$_baseUrl/rides/accept/$rideId'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi chấp nhận chuyến xe: ${e.toString()}');
    }
  }

  // 5. PATCH /api/rides/start/:id - Driver bắt đầu chuyến
  static Future<Map<String, dynamic>> startRide(String rideId) async {
    try {
      final response = await http.patch(
        Uri.parse('$_baseUrl/rides/start/$rideId'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi bắt đầu chuyến xe: ${e.toString()}');
    }
  }

  // 6. PATCH /api/rides/complete/:id - Driver hoàn thành chuyến
  static Future<Map<String, dynamic>> completeRide(
    String rideId, {
    double? fareFinal,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (fareFinal != null) {
        body['fareFinal'] = fareFinal;
      }

      final response = await http.patch(
        Uri.parse('$_baseUrl/rides/complete/$rideId'),
        headers: _headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi hoàn thành chuyến xe: ${e.toString()}');
    }
  }

  // 7. PATCH /api/rides/cancel/:id - Hủy chuyến xe
  static Future<Map<String, dynamic>> cancelRide(
    String rideId, {
    String? reason,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (reason != null) {
        body['reason'] = reason;
      }

      final response = await http.patch(
        Uri.parse('$_baseUrl/rides/cancel/$rideId'),
        headers: _headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi hủy chuyến xe: ${e.toString()}');
    }
  }

  // 8. GET /api/rides/:id - Lấy chi tiết ride
  static Future<Map<String, dynamic>> getRideDetails(String rideId) async {
    try {
      print('🔍 [DEBUG] Getting ride details for ID: $rideId');
      print('🔍 [DEBUG] URL: $_baseUrl/rides/$rideId');
      print('🔍 [DEBUG] Headers: $_headers');

      final response = await http
          .get(Uri.parse('$_baseUrl/rides/$rideId'), headers: _headers)
          .timeout(const Duration(seconds: 10));

      print('🔍 [DEBUG] Response status: ${response.statusCode}');
      print('🔍 [DEBUG] Response body: ${response.body}');

      return _handleResponse(response);
    } catch (e) {
      print('❌ [DEBUG] getRideDetails error: $e');
      throw Exception('Failed to get ride details');
    }
  }

  // 9. GET /api/rides/customer/active - Customer lấy ride đang active
  static Future<Map<String, dynamic>> getCustomerActiveRide() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/rides/customer/active'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy chuyến xe đang hoạt động: ${e.toString()}');
    }
  }

  // 10. GET /api/rides/driver/active - Driver lấy ride đang active
  static Future<Map<String, dynamic>> getDriverActiveRide() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/rides/driver/active'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy chuyến xe đang hoạt động: ${e.toString()}');
    }
  }

  // ================ RIDE HISTORY METHODS ================

  // GET /api/customer/rides/history - Lấy lịch sử chuyến đi (Fixed URL)
  static Future<Map<String, dynamic>> getRideHistory({
    int page = 1,
    int limit = 20,
    String? status,
  }) async {
    try {
      String url = '$_baseUrl/customer/rides/history?page=$page&limit=$limit';
      if (status != null && status.isNotEmpty && status != 'all') {
        url += '&status=$status';
      }

      print('🔍 [API] Calling getRideHistory (Fixed): $url');
      print('🔍 [API] Headers: ${_headers.keys.toList()}');
      print('🔍 [API] Token exists: ${_token != null}');

      final response = await http.get(Uri.parse(url), headers: _headers);

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy lịch sử chuyến đi: ${e.toString()}');
    }
  }

  // GET /api/driver/rides/history - Lấy lịch sử chuyến xe của driver
  static Future<Map<String, dynamic>> getDriverRideHistory({
    int page = 1,
    int limit = 20,
    String? status,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      String url = '$_baseUrl/driver/rides/history?page=$page&limit=$limit';
      if (status != null && status.isNotEmpty) {
        url += '&status=$status';
      }
      if (startDate != null) {
        url += '&dateFrom=${startDate.toIso8601String()}';
      }
      if (endDate != null) {
        url += '&dateTo=${endDate.toIso8601String()}';
      }

      final response = await http.get(Uri.parse(url), headers: _headers);

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy lịch sử chuyến xe driver: ${e.toString()}');
    }
  }

  // GET /api/driver/earnings - Lấy thống kê thu nhập driver
  static Future<Map<String, dynamic>> getDriverEarnings({
    String? period = 'month', // day, week, month, year
    DateTime? date,
  }) async {
    try {
      String url = '$_baseUrl/driver/earnings?period=$period';
      if (date != null) {
        url += '&date=${date.toIso8601String()}';
      }

      final response = await http.get(Uri.parse(url), headers: _headers);

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy thống kê thu nhập: ${e.toString()}');
    }
  }

  // ================ CUSTOMER PROFILE & STATS METHODS ================

  // GET /api/customer/profile - Xem hồ sơ khách hàng
  static Future<Map<String, dynamic>> getCustomerProfile() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/customer/profile'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy hồ sơ khách hàng: ${e.toString()}');
    }
  }

  // PUT /api/customer/profile - Cập nhật hồ sơ khách hàng
  static Future<Map<String, dynamic>> updateCustomerProfile(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/customer/profile'),
        headers: _headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi cập nhật hồ sơ khách hàng: ${e.toString()}');
    }
  }

  // GET /api/customer/rides/history - Lịch sử chuyến đi của khách hàng
  static Future<Map<String, dynamic>> getCustomerRideHistory({
    int page = 1,
    int limit = 20,
    String status = 'all',
    String vehicleType = 'all',
  }) async {
    try {
      String url = '$_baseUrl/customer/rides/history?page=$page&limit=$limit';
      if (status != 'all') {
        url += '&status=$status';
      }
      if (vehicleType != 'all') {
        url += '&vehicleType=$vehicleType';
      }

      print('🔍 [API] Calling getCustomerRideHistory: $url');
      print('🔍 [API] Headers: ${_headers.keys.toList()}');
      print('🔍 [API] Token exists: ${_token != null}');

      final response = await http
          .get(Uri.parse(url), headers: _headers)
          .timeout(const Duration(seconds: 15));

      print(
        '🔍 [API] Customer ride history response status: ${response.statusCode}',
      );
      print('🔍 [API] Response body length: ${response.body.length}');

      if (response.statusCode == 200) {
        final responseData = jsonDecode(response.body);
        print('🔍 [API] Response structure: ${responseData.keys.toList()}');

        if (responseData['data'] != null &&
            responseData['data']['rides'] != null) {
          final rides = responseData['data']['rides'] as List;
          print('✅ [API] Found ${rides.length} rides in response');
        }
      }

      return _handleResponse(response);
    } catch (e) {
      print('❌ [API] getCustomerRideHistory error: $e');
      throw Exception('Lỗi lấy lịch sử chuyến đi khách hàng: ${e.toString()}');
    }
  }

  // GET /api/customer/stats - Thống kê tổng quan của khách hàng
  static Future<Map<String, dynamic>> getCustomerStats() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/customer/stats'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy thống kê khách hàng: ${e.toString()}');
    }
  }

  // GET /api/customer/favorite-locations - Địa điểm yêu thích
  static Future<Map<String, dynamic>> getCustomerFavoriteLocations() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/customer/favorite-locations'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy địa điểm yêu thích: ${e.toString()}');
    }
  }

  // ================ DRIVER PROFILE & STATS METHODS ================

  // GET /api/driver/profile - Xem hồ sơ tài xế
  static Future<Map<String, dynamic>> getDriverProfile() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/driver/profile'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy hồ sơ tài xế: ${e.toString()}');
    }
  }

  // PUT /api/driver/profile - Cập nhật hồ sơ tài xế
  static Future<Map<String, dynamic>> updateDriverProfile(
    Map<String, dynamic> data,
  ) async {
    try {
      final response = await http.put(
        Uri.parse('$_baseUrl/driver/profile'),
        headers: _headers,
        body: jsonEncode(data),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi cập nhật hồ sơ tài xế: ${e.toString()}');
    }
  }

  // GET /api/driver/earnings - Thống kê thu nhập tài xế
  static Future<Map<String, dynamic>> getDriverDetailedEarnings({
    String period = 'week', // today, week, month, year
    DateTime? date,
  }) async {
    try {
      String url = '$_baseUrl/driver/earnings?period=$period';
      if (date != null) {
        url += '&date=${date.toIso8601String()}';
      }

      final response = await http.get(Uri.parse(url), headers: _headers);

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy thống kê thu nhập chi tiết: ${e.toString()}');
    }
  }

  // GET /api/driver/stats - Thống kê tổng quan tài xế
  static Future<Map<String, dynamic>> getDriverStats() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/driver/stats'),
        headers: _headers,
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi lấy thống kê tài xế: ${e.toString()}');
    }
  }

  // ================ FEEDBACK METHODS ================

  // POST /api/feedback/rating - Đánh giá sau chuyến xe
  static Future<Map<String, dynamic>> submitRating({
    required String rideId,
    required String toUserId,
    required int rating,
    String? comment,
  }) async {
    try {
      final body = {
        'rideId': rideId,
        'toUserId': toUserId,
        'rating': rating,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      };

      print('🔄 [API] submitRating request:');
      print('🔄 [API] URL: $_baseUrl/feedback/rating');
      print('🔄 [API] Headers: $_headers');
      print('🔄 [API] Body: $body');

      final response = await http.post(
        Uri.parse('$_baseUrl/feedback/rating'),
        headers: _headers,
        body: jsonEncode(body),
      );

      print('🔄 [API] submitRating response:');
      print('🔄 [API] Status Code: ${response.statusCode}');
      print('🔄 [API] Response Headers: ${response.headers}');
      print('🔄 [API] Response Body: ${response.body}');

      return _handleResponse(response);
    } catch (e) {
      print('❌ [API] submitRating exception: $e');
      throw Exception('Lỗi gửi đánh giá: ${e.toString()}');
    }
  }

  // POST /api/feedback/complaint - Gửi khiếu nại/phản hồi
  static Future<Map<String, dynamic>> submitComplaint({
    required String title,
    required String comment,
    required String category,
    String? rideId,
    String? toUserId,
    bool isAnonymous = false,
  }) async {
    try {
      final body = {
        'title': title,
        'comment': comment,
        'category': category,
        'isAnonymous': isAnonymous,
        if (rideId != null) 'rideId': rideId,
        if (toUserId != null) 'toUserId': toUserId,
      };

      final response = await http.post(
        Uri.parse('$_baseUrl/feedback/complaint'),
        headers: _headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi gửi khiếu nại: ${e.toString()}');
    }
  }

  // POST /api/feedback/compliment - Lời khen
  static Future<Map<String, dynamic>> submitCompliment({
    required String rideId,
    required String toUserId,
    required String comment,
  }) async {
    try {
      final body = {'rideId': rideId, 'toUserId': toUserId, 'comment': comment};

      final response = await http.post(
        Uri.parse('$_baseUrl/feedback/compliment'),
        headers: _headers,
        body: jsonEncode(body),
      );

      return _handleResponse(response);
    } catch (e) {
      throw Exception('Lỗi gửi lời khen: ${e.toString()}');
    }
  }

  // ================ UTILITY METHODS ================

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
}
