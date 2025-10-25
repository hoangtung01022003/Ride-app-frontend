import 'dart:async';
import 'socket_service.dart';
import 'auth_service.dart';
import 'api_service.dart';
import '../models/ride.dart';

/// Socket Manager for real-time ride status updates
/// Handles all socket events and UI state synchronization
class SocketManager {
  static SocketManager? _instance;
  static SocketManager get instance => _instance ??= SocketManager._();
  SocketManager._();

  // Stream controllers for real-time updates
  final _rideStatusController = StreamController<RideStatusUpdate>.broadcast();
  final _connectionStatusController = StreamController<bool>.broadcast();

  // Current ride state tracking
  Ride? _currentRide;
  bool _isConnected = false;

  // Getters
  Stream<RideStatusUpdate> get rideStatusStream => _rideStatusController.stream;
  Stream<bool> get connectionStatusStream => _connectionStatusController.stream;
  bool get isConnected => _isConnected;
  Ride? get currentRide => _currentRide;

  /// Initialize socket manager and setup listeners
  Future<void> initialize() async {
    await _setupSocketListeners();
    await _connectAsUser();
  }

  /// Connect as current user (customer or driver)
  Future<void> _connectAsUser() async {
    final user = AuthService.currentUser;
    if (user == null) return;

    try {
      if (!SocketService.isConnected) {
        SocketService.connect();
      }

      // Wait for connection
      await Future.delayed(const Duration(milliseconds: 500));

      // Emit user connect event
      SocketService.emit('user_connect', {
        'userId': user.id,
        'userType': user.role, // 'customer' or 'driver'
        'userData': {
          'name': user.name,
          'phone': user.phone,
          'rating': user.rating,
        },
      });

      _isConnected = true;
      _connectionStatusController.add(true);

      print('✅ [SocketManager] Connected as ${user.role}: ${user.id}');
    } catch (e) {
      print('❌ [SocketManager] Connection failed: $e');
      _isConnected = false;
      _connectionStatusController.add(false);
    }
  }

  /// Setup all socket event listeners
  Future<void> _setupSocketListeners() async {
    // Connection status events
    SocketService.on('connected', (data) {
      print('✅ [SocketManager] Socket connected: $data');
      _isConnected = true;
      _connectionStatusController.add(true);
    });

    SocketService.on('disconnect', (data) {
      print('💔 [SocketManager] Socket disconnected: $data');
      _isConnected = false;
      _connectionStatusController.add(false);

      // Auto-reconnect after delay
      Future.delayed(const Duration(seconds: 3), () {
        if (!_isConnected) {
          _reconnect();
        }
      });
    });

    // Ride status events
    SocketService.on('ride_accepted', _handleRideAccepted);
    SocketService.on('ride_status_changed', _handleRideStatusChanged);
    SocketService.on('ride_completed', _handleRideCompleted);
    SocketService.on('ride_cancelled', _handleRideCancelled);
    SocketService.on('driver_location', _handleDriverLocationUpdate);

    print('✅ [SocketManager] Socket listeners setup completed');
  }

  /// Handle ride accepted event - CRITICAL for real-time update like Grab
  void _handleRideAccepted(dynamic data) {
    try {
      print('🚗 [SocketManager] Ride accepted: $data');

      final rideId = data['rideId']?.toString();
      final driverInfo = data['driver'];
      final driverId = data['driverId']?.toString();

      if (rideId == null) {
        print('❌ [SocketManager] Missing rideId in ride_accepted event');
        return;
      }

      // Update current ride state IMMEDIATELY (like Grab)
      if (_currentRide != null && _currentRide!.id == rideId) {
        _currentRide = _currentRide!.copyWith(
          status: 'accepted',
          driverId: driverId,
          driverInfo: driverInfo,
        );

        // Emit UI update event INSTANTLY
        _rideStatusController.add(
          RideStatusUpdate(
            type: RideStatusUpdateType.accepted,
            ride: _currentRide!,
            message: '🚗 Tài xế đã chấp nhận chuyến xe!',
            driverInfo: driverInfo,
            timestamp: DateTime.now(),
          ),
        );

        print('✅ [SocketManager] Ride status updated to accepted INSTANTLY');
      }
    } catch (e) {
      print('❌ [SocketManager] Error handling ride_accepted: $e');
    }
  }

  /// Handle ride status changed event
  void _handleRideStatusChanged(dynamic data) {
    try {
      print('🔄 [SocketManager] Ride status changed: $data');

      final rideId = data['rideId']?.toString();
      final newStatus = data['status']?.toString();
      final message = data['message']?.toString() ?? 'Trạng thái đã thay đổi';

      if (rideId == null || newStatus == null) return;

      // Update current ride state IMMEDIATELY
      if (_currentRide != null && _currentRide!.id == rideId) {
        _currentRide = _currentRide!.copyWith(status: newStatus);

        // Determine update type
        RideStatusUpdateType updateType;
        switch (newStatus) {
          case 'in-progress':
            updateType = RideStatusUpdateType.started;
            break;
          case 'completed':
            updateType = RideStatusUpdateType.completed;
            break;
          case 'cancelled':
            updateType = RideStatusUpdateType.cancelled;
            break;
          default:
            updateType = RideStatusUpdateType.statusChanged;
        }

        _rideStatusController.add(
          RideStatusUpdate(
            type: updateType,
            ride: _currentRide!,
            message: message,
            timestamp: DateTime.now(),
          ),
        );
      }
    } catch (e) {
      print('❌ [SocketManager] Error handling ride_status_changed: $e');
    }
  }

  /// Handle ride completed event
  void _handleRideCompleted(dynamic data) {
    try {
      print('🏁 [SocketManager] Ride completed: $data');

      final rideId = data['rideId']?.toString();
      if (rideId == null) return;

      if (_currentRide != null && _currentRide!.id == rideId) {
        _currentRide = _currentRide!.copyWith(status: 'completed');

        _rideStatusController.add(
          RideStatusUpdate(
            type: RideStatusUpdateType.completed,
            ride: _currentRide!,
            message: '🎉 Chuyến xe đã hoàn thành!',
            fareData: {
              'fareEstimate': data['fareEstimate'],
              'fareFinal': data['fareFinal'],
              'totalDuration': data['totalDuration'],
            },
            timestamp: DateTime.now(),
          ),
        );
      }
    } catch (e) {
      print('❌ [SocketManager] Error handling ride_completed: $e');
    }
  }

  /// Handle ride cancelled event
  void _handleRideCancelled(dynamic data) {
    try {
      print('❌ [SocketManager] Ride cancelled: $data');

      final rideId = data['rideId']?.toString();
      if (rideId == null) return;

      if (_currentRide != null && _currentRide!.id == rideId) {
        _currentRide = _currentRide!.copyWith(status: 'cancelled');

        _rideStatusController.add(
          RideStatusUpdate(
            type: RideStatusUpdateType.cancelled,
            ride: _currentRide!,
            message: '❌ Chuyến xe đã bị hủy',
            cancelReason: data['reason']?.toString(),
            timestamp: DateTime.now(),
          ),
        );

        // Clear current ride after cancellation
        _currentRide = null;
      }
    } catch (e) {
      print('❌ [SocketManager] Error handling ride_cancelled: $e');
    }
  }

  /// Handle driver location updates
  void _handleDriverLocationUpdate(dynamic data) {
    try {
      final driverId = data['driverId']?.toString();
      final location = data['location'];

      if (_currentRide?.driverId == driverId && location != null) {
        _rideStatusController.add(
          RideStatusUpdate(
            type: RideStatusUpdateType.driverLocationUpdate,
            ride: _currentRide!,
            message: 'Vị trí tài xế đã cập nhật',
            driverLocation: {
              'lat': location['lat'] ?? location['latitude'],
              'lng': location['lng'] ?? location['longitude'],
            },
            timestamp: DateTime.now(),
          ),
        );
      }
    } catch (e) {
      print('❌ [SocketManager] Error handling driver_location: $e');
    }
  }

  /// Set current ride (called when creating/loading a ride)
  void setCurrentRide(Ride? ride) {
    _currentRide = ride;
    print('📍 [SocketManager] Current ride set: ${ride?.id ?? 'null'}');
  }

  /// Update ride status with optimistic UI updates and rollback support
  Future<bool> updateStatusFromSocket({
    required String newStatus,
    required String message,
    Map<String, dynamic>? additionalData,
  }) async {
    if (_currentRide == null) return false;

    // Store previous state for rollback
    final previousRide = _currentRide!;

    try {
      // Update state optimistically (like Grab - instant feedback)
      _currentRide = _currentRide!.copyWith(status: newStatus);

      // Emit immediate UI update
      _rideStatusController.add(
        RideStatusUpdate(
          type: _getUpdateTypeFromStatus(newStatus),
          ride: _currentRide!,
          message: message,
          timestamp: DateTime.now(),
        ),
      );

      // Background API verification (optional)
      _verifyStatusWithAPI().catchError((e) {
        print('⚠️ [SocketManager] API verification failed: $e');
        // Could implement rollback here if needed
      });

      return true;
    } catch (e) {
      print('❌ [SocketManager] Status update failed: $e');

      // Rollback on failure
      _currentRide = previousRide;
      _rideStatusController.add(
        RideStatusUpdate(
          type: RideStatusUpdateType.error,
          ride: previousRide,
          message: 'Cập nhật thất bại: $e',
          timestamp: DateTime.now(),
        ),
      );

      return false;
    }
  }

  /// Get update type from status string
  RideStatusUpdateType _getUpdateTypeFromStatus(String status) {
    switch (status) {
      case 'accepted':
        return RideStatusUpdateType.accepted;
      case 'in-progress':
        return RideStatusUpdateType.started;
      case 'completed':
        return RideStatusUpdateType.completed;
      case 'cancelled':
        return RideStatusUpdateType.cancelled;
      default:
        return RideStatusUpdateType.statusChanged;
    }
  }

  /// Verify current status with API (background check)
  Future<void> _verifyStatusWithAPI() async {
    if (_currentRide == null) return;

    try {
      final response = await ApiService.getRideDetails(_currentRide!.id);

      if (response['success'] == true && response['data'] != null) {
        final serverStatus = response['data']['status'];

        // Check if local state matches server state
        if (serverStatus != _currentRide!.status) {
          print(
            '⚠️ [SocketManager] Status mismatch detected. Server: $serverStatus, Local: ${_currentRide!.status}',
          );

          // Sync with server state
          _currentRide = _currentRide!.copyWith(status: serverStatus);
          _rideStatusController.add(
            RideStatusUpdate(
              type: _getUpdateTypeFromStatus(serverStatus),
              ride: _currentRide!,
              message: 'Đã đồng bộ với server',
              timestamp: DateTime.now(),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ [SocketManager] API verification error: $e');
    }
  }

  /// Reconnect socket
  Future<void> _reconnect() async {
    print('🔄 [SocketManager] Attempting to reconnect...');
    try {
      SocketService.reconnect();
      await _connectAsUser();
    } catch (e) {
      print('❌ [SocketManager] Reconnection failed: $e');
    }
  }

  /// Public method to reconnect socket
  Future<void> reconnect() async {
    await _reconnect();
  }

  /// Force refresh current ride status
  Future<void> refreshRideStatus() async {
    if (_currentRide != null) {
      await _verifyStatusWithAPI();
    }
  }

  /// Dispose resources
  void dispose() {
    _rideStatusController.close();
    _connectionStatusController.close();
    SocketService.cleanupRideListeners();
  }
}

/// Ride status update data class
class RideStatusUpdate {
  final RideStatusUpdateType type;
  final Ride ride;
  final String message;
  final DateTime timestamp;
  final Map<String, dynamic>? driverInfo;
  final Map<String, dynamic>? driverLocation;
  final Map<String, dynamic>? fareData;
  final String? cancelReason;

  const RideStatusUpdate({
    required this.type,
    required this.ride,
    required this.message,
    required this.timestamp,
    this.driverInfo,
    this.driverLocation,
    this.fareData,
    this.cancelReason,
  });
}

/// Types of ride status updates
enum RideStatusUpdateType {
  accepted,
  started,
  completed,
  cancelled,
  statusChanged,
  driverLocationUpdate,
  error,
}
