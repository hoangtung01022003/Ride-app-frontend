import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:socket_io_common/src/util/event_emitter.dart';
import '../utils/constants.dart';
import '../services/auth_service.dart';
import 'dart:async';

class SocketService {
  static IO.Socket? _socket;
  static bool _isConnected = false;
  static Timer? _reconnectTimer;
  static Timer? _heartbeatTimer;
  static int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;

  static bool get isConnected => _isConnected && _socket?.connected == true;
  static IO.Socket? get socket => _socket;

  // Kết nối socket với improved timeout handling
  static Future<void> connect([String? token]) async {
    if (_socket != null && isConnected) {
      print('🔗 Socket already connected');
      return;
    }

    try {
      // Cancel any existing reconnect timer
      _reconnectTimer?.cancel();

      final authToken = token ?? AuthService.token;
      print('🔄 Attempting socket connection to ${AppConfig.socketUrl}');

      // Improved socket configuration
      Map<String, dynamic> options = {
        'transports': [
          'websocket',
          'polling',
        ], // Fallback to polling if websocket fails
        'autoConnect': false,
        'timeout': 8000, // Increased timeout
        'forceNew': false,
        'reconnection': true,
        'reconnectionDelay': 2000,
        'reconnectionDelayMax': 10000,
        'reconnectionAttempts': _maxReconnectAttempts,
        'randomizationFactor': 0.5,
      };

      // Add authentication
      if (authToken != null && authToken.isNotEmpty) {
        options['query'] = {'token': authToken};
        options['auth'] = {'token': authToken};
      }

      _socket = IO.io(AppConfig.socketUrl, options);

      // Setup connection handlers with better error handling
      _setupConnectionHandlers();

      // Start connection with timeout protection
      _socket!.connect();

      // Start heartbeat to maintain connection
      _startHeartbeat();

      print('🚀 Socket connection initiated');
    } catch (e) {
      print('❌ Socket connection setup failed: $e');
      _handleConnectionFailure();
    }
  }

  static void _setupConnectionHandlers() {
    if (_socket == null) return;

    _socket!.onConnect((_) {
      print('✅ Socket connected successfully');
      _isConnected = true;
      _reconnectAttempts = 0;

      // Authenticate if logged in (non-blocking)
      if (AuthService.isLoggedIn && AuthService.currentUser != null) {
        Future.microtask(() {
          try {
            _socket!.emit('user_connect', {
              'userId': AuthService.currentUser!.id,
              'userType': AuthService.currentUser!.role,
              'userData': {
                'name': AuthService.currentUser!.name,
                'phone': AuthService.currentUser!.phone,
                'vehicleInfo': AuthService.currentUser!.vehicleInfo?.toJson(),
                'rating': AuthService.currentUser!.rating,
              },
            });
            print('🔐 Socket authentication sent');
          } catch (e) {
            print('⚠️ Socket auth emit failed: $e');
          }
        });
      }
    });

    _socket!.onDisconnect((reason) {
      print('🔌 Socket disconnected: $reason');
      _isConnected = false;
      _stopHeartbeat();

      // Auto-reconnect only if not manually disconnected
      if (reason != 'io client disconnect' &&
          _reconnectAttempts < _maxReconnectAttempts) {
        _scheduleReconnect();
      }
    });

    _socket!.onError((error) {
      print('❌ Socket error: $error');
      _isConnected = false;
      _handleConnectionFailure();
    });

    _socket!.onConnectError((error) {
      print('❌ Socket connection error: $error');
      _isConnected = false;
      _handleConnectionFailure();
    });

    // Connection status handlers
    _socket!.on('connect_timeout', (_) {
      print('⏰ Socket connection timeout');
      _handleConnectionFailure();
    });

    _socket!.on('disconnect', (reason) {
      print('🔌 Socket disconnect reason: $reason');
      _isConnected = false;
    });

    // Authentication handlers
    _socket!.on('authenticated', (data) {
      print('✅ Socket authenticated: $data');
    });

    _socket!.on('unauthorized', (data) {
      print('🚫 Socket authentication failed: $data');
      // Don't reconnect on auth failure
    });

    // Heartbeat response
    _socket!.on('pong', (data) {
      print('💓 Socket heartbeat received');
    });
  }

  static void _handleConnectionFailure() {
    _isConnected = false;
    _stopHeartbeat();

    if (_reconnectAttempts < _maxReconnectAttempts) {
      _scheduleReconnect();
    } else {
      print('💔 Socket max reconnection attempts reached, giving up');
    }
  }

  static void _scheduleReconnect() {
    _reconnectAttempts++;
    final delay = Duration(
      seconds: 2 * _reconnectAttempts,
    ); // Exponential backoff

    print(
      '🔄 Scheduling reconnect attempt $_reconnectAttempts in ${delay.inSeconds}s',
    );

    _reconnectTimer = Timer(delay, () {
      if (!isConnected) {
        print('🔄 Reconnect attempt $_reconnectAttempts');
        connect();
      }
    });
  }

  static void _startHeartbeat() {
    _stopHeartbeat();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
      if (isConnected) {
        try {
          _socket!.emit('ping', {
            'timestamp': DateTime.now().millisecondsSinceEpoch,
          });
        } catch (e) {
          print('❌ Heartbeat failed: $e');
          _handleConnectionFailure();
        }
      }
    });
  }

  static void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  // Ngắt kết nối socket
  static void disconnect() {
    print('🔌 Manually disconnecting socket');
    _reconnectTimer?.cancel();
    _stopHeartbeat();

    if (_socket != null) {
      _isConnected = false;
      try {
        _socket!.disconnect();
        _socket!.dispose();
      } catch (e) {
        print('⚠️ Error during socket disposal: $e');
      }
      _socket = null;
    }

    _reconnectAttempts = 0;
    print('✅ Socket disconnected and cleaned up');
  }

  // Safe emit with connection check
  static void emit(String event, [dynamic data]) {
    if (isConnected) {
      try {
        _socket!.emit(event, data);
        print('📤 Emitted event: $event');
      } catch (e) {
        print('❌ Failed to emit event $event: $e');
        _handleConnectionFailure();
      }
    } else {
      print('⚠️ Socket not connected, cannot emit event: $event');
      // Optionally queue events for when connection is restored
    }
  }

  // Safe event listening with error handling
  static void on(String event, Function(dynamic) callback) {
    if (_socket != null) {
      try {
        _socket!.on(event, (data) {
          try {
            callback(data);
          } catch (e) {
            print('❌ Error in event handler for $event: $e');
          }
        });
      } catch (e) {
        print('❌ Failed to setup listener for $event: $e');
      }
    }
  }

  // Gỡ bỏ listener safely
  static void off(String event, [Function? callback]) {
    try {
      _socket?.off(event, callback as EventHandler?);
    } catch (e) {
      print('⚠️ Error removing listener for $event: $e');
    }
  }

  // Improved reconnect with reset
  static void reconnect() {
    print('🔄 Manual reconnect requested');
    _reconnectAttempts = 0; // Reset attempts
    disconnect();

    Future.delayed(const Duration(milliseconds: 500), () {
      connect();
    });
  }

  // Force reconnect with fresh socket
  static void forceReconnect() {
    print('🔄 Force reconnect requested');
    _reconnectAttempts = 0;

    if (_socket != null) {
      try {
        _socket!.dispose();
      } catch (e) {
        print('⚠️ Error disposing old socket: $e');
      }
      _socket = null;
    }

    _isConnected = false;
    Future.delayed(const Duration(seconds: 1), () {
      connect();
    });
  }

  // Setup listeners cho ride events với improved error handling
  static void setupRideListeners({
    Function(Map<String, dynamic>)? onRideCreated,
    Function(Map<String, dynamic>)? onRideAccepted,
    Function(Map<String, dynamic>)? onRideStatusChanged,
    Function(Map<String, dynamic>)? onRideCancelled,
    Function(Map<String, dynamic>)? onRideCompleted,
    Function(Map<String, dynamic>)? onRideNoLongerAvailable,
  }) {
    cleanupRideListeners();

    final listeners = {
      'ride_created': onRideCreated,
      'ride_accepted': onRideAccepted,
      'ride_status_changed': onRideStatusChanged,
      'ride_cancelled': onRideCancelled,
      'ride_completed': onRideCompleted,
      'ride_no_longer_available': onRideNoLongerAvailable,
    };

    listeners.forEach((event, callback) {
      if (callback != null) {
        on(event, (data) {
          print('📱 [SOCKET] Received $event: $data');
          try {
            if (data is Map<String, dynamic>) {
              callback(data);
            } else {
              callback(Map<String, dynamic>.from(data ?? {}));
            }
          } catch (e) {
            print('❌ Error handling $event: $e');
          }
        });
      }
    });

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
