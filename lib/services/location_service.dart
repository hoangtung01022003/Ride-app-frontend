import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'dart:async';
import '../models/ride.dart';
import '../plugins/map4d_plugin.dart';

class LocationService {
  static StreamSubscription<Position>? _positionStream;
  static bool _isInitialized = false;

  // Initialize location service
  static Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      final hasPermission = await requestLocationPermission();
      if (!hasPermission) {
        throw Exception('Location permission denied');
      }

      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled');
      }

      _isInitialized = true;
      print('✅ LocationService initialized successfully');
    } catch (e) {
      print('❌ LocationService initialization failed: $e');
      throw e;
    }
  }

  // Get location stream for real-time tracking
  static Stream<Position> getLocationStream({
    LocationAccuracy accuracy = LocationAccuracy.high,
    int distanceFilter = 10, // meters
    Duration interval = const Duration(seconds: 5),
  }) {
    if (!_isInitialized) {
      throw Exception(
        'LocationService not initialized. Call initialize() first.',
      );
    }

    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: distanceFilter,
        timeLimit: const Duration(minutes: 1),
      ),
    ).handleError((error) {
      print('❌ Location stream error: $error');
    });
  }

  // Lấy vị trí hiện tại sử dụng Map4D
  static Future<Position> getCurrentLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    // Kiểm tra GPS có bật không
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        throw Exception('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permissions are permanently denied, we cannot request permissions.',
      );
    }

    // Thử sử dụng Map4D Plugin trước
    try {
      final locationData = await Map4DPlugin.instance.getCurrentLocation();
      if (locationData != null) {
        return Position(
          latitude: locationData['lat'],
          longitude: locationData['lng'],
          timestamp: DateTime.fromMillisecondsSinceEpoch(
            locationData['timestamp'] ?? DateTime.now().millisecondsSinceEpoch,
          ),
          accuracy: locationData['accuracy'] ?? 10.0,
          altitude: 0.0,
          altitudeAccuracy: 0.0,
          heading: 0.0,
          headingAccuracy: 0.0,
          speed: 0.0,
          speedAccuracy: 0.0,
        );
      }
    } catch (e) {
      print('Map4D location failed, falling back to Geolocator: $e');
    }

    // Fallback to Geolocator
    return await Geolocator.getCurrentPosition();
  }

  // Alias method for backward compatibility
  static Future<Position> getCurrentPosition() async {
    return await getCurrentLocation();
  }

  // Geocoding - Chuyển address thành coordinates sử dụng Map4D
  static Future<RideLocation> getLocationFromAddress(String address) async {
    try {
      // Thử tìm kiếm bằng Map4D trước
      final places = await Map4DPlugin.instance.searchPlaces(address);
      if (places.isNotEmpty) {
        final place = places.first;
        return RideLocation(
          address: place['address'],
          latitude: place['latitude'],
          longitude: place['longitude'],
        );
      }

      // Fallback to geocoding package
      List<Location> locations = await locationFromAddress(address);
      if (locations.isNotEmpty) {
        final location = locations.first;
        return RideLocation(
          address: address,
          latitude: location.latitude,
          longitude: location.longitude,
        );
      }
      throw Exception('Không tìm thấy địa chỉ');
    } catch (e) {
      throw Exception('Lỗi tìm kiếm địa chỉ: $e');
    }
  }

  // Reverse Geocoding - Chuyển coordinates thành address sử dụng Map4D
  static Future<String> getAddressFromCoordinates(
    double lat,
    double lng,
  ) async {
    try {
      // Thử sử dụng Map4D Geocoding trước
      final address = await Map4DPlugin.instance.getAddressFromCoordinates(
        lat,
        lng,
      );
      if (address.isNotEmpty && address != 'Không xác định được địa chỉ') {
        return address;
      }

      // Fallback to geocoding package
      List<Placemark> placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        return '${place.street}, ${place.subAdministrativeArea}, ${place.administrativeArea}';
      }
      return 'Không xác định được địa chỉ';
    } catch (e) {
      return 'Lat: ${lat.toStringAsFixed(6)}, Lng: ${lng.toStringAsFixed(6)}';
    }
  }

  // Tính khoảng cách giữa 2 điểm (Haversine formula)
  static double calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    return Geolocator.distanceBetween(lat1, lng1, lat2, lng2);
  }

  // Tính khoảng cách và duration sử dụng Map4D Route API
  static Future<Map<String, dynamic>> calculateDistanceAndDuration({
    required double originLat,
    required double originLng,
    required double destLat,
    required double destLng,
    String mode = 'driving', // driving, motorcycle, walking
  }) async {
    try {
      // Sử dụng Map4D Route API
      final routeData = await Map4DPlugin.instance.calculateRoute(
        startLat: originLat,
        startLng: originLng,
        endLat: destLat,
        endLng: destLng,
        mode: mode,
      );

      if (routeData != null && routeData['success'] == true) {
        return {
          'distance': {
            'value': routeData['distance']?.round() ?? 0,
            'text': routeData['distanceText'] ?? '0 km',
          },
          'duration': {
            'value': routeData['duration'] ?? 0,
            'text': routeData['durationText'] ?? '0 phút',
          },
          'status': 'OK',
          'source': 'map4d_api',
        };
      }

      // Fallback calculation
      throw Exception('Map4D Route API failed');
    } catch (e) {
      // Fallback calculation
      final distance = calculateDistance(
        originLat,
        originLng,
        destLat,
        destLng,
      );
      final duration = _estimateDuration(distance, mode);

      return {
        'distance': {
          'value': distance.round(),
          'text': '${(distance / 1000).toStringAsFixed(1)} km',
        },
        'duration': {'value': duration, 'text': _formatDuration(duration)},
        'status': 'OK',
        'source': 'fallback',
        'error': e.toString(),
      };
    }
  }

  // Ước tính thời gian di chuyển
  static int _estimateDuration(double distanceInMeters, String mode) {
    // Tốc độ trung bình (m/s)
    double speedMps;
    switch (mode) {
      case 'walking':
        speedMps = 1.4; // 5 km/h
        break;
      case 'motorcycle':
        speedMps = 7.0; // 25 km/h (xe máy trong thành phố)
        break;
      case 'driving':
      default:
        speedMps = 9.7; // 35 km/h (ô tô trong thành phố)
        break;
    }

    return (distanceInMeters / speedMps).round();
  }

  // Format thời gian
  static String _formatDuration(int seconds) {
    if (seconds < 60) {
      return '$seconds giây';
    } else if (seconds < 3600) {
      final minutes = (seconds / 60).round();
      return '$minutes phút';
    } else {
      final hours = (seconds / 3600).floor();
      final minutes = ((seconds % 3600) / 60).round();
      return '${hours}h ${minutes}m';
    }
  }

  // Tính giá cước dựa trên khoảng cách và loại xe (cập nhật cho Map4D)
  static double calculateFare({
    required double distanceInMeters,
    required int durationInSeconds,
    required String rideType,
  }) {
    // Sử dụng Map4D Plugin để tính fare
    return Map4DPlugin.instance.calculateFare(
      distance: distanceInMeters,
      duration: durationInSeconds,
      rideType: rideType,
    );
  }

  // Tìm kiếm địa điểm sử dụng Map4D
  static Future<List<Map<String, dynamic>>> searchPlaces(String query) async {
    try {
      // Sử dụng Map4D Places API
      final results = await Map4DPlugin.instance.searchPlaces(query);
      if (results.isNotEmpty) {
        return results;
      }

      // Fallback to geocoding package
      final locations = await locationFromAddress(query);

      List<Map<String, dynamic>> fallbackResults = [];
      for (final location in locations.take(5)) {
        final address = await getAddressFromCoordinates(
          location.latitude,
          location.longitude,
        );

        fallbackResults.add({
          'address': address,
          'latitude': location.latitude,
          'longitude': location.longitude,
        });
      }

      return fallbackResults;
    } catch (e) {
      return [];
    }
  }

  // Kiểm tra quyền location
  static Future<bool> checkLocationPermission() async {
    try {
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (e) {
      return false;
    }
  }

  // Request quyền location
  static Future<bool> requestLocationPermission() async {
    try {
      final permission = await Geolocator.requestPermission();
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (e) {
      return false;
    }
  }
}
