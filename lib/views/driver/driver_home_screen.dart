import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/socket_service.dart';
import '../../services/api_service.dart';
import '../../services/location_service.dart';
import '../../models/ride.dart';
import '../auth/login_screen.dart';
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
    _loadActiveRide(); // Add this to restore active ride on startup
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
        print('🚗 Driver connected to socket: ${user.id}');
      }
    } catch (e) {
      print('Error connecting to socket: $e');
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
      final token = AuthService.token;
      if (token == null) {
        throw Exception('Token không hợp lệ');
      }

      String queryParams = '';
      if (_currentPosition != null) {
        queryParams =
            '?lat=${_currentPosition!.latitude}&lng=${_currentPosition!.longitude}&radius=5000';
      }

      final response = await ApiService.get(
        '/rides/pending$queryParams',
        token,
      );

      if (response['success'] == true && response['data'] != null) {
        final ridesData = response['data'] as List;
        setState(() {
          _pendingRides =
              ridesData.map((rideJson) => Ride.fromJson(rideJson)).toList();
        });
      }
    } catch (e) {
      print('Error loading pending rides: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi tải danh sách chuyến xe: $e'),
            backgroundColor: Colors.red,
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
              Text('Đang chấp nhận chuyến...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );

      final response = await ApiService.patch(
        '/rides/accept/${ride.id}',
        {},
        token,
      );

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
        // Driver has an active ride, try to restore it
        _showActiveRideConflictDialog();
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
                            (user?.name?.isNotEmpty == true)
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
                          activeColor: Colors.green,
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

            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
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
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Tính năng lịch sử sẽ được phát triển tiếp',
                          ),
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
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Tính năng thu nhập sẽ được phát triển tiếp',
                          ),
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
      final token = AuthService.token;
      if (token == null) throw Exception('Token không hợp lệ');

      final response = await ApiService.patch(
        '/rides/start/${ride.id}',
        {},
        token,
      );

      if (response['success'] == true) {
        setState(() {
          _activeRide = Ride.fromJson(response['data']);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Đã bắt đầu chuyến xe!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Lỗi bắt đầu chuyến xe: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _completeRide(Ride ride) async {
    try {
      final token = AuthService.token;
      if (token == null) throw Exception('Token không hợp lệ');

      final response = await ApiService.patch('/rides/complete/${ride.id}', {
        'fareFinal': ride.fareEstimate,
      }, token);

      if (response['success'] == true) {
        setState(() {
          _activeRide = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('🎉 Chuyến xe đã hoàn thành!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('❌ Lỗi hoàn thành chuyến xe: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _toggleOnlineStatus(bool value) {
    setState(() {
      _isOnline = value;
    });

    if (_isOnline) {
      _startLocationUpdates();
      _loadPendingRides();
      // Also check for active ride when going online
      _loadActiveRide();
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
                  Text('Loại xe: ${user!.vehicleInfo!.type}'),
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

  Future<void> _loadActiveRide() async {
    try {
      final token = AuthService.token;
      if (token == null) {
        print('❌ No token available for loading active ride');
        return;
      }

      print('🔍 Loading active ride on startup...');

      // Try to get driver's active rides with multiple API calls for better reliability
      List<Ride> activeRides = [];

      try {
        // First try: get accepted rides
        final acceptedResponse = await ApiService.get(
          '/rides/driver/rides?status=accepted&limit=5',
          token,
        );

        if (acceptedResponse['success'] == true &&
            acceptedResponse['data'] != null) {
          final acceptedData = acceptedResponse['data'] as List;
          activeRides.addAll(
            acceptedData.map((rideJson) => Ride.fromJson(rideJson)).toList(),
          );
        }

        // Second try: get in-progress rides
        final inProgressResponse = await ApiService.get(
          '/rides/driver/rides?status=in-progress&limit=5',
          token,
        );

        if (inProgressResponse['success'] == true &&
            inProgressResponse['data'] != null) {
          final inProgressData = inProgressResponse['data'] as List;
          activeRides.addAll(
            inProgressData.map((rideJson) => Ride.fromJson(rideJson)).toList(),
          );
        }

        print('📊 Found ${activeRides.length} active rides');

        if (activeRides.isNotEmpty) {
          // Sort by creation date and take the most recent one
          activeRides.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          final mostRecentRide = activeRides.first;

          setState(() {
            _activeRide = mostRecentRide;
          });

          print(
            '✅ Restored active ride: ${_activeRide!.id} - Status: ${_activeRide!.status}',
          );

          // Show notification about restored ride
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '🚗 Đã khôi phục chuyến xe: ${_activeRide!.statusText}',
                ),
                backgroundColor: Colors.orange,
                duration: const Duration(seconds: 3),
                action: SnackBarAction(
                  label: 'Xem',
                  textColor: Colors.white,
                  onPressed: () {
                    // Scroll to active ride section
                  },
                ),
              ),
            );
          }
        } else {
          print('ℹ️ No active ride found');
        }
      } catch (apiError) {
        print('❌ API Error loading active rides: $apiError');
        // Fallback: try the combined query
        try {
          final response = await ApiService.get(
            '/rides/driver/rides?limit=10',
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
                          ride.status == 'accepted' ||
                          ride.status == 'in-progress',
                    )
                    .toList();

            if (activeRidesFiltered.isNotEmpty) {
              setState(() {
                _activeRide = activeRidesFiltered.first;
              });

              print('✅ Fallback: Restored active ride: ${_activeRide!.id}');

              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '🚗 Đã khôi phục chuyến xe: ${_activeRide!.statusText}',
                    ),
                    backgroundColor: Colors.orange,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
            }
          }
        } catch (fallbackError) {
          print('❌ Fallback API Error: $fallbackError');
        }
      }
    } catch (e) {
      print('❌ Error loading active ride: $e');
      // Don't show error to user on startup, just log it
    }
  }

  void _showActiveRideConflictDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.warning, color: Colors.orange),
                SizedBox(width: 8),
                Text('Chuyến xe đang hoạt động'),
              ],
            ),
            content: const Text(
              'Bạn đang có một chuyến xe khác đang hoạt động. '
              'Vui lòng hoàn thành chuyến đó trước khi nhận chuyến mới.\n\n'
              'Bạn có muốn khôi phục chuyến xe đang hoạt động không?',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  // Just refresh the pending rides list
                  _loadPendingRides();
                },
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  await _loadActiveRide();
                  // Also refresh pending rides in case the active ride is now completed
                  if (_activeRide == null) {
                    _loadPendingRides();
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Khôi phục'),
              ),
            ],
          ),
    );
  }

  @override
  void dispose() {
    SocketService.cleanupRideListeners();
    _stopLocationUpdates();
    super.dispose();
  }
}
