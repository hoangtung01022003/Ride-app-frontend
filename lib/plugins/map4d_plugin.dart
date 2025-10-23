import 'dart:math' as math;

class Map4DPlugin {
  static Map4DPlugin? _instance;

  static Map4DPlugin get instance => _instance ??= Map4DPlugin._();

  Map4DPlugin._();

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

  // Mock route calculation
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

  // Mock place search
  Future<List<Map<String, dynamic>>> searchPlaces(String query) async {
    await Future.delayed(const Duration(seconds: 1));

    // Mock search results
    return [
      {
        'address': 'Cầu Rồng, Hải Châu, Đà Nẵng',
        'latitude': 16.061370,
        'longitude': 108.229204,
      },
      {
        'address': 'Bãi biển Mỹ Khê, Ngũ Hành Sơn, Đà Nẵng',
        'latitude': 16.040361,
        'longitude': 108.248138,
      },
      {
        'address': 'Chùa Linh Ứng, Sơn Trà, Đà Nẵng',
        'latitude': 16.106052,
        'longitude': 108.267170,
      },
    ];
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
