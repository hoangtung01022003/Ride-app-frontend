import 'package:flutter/services.dart';

class Map4DController {
  final MethodChannel _channel;

  Map4DController.fromViewId(int viewId)
    : _channel = MethodChannel('map4d_native_view_$viewId');

  // Getter for channel access from Map4DWidget
  MethodChannel get channel => _channel;

  // Move camera to specific location
  Future<void> moveCamera({
    required double lat,
    required double lng,
    double? zoom,
    bool animate = false,
  }) async {
    await _channel.invokeMethod('moveCamera', {
      'lat': lat,
      'lng': lng,
      'zoom': zoom,
      'animate': animate,
    });
  }

  // Add marker to map
  Future<void> addMarker({
    required String markerId,
    required double lat,
    required double lng,
    String? title,
    String? snippet,
  }) async {
    await _channel.invokeMethod('addMarker', {
      'markerId': markerId,
      'lat': lat,
      'lng': lng,
      'title': title,
      'snippet': snippet,
    });
  }

  // Remove specific marker
  Future<void> removeMarker(String markerId) async {
    await _channel.invokeMethod('removeMarker', {'markerId': markerId});
  }

  // Clear all markers
  Future<void> clearMarkers() async {
    await _channel.invokeMethod('clearMarkers');
  }

  // Show driver marker with special icon
  Future<void> showDriverMarker({
    required String driverId,
    required double lat,
    required double lng,
    String? driverName,
  }) async {
    await _channel.invokeMethod('showDriverMarker', {
      'driverId': driverId,
      'lat': lat,
      'lng': lng,
      'driverName': driverName,
    });
  }

  // Show route polyline
  Future<void> showRoutePolyline({
    required String routeId,
    required List<Map<String, double>> points,
    String color = '#FF0000',
    double width = 5.0,
  }) async {
    await _channel.invokeMethod('showRoutePolyline', {
      'routeId': routeId,
      'points': points,
      'color': color,
      'width': width,
    });
  }

  // Clear all polylines
  Future<void> clearPolylines() async {
    await _channel.invokeMethod('clearPolylines');
  }

  // Focus camera on multiple points
  Future<void> focusOnPoints(List<Map<String, double>> points) async {
    await _channel.invokeMethod('focusOnPoints', {'points': points});
  }

  // Get current camera position
  Future<Map<String, dynamic>?> getCameraPosition() async {
    return await _channel.invokeMethod('getCameraPosition');
  }

  // Enable/disable my location
  Future<void> setMyLocationEnabled(bool enabled) async {
    await _channel.invokeMethod('setMyLocationEnabled', {'enabled': enabled});
  }

  void dispose() {
    _channel.setMethodCallHandler(null);
  }
}
