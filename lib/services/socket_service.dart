import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:socket_io_common/src/util/event_emitter.dart';
import '../utils/constants.dart';
import '../services/auth_service.dart';
import 'dart:async';

class SocketService {
  static IO.Socket? _socket;
  static bool _isConnected = false;

  static bool get isConnected => _isConnected;
  static IO.Socket? get socket => _socket;

  // Kết nối socket với token authentication
  static Future<void> connect([String? token]) async {
    if (_socket != null && _isConnected) {
      return; // Đã kết nối rồi
    }

    try {
      final authToken = token ?? AuthService.token;

      // Cấu hình socket với token trong query hoặc auth
      Map<String, dynamic> options = {
        'transports': ['websocket'],
        'autoConnect': false,
      };

      // Thêm token vào query nếu có
      if (authToken != null && authToken.isNotEmpty) {
        options['query'] = {'token': authToken};
        // Hoặc có thể dùng auth header
        options['auth'] = {'token': authToken};
      }

      _socket = IO.io(AppConfig.socketUrl, options);

      // Create a completer to wait for connection
      final completer = Completer<void>();

      _socket!.onConnect((_) {
        print('🔗 Socket connected to ${AppConfig.socketUrl}');
        _isConnected = true;

        // Authenticate socket với token (backup method)
        if (AuthService.isLoggedIn && AuthService.token != null) {
          _socket!.emit('authenticate', {
            'token': AuthService.token,
            'userId': AuthService.currentUser?.id,
            'role': AuthService.currentUser?.role,
          });
          print('🔐 Socket authentication sent');
        }

        if (!completer.isCompleted) {
          completer.complete();
        }
      });

      _socket!.onDisconnect((reason) {
        print('🔌 Socket disconnected: $reason');
        _isConnected = false;
      });

      _socket!.onError((error) {
        print('❌ Socket error: $error');
        _isConnected = false;
        if (!completer.isCompleted) {
          completer.completeError(error);
        }
      });

      _socket!.onConnectError((error) {
        print('❌ Socket connection error: $error');
        _isConnected = false;
        if (!completer.isCompleted) {
          completer.completeError(error);
        }
      });

      // Lắng nghe authentication response
      _socket!.on('authenticated', (data) {
        print('✅ Socket authenticated successfully: $data');
      });

      _socket!.on('unauthorized', (data) {
        print('🚫 Socket authentication failed: $data');
        disconnect();
      });

      _socket!.connect();

      // Wait for connection to complete or timeout
      await completer.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          throw Exception('Socket connection timeout');
        },
      );
    } catch (e) {
      print('❌ Socket connection failed: $e');
      _isConnected = false;
      _socket?.dispose();
      _socket = null;
      rethrow;
    }
  }

  // Ngắt kết nối socket
  static void disconnect() {
    if (_socket != null) {
      _socket!.disconnect();
      _socket!.dispose();
      _socket = null;
      _isConnected = false;
      print('🔌 Socket disconnected manually');
    }
  }

  // Lắng nghe sự kiện
  static void on(String event, Function(dynamic) callback) {
    _socket?.on(event, callback);
  }

  // Gỡ bỏ listener
  static void off(String event, [Function? callback]) {
    _socket?.off(event, callback as EventHandler?);
  }

  // Gửi sự kiện
  static void emit(String event, [dynamic data]) {
    if (_isConnected) {
      _socket?.emit(event, data);
    } else {
      print('⚠️ Socket not connected, cannot emit event: $event');
    }
  }

  // Kết nối lại
  static void reconnect() {
    disconnect();
    Future.delayed(const Duration(seconds: 1), () {
      connect();
    });
  }

  // Setup listeners cho ride events với callback cho viewmodels
  static void setupRideListeners({
    Function(Map<String, dynamic>)? onRideCreated,
    Function(Map<String, dynamic>)? onRideAccepted,
    Function(Map<String, dynamic>)? onRideStatusChanged,
    Function(Map<String, dynamic>)? onRideCancelled,
    Function(Map<String, dynamic>)? onRideCompleted,
    Function(Map<String, dynamic>)? onRideNoLongerAvailable,
  }) {
    // Cleanup existing listeners trước
    cleanupRideListeners();

    // "ride_created" event
    if (onRideCreated != null) {
      on('ride_created', (data) {
        print('📱 [SOCKET] Received ride_created: $data');
        try {
          onRideCreated(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_created: $e');
        }
      });
    }

    // "ride_accepted" event
    if (onRideAccepted != null) {
      on('ride_accepted', (data) {
        print('📱 [SOCKET] Received ride_accepted: $data');
        try {
          onRideAccepted(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_accepted: $e');
        }
      });
    }

    // "ride_completed" event
    if (onRideCompleted != null) {
      on('ride_completed', (data) {
        print('📱 [SOCKET] Received ride_completed: $data');
        try {
          onRideCompleted(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_completed: $e');
        }
      });
    }

    // Các event bổ sung
    if (onRideStatusChanged != null) {
      on('ride_status_changed', (data) {
        print('📱 [SOCKET] Received ride_status_changed: $data');
        try {
          onRideStatusChanged(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_status_changed: $e');
        }
      });
    }

    if (onRideCancelled != null) {
      on('ride_cancelled', (data) {
        print('📱 [SOCKET] Received ride_cancelled: $data');
        try {
          onRideCancelled(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_cancelled: $e');
        }
      });
    }

    if (onRideNoLongerAvailable != null) {
      on('ride_no_longer_available', (data) {
        print('📱 [SOCKET] Received ride_no_longer_available: $data');
        try {
          onRideNoLongerAvailable(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_no_longer_available: $e');
        }
      });
    }

    print('🎯 Socket ride listeners setup completed');
  }

  // Cleanup tất cả ride listeners
  static void cleanupRideListeners() {
    final events = [
      'ride_created',
      'ride_accepted',
      'ride_completed',
      'ride_status_changed',
      'ride_cancelled',
      'ride_no_longer_available',
    ];

    for (String event in events) {
      off(event);
    }
    print('🧹 Socket ride listeners cleaned up');
  }

  // Gửi location update (cho driver)
  static void updateLocation(double lat, double lng) {
    emit('location_update', {
      'userId': AuthService.currentUser?.id,
      'coordinates': [lng, lat], // [longitude, latitude]
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  // Join room (có thể dùng cho tracking ride cụ thể)
  static void joinRoom(String roomId) {
    emit('join_room', {'room': roomId});
  }

  // Leave room
  static void leaveRoom(String roomId) {
    emit('leave_room', {'room': roomId});
  }

  // Setup listeners cho driver events
  static void setupDriverListeners({
    Function(Map<String, dynamic>)? onRideCreated,
    Function(Map<String, dynamic>)? onRideNoLongerAvailable,
    Function(Map<String, dynamic>)? onRideCancelled,
    Function(Map<String, dynamic>)? onDriverLocationRequest,
  }) {
    // Cleanup existing listeners
    cleanupDriverListeners();

    // "new_ride_available" event - ride mới trong khu vực
    if (onRideCreated != null) {
      on('new_ride_available', (data) {
        print('🚗 [DRIVER SOCKET] New ride available: $data');
        try {
          onRideCreated(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling new_ride_available: $e');
        }
      });
    }

    // "ride_no_longer_available" event - ride đã được nhận bởi driver khác
    if (onRideNoLongerAvailable != null) {
      on('ride_no_longer_available', (data) {
        print('🚗 [DRIVER SOCKET] Ride no longer available: $data');
        try {
          onRideNoLongerAvailable(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_no_longer_available: $e');
        }
      });
    }

    // "ride_cancelled_by_customer" event
    if (onRideCancelled != null) {
      on('ride_cancelled_by_customer', (data) {
        print('🚗 [DRIVER SOCKET] Ride cancelled by customer: $data');
        try {
          onRideCancelled(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_cancelled_by_customer: $e');
        }
      });
    }

    // "request_location" event - server yêu cầu vị trí
    if (onDriverLocationRequest != null) {
      on('request_location', (data) {
        print('🚗 [DRIVER SOCKET] Location requested: $data');
        try {
          onDriverLocationRequest(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling request_location: $e');
        }
      });
    }

    print('🚗 Socket driver listeners setup completed');
  }

  // Cleanup driver listeners
  static void cleanupDriverListeners() {
    final driverEvents = [
      'new_ride_available',
      'ride_no_longer_available',
      'ride_cancelled_by_customer',
      'request_location',
    ];

    for (String event in driverEvents) {
      off(event);
    }
    print('🧹 Socket driver listeners cleaned up');
  }

  // Driver-specific emit methods

  // Emit driver location update
  static void emitDriverLocationUpdate(Map<String, dynamic> locationData) {
    emit('driver_location_update', locationData);
    print(
      '📍 [DRIVER SOCKET] Location update sent: ${locationData['latitude']}, ${locationData['longitude']}',
    );
  }

  // Emit driver online status
  static void emitDriverOnlineStatus(
    bool isOnline, {
    Map<String, dynamic>? additionalData,
  }) {
    final data = {
      'driverId': AuthService.currentUser?.id,
      'isOnline': isOnline,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      ...?additionalData,
    };

    emit('driver_status_changed', data);
    print(
      '🚗 [DRIVER SOCKET] Status changed: ${isOnline ? 'ONLINE' : 'OFFLINE'}',
    );
  }

  // Emit ride accepted by driver
  static void emitRideAccepted(Map<String, dynamic> rideData) {
    emit('ride_accepted', rideData);
    print('✅ [DRIVER SOCKET] Ride accepted: ${rideData['rideId']}');
  }

  // Emit ride status changed
  static void emitRideStatusChanged(Map<String, dynamic> statusData) {
    emit('ride_status_changed', statusData);
    print('🔄 [DRIVER SOCKET] Ride status changed: ${statusData['status']}');
  }

  // Emit ride completed
  static void emitRideCompleted(Map<String, dynamic> completionData) {
    emit('ride_completed', completionData);
    print('🏁 [DRIVER SOCKET] Ride completed: ${completionData['rideId']}');
  }

  // Emit driver arrived at pickup
  static void emitDriverArrived(String rideId, {String? message}) {
    emit('driver_arrived', {
      'rideId': rideId,
      'driverId': AuthService.currentUser?.id,
      'message': message ?? 'Tài xế đã đến điểm đón',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    print('🚗 [DRIVER SOCKET] Driver arrived at pickup: $rideId');
  }

  // Join driver pool for receiving ride notifications
  static void joinDriverPool(double lat, double lng, {int radius = 5000}) {
    emit('join_driver_pool', {
      'driverId': AuthService.currentUser?.id,
      'location': {'latitude': lat, 'longitude': lng},
      'radius': radius, // meters
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    print('🎯 [DRIVER SOCKET] Joined driver pool at: $lat, $lng');
  }

  // Leave driver pool
  static void leaveDriverPool() {
    emit('leave_driver_pool', {
      'driverId': AuthService.currentUser?.id,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    print('🚪 [DRIVER SOCKET] Left driver pool');
  }

  // Setup customer-specific listeners
  static void setupCustomerListeners({
    Function(Map<String, dynamic>)? onRideAccepted,
    Function(Map<String, dynamic>)? onRideStatusChanged,
    Function(Map<String, dynamic>)? onRideCompleted,
    Function(Map<String, dynamic>)? onDriverLocationUpdate,
    Function(Map<String, dynamic>)? onDriverArrived,
  }) {
    // Cleanup existing customer listeners
    cleanupCustomerListeners();

    if (onRideAccepted != null) {
      on('ride_accepted', (data) {
        print('👤 [CUSTOMER SOCKET] Ride accepted: $data');
        try {
          onRideAccepted(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_accepted: $e');
        }
      });
    }

    if (onRideStatusChanged != null) {
      on('ride_status_changed', (data) {
        print('👤 [CUSTOMER SOCKET] Ride status changed: $data');
        try {
          onRideStatusChanged(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_status_changed: $e');
        }
      });
    }

    if (onRideCompleted != null) {
      on('ride_completed', (data) {
        print('👤 [CUSTOMER SOCKET] Ride completed: $data');
        try {
          onRideCompleted(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling ride_completed: $e');
        }
      });
    }

    if (onDriverLocationUpdate != null) {
      on('driver_location_update', (data) {
        print('👤 [CUSTOMER SOCKET] Driver location update: $data');
        try {
          onDriverLocationUpdate(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling driver_location_update: $e');
        }
      });
    }

    if (onDriverArrived != null) {
      on('driver_arrived', (data) {
        print('👤 [CUSTOMER SOCKET] Driver arrived: $data');
        try {
          onDriverArrived(Map<String, dynamic>.from(data));
        } catch (e) {
          print('❌ Error handling driver_arrived: $e');
        }
      });
    }

    print('👤 Socket customer listeners setup completed');
  }

  // Cleanup customer listeners
  static void cleanupCustomerListeners() {
    final customerEvents = [
      'ride_accepted',
      'ride_status_changed',
      'ride_completed',
      'driver_location_update',
      'driver_arrived',
    ];

    for (String event in customerEvents) {
      off(event);
    }
    print('🧹 Socket customer listeners cleaned up');
  }

  // Customer-specific emit methods

  // Emit ride creation
  static void emitRideCreated(Map<String, dynamic> rideData) {
    emit('ride_created', rideData);
    print('🚀 [CUSTOMER SOCKET] Ride created: ${rideData['rideId']}');
  }

  // Emit ride cancellation
  static void emitRideCancelled(String rideId, {String? reason}) {
    emit('ride_cancelled', {
      'rideId': rideId,
      'customerId': AuthService.currentUser?.id,
      'reason': reason ?? 'Khách hàng hủy chuyến',
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    });
    print('❌ [CUSTOMER SOCKET] Ride cancelled: $rideId');
  }

  // Emit customer location update (if needed during ride)
  static void emitCustomerLocationUpdate(Map<String, dynamic> locationData) {
    emit('customer_location_update', locationData);
    print('📍 [CUSTOMER SOCKET] Customer location update sent');
  }
}
