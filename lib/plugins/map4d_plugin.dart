import 'dart:math' as math;
import 'dart:convert';
import 'package:http/http.dart' as http;

class Map4DPlugin {
  static Map4DPlugin? _instance;

  static Map4DPlugin get instance => _instance ??= Map4DPlugin._();

  Map4DPlugin._();

  // Cache for search results to improve performance
  static final Map<String, List<Map<String, dynamic>>> _searchCache = {};
  static final Map<String, DateTime> _cacheTimestamps = {};
  static const int _cacheTimeout = 300; // 5 minutes

  // Mock current location for Đà Nẵng
  Future<Map<String, dynamic>?> getCurrentLocation() async {
    // Simulate API delay
    await Future.delayed(const Duration(seconds: 1));

    return {
      'lat': 16.047079,
      'lng': 108.206230,
      'accuracy': 10.0,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }

  // Enhanced place search with intelligent suggestions
  Future<List<Map<String, dynamic>>> searchPlaces(
    String query, {
    double? currentLat,
    double? currentLng,
    int limit = 10,
  }) async {
    if (query.trim().isEmpty) {
      return _getPopularPlaces();
    }

    // Check cache first
    final cacheKey =
        '${query.toLowerCase()}_${currentLat ?? 0}_${currentLng ?? 0}';
    if (_isSearchCacheValid(cacheKey)) {
      return _searchCache[cacheKey]!;
    }

    try {
      await Future.delayed(
        const Duration(milliseconds: 800),
      ); // Simulate API delay

      final results = <Map<String, dynamic>>[];

      // 1. Search in popular places first (local data)
      final popularResults = _searchInPopularPlaces(query);
      results.addAll(popularResults);

      // 2. Search in Vietnamese street names and common places
      final vietnameseResults = _searchVietnamesePlaces(query);
      results.addAll(vietnameseResults);

      // 3. Generate additional results based on query patterns
      final generatedResults = _generateSmartResults(
        query,
        currentLat,
        currentLng,
      );
      results.addAll(generatedResults);

      // Remove duplicates and sort by relevance
      final uniqueResults = _removeDuplicatesAndSort(
        results,
        query,
        currentLat,
        currentLng,
      );

      // Cache the results
      _searchCache[cacheKey] = uniqueResults.take(limit).toList();
      _cacheTimestamps[cacheKey] = DateTime.now();

      return uniqueResults.take(limit).toList();
    } catch (e) {
      print('Error in place search: $e');
      return _getFallbackResults(query);
    }
  }

  // Get autocomplete suggestions (real-time suggestions)
  Future<List<Map<String, dynamic>>> getAutocompleteSuggestions(
    String query, {
    double? currentLat,
    double? currentLng,
  }) async {
    if (query.trim().length < 2) {
      return _getRecentAndFavorites();
    }

    // Quick local search for immediate feedback
    final quickResults = <Map<String, dynamic>>[];

    // Search in popular places
    final popular = _searchInPopularPlaces(query);
    quickResults.addAll(popular.take(3));

    // Add Vietnamese common places
    final vietnamese = _searchVietnameseCommonPlaces(query);
    quickResults.addAll(vietnamese.take(2));

    return quickResults.take(5).toList();
  }

  // Search in popular places
  List<Map<String, dynamic>> _searchInPopularPlaces(String query) {
    final popularPlaces = _getPopularPlaces();
    return popularPlaces.where((place) {
      final address = place['address'].toString().toLowerCase();
      final queryLower = query.toLowerCase();
      return address.contains(queryLower) ||
          _removeVietnameseAccents(
            address,
          ).contains(_removeVietnameseAccents(queryLower));
    }).toList();
  }

  // Enhanced popular places for Da Nang
  List<Map<String, dynamic>> _getPopularPlaces() {
    return [
      {
        'address': 'Cầu Rồng, Hải Châu, Đà Nẵng',
        'latitude': 16.061370,
        'longitude': 108.229204,
        'type': 'landmark',
        'icon': 'bridge',
      },
      {
        'address': 'Bãi biển Mỹ Khê, Ngũ Hành Sơn, Đà Nẵng',
        'latitude': 16.040361,
        'longitude': 108.248138,
        'type': 'beach',
        'icon': 'beach',
      },
      {
        'address': 'Chùa Linh Ứng, Sơn Trà, Đà Nẵng',
        'latitude': 16.106052,
        'longitude': 108.267170,
        'type': 'temple',
        'icon': 'temple',
      },
      {
        'address': 'Bến Ninh Kiều, Hải Châu, Đà Nẵng',
        'latitude': 16.070187,
        'longitude': 108.210567,
        'type': 'port',
        'icon': 'port',
      },
      {
        'address': 'Vincom Plaza Đà Nẵng, Thanh Khê, Đà Nẵng',
        'latitude': 16.071503,
        'longitude': 108.224139,
        'type': 'shopping',
        'icon': 'shopping',
      },
      {
        'address': 'Sân bay Quốc tế Đà Nẵng',
        'latitude': 16.043922,
        'longitude': 108.196831,
        'type': 'airport',
        'icon': 'airport',
      },
      {
        'address': 'Bệnh viện C Đà Nẵng, Hải Châu',
        'latitude': 16.068140,
        'longitude': 108.207280,
        'type': 'hospital',
        'icon': 'hospital',
      },
      {
        'address': 'Trường ĐH Bách Khoa Đà Nẵng',
        'latitude': 16.074662,
        'longitude': 108.151817,
        'type': 'university',
        'icon': 'school',
      },
      {
        'address': 'Chợ Hàn, Hải Châu, Đà Nẵng',
        'latitude': 16.071111,
        'longitude': 108.218889,
        'type': 'market',
        'icon': 'store',
      },
      {
        'address': 'Bảo tàng Đà Nẵng, Hải Châu',
        'latitude': 16.063889,
        'longitude': 108.213611,
        'type': 'museum',
        'icon': 'museum',
      },
      {
        'address': 'Cầu Thuận Phước, Hải Châu, Đà Nẵng',
        'latitude': 16.087222,
        'longitude': 108.237500,
        'type': 'bridge',
        'icon': 'bridge',
      },
      {
        'address': 'Công viên Châu Á, Hải Châu, Đà Nẵng',
        'latitude': 16.053889,
        'longitude': 108.223611,
        'type': 'park',
        'icon': 'park',
      },
    ];
  }

  // Search Vietnamese places with smart matching
  List<Map<String, dynamic>> _searchVietnamesePlaces(String query) {
    final streets = [
      'Nguyễn Huệ',
      'Lê Lợi',
      'Hai Bà Trưng',
      'Trần Phú',
      'Hoàng Diệu',
      'Điện Biên Phủ',
      'Nguyễn Tất Thành',
      'Võ Nguyên Giáp',
      'Lê Duẩn',
      'Phan Châu Trinh',
      'Nguyễn Chí Thanh',
      'Tôn Đức Thắng',
      'Nguyễn Văn Linh',
      'Bach Đằng',
      'Lê Đình Lý',
      'Núi Thành',
      'Nguyễn Hữu Thọ',
      'Hoàng Sa',
    ];

    final districts = [
      'Hải Châu',
      'Thanh Khê',
      'Sơn Trà',
      'Ngũ Hành Sơn',
      'Liên Chiểu',
      'Cẩm Lệ',
    ];

    final results = <Map<String, dynamic>>[];
    final queryLower = query.toLowerCase();
    final queryNoAccent = _removeVietnameseAccents(queryLower);

    // Search streets
    for (final street in streets) {
      final streetLower = street.toLowerCase();
      final streetNoAccent = _removeVietnameseAccents(streetLower);

      if (streetLower.contains(queryLower) ||
          streetNoAccent.contains(queryNoAccent) ||
          queryLower.contains(streetLower) ||
          queryNoAccent.contains(streetNoAccent)) {
        for (int i = 0; i < 3; i++) {
          final district = districts[i % districts.length];
          final houseNumber = (i + 1) * 50 + (queryLower.length * 10);

          results.add({
            'address': '$houseNumber $street, Q.$district, Đà Nẵng',
            'latitude': 16.047079 + (i * 0.01) + (queryLower.length * 0.001),
            'longitude': 108.206230 + (i * 0.01) + (queryLower.length * 0.001),
            'type': 'street',
            'icon': 'place',
          });
        }
      }
    }

    return results;
  }

  // Generate smart results based on query patterns
  List<Map<String, dynamic>> _generateSmartResults(
    String query,
    double? currentLat,
    double? currentLng,
  ) {
    final results = <Map<String, dynamic>>[];
    final queryLower = query.toLowerCase();

    // Common place types in Vietnamese
    final placeTypes = {
      'bệnh viện': ['hospital', '🏥'],
      'trường': ['school', '🏫'],
      'chợ': ['market', '🏪'],
      'siêu thị': ['supermarket', '🛒'],
      'ngân hàng': ['bank', '🏦'],
      'khách sạn': ['hotel', '🏨'],
      'nhà hàng': ['restaurant', '🍽️'],
      'quán ăn': ['restaurant', '🍜'],
      'cafe': ['cafe', '☕'],
      'cửa hàng': ['store', '🏪'],
      'văn phòng': ['office', '🏢'],
      'công ty': ['office', '🏢'],
      'bưu điện': ['post_office', '📮'],
      'atm': ['atm', '💳'],
    };

    for (final entry in placeTypes.entries) {
      if (queryLower.contains(entry.key)) {
        for (int i = 0; i < 2; i++) {
          results.add({
            'address':
                '${entry.value[1]} ${query.trim()} ${i + 1}, Q.Hải Châu, Đà Nẵng',
            'latitude': (currentLat ?? 16.047079) + (i * 0.005),
            'longitude': (currentLng ?? 108.206230) + (i * 0.005),
            'type': entry.value[0],
            'icon': entry.value[0],
          });
        }
      }
    }

    return results;
  }

  // Quick search for autocomplete
  List<Map<String, dynamic>> _searchVietnameseCommonPlaces(String query) {
    final commonPlaces = [
      'Sân bay',
      'Bệnh viện',
      'Trường học',
      'Chợ',
      'Siêu thị',
      'Ngân hàng',
      'Khách sạn',
      'Nhà hàng',
      'Quán cafe',
      'Cửa hàng',
      'Bưu điện',
      'ATM',
    ];

    final results = <Map<String, dynamic>>[];
    final queryLower = query.toLowerCase();

    for (final place in commonPlaces) {
      if (place.toLowerCase().contains(queryLower) ||
          _removeVietnameseAccents(
            place.toLowerCase(),
          ).contains(_removeVietnameseAccents(queryLower))) {
        results.add({
          'address': '$place gần đây',
          'latitude': 16.047079,
          'longitude': 108.206230,
          'type': 'suggestion',
          'icon': 'search',
          'isTemplate': true,
        });
      }
    }

    return results;
  }

  // Get recent and favorite places (mock data)
  List<Map<String, dynamic>> _getRecentAndFavorites() {
    return [
      {
        'address': '📍 Vị trí hiện tại',
        'latitude': 16.047079,
        'longitude': 108.206230,
        'type': 'current_location',
        'icon': 'my_location',
      },
      {
        'address': '🏠 Nhà',
        'latitude': 16.050000,
        'longitude': 108.210000,
        'type': 'home',
        'icon': 'home',
      },
      {
        'address': '🏢 Công ty',
        'latitude': 16.045000,
        'longitude': 108.205000,
        'type': 'work',
        'icon': 'work',
      },
    ];
  }

  // Remove duplicates and sort by relevance
  List<Map<String, dynamic>> _removeDuplicatesAndSort(
    List<Map<String, dynamic>> results,
    String query,
    double? currentLat,
    double? currentLng,
  ) {
    // Remove duplicates based on coordinates
    final uniqueResults = <Map<String, dynamic>>[];
    final seenCoordinates = <String>{};

    for (final result in results) {
      final coordKey = '${result['latitude']}_${result['longitude']}';
      if (!seenCoordinates.contains(coordKey)) {
        seenCoordinates.add(coordKey);
        uniqueResults.add(result);
      }
    }

    // Sort by relevance (exact match first, then by distance if location available)
    uniqueResults.sort((a, b) {
      final aAddress = a['address'].toString().toLowerCase();
      final bAddress = b['address'].toString().toLowerCase();
      final queryLower = query.toLowerCase();

      // Exact match first
      final aExact = aAddress.startsWith(queryLower) ? 1 : 0;
      final bExact = bAddress.startsWith(queryLower) ? 1 : 0;

      if (aExact != bExact) return bExact - aExact;

      // Then by distance if current location available
      if (currentLat != null && currentLng != null) {
        final aDist = _calculateDistance(
          currentLat,
          currentLng,
          a['latitude'],
          a['longitude'],
        );
        final bDist = _calculateDistance(
          currentLat,
          currentLng,
          b['latitude'],
          b['longitude'],
        );
        return aDist.compareTo(bDist);
      }

      // Finally by alphabetical order
      return aAddress.compareTo(bAddress);
    });

    return uniqueResults;
  }

  // Remove Vietnamese accents for better search
  String _removeVietnameseAccents(String text) {
    const vietnameseMap = {
      'à': 'a',
      'á': 'a',
      'ạ': 'a',
      'ả': 'a',
      'ã': 'a',
      'â': 'a',
      'ầ': 'a',
      'ấ': 'a',
      'ậ': 'a',
      'ẩ': 'a',
      'ẫ': 'a',
      'ă': 'a',
      'ằ': 'a',
      'ắ': 'a',
      'ặ': 'a',
      'ẳ': 'a',
      'ẵ': 'a',
      'è': 'e',
      'é': 'e',
      'ẹ': 'e',
      'ẻ': 'e',
      'ẽ': 'e',
      'ê': 'e',
      'ề': 'e',
      'ế': 'e',
      'ệ': 'e',
      'ể': 'e',
      'ễ': 'e',
      'ì': 'i',
      'í': 'i',
      'ị': 'i',
      'ỉ': 'i',
      'ĩ': 'i',
      'ò': 'o',
      'ó': 'o',
      'ọ': 'o',
      'ỏ': 'o',
      'õ': 'o',
      'ô': 'o',
      'ồ': 'o',
      'ố': 'o',
      'ộ': 'o',
      'ổ': 'o',
      'ỗ': 'o',
      'ơ': 'o',
      'ờ': 'o',
      'ớ': 'o',
      'ợ': 'o',
      'ở': 'o',
      'ỡ': 'o',
      'ù': 'u',
      'ú': 'u',
      'ụ': 'u',
      'ủ': 'u',
      'ũ': 'u',
      'ư': 'u',
      'ừ': 'u',
      'ứ': 'u',
      'ự': 'u',
      'ử': 'u',
      'ữ': 'u',
      'ỳ': 'y',
      'ý': 'y',
      'ỵ': 'y',
      'ỷ': 'y',
      'ỹ': 'y',
      'đ': 'd',
    };

    String result = text;
    for (final entry in vietnameseMap.entries) {
      result = result.replaceAll(entry.key, entry.value);
      result = result.replaceAll(
        entry.key.toUpperCase(),
        entry.value.toUpperCase(),
      );
    }
    return result;
  }

  // Get fallback results when search fails
  List<Map<String, dynamic>> _getFallbackResults(String query) {
    return [
      {
        'address': 'Không tìm thấy "$query". Thử tìm: Cầu Rồng',
        'latitude': 16.061370,
        'longitude': 108.229204,
        'type': 'suggestion',
        'icon': 'search',
      },
      {
        'address': 'Không tìm thấy "$query". Thử tìm: Mỹ Khê',
        'latitude': 16.040361,
        'longitude': 108.248138,
        'type': 'suggestion',
        'icon': 'search',
      },
    ];
  }

  // Cache validation
  bool _isSearchCacheValid(String key) {
    final timestamp = _cacheTimestamps[key];
    if (timestamp == null) return false;
    return DateTime.now().difference(timestamp).inSeconds < _cacheTimeout;
  }

  // Clear old cache entries
  static void clearOldCache() {
    final now = DateTime.now();
    final keysToRemove = <String>[];

    for (final entry in _cacheTimestamps.entries) {
      if (now.difference(entry.value).inSeconds > _cacheTimeout) {
        keysToRemove.add(entry.key);
      }
    }

    for (final key in keysToRemove) {
      _searchCache.remove(key);
      _cacheTimestamps.remove(key);
    }
  }

  Future<Map<String, dynamic>?> calculateRoute({
    required double startLat,
    required double startLng,
    required double endLat,
    required double endLng,
    String mode = 'driving',
  }) async {
    // Simulate API delay
    await Future.delayed(const Duration(seconds: 2));

    // Calculate simple distance
    final distance = _calculateDistance(startLat, startLng, endLat, endLng);
    final duration = _calculateDuration(distance, mode);

    // Generate simple route points
    final points = _generateRoutePoints(startLat, startLng, endLat, endLng);

    return {
      'success': true,
      'distance': distance,
      'duration': duration,
      'distanceText': '${(distance / 1000).toStringAsFixed(1)} km',
      'durationText': '${(duration / 60).toInt()} phút',
      'points': points,
    };
  }

  // Mock fare calculation (synchronous)
  double calculateFare({
    required double distance, // in meters
    required int duration, // in seconds
    required String rideType,
  }) {
    double baseFare = rideType == 'car' ? 15000 : 10000; // VND
    double perKmRate = rideType == 'car' ? 8000 : 3500; // VND per km
    double timeRate = rideType == 'car' ? 200 : 100; // VND per minute

    double distanceKm = distance / 1000;
    double durationMin = duration / 60;

    double totalFare =
        baseFare + (distanceKm * perKmRate) + (durationMin * timeRate);

    // Minimum fare
    double minFare = rideType == 'car' ? 25000 : 15000;

    return totalFare < minFare ? minFare : totalFare;
  }

  // Mock address from coordinates
  Future<String> getAddressFromCoordinates(double lat, double lng) async {
    await Future.delayed(const Duration(milliseconds: 500));

    // Generate mock Vietnamese addresses
    final streets = [
      'Nguyễn Huệ',
      'Lê Lợi',
      'Hai Bà Trưng',
      'Trần Phú',
      'Hoàng Diệu',
    ];
    final districts = [
      'Hải Châu',
      'Thanh Khê',
      'Sơn Trà',
      'Ngũ Hành Sơn',
      'Liên Chiểu',
    ];

    final streetIndex = (lat * lng * 1000).abs().toInt() % streets.length;
    final districtIndex = (lat + lng * 100).abs().toInt() % districts.length;
    final houseNumber = ((lat * lng * 10000).abs().toInt() % 500) + 1;

    return '$houseNumber ${streets[streetIndex]}, Q.${districts[districtIndex]}, Đà Nẵng';
  }

  // Helper methods
  double _calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double earthRadius = 6371000; // meters
    final dLat = _degreesToRadians(lat2 - lat1);
    final dLng = _degreesToRadians(lng2 - lng1);

    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(_degreesToRadians(lat1)) *
            math.cos(_degreesToRadians(lat2)) *
            math.pow(math.sin(dLng / 2), 2);
    final c = 2 * math.asin(math.sqrt(a));

    return earthRadius * c;
  }

  double _degreesToRadians(double degrees) {
    return degrees * (math.pi / 180);
  }

  int _calculateDuration(double distance, String mode) {
    double speedMps;
    switch (mode) {
      case 'walking':
        speedMps = 1.4; // 5 km/h
        break;
      case 'motorcycle':
        speedMps = 7.0; // 25 km/h
        break;
      case 'driving':
      default:
        speedMps = 9.7; // 35 km/h
        break;
    }

    return (distance / speedMps).round();
  }

  List<Map<String, double>> _generateRoutePoints(
    double startLat,
    double startLng,
    double endLat,
    double endLng,
  ) {
    final points = <Map<String, double>>[];

    // Add start point
    points.add({'lat': startLat, 'lng': startLng});

    // Generate intermediate points
    const steps = 5;
    for (int i = 1; i < steps; i++) {
      final ratio = i / steps;
      final lat = startLat + (endLat - startLat) * ratio;
      final lng = startLng + (endLng - startLng) * ratio;
      points.add({'lat': lat, 'lng': lng});
    }

    // Add end point
    points.add({'lat': endLat, 'lng': endLng});

    return points;
  }
}
