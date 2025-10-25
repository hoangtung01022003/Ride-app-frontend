import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/socket_service.dart';
import '../../services/api_service.dart';
import '../../services/location_service.dart';
import '../../models/ride.dart';
import '../auth/login_screen.dart';
import 'driver_ride_history_screen.dart';
import 'driver_earnings_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:async';

class DriverHomeScreen extends StatefulWidget {
  const DriverHomeScreen({super.key});

  @override
  State<DriverHomeScreen> createState() => _DriverHomeScreenState();
}

class _DriverHomeScreenState extends State<DriverHomeScreen> {
  bool _isOnline = false;
  List<Ride> _pendingRides = [];
  bool _isLoadingRides = false;
  Timer? _locationTimer;
  Position? _currentPosition;
  Ride? _activeRide;

  @override
  void initState() {
    super.initState();
    _setupSocketListeners();
    _connectToSocket();
    _loadActiveRide(); // Thêm lại để restore active ride
  }

  void _setupSocketListeners() {
    SocketService.setupRideListeners(
      onRideCreated: (data) {
        if (_isOnline && mounted) {
          _showRideNotification('Có chuyến xe mới!', data['message'] ?? '');
          _loadPendingRides();
        }
      },
      onRideStatusChanged: (data) {
        if (mounted) {
          _showRideNotification('Cập nhật chuyến xe', data['message'] ?? '');
          if (_activeRide != null && data['rideId'] == _activeRide!.id) {
            setState(() {
              _activeRide = _activeRide!.copyWith(status: data['status']);
            });
          }
        }
      },
      onRideCancelled: (data) {
        if (mounted) {
          _showRideNotification('Chuyến xe bị hủy', data['message'] ?? '');
          setState(() {
            _pendingRides.removeWhere((ride) => ride.id == data['rideId']);
            if (_activeRide != null && _activeRide!.id == data['rideId']) {
              _activeRide = null;
            }
          });
        }
      },
      onRideNoLongerAvailable: (data) {
        if (mounted) {
          setState(() {
            _pendingRides.removeWhere((ride) => ride.id == data['rideId']);
          });
        }
      },
    );
  }

  Future<void> _connectToSocket() async {
    try {
      if (!SocketService.isConnected) {
        await SocketService.connect();
      }

      final user = AuthService.currentUser;
      if (user != null) {
        // Send driver connection info to server
        SocketService.emit('user_connect', {
          'userId': user.id,
          'userType': 'driver',
          'userData': {
            'name': user.name,
            'phone': user.phone,
            'vehicleInfo': user.vehicleInfo?.toJson(),
            'rating': user.rating,
          },
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi kết nối socket: $e'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  void _showRideNotification(String title, String message) {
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
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'Xem',
            onPressed: () {
              _showPendingRidesDialog();
            },
          ),
        ),
      );
    }
  }

  Future<void> _loadPendingRides() async {
    setState(() {
      _isLoadingRides = true;
    });

    try {
      // Ensure token is set
      final token = AuthService.token;
      if (token == null || token.isEmpty) {
        throw Exception('Token không tồn tại, vui lòng đăng nhập lại');
      }

      // Set token to ApiService (ensure it's available)
      ApiService.setToken(token);

      // Debug current user info
      final user = AuthService.currentUser;
      print('🔍 [Driver] Current user: ${user?.name}, Role: ${user?.role}');
      print('🔍 [Driver] Vehicle info exists: ${user?.vehicleInfo != null}');
      if (user?.vehicleInfo != null) {
        print('🔍 [Driver] Vehicle type: ${user!.vehicleInfo!.vehicleType}');
      } else {
        print(
          '❌ [Driver] Missing vehicle info! This will cause backend error.',
        );
      }

      // Sử dụng method getPendingRides từ ApiService
      final response = await ApiService.getPendingRides(
        lat: _currentPosition?.latitude,
        lng: _currentPosition?.longitude,
        radius: 5000,
        limit: 20,
      );

      if (response['success'] == true && response['data'] != null) {
        final ridesData = response['data'] as List;
        print('🔍 [Driver] Received ${ridesData.length} pending rides');

        setState(() {
          _pendingRides =
              ridesData.map((rideJson) => Ride.fromJson(rideJson)).toList();
        });
      } else {
        print(
          '⚠️ [Driver] API returned success: false - ${response['message']}',
        );
      }
    } catch (e) {
      print('❌ [Driver] Error loading pending rides: $e');
      if (mounted) {
        String errorMessage = 'Lỗi tải danh sách chuyến xe';

        // Handle specific errors
        if (e.toString().contains('401') || e.toString().contains('403')) {
          errorMessage = 'Phiên đăng nhập hết hạn, vui lòng đăng nhập lại';
        } else if (e.toString().contains('vehicle information not found')) {
          errorMessage = 'Thiếu thông tin xe, vui lòng cập nhật hồ sơ';
        } else if (e.toString().contains('Token không tồn tại')) {
          errorMessage = 'Chưa đăng nhập, vui lòng đăng nhập lại';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$errorMessage: ${e.toString().length > 100 ? '${e.toString().substring(0, 100)}...' : e.toString()}',
            ),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Thử lại',
              textColor: Colors.white,
              onPressed: () => _loadPendingRides(),
            ),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoadingRides = false;
      });
    }
  }

  Future<void> _acceptRide(Ride ride) async {
    try {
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
              Text('Đang chấp nhận chuyến...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      // Sử dụng method acceptRide từ ApiService
      final response = await ApiService.acceptRide(ride.id);

      if (response['success'] == true) {
        setState(() {
          _activeRide = Ride.fromJson(response['data']);
          _pendingRides.removeWhere((r) => r.id == ride.id);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Đã chấp nhận chuyến xe thành công!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error accepting ride: $e');

      // Handle specific error cases
      if (e.toString().contains('already have an active ride')) {
        // Driver has an active ride
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Bạn đã có chuyến xe đang hoạt động!'),
            backgroundColor: Colors.orange,
          ),
        );
      } else if (e.toString().contains('Vehicle type mismatch')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Loại xe không phù hợp với chuyến này!'),
            backgroundColor: Colors.red,
          ),
        );
      } else if (e.toString().contains('not available')) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Chuyến xe không còn khả dụng!'),
            backgroundColor: Colors.red,
          ),
        );
        // Refresh pending rides
        _loadPendingRides();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Lỗi chấp nhận chuyến xe: $e'),
            backgroundColor: Colors.red,
            action: SnackBarAction(
              label: 'Thử lại',
              textColor: Colors.white,
              onPressed: () => _acceptRide(ride),
            ),
          ),
        );
      }
    }
  }

  Future<void> _startLocationUpdates() async {
    try {
      _currentPosition = await LocationService.getCurrentPosition();

      _locationTimer = Timer.periodic(const Duration(seconds: 10), (
        timer,
      ) async {
        try {
          final position = await LocationService.getCurrentPosition();
          setState(() {
            _currentPosition = position;
          });

          if (SocketService.isConnected && _isOnline) {
            SocketService.emit('driver_location_update', {
              'driverId': AuthService.currentUser?.id,
              'lat': position.latitude,
              'lng': position.longitude,
              'heading': position.heading,
              'speed': position.speed,
            });
          }
        } catch (e) {
          print('Error updating location: $e');
        }
      });
    } catch (e) {
      print('Error starting location updates: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Lỗi cập nhật vị trí: $e'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  void _stopLocationUpdates() {
    _locationTimer?.cancel();
    _locationTimer = null;
  }

  void _showPendingRidesDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.list_alt, color: Colors.blue),
                const SizedBox(width: 8),
                const Text('Chuyến xe có sẵn'),
                const Spacer(),
                if (_isLoadingRides)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 400,
              child:
                  _pendingRides.isEmpty
                      ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.inbox_outlined,
                              size: 64,
                              color: Colors.grey,
                            ),
                            SizedBox(height: 16),
                            Text('Không có chuyến xe nào'),
                          ],
                        ),
                      )
                      : ListView.builder(
                        itemCount: _pendingRides.length,
                        itemBuilder: (context, index) {
                          final ride = _pendingRides[index];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.blue.shade100,
                                child: Icon(
                                  Icons.directions_car,
                                  color: Colors.blue,
                                ),
                              ),
                              title: Text(
                                '${ride.fareEstimate.toStringAsFixed(0)} VND',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Từ: ${ride.pickup.address}'),
                                  Text('Đến: ${ride.destination.address}'),
                                  Text('Khoảng cách: ${ride.distanceText}'),
                                ],
                              ),
                              trailing: ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(context);
                                  _acceptRide(ride);
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Nhận'),
                              ),
                              isThreeLine: true,
                            ),
                          );
                        },
                      ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _loadPendingRides();
                },
                child: const Text('Làm mới'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đóng'),
              ),
            ],
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text('Tài xế ${user?.name ?? ''}'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              color: _isOnline ? Colors.green.shade50 : Colors.grey.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor:
                              _isOnline ? Colors.green : Colors.grey,
                          child: Text(
                            user?.name.isNotEmpty == true
                                ? user!.name.substring(0, 1).toUpperCase()
                                : 'D',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user?.name ?? 'Tài xế',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(
                                    _isOnline
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_off,
                                    size: 16,
                                    color:
                                        _isOnline ? Colors.green : Colors.grey,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _isOnline
                                        ? 'Đang hoạt động'
                                        : 'Ngoại tuyến',
                                    style: TextStyle(
                                      color:
                                          _isOnline
                                              ? Colors.green
                                              : Colors.grey,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _isOnline,
                          onChanged: _toggleOnlineStatus,
                          activeThumbColor: Colors.green,
                        ),
                      ],
                    ),
                    if (user?.vehicleInfo != null) ...[
                      const SizedBox(height: 12),
                      const Divider(),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(Icons.directions_car, size: 16),
                          const SizedBox(width: 8),
                          Text(
                            '${user!.vehicleInfo!.brand} ${user.vehicleInfo!.model} - ${user.vehicleInfo!.licensePlate}',
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            if (_activeRide != null) ...[
              Card(
                color: Colors.orange.shade50,
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.local_taxi, color: Colors.orange),
                          const SizedBox(width: 8),
                          const Text(
                            'Chuyến xe hiện tại',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('Trạng thái: ${_activeRide!.statusText}'),
                      Text('Từ: ${_activeRide!.pickup.address}'),
                      Text('Đến: ${_activeRide!.destination.address}'),
                      Text(
                        'Cước phí: ${_activeRide!.fareEstimate.toStringAsFixed(0)} VND',
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (_activeRide!.status == 'accepted')
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _startRide(_activeRide!),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blue,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Bắt đầu chuyến'),
                              ),
                            ),
                          if (_activeRide!.status == 'in-progress')
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _completeRide(_activeRide!),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text('Hoàn thành'),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Grid của 4 ô chức năng được cải thiện
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.0, // Tạo hình vuông cân bằng
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  _buildActionCard(
                    icon: Icons.list_alt,
                    title: 'Chuyến có sẵn',
                    subtitle: 'Xem chuyến xe mới',
                    color: Colors.blue,
                    badge:
                        _pendingRides.isNotEmpty
                            ? _pendingRides.length.toString()
                            : null,
                    onTap: () {
                      if (!_isOnline) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Bạn cần bật trạng thái hoạt động để xem chuyến xe',
                            ),
                          ),
                        );
                      } else {
                        _loadPendingRides();
                        _showPendingRidesDialog();
                      }
                    },
                  ),
                  _buildActionCard(
                    icon: Icons.history,
                    title: 'Lịch sử',
                    subtitle: 'Chuyến đã hoàn thành',
                    color: Colors.orange,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DriverRideHistoryScreen(),
                        ),
                      );
                    },
                  ),
                  _buildActionCard(
                    icon: Icons.account_balance_wallet,
                    title: 'Thu nhập',
                    subtitle: 'Xem thu nhập',
                    color: Colors.green,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const DriverEarningsScreen(),
                        ),
                      );
                    },
                  ),
                  _buildActionCard(
                    icon: Icons.person,
                    title: 'Hồ sơ',
                    subtitle: 'Thông tin cá nhân',
                    color: Colors.purple,
                    onTap: () {
                      _showProfileDialog();
                    },
                  ),
                ],
              ),
            ),

            Card(
              color:
                  SocketService.isConnected
                      ? Colors.green.shade50
                      : Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Icon(
                      SocketService.isConnected ? Icons.wifi : Icons.wifi_off,
                      color:
                          SocketService.isConnected ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kết nối: ${SocketService.isConnected ? "Bình thường" : "Mất kết nối"}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            SocketService.isConnected
                                ? 'Bạn sẽ nhận được thông báo chuyến xe mới'
                                : 'Kiểm tra kết nối internet của bạn',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!SocketService.isConnected)
                      TextButton(
                        onPressed: () {
                          SocketService.reconnect();
                          _connectToSocket();
                          setState(() {});
                        },
                        child: const Text('Kết nối lại'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
    String? badge,
  }) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 32, color: color),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            if (badge != null)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 24,
                    minHeight: 24,
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _startRide(Ride ride) async {
    try {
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
              Text('Đang bắt đầu chuyến...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      final response = await ApiService.startRide(ride.id);

      if (response['success'] == true) {
        setState(() {
          _activeRide = Ride.fromJson(response['data']);
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Đã bắt đầu chuyến xe thành công!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error starting ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Lỗi bắt đầu chuyến xe: $e'),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: 'Thử lại',
            textColor: Colors.white,
            onPressed: () => _startRide(ride),
          ),
        ),
      );
    }
  }

  Future<void> _completeRide(Ride ride) async {
    try {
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
              Text('Đang hoàn thành chuyến...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      final response = await ApiService.completeRide(ride.id);

      if (response['success'] == true) {
        setState(() {
          _activeRide = null; // Clear active ride after completion
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 Chuyến xe đã hoàn thành thành công!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print('Error completing ride: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Lỗi hoàn thành chuyến xe: $e'),
          backgroundColor: Colors.red,
          action: SnackBarAction(
            label: 'Thử lại',
            textColor: Colors.white,
            onPressed: () => _completeRide(ride),
          ),
        ),
      );
    }
  }

  Future<void> _loadActiveRide() async {
    print('🔄 [Driver] Loading active ride on startup...');

    try {
      final response = await ApiService.getDriverActiveRide();
      print('🔄 [Driver] Active ride response: ${response.toString()}');

      if (response['success'] == true && response['data'] != null) {
        final rideData = response['data'];
        print(
          '🔄 [Driver] Found active ride: ${rideData['_id']} - Status: ${rideData['status']}',
        );

        // Convert backend data to frontend format
        final ride = Ride.fromJson({
          'id': rideData['_id'],
          'pickup': {
            'address': rideData['pickup']['address'],
            'latitude':
                rideData['pickup']['coordinates'][1], // [lng, lat] -> lat
            'longitude':
                rideData['pickup']['coordinates'][0], // [lng, lat] -> lng
          },
          'destination': {
            'address': rideData['destination']['address'],
            'latitude': rideData['destination']['coordinates'][1],
            'longitude': rideData['destination']['coordinates'][0],
          },
          'customerId': rideData['customerId']['_id'] ?? rideData['customerId'],
          'driverId': rideData['driverId']?['_id'],
          'status': rideData['status'],
          'fareEstimate': rideData['fareEstimate']?.toDouble() ?? 0.0,
          'distance': rideData['distance']?.toDouble() ?? 1000.0,
          'duration':
              (rideData['duration']?['estimated'] ?? 5) *
              60, // convert minutes to seconds
          'createdAt':
              rideData['createdAt'] ?? DateTime.now().toIso8601String(),
          'rideType': rideData['vehicleType'] ?? 'car',
          'paymentMethod': rideData['paymentMethod'] ?? 'cash',
        });

        setState(() {
          _activeRide = ride;
        });

        // Show restoration message to user
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Đã khôi phục chuyến xe: ${ride.statusText}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 3),
            ),
          );
        }

        print(
          '✅ [Driver] Restored active ride: ${ride.id} - Status: ${ride.status}',
        );
      } else {
        print('ℹ️ [Driver] No active ride found');
      }
    } catch (e) {
      print('❌ [Driver] Error loading active ride: $e');
      // Show error to user only if it's a critical error
      if (e.toString().contains('401') || e.toString().contains('403')) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '⚠️ Phiên đăng nhập hết hạn, vui lòng đăng nhập lại',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    }
  }

  void _toggleOnlineStatus(bool value) {
    setState(() {
      _isOnline = value;
    });

    if (_isOnline) {
      _startLocationUpdates();
      _loadPendingRides();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '✅ Bạn đã bật trạng thái hoạt động. Sẵn sàng nhận chuyến xe!',
          ),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      _stopLocationUpdates();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⏸️ Bạn đã tắt trạng thái hoạt động.'),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  void _showProfileDialog() {
    final user = AuthService.currentUser;
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Thông tin tài xế'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tên: ${user?.name ?? 'N/A'}'),
                const SizedBox(height: 8),
                Text('Email: ${user?.email ?? 'N/A'}'),
                const SizedBox(height: 8),
                Text('Số điện thoại: ${user?.phone ?? 'N/A'}'),
                const SizedBox(height: 8),
                Text('Vai trò: ${user?.role ?? 'N/A'}'),
                const SizedBox(height: 8),
                Text(
                  'Đánh giá: ${user?.rating?.toStringAsFixed(1) ?? 'N/A'} ⭐',
                ),
                if (user?.vehicleInfo != null) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Thông tin xe:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text('Loại xe: ${user!.vehicleInfo!.vehicleType}'),
                  Text('Hãng: ${user.vehicleInfo!.brand}'),
                  Text('Model: ${user.vehicleInfo!.model}'),
                  Text('Biển số: ${user.vehicleInfo!.licensePlate}'),
                  Text('Màu: ${user.vehicleInfo!.color}'),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đóng'),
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
      setState(() {
        _isOnline = false;
      });

      SocketService.cleanupRideListeners();
      SocketService.disconnect();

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

  @override
  void dispose() {
    SocketService.cleanupRideListeners();
    _stopLocationUpdates();
    super.dispose();
  }
}
