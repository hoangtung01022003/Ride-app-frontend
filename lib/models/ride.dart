import 'package:flutter/material.dart';
import 'dart:math' as math;

class Ride {
  final String id;
  final String customerId;
  final String? driverId;
  final RideLocation pickup;
  final RideLocation destination;
  final String status;
  final String rideType;
  final double fareEstimate;
  final double? fareFinal;
  final double? distance;
  final int? duration;
  final String? paymentMethod;
  final DateTime createdAt;
  final DateTime? startTime;
  final DateTime? endTime;
  final Map<String, dynamic>? driverInfo;
  final Map<String, dynamic>? customerInfo;

  Ride({
    required this.id,
    required this.customerId,
    this.driverId,
    required this.pickup,
    required this.destination,
    required this.status,
    required this.rideType,
    required this.fareEstimate,
    this.fareFinal,
    this.distance,
    this.duration,
    this.paymentMethod,
    required this.createdAt,
    this.startTime,
    this.endTime,
    this.driverInfo,
    this.customerInfo,
  });

  factory Ride.fromJson(Map<String, dynamic> json) {
    // Calculate distance if not provided
    double? calculatedDistance;
    try {
      final pickupData = json['pickup'] ?? {};
      final destinationData = json['destination'] ?? {};

      // Parse distance from various possible sources
      double? apiDistance = _parseDouble(json['distance']);

      // If distance is 0 or null, try to calculate from coordinates
      if (apiDistance <= 0) {
        final pickup = RideLocation.fromJson(pickupData);
        final destination = RideLocation.fromJson(destinationData);

        if (pickup.latitude != 0 &&
            pickup.longitude != 0 &&
            destination.latitude != 0 &&
            destination.longitude != 0) {
          calculatedDistance = _calculateDistance(
            pickup.latitude,
            pickup.longitude,
            destination.latitude,
            destination.longitude,
          );
          print(
            '🧮 Calculated distance: ${calculatedDistance.toStringAsFixed(1)} meters',
          );
        }
      } else {
        // Check if distance is in kilometers, convert to meters if needed
        calculatedDistance =
            apiDistance < 100 ? apiDistance * 1000 : apiDistance;
        print(
          '📏 API distance: ${calculatedDistance.toStringAsFixed(1)} meters',
        );
      }
    } catch (e) {
      print('❌ Error calculating distance: $e');
    }

    return Ride(
      id: json['_id'] ?? json['id'] ?? '',
      customerId:
          json['customerId'] is String
              ? json['customerId']
              : json['customerId']?['_id'] ?? '',
      driverId:
          json['driverId'] is String
              ? json['driverId']
              : json['driverId']?['_id'],
      pickup: RideLocation.fromJson(json['pickup'] ?? {}),
      destination: RideLocation.fromJson(json['destination'] ?? {}),
      status: json['status'] ?? 'pending',
      rideType: json['rideType'] ?? 'motorbike',
      fareEstimate: _parseDouble(json['fareEstimate'] ?? 0),
      fareFinal: _parseDouble(json['fareFinal']),
      distance: calculatedDistance ?? _parseDouble(json['distance']) ?? 0.0,
      duration: _parseInt(json['duration']),
      paymentMethod: json['paymentMethod'],
      createdAt:
          json['createdAt'] != null
              ? DateTime.parse(json['createdAt'])
              : DateTime.now(),
      startTime:
          json['startTime'] != null ? DateTime.parse(json['startTime']) : null,
      endTime: json['endTime'] != null ? DateTime.parse(json['endTime']) : null,
      driverInfo:
          json['driverId'] is Map
              ? Map<String, dynamic>.from(json['driverId'])
              : null,
      customerInfo:
          json['customerId'] is Map
              ? Map<String, dynamic>.from(json['customerId'])
              : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'customerId': customerId,
      'driverId': driverId,
      'pickup': pickup.toJson(),
      'destination': destination.toJson(),
      'status': status,
      'rideType': rideType,
      'fareEstimate': fareEstimate,
      'fareFinal': fareFinal,
      'distance': distance,
      'duration': duration,
      'paymentMethod': paymentMethod,
      'createdAt': createdAt.toIso8601String(),
      'startTime': startTime?.toIso8601String(),
      'endTime': endTime?.toIso8601String(),
    };
  }

  Ride copyWith({
    String? id,
    String? customerId,
    String? driverId,
    RideLocation? pickup,
    RideLocation? destination,
    String? status,
    String? rideType,
    double? fareEstimate,
    double? fareFinal,
    double? distance,
    int? duration,
    String? paymentMethod,
    DateTime? createdAt,
    DateTime? startTime,
    DateTime? endTime,
    Map<String, dynamic>? driverInfo,
    Map<String, dynamic>? customerInfo,
  }) {
    return Ride(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      driverId: driverId ?? this.driverId,
      pickup: pickup ?? this.pickup,
      destination: destination ?? this.destination,
      status: status ?? this.status,
      rideType: rideType ?? this.rideType,
      fareEstimate: fareEstimate ?? this.fareEstimate,
      fareFinal: fareFinal ?? this.fareFinal,
      distance: distance ?? this.distance,
      duration: duration ?? this.duration,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      createdAt: createdAt ?? this.createdAt,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      driverInfo: driverInfo ?? this.driverInfo,
      customerInfo: customerInfo ?? this.customerInfo,
    );
  }

  String get statusText {
    switch (status.toLowerCase()) {
      case 'pending':
        return 'Đang tìm tài xế';
      case 'accepted':
        return 'Đã có tài xế nhận';
      case 'in-progress':
        return 'Đang di chuyển';
      case 'completed':
        return 'Hoàn thành';
      case 'cancelled':
        return 'Đã hủy';
      default:
        return status;
    }
  }

  Color get statusColor {
    switch (status.toLowerCase()) {
      case 'pending':
        return Colors.orange;
      case 'accepted':
        return Colors.blue;
      case 'in-progress':
        return Colors.green;
      case 'completed':
        return Colors.green.shade700;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  String get distanceText {
    if (distance == null || distance! <= 0) return 'Chưa xác định';

    if (distance! < 1000) {
      return '${distance!.toStringAsFixed(0)} m';
    } else {
      return '${(distance! / 1000).toStringAsFixed(1)} km';
    }
  }

  get vehicleType => null;

  @override
  String toString() {
    return 'Ride(id: $id, status: $status, pickup: ${pickup.address})';
  }

  // Helper methods để parse số an toàn
  static double _parseDouble(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }
    return 0.0;
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.round();
    if (value is String) {
      return int.tryParse(value) ?? 0;
    }
    return 0;
  }

  static double _calculateDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double earthRadius = 6371000; // Earth radius in meters
    final double dLat = _toRadians(lat2 - lat1);
    final double dLng = _toRadians(lng2 - lng1);

    final double a =
        (math.sin(dLat / 2) * math.sin(dLat / 2)) +
        (math.cos(_toRadians(lat1)) *
            math.cos(_toRadians(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2));

    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));

    return earthRadius * c; // Distance in meters
  }

  static double _toRadians(double degrees) {
    return degrees * (math.pi / 180);
  }
}

class RideLocation {
  final String address;
  final double latitude;
  final double longitude;

  RideLocation({
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  factory RideLocation.fromJson(Map<String, dynamic> json) {
    final coordinates = json['coordinates'] as List?;

    double lat = 0.0;
    double lng = 0.0;

    if (coordinates != null && coordinates.length >= 2) {
      // Safe parsing cho coordinates từ GeoJSON format [lng, lat]
      lng = _parseCoordinate(coordinates[0]);
      lat = _parseCoordinate(coordinates[1]);
    } else {
      // Fallback đến latitude/longitude fields
      lat = _parseCoordinate(json['latitude']);
      lng = _parseCoordinate(json['longitude']);
    }

    return RideLocation(
      address: json['address'] ?? '',
      latitude: lat,
      longitude: lng,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'address': address,
      'coordinates': [longitude, latitude], // GeoJSON format [lng, lat]
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  @override
  String toString() {
    return 'RideLocation(address: $address, lat: $latitude, lng: $longitude)';
  }

  // Helper method để parse coordinate an toàn
  static double _parseCoordinate(dynamic value) {
    if (value == null) return 0.0;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value) ?? 0.0;
    }
    return 0.0;
  }
}
