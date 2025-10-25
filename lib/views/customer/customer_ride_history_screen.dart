import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/ride.dart';
import '../../services/api_service.dart';

class CustomerRideHistoryScreen extends StatefulWidget {
  const CustomerRideHistoryScreen({super.key});

  @override
  State<CustomerRideHistoryScreen> createState() =>
      _CustomerRideHistoryScreenState();
}

class _CustomerRideHistoryScreenState extends State<CustomerRideHistoryScreen> {
  List<Ride> _rides = [];
  bool _isLoading = false;
  String _selectedFilter = 'all'; // all, completed, cancelled
  String _selectedVehicleType = 'all'; // all, bike, car
  int _currentPage = 1;
  final int _pageSize = 20;
  bool _hasMoreData = true;

  @override
  void initState() {
    super.initState();
    _loadRideHistory();
  }

  Future<void> _loadRideHistory({bool refresh = false}) async {
    if (_isLoading) return;

    if (refresh) {
      _currentPage = 1;
      _hasMoreData = true;
      _rides.clear();
    }

    if (!_hasMoreData && !refresh) return;

    setState(() {
      _isLoading = true;
    });

    try {
      print('🔍 [DEBUG] Loading customer ride history...');
      print(
        '🔍 [DEBUG] Filter: $_selectedFilter, Vehicle: $_selectedVehicleType, Page: $_currentPage',
      );

      // SỬA: Sử dụng đúng API route từ backend
      final response = await ApiService.getCustomerRideHistory(
        page: _currentPage,
        limit: _pageSize,
        status: _selectedFilter == 'all' ? 'all' : _selectedFilter,
        vehicleType: _selectedVehicleType,
      ).timeout(const Duration(seconds: 15));

      print('🔍 [DEBUG] API Response success: ${response['success']}');

      if (response['success'] == true && response['data'] != null) {
        final responseData = response['data'];
        print('🔍 [DEBUG] Response data type: ${responseData.runtimeType}');

        // Handle response structure từ backend
        List<dynamic> ridesData = [];

        if (responseData is Map && responseData.containsKey('rides')) {
          // Backend structure: { rides: [...], pagination: {...} }
          ridesData = responseData['rides'] as List;

          final pagination = responseData['pagination'];
          if (pagination != null) {
            _hasMoreData = pagination['hasNextPage'] ?? false;
            print('🔍 [DEBUG] Has more data: $_hasMoreData');
          } else {
            _hasMoreData = ridesData.length >= _pageSize;
          }
        } else if (responseData is List) {
          // Direct array response
          ridesData = responseData;
          _hasMoreData = ridesData.length >= _pageSize;
        } else {
          print('❌ [DEBUG] Unexpected response structure: $responseData');
          throw Exception('Invalid response format');
        }

        // Convert JSON to Ride objects với error handling tốt hơn
        final newRides = <Ride>[];
        for (int i = 0; i < ridesData.length; i++) {
          try {
            final rideJson = ridesData[i];

            // Đảm bảo có đầy đủ fields required
            if (rideJson is Map<String, dynamic>) {
              // Convert backend format to frontend format
              final convertedJson = {
                'id': rideJson['_id'] ?? rideJson['id'] ?? '',
                'pickup': {
                  'address':
                      rideJson['pickup']?['address'] ?? 'Unknown location',
                  'latitude': rideJson['pickup']?['coordinates']?[1] ?? 0.0,
                  'longitude': rideJson['pickup']?['coordinates']?[0] ?? 0.0,
                },
                'destination': {
                  'address':
                      rideJson['destination']?['address'] ??
                      'Unknown destination',
                  'latitude':
                      rideJson['destination']?['coordinates']?[1] ?? 0.0,
                  'longitude':
                      rideJson['destination']?['coordinates']?[0] ?? 0.0,
                },
                'customerId':
                    rideJson['customerId']?['_id'] ??
                    rideJson['customerId'] ??
                    '',
                'driverId':
                    rideJson['driverId']?['_id'] ?? rideJson['driverId'],
                'status': rideJson['status'] ?? 'unknown',
                'fareEstimate': (rideJson['fareEstimate'] ?? 0).toDouble(),
                'fareFinal':
                    (rideJson['fareFinal'] ?? rideJson['fareEstimate'] ?? 0)
                        .toDouble(),
                'distance': (rideJson['distance'] ?? 1000).toDouble(),
                'duration':
                    (rideJson['duration']?['estimated'] ?? 5) *
                    60, // minutes to seconds
                'createdAt':
                    rideJson['createdAt'] ?? DateTime.now().toIso8601String(),
                'vehicleType': rideJson['vehicleType'] ?? 'car',
                'paymentMethod': rideJson['paymentMethod'] ?? 'cash',
                'distanceText':
                    '${((rideJson['distance'] ?? 1000) / 1000).toStringAsFixed(1)} km',
                'durationText':
                    '${(rideJson['duration']?['estimated'] ?? 5)} phút',
              };

              final ride = Ride.fromJson(convertedJson);
              newRides.add(ride);
            } else {
              print('❌ [DEBUG] Invalid ride data at index $i: $rideJson');
            }
          } catch (e) {
            print('❌ [DEBUG] Error parsing ride at index $i: $e');
            // Continue với rides khác thay vì crash
          }
        }

        if (mounted) {
          setState(() {
            if (refresh) {
              _rides = newRides;
            } else {
              _rides.addAll(newRides);
            }
            _currentPage++;
          });
        }

        print(
          '✅ [DEBUG] Customer ride history loaded: ${newRides.length} new rides, total: ${_rides.length}',
        );

        // Show success message nếu có data
        if (newRides.isNotEmpty && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Đã tải ${newRides.length} chuyến đi'),
              backgroundColor: const Color(0xFF4CAF50),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } else {
        print('❌ [DEBUG] API returned success: false - ${response['message']}');

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'ℹ️ ${response['message'] ?? 'Chưa có lịch sử chuyến đi'}',
              ),
              backgroundColor: const Color(0xFF2196F3),
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      print('❌ [DEBUG] Error loading customer ride history: $e');

      if (mounted) {
        String errorMessage = 'Lỗi tải lịch sử chuyến đi';

        if (e.toString().contains('TimeoutException') ||
            e.toString().contains('timeout')) {
          errorMessage = 'Kết nối quá chậm, vui lòng thử lại';
        } else if (e.toString().contains('401') ||
            e.toString().contains('403')) {
          errorMessage = 'Phiên đăng nhập hết hạn, vui lòng đăng nhập lại';
        } else if (e.toString().contains('network') ||
            e.toString().contains('Connection')) {
          errorMessage = 'Lỗi kết nối mạng, vui lòng kiểm tra internet';
        } else if (e.toString().contains('Failed to get ride details')) {
          errorMessage = 'Lỗi tải chi tiết chuyến đi, vui lòng thử lại';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMessage'),
            backgroundColor: const Color(0xFFF44336),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Thử lại',
              textColor: Colors.white,
              onPressed: () => _loadRideHistory(refresh: true),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử chuyến đi'),
        backgroundColor: const Color(0xFF2E7D32), // Material Green 800
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      backgroundColor: const Color(0xFFF1F8E9), // Light Green 50
      body: Column(
        children: [
          // Filter section
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [const Color(0xFF66BB6A), const Color(0xFF4CAF50)],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: Column(
              children: [
                // Filter chips row 1
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'Tất cả', true),
                      const SizedBox(width: 8),
                      _buildFilterChip('completed', 'Hoàn thành', true),
                      const SizedBox(width: 8),
                      _buildFilterChip('cancelled', 'Đã hủy', true),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Filter chips row 2 - Vehicle type
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip('all', 'Tất cả xe', false),
                      const SizedBox(width: 8),
                      _buildFilterChip('bike', 'Xe máy', false),
                      const SizedBox(width: 8),
                      _buildFilterChip('car', 'Ô tô', false),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Statistics summary
          if (_rides.isNotEmpty)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 15,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildStatItem(
                    'Tổng chuyến',
                    _rides.length.toString(),
                    Icons.directions_car,
                    const Color(0xFF2E7D32),
                  ),
                  Container(
                    width: 1,
                    height: 40,
                    color: const Color(0xFFE0E0E0),
                  ),
                  _buildStatItem(
                    'Hoàn thành',
                    _rides
                        .where((r) => r.status == 'completed')
                        .length
                        .toString(),
                    Icons.check_circle,
                    const Color(0xFF4CAF50),
                  ),
                  Container(
                    width: 1,
                    height: 40,
                    color: const Color(0xFFE0E0E0),
                  ),
                  _buildStatItem(
                    'Tổng chi phí',
                    '${_calculateTotalSpent()}K',
                    Icons.account_balance_wallet,
                    const Color(0xFF66BB6A),
                  ),
                ],
              ),
            ),

          // Rides list
          Expanded(
            child:
                _isLoading && _rides.isEmpty
                    ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Color(0xFF4CAF50),
                            ),
                          ),
                          SizedBox(height: 16),
                          Text(
                            'Đang tải lịch sử...',
                            style: TextStyle(color: Color(0xFF2E7D32)),
                          ),
                        ],
                      ),
                    )
                    : _rides.isEmpty
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8F5E8),
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: const Icon(
                              Icons.history_outlined,
                              size: 64,
                              color: Color(0xFF4CAF50),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'Chưa có chuyến đi nào',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF2E7D32),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Lịch sử chuyến đi sẽ hiển thị ở đây',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 20),
                          ElevatedButton.icon(
                            onPressed: () => _loadRideHistory(refresh: true),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Tải lại'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4CAF50),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(25),
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                    : RefreshIndicator(
                      color: const Color(0xFF4CAF50),
                      onRefresh: () => _loadRideHistory(refresh: true),
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (scrollInfo) {
                          if (!_isLoading &&
                              _hasMoreData &&
                              scrollInfo.metrics.pixels ==
                                  scrollInfo.metrics.maxScrollExtent) {
                            _loadRideHistory();
                          }
                          return false;
                        },
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _rides.length + (_hasMoreData ? 1 : 0),
                          itemBuilder: (context, index) {
                            if (index == _rides.length) {
                              return const Center(
                                child: Padding(
                                  padding: EdgeInsets.all(16),
                                  child: CircularProgressIndicator(
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Color(0xFF4CAF50),
                                    ),
                                  ),
                                ),
                              );
                            }
                            return _buildRideCard(_rides[index]);
                          },
                        ),
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, bool isStatusFilter) {
    bool isSelected;
    if (isStatusFilter) {
      isSelected = _selectedFilter == value;
    } else {
      isSelected = _selectedVehicleType == value;
    }

    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : const Color(0xFF2E7D32),
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          fontSize: 13,
        ),
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          if (isStatusFilter) {
            _selectedFilter = value;
          } else {
            _selectedVehicleType = value;
          }
        });
        _loadRideHistory(refresh: true);
      },
      selectedColor: Colors.white.withOpacity(0.3),
      backgroundColor: Colors.white.withOpacity(0.9),
      side: BorderSide(
        color: isSelected ? Colors.white : const Color(0xFF2E7D32),
        width: 1.5,
      ),
      showCheckmark: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildRideCard(Ride ride) {
    Color statusColor;
    IconData statusIcon;
    String statusText;

    switch (ride.status) {
      case 'completed':
        statusColor = const Color(0xFF4CAF50);
        statusIcon = Icons.check_circle;
        statusText = 'Hoàn thành';
        break;
      case 'cancelled':
        statusColor = const Color(0xFFF44336);
        statusIcon = Icons.cancel;
        statusText = 'Đã hủy';
        break;
      case 'in-progress':
        statusColor = const Color(0xFF2196F3);
        statusIcon = Icons.play_circle;
        statusText = 'Đang thực hiện';
        break;
      default:
        statusColor = const Color(0xFFFF9800);
        statusIcon = Icons.access_time;
        statusText = 'Chờ xử lý';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _showRideDetails(ride),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Header row with fare and status
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${NumberFormat('#,###').format(ride.fareEstimate.toInt())} VNĐ',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor.withOpacity(0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(statusIcon, size: 14, color: statusColor),
                        const SizedBox(width: 4),
                        Text(
                          statusText,
                          style: TextStyle(
                            color: statusColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Routes info
              Row(
                children: [
                  Column(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: Color(0xFF4CAF50),
                          shape: BoxShape.circle,
                        ),
                      ),
                      Container(
                        width: 2,
                        height: 30,
                        color: const Color(0xFFE0E0E0),
                      ),
                      Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF44336),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ride.pickup.address,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1B5E20),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 20),
                        Text(
                          ride.destination.address,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF1B5E20),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              // Footer info
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E8),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              ride.vehicleType == 'bike'
                                  ? Icons.two_wheeler
                                  : Icons.directions_car,
                              size: 14,
                              color: const Color(0xFF2E7D32),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              ride.vehicleType == 'bike' ? 'Xe máy' : 'Ô tô',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF2E7D32),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  Text(
                    _formatDateTime(ride.createdAt.toString()),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _calculateTotalSpent() {
    final total = _rides
        .where((r) => r.status == 'completed')
        .fold(0.0, (sum, ride) => sum + ride.fareEstimate);
    return (total / 1000).round(); // Convert to thousands
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text(
              'Bộ lọc chuyến đi',
              style: TextStyle(
                color: Color(0xFF2E7D32),
                fontWeight: FontWeight.bold,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Trạng thái chuyến đi:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _buildDialogFilterChip('all', 'Tất cả', true),
                    _buildDialogFilterChip('completed', 'Hoàn thành', true),
                    _buildDialogFilterChip('cancelled', 'Đã hủy', true),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Loại phương tiện:',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    _buildDialogFilterChip('all', 'Tất cả', false),
                    _buildDialogFilterChip('bike', 'Xe máy', false),
                    _buildDialogFilterChip('car', 'Ô tô', false),
                  ],
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedFilter = 'all';
                    _selectedVehicleType = 'all';
                  });
                  Navigator.pop(context);
                  _loadRideHistory(refresh: true);
                },
                child: const Text(
                  'Xóa bộ lọc',
                  style: TextStyle(color: Color(0xFF757575)),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _loadRideHistory(refresh: true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4CAF50),
                  foregroundColor: Colors.white,
                ),
                child: const Text('Áp dụng'),
              ),
            ],
          ),
    );
  }

  Widget _buildDialogFilterChip(
    String value,
    String label,
    bool isStatusFilter,
  ) {
    bool isSelected;
    if (isStatusFilter) {
      isSelected = _selectedFilter == value;
    } else {
      isSelected = _selectedVehicleType == value;
    }

    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : const Color(0xFF2E7D32),
          fontWeight: FontWeight.w500,
        ),
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          if (isStatusFilter) {
            _selectedFilter = value;
          } else {
            _selectedVehicleType = value;
          }
        });
      },
      selectedColor: const Color(0xFF4CAF50),
      backgroundColor: Colors.white,
      side: BorderSide(color: const Color(0xFF4CAF50).withOpacity(0.3)),
      showCheckmark: false,
    );
  }

  void _showRideDetails(Ride ride) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              'Chi tiết chuyến #${ride.id.substring(0, 8)}',
              style: const TextStyle(
                color: Color(0xFF2E7D32),
                fontWeight: FontWeight.bold,
              ),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow('Trạng thái', ride.statusText),
                  _buildDetailRow(
                    'Cước phí',
                    '${NumberFormat('#,###').format(ride.fareEstimate.toInt())} VNĐ',
                  ),
                  _buildDetailRow(
                    'Loại xe',
                    ride.vehicleType == 'bike' ? 'Xe máy' : 'Ô tô',
                  ),
                  _buildDetailRow('Khoảng cách', ride.distanceText),
                  _buildDetailRow(
                    'Thời gian tạo',
                    _formatDateTime(ride.createdAt.toString()),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Điểm đón:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(ride.pickup.address),
                  const SizedBox(height: 12),
                  const Text(
                    'Điểm đến:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(ride.destination.address),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Đóng',
                  style: TextStyle(color: Color(0xFF4CAF50)),
                ),
              ),
            ],
          ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF757575),
              ),
            ),
          ),
          const Text(': '),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(color: Color(0xFF1B5E20)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDateTime(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return DateFormat('HH:mm - dd/MM/yyyy').format(date);
    } catch (e) {
      return 'N/A';
    }
  }
}
