import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../services/socket_manager.dart';
import '../../widgets/map4d_widget.dart';
import '../../widgets/location_search_dialog.dart';
import '../../plugins/map4d_controller.dart';
import '../../plugins/map4d_plugin.dart';
import '../../models/ride.dart';
import '../auth/login_screen.dart';
import 'customer_menu_drawer.dart';
import 'dart:async';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  Map4DController? _mapController;
  bool _isMapReady = false;

  // Ride booking states
  RideLocation? _pickupLocation;
  RideLocation? _destinationLocation;
  Ride? _currentRide;
  String _selectedVehicleType = 'car';

  // Route calculation states
  double? _distance;
  int? _duration;
  double? _fareEstimate;
  List<Map<String, double>>? _routePoints;
  Map<String, dynamic>? _fareComparison;

  // UI states
  bool _isSelectingPickup = false;
  bool _isSelectingDestination = false;
  bool _isCalculatingRoute = false;
  bool _isBookingRide = false;

  // Socket manager subscription
  StreamSubscription<RideStatusUpdate>? _rideStatusSubscription;
  StreamSubscription<bool>? _connectionStatusSubscription;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  @override
  void dispose() {
    _rideStatusSubscription?.cancel();
    _connectionStatusSubscription?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  /// Initialize app with socket manager and load existing ride
  Future<void> _initializeApp() async {
    await _initializeLocation();
    await _setupSocketManager();
    await _loadActiveRide();
  }

  /// Setup SocketManager for real-time updates like Grab
  Future<void> _setupSocketManager() async {
    try {
      // Initialize socket manager
      await SocketManager.instance.initialize();

      // Listen to real-time ride status updates
      _rideStatusSubscription = SocketManager.instance.rideStatusStream.listen(
        _handleRideStatusUpdate,
        onError: (error) {
          print('❌ [Customer] Ride status stream error: $error');
        },
      );

      // Listen to connection status
      _connectionStatusSubscription = SocketManager
          .instance
          .connectionStatusStream
          .listen(_handleConnectionStatusChange);

      print('✅ [Customer] SocketManager setup completed');
    } catch (e) {
      print('❌ [Customer] SocketManager setup failed: $e');
    }
  }

  /// Handle real-time ride status updates (CRITICAL for Grab-like experience)
  void _handleRideStatusUpdate(RideStatusUpdate update) {
    if (!mounted) return;

    print('🔥 [Customer] Real-time update: ${update.type} - ${update.message}');

    try {
      switch (update.type) {
        case RideStatusUpdateType.accepted:
          _handleRideAccepted(update);
          break;
        case RideStatusUpdateType.started:
          _handleRideStarted(update);
          break;
        case RideStatusUpdateType.completed:
          _handleRideCompleted(update);
          break;
        case RideStatusUpdateType.cancelled:
          _handleRideCancelled(update);
          break;
        case RideStatusUpdateType.driverLocationUpdate:
          _handleDriverLocationUpdate(update);
          break;
        case RideStatusUpdateType.error:
          _handleUpdateError(update);
          break;
        default:
          _handleGenericStatusChange(update);
      }
    } catch (e) {
      print('❌ [Customer] Error handling ride status update: $e');
    }
  }

  /// Handle ride accepted - Update UI INSTANTLY like Grab
  void _handleRideAccepted(RideStatusUpdate update) {
    setState(() {
      _currentRide = update.ride;
    });

    // Show instant notification
    _showStatusUpdateNotification(
      '🚗 Tài xế đã chấp nhận!',
      update.message,
      Colors.green,
    );

    // Update map with driver info
    if (update.driverInfo != null) {
      _showDriverOnMap(update.driverInfo!).catchError((e) {
        print('Warning: Failed to show driver on map: $e');
      });
    }

    print('✅ [Customer] Ride accepted - UI updated INSTANTLY');
  }

  /// Handle ride started
  void _handleRideStarted(RideStatusUpdate update) {
    setState(() {
      _currentRide = update.ride;
    });

    _showStatusUpdateNotification(
      '🚀 Chuyến xe bắt đầu!',
      update.message,
      Colors.orange,
    );

    // Show route on map
    _showRouteOnMap().catchError((e) {
      print('Warning: Failed to show route on map: $e');
    });
  }

  /// Handle ride completed
  void _handleRideCompleted(RideStatusUpdate update) {
    setState(() {
      _currentRide = update.ride;
    });

    // Show completion dialog
    _showRideCompletedDialog(update.fareData ?? {});
  }

  /// Handle ride cancelled
  void _handleRideCancelled(RideStatusUpdate update) {
    setState(() {
      _currentRide = null;
    });
    _clearRideData();

    _showStatusUpdateNotification(
      '❌ Chuyến xe bị hủy',
      update.message,
      Colors.red,
    );
  }

  /// Handle driver location updates
  void _handleDriverLocationUpdate(RideStatusUpdate update) {
    if (update.driverLocation != null) {
      _updateDriverLocationOnMap(update.driverLocation!).catchError((e) {
        print('Warning: Failed to update driver location: $e');
      });
    }
  }

  /// Handle update errors
  void _handleUpdateError(RideStatusUpdate update) {
    _showStatusUpdateNotification(
      '⚠️ Lỗi cập nhật',
      update.message,
      Colors.orange,
    );
  }

  /// Handle generic status changes
  void _handleGenericStatusChange(RideStatusUpdate update) {
    setState(() {
      _currentRide = update.ride;
    });

    _showStatusUpdateNotification(
      'Cập nhật chuyến xe',
      update.message,
      Colors.blue,
    );
  }

  /// Handle connection status changes
  void _handleConnectionStatusChange(bool isConnected) {
    if (!mounted) return;

    if (isConnected) {
      print('✅ [Customer] Socket connected - real-time updates active');
    } else {
      print('💔 [Customer] Socket disconnected - attempting reconnection');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.wifi_off, color: Colors.white),
              SizedBox(width: 8),
              Text('Mất kết nối - đang kết nối lại...'),
            ],
          ),
          backgroundColor: Colors.orange,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _initializeLocation() async {
    if (!mounted) return;

    try {
      // Lấy vị trí thực tế của user với timeout
      final locationData = await AuthService.getCurrentUserLocation().timeout(
        Duration(seconds: 10),
      );

      if (!mounted) return; // Check mounted again after async call

      if (locationData != null) {
        // Hiển thị thông báo nếu đang sử dụng vị trí mặc định
        if (locationData['isDefault'] == true) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Không thể lấy vị trí hiện tại, sử dụng vị trí mặc định',
                ),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 3),
              ),
            );
          }
        } else {
          // Cập nhật vị trí lên server (tùy chọn) - không await để tránh block
          AuthService.updateUserLocation(
            locationData['lat'],
            locationData['lng'],
          ).catchError((e) {
            print('Warning: Failed to update user location: $e');
          });
        }

        // Lấy địa chỉ từ tọa độ với timeout và error handling
        String address = 'Vị trí hiện tại';
        try {
          address = await Map4DPlugin.instance
              .getAddressFromCoordinates(
                locationData['lat'],
                locationData['lng'],
              )
              .timeout(Duration(seconds: 8));
        } catch (e) {
          print('Warning: Failed to get address from coordinates: $e');
          // Sử dụng địa chỉ mặc định
        }

        if (mounted) {
          setState(() {
            _pickupLocation = RideLocation(
              address: address,
              latitude: locationData['lat'],
              longitude: locationData['lng'],
            );
          });

          // Move camera to current location when map is ready
          if (_isMapReady) {
            _updateMapLocation().catchError((e) {
              print('Warning: Failed to update map location: $e');
            });
          }
        }
      }
    } catch (e) {
      print('Error initializing location: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Lỗi lấy vị trí: ${e.toString().length > 50 ? '${e.toString().substring(0, 50)}...' : e.toString()}',
            ),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _updateDriverLocationOnMap(Map<String, dynamic> location) async {
    if (_mapController == null || !_isMapReady || !mounted) return;

    try {
      final lat =
          location['lat']?.toDouble() ?? location['latitude']?.toDouble();
      final lng =
          location['lng']?.toDouble() ?? location['longitude']?.toDouble();

      if (lat != null && lng != null && _currentRide?.driverId != null) {
        await _mapController!
            .showDriverMarker(
              driverId: _currentRide!.driverId!,
              lat: lat,
              lng: lng,
              driverName: _currentRide!.driverInfo?['name'] ?? 'Tài xế',
            )
            .timeout(Duration(seconds: 5));
        print('📍 Updated driver location on map: $lat, $lng');
      }
    } catch (e) {
      print('❌ Error updating driver location on map: $e');
    }
  }

  Future<void> _updateMapLocation() async {
    if (_mapController == null || !_isMapReady || !mounted) return;

    try {
      if (_pickupLocation != null) {
        await _mapController!
            .moveCamera(
              lat: _pickupLocation!.latitude,
              lng: _pickupLocation!.longitude,
              zoom: 15.0,
              animate: true,
            )
            .timeout(Duration(seconds: 8));
      }

      await _updateMarkers().timeout(Duration(seconds: 5));
    } catch (e) {
      print('Error updating map location: $e');
    }
  }

  Future<void> _updateMarkers() async {
    if (_mapController == null || !_isMapReady || !mounted) return;

    try {
      await _mapController!.clearMarkers().timeout(Duration(seconds: 3));

      // Add pickup marker
      if (_pickupLocation != null) {
        await _mapController!
            .addMarker(
              markerId: 'pickup',
              lat: _pickupLocation!.latitude,
              lng: _pickupLocation!.longitude,
              title: 'Điểm đón',
              snippet: _pickupLocation!.address,
            )
            .timeout(Duration(seconds: 3));
      }

      // Add destination marker
      if (_destinationLocation != null) {
        await _mapController!
            .addMarker(
              markerId: 'destination',
              lat: _destinationLocation!.latitude,
              lng: _destinationLocation!.longitude,
              title: 'Điểm đến',
              snippet: _destinationLocation!.address,
            )
            .timeout(Duration(seconds: 3));
      }
    } catch (e) {
      print('Error updating markers: $e');
    }
  }

  Future<void> _onMapTap(double lat, double lng) async {
    if (!mounted) return;

    try {
      if (_isSelectingPickup) {
        final address = await Map4DPlugin.instance
            .getAddressFromCoordinates(lat, lng)
            .timeout(Duration(seconds: 8));

        if (mounted) {
          setState(() {
            _pickupLocation = RideLocation(
              address: address,
              latitude: lat,
              longitude: lng,
            );
            _isSelectingPickup = false;
          });

          await _updateMarkers().catchError((e) {
            print('Warning: Failed to update markers: $e');
          });

          if (_destinationLocation != null) {
            _calculateRoute().catchError((e) {
              print('Warning: Failed to calculate route: $e');
            });
          }
        }
      } else if (_isSelectingDestination) {
        final address = await Map4DPlugin.instance
            .getAddressFromCoordinates(lat, lng)
            .timeout(Duration(seconds: 8));

        if (mounted) {
          setState(() {
            _destinationLocation = RideLocation(
              address: address,
              latitude: lat,
              longitude: lng,
            );
            _isSelectingDestination = false;
          });

          await _updateMarkers().catchError((e) {
            print('Warning: Failed to update markers: $e');
          });

          if (_pickupLocation != null) {
            _calculateRoute().catchError((e) {
              print('Warning: Failed to calculate route: $e');
            });
          }
        }
      }
    } catch (e) {
      print('Error in onMapTap: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Lỗi lấy địa chỉ: ${e.toString().length > 30 ? '${e.toString().substring(0, 30)}...' : e.toString()}',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }
    }
  }

  Future<void> _calculateRoute() async {
    if (_pickupLocation == null || _destinationLocation == null || !mounted) {
      return;
    }

    setState(() {
      _isCalculatingRoute = true;
    });

    try {
      final routeData = await Map4DPlugin.instance
          .calculateRoute(
            startLat: _pickupLocation!.latitude,
            startLng: _pickupLocation!.longitude,
            endLat: _destinationLocation!.latitude,
            endLng: _destinationLocation!.longitude,
            mode: 'driving',
          )
          .timeout(Duration(seconds: 15));

      if (!mounted) return; // Check mounted after async call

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

        if (mounted) {
          setState(() {
            _distance = distance;
            _duration = duration;
            _fareEstimate = fare;
            _routePoints = points;
          });

          // Show route on map only if map controller is available
          if (_mapController != null && points.isNotEmpty) {
            try {
              await _mapController!
                  .showRoutePolyline(
                    routeId: 'route',
                    points: points,
                    color: '#0066CC',
                    width: 6.0,
                  )
                  .timeout(Duration(seconds: 5));
              await _mapController!
                  .focusOnPoints(points)
                  .timeout(Duration(seconds: 5));
            } catch (e) {
              print('Error showing route on map: $e');
              // Continue without showing route on map
            }
          }
        }
      } else {
        throw Exception('Route calculation failed: Invalid response');
      }
    } catch (e) {
      print('Error calculating route: $e');

      if (!mounted) return;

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

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Sử dụng tính toán đơn giản do lỗi API'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 3),
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCalculatingRoute = false;
        });
      }
    }
  }

  Future<void> _calculateRouteWithVehicleType() async {
    if (_pickupLocation == null || _destinationLocation == null || !mounted) {
      return;
    }

    setState(() {
      _isCalculatingRoute = true;
    });

    try {
      // Tính route cơ bản
      await _calculateRoute();

      // Sau khi có distance và duration, tính giá cho cả bike và car
      if (_distance != null && _duration != null && mounted) {
        await _estimateFareComparison();
      }
    } catch (e) {
      print('Error calculating route with vehicle type: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isCalculatingRoute = false;
        });
      }
    }
  }

  Future<void> _estimateFareComparison() async {
    if (_distance == null || _duration == null || !mounted) return;

    try {
      // Sử dụng API estimate-fare để lấy giá chính xác cho cả bike và car
      final estimateData = {
        'vehicleType': _selectedVehicleType,
        'distance': _distance! / 1000, // Convert to km
        'estimatedDuration': (_duration! / 60).round(), // Convert to minutes
        'options': {},
      };

      final response = await ApiService.estimateFare(
        estimateData,
      ).timeout(Duration(seconds: 10));

      if (!mounted) return; // Check mounted after async call

      if (response['success'] == true && response['data'] != null) {
        final data = response['data'];
        final selectedVehicle = data['selectedVehicle'];
        final comparison = data['comparison'];
        final suggestions = data['suggestions'];

        setState(() {
          _fareEstimate = selectedVehicle['fareEstimate']?.toDouble();
          _fareComparison = {
            'bike': comparison['bike'],
            'car': comparison['car'],
            'savings':
                comparison['difference'] > 0 ? comparison['difference'] : 0,
            'cheapest': suggestions['cheapest'],
          };
        });

        print(
          '💰 Fare comparison updated: bike=${comparison['bike']['fareEstimate']}, car=${comparison['car']['fareEstimate']}',
        );
      }
    } catch (e) {
      print('Error estimating fare comparison: $e');
      if (!mounted) return;

      // Fallback to simple calculation if API fails
      final baseFare = _selectedVehicleType == 'bike' ? 15000 : 25000;
      final perKmRate = _selectedVehicleType == 'bike' ? 5000 : 8000;
      final estimatedFare = baseFare + ((_distance! / 1000) * perKmRate);

      setState(() {
        _fareEstimate = estimatedFare;
        _fareComparison = {
          'bike': {'fareEstimate': 15000 + ((_distance! / 1000) * 5000)},
          'car': {'fareEstimate': 25000 + ((_distance! / 1000) * 8000)},
          'savings': _selectedVehicleType == 'bike' ? 10000 : 0,
          'cheapest': 'bike',
        };
      });
    }
  }

  Future<void> _bookRide() async {
    if (_pickupLocation == null ||
        _destinationLocation == null ||
        _fareEstimate == null ||
        !mounted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng chọn điểm đón và điểm đến')),
        );
      }
      return;
    }

    setState(() {
      _isBookingRide = true;
    });

    try {
      final distance = _distance ?? 1500.0;
      final duration = _duration ?? 120;

      final rideData = {
        'pickup': {
          'address': _pickupLocation!.address,
          'coordinates': [
            _pickupLocation!.longitude,
            _pickupLocation!.latitude,
          ],
        },
        'destination': {
          'address': _destinationLocation!.address,
          'coordinates': [
            _destinationLocation!.longitude,
            _destinationLocation!.latitude,
          ],
        },
        'vehicleType': _selectedVehicleType,
        'distance': (distance / 1000),
        'estimatedDuration': (duration / 60).round(),
        'paymentMethod': 'cash',
        'options': {},
      };

      final token = AuthService.token;
      if (token == null || token.isEmpty) {
        throw Exception('Token không hợp lệ. Vui lòng đăng nhập lại.');
      }

      final response = await ApiService.createRide(
        token,
        rideData,
      ).timeout(Duration(seconds: 15));

      if (!mounted) return;

      if (response['success'] == true && response['data'] != null) {
        final rideJson = response['data'];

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
          'driverId': rideJson['driverId'],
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

        // Register ride with SocketManager for real-time updates
        SocketManager.instance.setCurrentRide(ride);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                '✅ Đã tạo chuyến xe thành công! Đang tìm tài xế...',
              ),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 3),
            ),
          );
        }

        print('🔍 Ride created, waiting for real-time driver acceptance...');
      } else {
        throw Exception(response['message'] ?? 'Phản hồi API không hợp lệ');
      }
    } catch (e) {
      print('Error booking ride: $e');

      if (!mounted) return;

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
        errorMessage =
            'Lỗi: ${e.toString().length > 50 ? '${e.toString().substring(0, 50)}...' : e.toString()}';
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
    if (_mapController == null || !_isMapReady || !mounted) return;

    try {
      final lat = driverInfo['location']?['latitude'] ?? driverInfo['lat'];
      final lng = driverInfo['location']?['longitude'] ?? driverInfo['lng'];

      if (lat != null && lng != null) {
        await _mapController!
            .showDriverMarker(
              driverId: driverInfo['_id'] ?? 'driver',
              lat: lat.toDouble(),
              lng: lng.toDouble(),
              driverName: driverInfo['name'],
            )
            .timeout(Duration(seconds: 5));
      }
    } catch (e) {
      print('Error showing driver on map: $e');
    }
  }

  Future<void> _showRouteOnMap() async {
    if (_routePoints != null &&
        _routePoints!.isNotEmpty &&
        _mapController != null &&
        mounted) {
      try {
        await _mapController!
            .showRoutePolyline(
              routeId: 'active_route',
              points: _routePoints!,
              color: '#00AA00',
              width: 8.0,
            )
            .timeout(Duration(seconds: 5));
      } catch (e) {
        print('Error showing route on map: $e');
      }
    }
  }

  Future<void> _loadActiveRide() async {
    if (!mounted) return;

    print('🔄 [Customer] Loading active ride on startup...');

    try {
      final response = await ApiService.getCustomerActiveRide().timeout(
        Duration(seconds: 10),
      );

      if (!mounted) return;

      if (response['success'] == true && response['data'] != null) {
        final rideData = response['data'];

        // Validate and convert ride data
        if (rideData['_id'] != null &&
            rideData['pickup'] != null &&
            rideData['destination'] != null) {
          final pickupCoords = rideData['pickup']['coordinates'];
          final destCoords = rideData['destination']['coordinates'];

          if (pickupCoords?.length == 2 && destCoords?.length == 2) {
            final ride = Ride.fromJson({
              'id': rideData['_id'],
              'pickup': {
                'address':
                    rideData['pickup']['address'] ?? 'Unknown pickup address',
                'latitude': pickupCoords[1]?.toDouble() ?? 0.0,
                'longitude': pickupCoords[0]?.toDouble() ?? 0.0,
              },
              'destination': {
                'address':
                    rideData['destination']['address'] ??
                    'Unknown destination address',
                'latitude': destCoords[1]?.toDouble() ?? 0.0,
                'longitude': destCoords[0]?.toDouble() ?? 0.0,
              },
              'customerId':
                  rideData['customerId'] is String
                      ? rideData['customerId']
                      : rideData['customerId']?['_id'] ?? 'unknown',
              'driverId':
                  rideData['driverId'] is String
                      ? rideData['driverId']
                      : rideData['driverId']?['_id'],
              'status': rideData['status'] ?? 'pending',
              'fareEstimate': (rideData['fareEstimate'] ?? 0).toDouble(),
              'distance': (rideData['distance'] ?? 1.0).toDouble() * 1000,
              'duration': (rideData['duration']?['estimated'] ?? 5) * 60,
              'createdAt':
                  rideData['createdAt'] ?? DateTime.now().toIso8601String(),
              'rideType': rideData['vehicleType'] ?? 'car',
              'paymentMethod': rideData['paymentMethod'] ?? 'cash',
            });

            if (mounted) {
              setState(() {
                _currentRide = ride;
                _pickupLocation = ride.pickup;
                _destinationLocation = ride.destination;
                _fareEstimate = ride.fareEstimate;
                _selectedVehicleType = ride.rideType;
              });

              // Register with SocketManager for real-time updates
              SocketManager.instance.setCurrentRide(ride);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('✅ Đã khôi phục chuyến xe: ${ride.statusText}'),
                  backgroundColor: Colors.blue,
                  duration: const Duration(seconds: 3),
                ),
              );

              print(
                '✅ [Customer] Successfully restored active ride with real-time updates',
              );

              // Update map
              Future.delayed(const Duration(milliseconds: 500), () {
                if (mounted && _mapController != null && _isMapReady) {
                  _updateMarkers().catchError((e) {
                    print(
                      'Warning: Failed to update markers after restore: $e',
                    );
                  });
                  _updateMapLocation().catchError((e) {
                    print(
                      'Warning: Failed to update map location after restore: $e',
                    );
                  });
                }
              });

              // Restore driver info if available
              if (rideData['driverId'] != null && rideData['driverId'] is Map) {
                setState(() {
                  _currentRide = _currentRide!.copyWith(
                    driverInfo: rideData['driverId'],
                  );
                });
                print('✅ [Customer] Driver info restored');
              }
            }
          }
        }
      }
    } catch (e) {
      print('❌ [Customer] Error loading active ride: $e');

      if (!mounted) return;

      if (e.toString().contains('401') || e.toString().contains('403')) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              '⚠️ Phiên đăng nhập hết hạn, vui lòng đăng nhập lại',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 4),
          ),
        );
      }
    }
  }

  void _showCancelRideDialog() {
    if (!mounted) return;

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
    if (_currentRide == null || !mounted) return;

    try {
      // Show loading state
      if (mounted) {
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
                Text('Đang hủy chuyến xe...'),
              ],
            ),
            backgroundColor: Colors.orange,
            duration: Duration(
              seconds: 30,
            ), // Long duration as we'll replace it
          ),
        );
      }

      // Call API to cancel ride
      final response = await ApiService.cancelRide(
        _currentRide!.id,
      ).timeout(Duration(seconds: 15));

      if (!mounted) return; // Check mounted after async call

      // Clear the loading snackbar
      ScaffoldMessenger.of(context).clearSnackBars();

      if (response['success'] == true) {
        // Clear ride data from UI
        setState(() {
          _currentRide = null;
        });
        _clearRideData();

        // Show success message
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('✅ Đã hủy chuyến xe thành công'),
              ],
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );

        print('✅ Ride cancelled successfully');
      } else {
        throw Exception(response['message'] ?? 'Không thể hủy chuyến xe');
      }
    } catch (e) {
      print('❌ Error cancelling ride: $e');

      if (!mounted) return;

      // Clear loading snackbar
      ScaffoldMessenger.of(context).clearSnackBars();

      // Show error message
      String errorMessage = 'Lỗi hủy chuyến xe';

      if (e.toString().contains('Connection') ||
          e.toString().contains('network')) {
        errorMessage = 'Lỗi kết nối mạng. Vui lòng kiểm tra internet.';
      } else if (e.toString().contains('401') || e.toString().contains('403')) {
        errorMessage = 'Phiên đăng nhập hết hạn. Vui lòng đăng nhập lại.';
      } else if (e.toString().contains('404')) {
        errorMessage = 'Không tìm thấy chuyến xe này.';
      } else if (e.toString().contains('400')) {
        errorMessage = 'Chuyến xe không thể hủy ở trạng thái hiện tại.';
      } else if (e.toString().contains('TimeoutException')) {
        errorMessage = 'Kết nối quá chậm. Vui lòng thử lại.';
      } else {
        errorMessage =
            'Lỗi: ${e.toString().length > 50 ? '${e.toString().substring(0, 50)}...' : e.toString()}';
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error, color: Colors.white),
              const SizedBox(width: 8),
              Expanded(child: Text('❌ $errorMessage')),
            ],
          ),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: 'Thử lại',
            textColor: Colors.white,
            onPressed: () => _showCancelRideDialog(),
          ),
        ),
      );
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
    final dLng = (lng1 - lng2) * (3.14159265359 / 180);
    final a = 0.5 - 0.5 * (dLat * dLat + dLng * dLng);
    return earthRadius * 2 * (a > 0 ? (a < 1 ? a.abs() : 1) : 0);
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

  void _showRideCompletedDialog(Map<String, dynamic> data) {
    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => _buildRatingDialog(data),
    );
  }

  Widget _buildRatingDialog(Map<String, dynamic> data) {
    int selectedRating = 5; // Default 5 sao
    final commentController = TextEditingController();
    bool isSubmittingRating = false;

    return StatefulBuilder(
      builder: (context, setState) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle, color: Colors.green, size: 48),
              ),
              const SizedBox(height: 16),
              const Text(
                'Chuyến xe hoàn thành!',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thông tin chuyến xe
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Thông tin chuyến xe:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (data['fareEstimate'] != null)
                        Text('💰 Cước phí: ${data['fareEstimate']} VND'),
                      if (_distance != null)
                        Text(
                          '📏 Khoảng cách: ${(_distance! / 1000).toStringAsFixed(1)} km',
                        ),
                      if (_duration != null)
                        Text('⏱️ Thời gian: ${(_duration! / 60).toInt()} phút'),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Driver info (nếu có)
                if (_currentRide?.driverInfo != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: Colors.blue,
                          child: Icon(Icons.person, color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tài xế: ${_currentRide!.driverInfo!['name']}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text('📞 ${_currentRide!.driverInfo!['phone']}'),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Rating section
                  const Text(
                    'Đánh giá tài xế:',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  // Star rating
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedRating = index + 1;
                          });
                        },
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.star,
                            size: 40,
                            color:
                                index < selectedRating
                                    ? Colors.amber
                                    : Colors.grey.shade300,
                          ),
                        ),
                      );
                    }),
                  ),

                  const SizedBox(height: 8),

                  // Rating text
                  Center(
                    child: Text(
                      _getRatingText(selectedRating),
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Comment section
                  const Text(
                    'Nhận xét (tùy chọn):',
                    style: TextStyle(fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: commentController,
                    decoration: InputDecoration(
                      hintText: 'Chia sẻ trải nghiệm của bạn...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      contentPadding: const EdgeInsets.all(12),
                    ),
                    maxLines: 3,
                    maxLength: 200,
                  ),
                ],

                const SizedBox(height: 8),
                const Text(
                  'Cảm ơn bạn đã sử dụng dịch vụ! 🚗✨',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            // Bỏ qua đánh giá
            TextButton(
              onPressed:
                  isSubmittingRating
                      ? null
                      : () {
                        Navigator.pop(context);
                        _clearRideData();
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Bạn có thể đánh giá sau trong lịch sử chuyến xe',
                              ),
                              backgroundColor: Colors.blue,
                            ),
                          );
                        }
                      },
              child: Text(
                'Bỏ qua',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),

            // Gửi đánh giá (nếu có driver)
            if (_currentRide?.driverInfo != null)
              ElevatedButton(
                onPressed:
                    isSubmittingRating
                        ? null
                        : () async {
                          setState(() {
                            isSubmittingRating = true;
                          });

                          try {
                            print('🔄 [Rating] Starting rating submission...');
                            print('🔄 [Rating] RideId: ${_currentRide!.id}');
                            print(
                              '🔄 [Rating] ToUserId: ${_currentRide!.driverInfo!['_id'] ?? _currentRide!.driverInfo!['id']}',
                            );
                            print('🔄 [Rating] Rating: $selectedRating');
                            print(
                              '🔄 [Rating] Comment: ${commentController.text.trim()}',
                            );

                            final response = await ApiService.submitRating(
                              rideId: _currentRide!.id,
                              toUserId:
                                  _currentRide!.driverInfo!['_id'] ??
                                  _currentRide!.driverInfo!['id'],
                              rating: selectedRating,
                              comment:
                                  commentController.text.trim().isNotEmpty
                                      ? commentController.text.trim()
                                      : null,
                            ).timeout(Duration(seconds: 15));

                            print('✅ [Rating] API Response: $response');

                            // Check for successful response
                            if (response['success'] == true) {
                              print('✅ [Rating] Rating submitted successfully');

                              if (mounted) {
                                Navigator.pop(context);
                                _clearRideData();

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Row(
                                      children: [
                                        const Icon(
                                          Icons.check_circle,
                                          color: Colors.white,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            'Cảm ơn bạn đã đánh giá $selectedRating ⭐!',
                                          ),
                                        ),
                                      ],
                                    ),
                                    backgroundColor: Colors.green,
                                    duration: const Duration(seconds: 3),
                                  ),
                                );
                              }
                            } else {
                              throw Exception(
                                'Server response: ${response['message'] ?? 'Unknown error'}',
                              );
                            }
                          } catch (e) {
                            print('❌ [Rating] Error: $e');

                            if (mounted) {
                              setState(() {
                                isSubmittingRating = false;
                              });

                              String errorMessage = 'Lỗi gửi đánh giá';
                              final errorStr = e.toString();

                              if (errorStr.contains('TimeoutException')) {
                                errorMessage =
                                    'Kết nối quá chậm, vui lòng thử lại';
                              } else if (errorStr.contains('Connection')) {
                                errorMessage = 'Lỗi kết nối mạng';
                              } else if (errorStr.contains('401') ||
                                  errorStr.contains('403')) {
                                errorMessage = 'Phiên đăng nhập hết hạn';
                              } else if (errorStr.contains('already rated')) {
                                errorMessage =
                                    'Bạn đã đánh giá chuyến xe này rồi';
                              } else {
                                // Extract meaningful error message
                                if (errorStr.contains('Exception:')) {
                                  final parts = errorStr.split('Exception:');
                                  if (parts.length > 1) {
                                    errorMessage = parts[1].trim();
                                  }
                                }
                              }

                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '❌ $errorMessage',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  backgroundColor: Colors.red,
                                  duration: Duration(seconds: 5),
                                  action: SnackBarAction(
                                    label: 'Thử lại',
                                    textColor: Colors.white,
                                    onPressed: () {
                                      // Reset state and allow retry
                                      setState(() {
                                        isSubmittingRating = false;
                                      });
                                    },
                                  ),
                                ),
                              );
                            }
                          }
                        },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child:
                    isSubmittingRating
                        ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                        : const Text('Gửi đánh giá'),
              ),

            // Chỉ có nút đóng nếu không có driver info
            if (_currentRide?.driverInfo == null)
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _clearRideData();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Đóng'),
              ),
          ],
        );
      },
    );
  }

  String _getRatingText(int rating) {
    switch (rating) {
      case 1:
        return 'Rất không hài lòng 😞';
      case 2:
        return 'Không hài lòng 🙁';
      case 3:
        return 'Bình thường 😐';
      case 4:
        return 'Hài lòng 😊';
      case 5:
        return 'Rất hài lòng 🤩';
      default:
        return 'Chọn số sao';
    }
  }

  void _clearRideData() {
    if (mounted) {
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
  }

  Future<void> _searchLocation(bool isPickup) async {
    if (!mounted) return;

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
              if (mounted) {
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
                _updateMarkers().catchError((e) {
                  print(
                    'Warning: Failed to update markers after location selection: $e',
                  );
                });

                // Tự động tính route nếu đã có cả 2 điểm
                if (_pickupLocation != null && _destinationLocation != null) {
                  _calculateRoute().catchError((e) {
                    print(
                      'Warning: Failed to calculate route after location selection: $e',
                    );
                  });
                }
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
      drawer: const CustomerMenuDrawer(), // Add menu drawer here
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
              _updateMapLocation().catchError((e) {
                print('Warning: Failed to update map location: $e');
              });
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
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Compact location input section
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                // Pickup location - more compact
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _searchLocation(true),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: const BoxDecoration(
                              color: Colors.green,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Điểm đón',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _pickupLocation?.address ??
                                      'Nhập địa chỉ đón...',
                                  style: TextStyle(
                                    fontSize: 15,
                                    color:
                                        _pickupLocation != null
                                            ? Colors.black87
                                            : Colors.grey.shade500,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.search,
                            color: Colors.grey.shade400,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Divider line
                Container(
                  height: 1,
                  margin: const EdgeInsets.only(left: 40),
                  color: Colors.grey.shade200,
                ),

                // Destination location - more compact
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _searchLocation(false),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(12),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Điểm đến',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _destinationLocation?.address ??
                                      'Bạn muốn đi đâu?',
                                  style: TextStyle(
                                    fontSize: 15,
                                    color:
                                        _destinationLocation != null
                                            ? Colors.black87
                                            : Colors.grey.shade500,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.search,
                            color: Colors.grey.shade400,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Current location button - more prominent like Grab
          if (_pickupLocation == null || _destinationLocation == null)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                onPressed: () async {
                  try {
                    final locationData =
                        await AuthService.getCurrentUserLocation();
                    if (locationData != null) {
                      final address = await Map4DPlugin.instance
                          .getAddressFromCoordinates(
                            locationData['lat'],
                            locationData['lng'],
                          );

                      if (_pickupLocation == null) {
                        setState(() {
                          _pickupLocation = RideLocation(
                            address: address,
                            latitude: locationData['lat'],
                            longitude: locationData['lng'],
                          );
                        });
                        await _updateMarkers();
                        if (_destinationLocation != null) {
                          _calculateRoute();
                        }
                      }
                    }
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Không thể lấy vị trí hiện tại'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                  }
                },
                icon: Icon(
                  Icons.my_location,
                  size: 18,
                  color: Colors.blue.shade600,
                ),
                label: Text(
                  'Vị trí hiện tại',
                  style: TextStyle(
                    color: Colors.blue.shade600,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 16,
                  ),
                  side: BorderSide(color: Colors.blue.shade200),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

          // Vehicle selection section - more compact like Grab
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Chọn loại xe',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 12),

                // Vehicle options in rows like Grab
                Row(
                  children: [
                    // GrabBike option
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedVehicleType = 'bike';
                          });
                          if (_pickupLocation != null &&
                              _destinationLocation != null) {
                            _calculateRouteWithVehicleType();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color:
                                _selectedVehicleType == 'bike'
                                    ? Colors.green.shade50
                                    : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  _selectedVehicleType == 'bike'
                                      ? Colors.green
                                      : Colors.grey.shade300,
                              width: _selectedVehicleType == 'bike' ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color:
                                      _selectedVehicleType == 'bike'
                                          ? Colors.green.withOpacity(0.1)
                                          : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(
                                  Icons.motorcycle,
                                  color:
                                      _selectedVehicleType == 'bike'
                                          ? Colors.green
                                          : Colors.grey.shade600,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Bike',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            _selectedVehicleType == 'bike'
                                                ? Colors.green
                                                : Colors.grey.shade800,
                                      ),
                                    ),
                                    Text(
                                      'Nhanh, tiết kiệm',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    if (_fareComparison != null &&
                                        _fareComparison!['bike'] != null)
                                      Text(
                                        '${_fareComparison!['bike']['fareEstimate'].toStringAsFixed(0)}₫',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green.shade700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(width: 12),

                    // GrabCar option
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          setState(() {
                            _selectedVehicleType = 'car';
                          });
                          if (_pickupLocation != null &&
                              _destinationLocation != null) {
                            _calculateRouteWithVehicleType();
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color:
                                _selectedVehicleType == 'car'
                                    ? Colors.blue.shade50
                                    : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  _selectedVehicleType == 'car'
                                      ? Colors.blue
                                      : Colors.grey.shade300,
                              width: _selectedVehicleType == 'car' ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color:
                                      _selectedVehicleType == 'car'
                                          ? Colors.blue.withOpacity(0.1)
                                          : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(
                                  Icons.directions_car,
                                  color:
                                      _selectedVehicleType == 'car'
                                          ? Colors.blue
                                          : Colors.grey.shade600,
                                  size: 24,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Car',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            _selectedVehicleType == 'car'
                                                ? Colors.blue
                                                : Colors.grey.shade800,
                                      ),
                                    ),
                                    Text(
                                      'Thoải mái, an toàn',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                    if (_fareComparison != null &&
                                        _fareComparison!['car'] != null)
                                      Text(
                                        '${_fareComparison!['car']['fareEstimate'].toStringAsFixed(0)}₫',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.blue.shade700,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                // Savings notification - compact
                if (_fareComparison != null &&
                    _fareComparison!['savings'] != null &&
                    _fareComparison!['savings'] > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.savings,
                          size: 16,
                          color: Colors.orange.shade700,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Tiết kiệm ${_fareComparison!['savings'].toStringAsFixed(0)}₫ khi chọn GrabBike',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Route info - compact version
          if (_distance != null && _duration != null && _fareEstimate != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      Text(
                        '${(_distance! / 1000).toStringAsFixed(1)} km',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Khoảng cách',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        '${(_duration! / 60).toInt()} phút',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Thời gian',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    children: [
                      Text(
                        '${_fareEstimate!.toStringAsFixed(0)}₫',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.green.shade700,
                        ),
                      ),
                      Text(
                        'Giá cước',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // Loading indicator - compact
          if (_isCalculatingRoute)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.orange.shade700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Đang tính toán...',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.orange.shade800,
                    ),
                  ),
                ],
              ),
            ),

          // Book button - Grab style
          Container(
            width: double.infinity,
            height: 48,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color:
                  (_pickupLocation != null &&
                          _destinationLocation != null &&
                          _fareEstimate != null &&
                          !_isBookingRide &&
                          !_isCalculatingRoute)
                      ? Colors.green.shade600
                      : Colors.grey.shade300,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap:
                    (_pickupLocation != null &&
                            _destinationLocation != null &&
                            _fareEstimate != null &&
                            !_isBookingRide &&
                            !_isCalculatingRoute)
                        ? _bookRide
                        : null,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  alignment: Alignment.center,
                  child:
                      _isBookingRide
                          ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Đang đặt chuyến...',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          )
                          : Text(
                            _pickupLocation != null &&
                                    _destinationLocation != null
                                ? (_fareEstimate != null
                                    ? 'Đặt ${_selectedVehicleType == 'bike' ? 'GrabBike' : 'GrabCar'}'
                                    : 'Đặt chuyến')
                                : 'Vui lòng chọn điểm đón và điểm đến',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color:
                                  (_pickupLocation != null &&
                                          _destinationLocation != null)
                                      ? Colors.white
                                      : Colors.grey.shade600,
                            ),
                          ),
                ),
              ),
            ),
          ),
        ],
      ),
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
              // Auto-refresh indicator - subtle and informative
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.sync, size: 12, color: Colors.green.shade600),
                    const SizedBox(width: 4),
                    Text(
                      'Tự động cập nhật',
                      style: TextStyle(
                        fontSize: 10,
                        color: Colors.green.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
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
              // Live status indicator - subtle animation
              if (_currentRide!.status == 'pending')
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    shape: BoxShape.circle,
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(seconds: 1),
                    decoration: BoxDecoration(
                      color: Colors.orange.withOpacity(0.3),
                      shape: BoxShape.circle,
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

          // Action buttons - only cancel button now
          if (_currentRide!.status == 'pending' ||
              _currentRide!.status == 'accepted')
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _showCancelRideDialog,
                icon: const Icon(Icons.cancel, size: 18),
                label: const Text('Hủy chuyến'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

          // Connection status indicator with enhanced info
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color:
                  SocketManager.instance.isConnected
                      ? Colors.green.shade50
                      : Colors.red.shade50,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color:
                    SocketManager.instance.isConnected
                        ? Colors.green.shade200
                        : Colors.red.shade200,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  SocketManager.instance.isConnected
                      ? Icons.wifi
                      : Icons.wifi_off,
                  size: 14,
                  color:
                      SocketManager.instance.isConnected
                          ? Colors.green
                          : Colors.red,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    SocketManager.instance.isConnected
                        ? 'Đang theo dõi trạng thái thời gian thực'
                        : 'Mất kết nối - vui lòng kiểm tra internet',
                    style: TextStyle(
                      fontSize: 12,
                      color:
                          SocketManager.instance.isConnected
                              ? Colors.green.shade700
                              : Colors.red.shade700,
                    ),
                  ),
                ),
                if (!SocketManager.instance.isConnected) ...[
                  TextButton(
                    onPressed: () {
                      SocketManager.instance.reconnect();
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
}
