import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../services/socket_service.dart';
import '../../services/location_service.dart';
import '../../widgets/map4d_widget.dart';
import '../../widgets/location_search_dialog.dart';
import '../../plugins/map4d_controller.dart';
import '../../plugins/map4d_plugin.dart';
import '../../models/ride.dart';
import '../auth/login_screen.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  Map4DController? _mapController;
  bool _isMapReady = false;

  // Mock markers and polylines for display
  List<Map<String, dynamic>> _markers = [];
  List<Map<String, dynamic>> _polylines = [];

  // Ride booking states
  RideLocation? _pickupLocation;
  RideLocation? _destinationLocation;
  Ride? _currentRide;

  // Route calculation states
  double? _distance;
  int? _duration;
  double? _fareEstimate;
  List<Map<String, double>>? _routePoints;

  // UI states
  bool _isSelectingPickup = false;
  bool _isSelectingDestination = false;
  bool _isCalculatingRoute = false;
  bool _isBookingRide = false;

  @override
  void initState() {
    super.initState();
    _initializeLocation();
    _setupSocketListeners();
    _loadActiveRide(); // Add this to restore active ride on startup
  }

  @override
  void dispose() {
    _mapController?.dispose();
    SocketService.cleanupRideListeners();
    super.dispose();
  }

  Future<void> _initializeLocation() async {
    try {
      // Lấy vị trí thực tế của user
      final locationData = await AuthService.getCurrentUserLocation();

      if (locationData != null) {
        // Hiển thị thông báo nếu đang sử dụng vị trí mặc định
        if (locationData['isDefault'] == true) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Không thể lấy vị trí hiện tại, sử dụng vị trí mặc định',
              ),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        } else {
          // Cập nhật vị trí lên server (tùy chọn)
          AuthService.updateUserLocation(
            locationData['lat'],
            locationData['lng'],
          );
        }

        // Lấy địa chỉ từ tọa độ
        final address = await Map4DPlugin.instance.getAddressFromCoordinates(
          locationData['lat'],
          locationData['lng'],
        );

        setState(() {
          _pickupLocation = RideLocation(
            address: address,
            latitude: locationData['lat'],
            longitude: locationData['lng'],
          );
        });

        // Move camera to current location when map is ready
        if (_isMapReady) {
          await _updateMapLocation();
        }
      }
    } catch (e) {
      print('Error initializing location: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi lấy vị trí: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _setupSocketListeners() {
    print('🎯 Customer: Setting up socket listeners...');

    if (!SocketService.isConnected) {
      SocketService.connect();
    }

    // Connect as customer to receive notifications
    final user = AuthService.currentUser;
    if (user != null) {
      SocketService.emit('user_connect', {
        'userId': user.id,
        'userType': 'customer',
        'userData': {
          'name': user.name,
          'phone': user.phone,
          'rating': user.rating,
        },
      });
      print('👤 Customer connected to socket: ${user.id}');
    }

    SocketService.setupRideListeners(
      onRideAccepted: (data) {
        print('🚗 Customer received ride_accepted: $data');
        if (mounted && _currentRide != null) {
          // Verify this is for current ride
          final rideId = data['rideId']?.toString() ?? '';
          if (rideId == _currentRide!.id) {
            setState(() {
              _currentRide = _currentRide!.copyWith(
                status: 'accepted',
                driverId: data['driverId']?.toString(),
                driverInfo: data['driver'],
              );
            });

            // Auto-refresh ride data to get complete info
            _refreshRideStatusSilent();

            // Show driver on map if location available
            if (data['driver'] != null) {
              _showDriverOnMap(data['driver']);
            }

            _showStatusUpdateNotification(
              '🚗 Tài xế đã chấp nhận!',
              data['message'] ?? 'Tài xế đã chấp nhận chuyến xe của bạn!',
              Colors.green,
            );
          }
        }
      },
      onRideStatusChanged: (data) {
        print('🔄 Customer received ride_status_changed: $data');
        if (mounted && _currentRide != null) {
          final rideId = data['rideId']?.toString() ?? '';
          if (rideId == _currentRide!.id) {
            final newStatus =
                data['status']?.toString() ?? _currentRide!.status;

            setState(() {
              _currentRide = _currentRide!.copyWith(status: newStatus);
            });

            // Auto-refresh to get complete updated data
            _refreshRideStatusSilent();

            // Show appropriate message based on status
            String message =
                data['message'] ?? 'Trạng thái chuyến xe đã thay đổi';
            Color bgColor = Colors.blue;

            switch (newStatus) {
              case 'in-progress':
                message = '🚀 Tài xế đã bắt đầu chuyến xe';
                bgColor = Colors.orange;
                _showRouteOnMap();
                break;
              case 'completed':
                message = '🎉 Chuyến xe đã hoàn thành';
                bgColor = Colors.green;
                // Will be handled by onRideCompleted
                break;
              case 'cancelled':
                message = '❌ Chuyến xe đã bị hủy';
                bgColor = Colors.red;
                setState(() {
                  _currentRide = null;
                });
                _clearRideData();
                break;
            }

            if (newStatus != 'completed') {
              // Don't show notification for completed, it has its own handler
              _showStatusUpdateNotification(
                'Cập nhật chuyến xe',
                message,
                bgColor,
              );
            }
          }
        }
      },
      onRideCompleted: (data) {
        print('🏁 Customer received ride_completed: $data');
        if (mounted) {
          final rideId = data['rideId']?.toString() ?? '';
          if (_currentRide != null && rideId == _currentRide!.id) {
            setState(() {
              _currentRide = null;
            });
            _clearRideData();
            _showRideCompletedDialog(data);
          }
        }
      },
      onRideCancelled: (data) {
        print('❌ Customer received ride_cancelled: $data');
        if (mounted && _currentRide != null) {
          final rideId = data['rideId']?.toString() ?? '';
          if (rideId == _currentRide!.id) {
            setState(() {
              _currentRide = null;
            });
            _clearRideData();

            _showStatusUpdateNotification(
              'Chuyến xe bị hủy',
              data['message'] ?? 'Chuyến xe đã bị hủy',
              Colors.red,
            );
          }
        }
      },
    );

    // Listen for driver location updates
    SocketService.on('driver_location', (data) {
      print('📍 Customer received driver_location: ${data['driverId']}');
      if (mounted && _currentRide != null && _currentRide!.driverId != null) {
        final driverId = data['driverId']?.toString() ?? '';
        if (driverId == _currentRide!.driverId) {
          // Update driver location on map
          final location = data['location'];
          if (location != null) {
            _updateDriverLocationOnMap(location);
          }
        }
      }
    });

    // Listen for general connection events
    SocketService.on('connected', (data) {
      print('✅ Customer socket connected: $data');
      // Re-setup listeners to ensure they're active
      Future.delayed(Duration(seconds: 1), () {
        if (mounted) {
          _setupSocketListeners();
        }
      });
    });

    SocketService.on('disconnect', (data) {
      print('💔 Customer socket disconnected: $data');
      // Try to reconnect after a delay
      Future.delayed(Duration(seconds: 3), () {
        if (mounted && !SocketService.isConnected) {
          print('🔄 Attempting to reconnect socket...');
          SocketService.reconnect();
          _setupSocketListeners();
        }
      });
    });

    print('✅ Customer socket listeners setup completed');
  }

  void _showStatusUpdateNotification(
    String title,
    String message,
    Color color,
  ) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              if (message.isNotEmpty) Text(message),
            ],
          ),
          backgroundColor: color,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  // Silent refresh that doesn't show loading to user
  Future<void> _refreshRideStatusSilent() async {
    if (_currentRide == null) return;

    try {
      final token = AuthService.token;
      if (token == null) return;

      print('🔄 Silently refreshing ride status...');

      // Get updated ride info from server
      final response = await ApiService.get(
        '/rides/${_currentRide!.id}',
        token,
      );

      if (response['success'] == true && response['data'] != null) {
        final updatedRideData = response['data'];

        // Update current ride with fresh data from server
        setState(() {
          _currentRide = Ride.fromJson({
            'id': updatedRideData['_id'] ?? _currentRide!.id,
            'pickup': _currentRide!.pickup.toJson(),
            'destination': _currentRide!.destination.toJson(),
            'customerId':
                updatedRideData['customerId'] ?? _currentRide!.customerId,
            'driverId': updatedRideData['driverId'],
            'status': updatedRideData['status'] ?? _currentRide!.status,
            'fareEstimate':
                updatedRideData['fareEstimate'] ?? _currentRide!.fareEstimate,
            'distance': _currentRide!.distance,
            'duration': _currentRide!.duration,
            'createdAt':
                updatedRideData['createdAt'] ?? _currentRide!.createdAt,
            'rideType': updatedRideData['rideType'] ?? _currentRide!.rideType,
            'paymentMethod':
                updatedRideData['paymentMethod'] ?? _currentRide!.paymentMethod,
          });

          // Update driver info if available
          if (updatedRideData['driverId'] != null &&
              updatedRideData['driverId'] is Map) {
            _currentRide = _currentRide!.copyWith(
              driverInfo: updatedRideData['driverId'], // populated driver data
            );
          }
        });

        print('✅ Silent refresh completed: ${_currentRide!.status}');
      }
    } catch (e) {
      print('❌ Silent refresh error: $e');
      // Don't show error to user for silent refresh
    }
  }

  Future<void> _updateDriverLocationOnMap(Map<String, dynamic> location) async {
    if (_mapController == null || !_isMapReady) return;

    try {
      final lat =
          location['lat']?.toDouble() ?? location['latitude']?.toDouble();
      final lng =
          location['lng']?.toDouble() ?? location['longitude']?.toDouble();

      if (lat != null && lng != null) {
        await _mapController!.showDriverMarker(
          driverId: _currentRide!.driverId!,
          lat: lat,
          lng: lng,
          driverName: _currentRide!.driverInfo?['name'] ?? 'Tài xế',
        );
        print('📍 Updated driver location on map: $lat, $lng');
      }
    } catch (e) {
      print('❌ Error updating driver location on map: $e');
    }
  }

  Future<void> _updateMapLocation() async {
    if (_mapController == null || !_isMapReady) return;

    if (_pickupLocation != null) {
      await _mapController!.moveCamera(
        lat: _pickupLocation!.latitude,
        lng: _pickupLocation!.longitude,
        zoom: 15.0,
        animate: true,
      );
    }

    await _updateMarkers();
  }

  Future<void> _updateMarkers() async {
    if (_mapController == null || !_isMapReady) return;

    await _mapController!.clearMarkers();

    // Add pickup marker
    if (_pickupLocation != null) {
      await _mapController!.addMarker(
        markerId: 'pickup',
        lat: _pickupLocation!.latitude,
        lng: _pickupLocation!.longitude,
        title: 'Điểm đón',
        snippet: _pickupLocation!.address,
      );
    }

    // Add destination marker
    if (_destinationLocation != null) {
      await _mapController!.addMarker(
        markerId: 'destination',
        lat: _destinationLocation!.latitude,
        lng: _destinationLocation!.longitude,
        title: 'Điểm đến',
        snippet: _destinationLocation!.address,
      );
    }
  }

  Future<void> _onMapTap(double lat, double lng) async {
    if (_isSelectingPickup) {
      final address = await Map4DPlugin.instance.getAddressFromCoordinates(
        lat,
        lng,
      );
      setState(() {
        _pickupLocation = RideLocation(
          address: address,
          latitude: lat,
          longitude: lng,
        );
        _isSelectingPickup = false;
      });
      await _updateMarkers();
      if (_destinationLocation != null) {
        await _calculateRoute();
      }
    } else if (_isSelectingDestination) {
      final address = await Map4DPlugin.instance.getAddressFromCoordinates(
        lat,
        lng,
      );
      setState(() {
        _destinationLocation = RideLocation(
          address: address,
          latitude: lat,
          longitude: lng,
        );
        _isSelectingDestination = false;
      });
      await _updateMarkers();
      if (_pickupLocation != null) {
        await _calculateRoute();
      }
    }
  }

  Future<void> _calculateRoute() async {
    if (_pickupLocation == null || _destinationLocation == null) return;

    setState(() {
      _isCalculatingRoute = true;
    });

    try {
      final routeData = await Map4DPlugin.instance.calculateRoute(
        startLat: _pickupLocation!.latitude,
        startLng: _pickupLocation!.longitude,
        endLat: _destinationLocation!.latitude,
        endLng: _destinationLocation!.longitude,
        mode: 'driving',
      );

      if (routeData != null && routeData['success'] == true) {
        // Safely handle null values
        final distance = (routeData['distance'] as num?)?.toDouble() ?? 0.0;
        final duration = (routeData['duration'] as int?) ?? 0;
        final points =
            (routeData['points'] as List?)
                ?.cast<Map<String, dynamic>>()
                .map(
                  (p) => {
                    'lat': (p['lat'] as num?)?.toDouble() ?? 0.0,
                    'lng': (p['lng'] as num?)?.toDouble() ?? 0.0,
                  },
                )
                .toList() ??
            <Map<String, double>>[];

        final fare = Map4DPlugin.instance.calculateFare(
          distance: distance,
          duration: duration,
          rideType: 'car',
        );

        setState(() {
          _distance = distance;
          _duration = duration;
          _fareEstimate = fare;
          _routePoints = points;
        });

        // Show route on map only if map controller is available
        if (_mapController != null && points.isNotEmpty) {
          try {
            await _mapController!.showRoutePolyline(
              routeId: 'route',
              points: points,
              color: '#0066CC',
              width: 6.0,
            );
            await _mapController!.focusOnPoints(points);
          } catch (e) {
            print('Error showing route on map: $e');
            // Continue without showing route on map
          }
        }
      } else {
        throw Exception('Route calculation failed: Invalid response');
      }
    } catch (e) {
      print('Error calculating route: $e');

      // Fallback calculation for demo purposes
      if (_pickupLocation != null && _destinationLocation != null) {
        final distance = _calculateSimpleDistance(
          _pickupLocation!.latitude,
          _pickupLocation!.longitude,
          _destinationLocation!.latitude,
          _destinationLocation!.longitude,
        );

        final duration =
            (distance / 35000 * 3600).round(); // Assume 35 km/h speed
        final fare =
            25000 + (distance / 1000 * 8000); // Base fare + per km rate

        setState(() {
          _distance = distance;
          _duration = duration;
          _fareEstimate = fare;
          _routePoints = [
            {
              'lat': _pickupLocation!.latitude,
              'lng': _pickupLocation!.longitude,
            },
            {
              'lat': _destinationLocation!.latitude,
              'lng': _destinationLocation!.longitude,
            },
          ];
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sử dụng tính toán đơn giản do lỗi API'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCalculatingRoute = false;
        });
      }
    }
  }

  // Helper method for simple distance calculation
  double _calculateSimpleDistance(
    double lat1,
    double lng1,
    double lat2,
    double lng2,
  ) {
    const double earthRadius = 6371000; // meters
    final dLat = (lat2 - lat1) * (3.14159265359 / 180);
    final dLng = (lng2 - lng1) * (3.14159265359 / 180);

    final a = 0.5 - 0.5 * (dLat * dLat + dLng * dLng);
    return earthRadius * 2 * (a > 0 ? (a < 1 ? a.abs() : 1) : 0);
  }

  Future<void> _bookRide() async {
    if (_pickupLocation == null ||
        _destinationLocation == null ||
        _fareEstimate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn điểm đón và điểm đến')),
      );
      return;
    }

    setState(() {
      _isBookingRide = true;
    });

    try {
      // Ensure all required data is available
      final distance = _distance ?? 1500.0; // Default 1.5km if not calculated
      final duration = _duration ?? 120; // Default 2 minutes if not calculated

      // Format data theo yêu cầu của server API
      final rideData = {
        'pickup': {
          'address': _pickupLocation!.address,
          'coordinates': [
            _pickupLocation!.longitude,
            _pickupLocation!.latitude,
          ], // [lng, lat] format for GeoJSON
        },
        'destination': {
          'address': _destinationLocation!.address,
          'coordinates': [
            _destinationLocation!.longitude,
            _destinationLocation!.latitude,
          ], // [lng, lat] format for GeoJSON
        },
        'fareEstimate': _fareEstimate!.round(),
        'rideType': 'car',
        'paymentMethod': 'cash',
        'distance':
            (distance / 1000), // Convert meters to kilometers (Number format)
        'estimatedDuration':
            (duration / 60)
                .round(), // Convert seconds to minutes (Number format)
      };

      print('Sending ride data: $rideData'); // Debug log

      // Check if we have a valid token
      final token = AuthService.token;
      if (token == null || token.isEmpty) {
        throw Exception('Token không hợp lệ. Vui lòng đăng nhập lại.');
      }

      final response = await ApiService.createRide(token, rideData);

      print('API Response: $response'); // Debug log

      if (response['success'] == true && response['data'] != null) {
        // Server trả về data object
        final rideJson = response['data'];

        // Create ride object với dữ liệu từ server
        final ride = Ride.fromJson({
          'id':
              rideJson['_id'] ??
              DateTime.now().millisecondsSinceEpoch.toString(),
          'pickup': _pickupLocation!.toJson(),
          'destination': _destinationLocation!.toJson(),
          'customerId':
              rideJson['customerId'] ??
              AuthService.currentUser?.id ??
              'unknown',
          'driverId': rideJson['driverId'], // null initially
          'status': rideJson['status'] ?? 'pending',
          'fareEstimate': rideJson['fareEstimate'] ?? _fareEstimate!.round(),
          'distance': distance,
          'duration': duration,
          'createdAt':
              rideJson['createdAt'] ?? DateTime.now().toIso8601String(),
          'rideType': rideJson['rideType'] ?? 'car',
          'paymentMethod': rideJson['paymentMethod'] ?? 'cash',
        });

        setState(() {
          _currentRide = ride;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Đã tạo chuyến xe thành công! Đang tìm tài xế...'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        // DO NOT simulate driver search - wait for real socket events only
        print(
          '🔍 Ride created successfully, waiting for real driver to accept...',
        );
      } else {
        throw Exception(response['message'] ?? 'Phản hồi API không hợp lệ');
      }
    } catch (e) {
      print('Error booking ride: $e'); // Debug log

      // Show user-friendly error message
      String errorMessage = 'Lỗi tạo chuyến xe';

      if (e.toString().contains('Connection') ||
          e.toString().contains('network')) {
        errorMessage = 'Lỗi kết nối mạng. Vui lòng kiểm tra internet.';
      } else if (e.toString().contains('Token') ||
          e.toString().contains('401')) {
        errorMessage = 'Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.';
      } else if (e.toString().contains('400')) {
        errorMessage = 'Dữ liệu không hợp lệ. Vui lòng kiểm tra lại thông tin.';
      } else if (e.toString().contains('404')) {
        errorMessage = 'API không tìm thấy. Vui lòng liên hệ support.';
      } else if (e.toString().contains('500')) {
        errorMessage = 'Lỗi server. Vui lòng thử lại sau.';
      } else {
        errorMessage = 'Lỗi: ${e.toString()}';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ $errorMessage'),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Thử lại',
            textColor: Colors.white,
            onPressed: () => _bookRide(),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isBookingRide = false;
        });
      }
    }
  }

  Future<void> _showDriverOnMap(Map<String, dynamic> driverInfo) async {
    if (_mapController == null || !_isMapReady) return;

    final lat = driverInfo['location']?['latitude'] ?? driverInfo['lat'];
    final lng = driverInfo['location']?['longitude'] ?? driverInfo['lng'];

    if (lat != null && lng != null) {
      await _mapController!.showDriverMarker(
        driverId: driverInfo['_id'] ?? 'driver',
        lat: lat.toDouble(),
        lng: lng.toDouble(),
        driverName: driverInfo['name'],
      );
    }
  }

  Future<void> _showRouteOnMap() async {
    if (_routePoints != null && _routePoints!.isNotEmpty) {
      await _mapController!.showRoutePolyline(
        routeId: 'active_route',
        points: _routePoints!,
        color: '#00AA00',
        width: 8.0,
      );
    }
  }

  void _showRideCompletedDialog(Map<String, dynamic> data) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: const Text('🎉 Chuyến xe hoàn thành'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Cảm ơn bạn đã sử dụng dịch vụ!'),
                const SizedBox(height: 16),
                if (data['fareEstimate'] != null)
                  Text('Cước phí: ${data['fareEstimate']} VND'),
                if (_distance != null)
                  Text(
                    'Khoảng cách: ${(_distance! / 1000).toStringAsFixed(1)} km',
                  ),
                if (_duration != null)
                  Text('Thời gian: ${(_duration! / 60).toInt()} phút'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _clearRideData();
                },
                child: const Text('Đóng'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  // TODO: Navigate to rating screen
                },
                child: const Text('Đánh giá'),
              ),
            ],
          ),
    );
  }

  void _clearRideData() {
    setState(() {
      _pickupLocation = null;
      _destinationLocation = null;
      _distance = null;
      _duration = null;
      _fareEstimate = null;
      _routePoints = null;
      _currentRide = null;
    });

    _mapController?.clearMarkers();
    _mapController?.clearPolylines();
  }

  Future<void> _searchLocation(bool isPickup) async {
    showDialog(
      context: context,
      builder:
          (context) => LocationSearchDialog(
            title: isPickup ? 'Chọn điểm đón' : 'Chọn điểm đến',
            initialQuery:
                isPickup
                    ? (_pickupLocation?.address ?? '')
                    : (_destinationLocation?.address ?? ''),
            onLocationSelected: (location) {
              setState(() {
                if (isPickup) {
                  _pickupLocation = location;
                  _isSelectingPickup = false;
                } else {
                  _destinationLocation = location;
                  _isSelectingDestination = false;
                }
              });

              Navigator.pop(context);
              _updateMarkers();

              // Tự động tính route nếu đã có cả 2 điểm
              if (_pickupLocation != null && _destinationLocation != null) {
                _calculateRoute();
              }
            },
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text('Khách hàng ${user?.name ?? ''}'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: Stack(
        children: [
          // Map4D Native Widget
          Map4DWidget(
            initialLat:
                _pickupLocation?.latitude ??
                16.047079, // Sử dụng vị trí thực tế hoặc fallback Đà Nẵng
            initialLng: _pickupLocation?.longitude ?? 108.206230,
            initialZoom: 15.0, // Tăng zoom để hiển thị chi tiết hơn
            onMapCreated: () {
              print('Map4D widget created');
            },
            onMapReady: (data) {
              setState(() {
                _isMapReady = true;
              });
              _updateMapLocation();
            },
            onMarkerClick: (data) {
              print('Marker clicked: ${data['markerId']}');
            },
            onMapTap: _onMapTap,
            enableMarkerClickListener: true,
            enableMapTap: _isSelectingPickup || _isSelectingDestination,
          ),

          // Map status indicator
          if (!_isMapReady)
            Positioned(
              top: 20,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade300),
                ),
                child: const Row(
                  children: [
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 12),
                    Text('Đang khởi tạo Map4D...'),
                  ],
                ),
              ),
            ),

          // Location selection indicators
          if (_isSelectingPickup || _isSelectingDestination)
            Positioned(
              top: 80,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.touch_app, color: Colors.orange),
                    const SizedBox(width: 12),
                    Text(
                      _isSelectingPickup
                          ? 'Chạm vào bản đồ để chọn điểm đón'
                          : 'Chạm vào bản đồ để chọn điểm đến',
                    ),
                  ],
                ),
              ),
            ),

          // Bottom booking panel
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 10,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child:
                      _currentRide == null
                          ? _buildBookingPanel()
                          : _buildRideStatusPanel(),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingPanel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Simple location input fields (Grab style)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            children: [
              // Pickup location
              GestureDetector(
                onTap: () => _searchLocation(true),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade300),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _pickupLocation?.address ?? 'Chọn điểm đón',
                          style: TextStyle(
                            fontSize: 16,
                            color:
                                _pickupLocation != null
                                    ? Colors.black
                                    : Colors.grey.shade600,
                            fontWeight:
                                _pickupLocation != null
                                    ? FontWeight.w500
                                    : FontWeight.normal,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_pickupLocation != null)
                        GestureDetector(
                          onTap:
                              () => setState(() {
                                _pickupLocation = null;
                                _clearRouteData();
                              }),
                          child: Icon(
                            Icons.clear,
                            color: Colors.grey.shade600,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Destination location
              GestureDetector(
                onTap: () => _searchLocation(false),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.rectangle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _destinationLocation?.address ?? 'Chọn điểm đến',
                          style: TextStyle(
                            fontSize: 16,
                            color:
                                _destinationLocation != null
                                    ? Colors.black
                                    : Colors.grey.shade600,
                            fontWeight:
                                _destinationLocation != null
                                    ? FontWeight.w500
                                    : FontWeight.normal,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (_destinationLocation != null)
                        GestureDetector(
                          onTap:
                              () => setState(() {
                                _destinationLocation = null;
                                _clearRouteData();
                              }),
                          child: Icon(
                            Icons.clear,
                            color: Colors.grey.shade600,
                            size: 20,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),

        // Route information
        if (_distance != null &&
            _duration != null &&
            _fareEstimate != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade200),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Khoảng cách',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Text(
                          '${(_distance! / 1000).toStringAsFixed(1)} km',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          'Thời gian',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Text(
                          '${(_duration! / 60).toInt()} phút',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'Giá cước',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Text(
                          '${_fareEstimate!.toStringAsFixed(0)} VND',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],

        // Error display
        if (_isCalculatingRoute)
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange.shade200),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Text('Đang tính toán tuyến đường...'),
              ],
            ),
          ),

        const SizedBox(height: 16),

        // Book ride button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed:
                (_pickupLocation != null &&
                        _destinationLocation != null &&
                        _fareEstimate != null &&
                        !_isBookingRide &&
                        !_isCalculatingRoute)
                    ? _bookRide
                    : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 2,
            ),
            child:
                _isBookingRide
                    ? const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(width: 12),
                        Text(
                          'Đang đặt chuyến...',
                          style: TextStyle(fontSize: 16),
                        ),
                      ],
                    )
                    : Text(
                      _pickupLocation != null && _destinationLocation != null
                          ? 'Đặt chuyến'
                          : 'Vui lòng chọn điểm đón và điểm đến',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
          ),
        ),
      ],
    );
  }

  void _clearRouteData() {
    setState(() {
      _distance = null;
      _duration = null;
      _fareEstimate = null;
      _routePoints = null;
    });
  }

  Widget _buildRideStatusPanel() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _currentRide!.statusColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _currentRide!.statusColor.withOpacity(0.3)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info, color: _currentRide!.statusColor),
              const SizedBox(width: 8),
              const Text(
                'Trạng thái chuyến xe',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const Spacer(),
              // Debug info - show ride ID
              Text(
                'ID: ${_currentRide!.id.substring(_currentRide!.id.length - 6)}',
                style: TextStyle(
                  fontSize: 10,
                  color: Colors.grey.shade600,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Status with loading indicator for pending
          Row(
            children: [
              if (_currentRide!.status == 'pending') ...[
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _currentRide!.statusColor,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  _currentRide!.statusText,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: _currentRide!.statusColor,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),
          Text('Từ: ${_currentRide!.pickup.address}'),
          Text('Đến: ${_currentRide!.destination.address}'),
          Text(
            'Cước phí: ${_currentRide!.fareEstimate.toStringAsFixed(0)} VND',
          ),

          // Show driver info if available
          if (_currentRide!.driverInfo != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.green.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.person,
                        color: Colors.green.shade700,
                        size: 16,
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Thông tin tài xế',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text('Tên: ${_currentRide!.driverInfo!['name']}'),
                  Text('SĐT: ${_currentRide!.driverInfo!['phone']}'),
                  if (_currentRide!.driverInfo!['rating'] != null)
                    Text('Đánh giá: ${_currentRide!.driverInfo!['rating']} ⭐'),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // Action buttons
          Row(
            children: [
              // Refresh button
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _refreshRideStatus,
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Làm mới'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.blue,
                    side: BorderSide(color: Colors.blue.shade300),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Cancel button - only show if ride is pending or accepted
              if (_currentRide!.status == 'pending' ||
                  _currentRide!.status == 'accepted')
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _showCancelRideDialog,
                    icon: const Icon(Icons.cancel, size: 18),
                    label: const Text('Hủy chuyến'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
            ],
          ),

          // Connection status indicator
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color:
                  SocketService.isConnected
                      ? Colors.green.shade50
                      : Colors.red.shade50,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color:
                    SocketService.isConnected
                        ? Colors.green.shade200
                        : Colors.red.shade200,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  SocketService.isConnected ? Icons.wifi : Icons.wifi_off,
                  size: 14,
                  color: SocketService.isConnected ? Colors.green : Colors.red,
                ),
                const SizedBox(width: 6),
                Text(
                  SocketService.isConnected ? 'Kết nối ổn định' : 'Mất kết nối',
                  style: TextStyle(
                    fontSize: 12,
                    color:
                        SocketService.isConnected
                            ? Colors.green.shade700
                            : Colors.red.shade700,
                  ),
                ),
                if (!SocketService.isConnected) ...[
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      SocketService.reconnect();
                      _setupSocketListeners();
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      minimumSize: Size.zero,
                    ),
                    child: const Text(
                      'Kết nối lại',
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Add refresh functionality
  Future<void> _refreshRideStatus() async {
    if (_currentRide == null) return;

    try {
      final token = AuthService.token;
      if (token == null) {
        throw Exception('Token không hợp lệ');
      }

      // Show loading indicator
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 12),
              Text('Đang làm mới...'),
            ],
          ),
          duration: Duration(seconds: 1),
        ),
      );

      // Get updated ride info from server
      final response = await ApiService.get(
        '/rides/${_currentRide!.id}',
        token,
      );

      if (response['success'] == true && response['data'] != null) {
        final updatedRideData = response['data'];

        // Update current ride with fresh data from server
        setState(() {
          _currentRide = Ride.fromJson({
            'id': updatedRideData['_id'] ?? _currentRide!.id,
            'pickup': _currentRide!.pickup.toJson(),
            'destination': _currentRide!.destination.toJson(),
            'customerId':
                updatedRideData['customerId'] ?? _currentRide!.customerId,
            'driverId': updatedRideData['driverId'],
            'status': updatedRideData['status'] ?? _currentRide!.status,
            'fareEstimate':
                updatedRideData['fareEstimate'] ?? _currentRide!.fareEstimate,
            'distance': _currentRide!.distance,
            'duration': _currentRide!.duration,
            'createdAt':
                updatedRideData['createdAt'] ?? _currentRide!.createdAt,
            'rideType': updatedRideData['rideType'] ?? _currentRide!.rideType,
            'paymentMethod':
                updatedRideData['paymentMethod'] ?? _currentRide!.paymentMethod,
          });

          // Update driver info if available
          if (updatedRideData['driverId'] != null) {
            _currentRide = _currentRide!.copyWith(
              driverInfo: updatedRideData['driverId'], // populated driver data
            );
          }
        });

        print('🔄 Ride status refreshed: ${_currentRide!.status}');

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Đã cập nhật: ${_currentRide!.statusText}'),
            backgroundColor: Colors.green,
          ),
        );

        // Handle status changes
        if (_currentRide!.status == 'completed') {
          _showRideCompletedDialog({
            'fareEstimate': _currentRide!.fareEstimate,
          });
        } else if (_currentRide!.status == 'cancelled') {
          setState(() {
            _currentRide = null;
          });
          _clearRideData();
        }
      } else {
        throw Exception('Không thể lấy thông tin chuyến xe');
      }
    } catch (e) {
      print('Error refreshing ride status: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Lỗi làm mới: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Add cancel ride functionality
  void _showCancelRideDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.warning, color: Colors.red),
                SizedBox(width: 8),
                Text('Hủy chuyến xe'),
              ],
            ),
            content: const Text(
              'Bạn có chắc chắn muốn hủy chuyến xe này không?\n\n'
              'Lưu ý: Nếu tài xế đã chấp nhận, việc hủy có thể ảnh hưởng đến đánh giá của bạn.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Không'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _cancelRide();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Hủy chuyến'),
              ),
            ],
          ),
    );
  }

  Future<void> _cancelRide() async {
    if (_currentRide == null) return;

    try {
      final token = AuthService.token;
      if (token == null) {
        throw Exception('Token không hợp lệ');
      }

      // Show loading
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              ),
              SizedBox(width: 12),
              Text('Đang hủy chuyến...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // Cancel ride via API
      final response = await ApiService.patch(
        '/rides/cancel/${_currentRide!.id}',
        {'reason': 'Khách hàng hủy chuyến'},
        token,
      );

      if (response['success'] == true) {
        setState(() {
          _currentRide = null;
        });
        _clearRideData();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Đã hủy chuyến xe thành công'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        throw Exception(response['message'] ?? 'Không thể hủy chuyến xe');
      }
    } catch (e) {
      print('Error cancelling ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Lỗi hủy chuyến: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Đăng xuất'),
            content: const Text('Bạn có chắc chắn muốn đăng xuất?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Hủy'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Đăng xuất'),
              ),
            ],
          ),
    );

    if (shouldLogout == true) {
      await AuthService.logout();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }

  Future<void> _loadActiveRide() async {
    try {
      final token = AuthService.token;
      if (token == null) {
        print('❌ Customer: No token available for loading active ride');
        return;
      }

      print('🔍 Customer: Loading active ride on startup...');

      // Try to get customer's active rides with multiple API calls for better reliability
      List<Ride> activeRides = [];

      try {
        // First try: get pending rides
        final pendingResponse = await ApiService.get(
          '/rides/myrides?status=pending&limit=5',
          token,
        );

        if (pendingResponse['success'] == true &&
            pendingResponse['data'] != null) {
          final pendingData = pendingResponse['data'] as List;
          activeRides.addAll(
            pendingData.map((rideJson) => Ride.fromJson(rideJson)).toList(),
          );
        }

        // Second try: get accepted rides
        final acceptedResponse = await ApiService.get(
          '/rides/myrides?status=accepted&limit=5',
          token,
        );

        if (acceptedResponse['success'] == true &&
            acceptedResponse['data'] != null) {
          final acceptedData = acceptedResponse['data'] as List;
          activeRides.addAll(
            acceptedData.map((rideJson) => Ride.fromJson(rideJson)).toList(),
          );
        }

        // Third try: get in-progress rides
        final inProgressResponse = await ApiService.get(
          '/rides/myrides?status=in-progress&limit=5',
          token,
        );

        if (inProgressResponse['success'] == true &&
            inProgressResponse['data'] != null) {
          final inProgressData = inProgressResponse['data'] as List;
          activeRides.addAll(
            inProgressData.map((rideJson) => Ride.fromJson(rideJson)).toList(),
          );
        }

        print('📊 Customer: Found ${activeRides.length} active rides');

        if (activeRides.isNotEmpty) {
          // Sort by creation date and take the most recent one
          activeRides.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          final mostRecentRide = activeRides.first;

          setState(() {
            _currentRide = mostRecentRide;
          });

          print(
            '✅ Customer: Restored active ride: ${_currentRide!.id} - Status: ${_currentRide!.status}',
          );

          // Show notification about restored ride
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '🚗 Đã khôi phục chuyến xe: ${_currentRide!.statusText}',
                ),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 4),
                action: SnackBarAction(
                  label: 'Xem',
                  textColor: Colors.white,
                  onPressed: () {
                    // The ride status panel will show automatically
                  },
                ),
              ),
            );
          }
        } else {
          print('ℹ️ Customer: No active ride found');
        }
      } catch (apiError) {
        print('❌ Customer: API Error loading active rides: $apiError');
        // Fallback: try the combined query
        try {
          final response = await ApiService.get(
            '/rides/myrides?limit=10',
            token,
          );

          if (response['success'] == true && response['data'] != null) {
            final ridesData = response['data'] as List;
            final allRides =
                ridesData.map((rideJson) => Ride.fromJson(rideJson)).toList();

            // Filter active rides manually
            final activeRidesFiltered =
                allRides
                    .where(
                      (ride) =>
                          ride.status == 'pending' ||
                          ride.status == 'accepted' ||
                          ride.status == 'in-progress',
                    )
                    .toList();

            if (activeRidesFiltered.isNotEmpty) {
              setState(() {
                _currentRide = activeRidesFiltered.first;
              });

              print(
                '✅ Customer: Fallback: Restored active ride: ${_currentRide!.id}',
              );

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '🚗 Đã khôi phục chuyến xe: ${_currentRide!.statusText}',
                    ),
                    backgroundColor: Colors.orange,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
            }
          }
        } catch (fallbackError) {
          print('❌ Customer: Fallback API Error: $fallbackError');
        }
      }
    } catch (e) {
      print('❌ Customer: Error loading active ride: $e');
      // Don't show error to user on startup, just log it
    }
  }
}

class _LocationButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? address;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onSearchTap;

  const _LocationButton({
    required this.icon,
    required this.label,
    this.address,
    required this.color,
    required this.isSelected,
    required this.onTap,
    this.onSearchTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: isSelected ? color.withOpacity(0.1) : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          // Main location info
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(icon, color: color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                        if (address != null)
                          Text(
                            address!,
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 2,
                          )
                        else
                          Text(
                            'Chưa chọn $label',
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Action buttons
          Container(
            decoration: BoxDecoration(
              color: color.withOpacity(0.05),
              borderRadius: const BorderRadius.vertical(
                bottom: Radius.circular(8),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: onSearchTap,
                    icon: Icon(Icons.search, size: 16, color: color),
                    label: Text(
                      'Tìm kiếm',
                      style: TextStyle(fontSize: 12, color: color),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                    ),
                  ),
                ),
                Container(width: 1, height: 20, color: color.withOpacity(0.2)),
                Expanded(
                  child: TextButton.icon(
                    onPressed: onTap,
                    icon: Icon(
                      isSelected ? Icons.close : Icons.map,
                      size: 16,
                      color: color,
                    ),
                    label: Text(
                      isSelected ? 'Hủy' : 'Chọn trên map',
                      style: TextStyle(fontSize: 12, color: color),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
