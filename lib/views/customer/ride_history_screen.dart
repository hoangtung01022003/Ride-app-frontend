import 'package:flutter/material.dart';
import '../../models/ride.dart';
import '../../services/api_service.dart';

class RideHistoryScreen extends StatefulWidget {
  const RideHistoryScreen({super.key});

  @override
  State<RideHistoryScreen> createState() => _RideHistoryScreenState();
}

class _RideHistoryScreenState extends State<RideHistoryScreen> {
  List<Ride> _rides = [];
  bool _isLoading = true;
  String _selectedFilter = 'all'; // all, completed, cancelled
  int _currentPage = 1;
  bool _hasMoreData = true;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _loadRideHistory();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels ==
        _scrollController.position.maxScrollExtent) {
      if (!_isLoading && _hasMoreData) {
        _loadMoreRides();
      }
    }
  }

  Future<void> _loadRideHistory() async {
    setState(() {
      _isLoading = true;
      _currentPage = 1;
      _rides.clear();
    });

    try {
      final response = await ApiService.getRideHistory(
        page: _currentPage,
        limit: 20,
        status: _selectedFilter == 'all' ? null : _selectedFilter,
      );

      print('🔍 [DEBUG] Full response: $response');

      if (response['success'] == true && response['data'] != null) {
        // Fix: Access rides array correctly from response structure
        final Map<String, dynamic> dataMap = response['data'];
        final List<dynamic> ridesData = dataMap['rides'] ?? [];

        print('🔍 [DEBUG] Found ${ridesData.length} rides in response');

        final List<Ride> newRides =
            ridesData
                .map((rideJson) => _parseRideFromHistory(rideJson))
                .toList();

        setState(() {
          _rides = newRides;
          _hasMoreData = newRides.length >= 20;
          _isLoading = false;
        });
      } else {
        print('❌ [DEBUG] Invalid response structure: $response');
        setState(() => _isLoading = false);
      }
    } catch (e) {
      print('Error loading ride history: $e');
      setState(() => _isLoading = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi tải lịch sử: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _loadMoreRides() async {
    setState(() => _isLoading = true);

    try {
      _currentPage++;
      final response = await ApiService.getRideHistory(
        page: _currentPage,
        limit: 20,
        status: _selectedFilter == 'all' ? null : _selectedFilter,
      );

      if (response['success'] == true && response['data'] != null) {
        // Fix: Access rides array correctly from response structure
        final Map<String, dynamic> dataMap = response['data'];
        final List<dynamic> ridesData = dataMap['rides'] ?? [];

        final List<Ride> newRides =
            ridesData
                .map((rideJson) => _parseRideFromHistory(rideJson))
                .toList();

        setState(() {
          _rides.addAll(newRides);
          _hasMoreData = newRides.length >= 20;
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading more rides: $e');
      setState(() => _isLoading = false);
    }
  }

  Ride _parseRideFromHistory(Map<String, dynamic> rideJson) {
    final pickupCoords = rideJson['pickup']['coordinates'];
    final destCoords = rideJson['destination']['coordinates'];

    return Ride.fromJson({
      'id': rideJson['_id'],
      'pickup': {
        'address': rideJson['pickup']['address'] ?? 'Unknown address',
        'latitude':
            pickupCoords != null && pickupCoords.length > 1
                ? pickupCoords[1]?.toDouble() ?? 0.0
                : 0.0,
        'longitude':
            pickupCoords != null && pickupCoords.length > 0
                ? pickupCoords[0]?.toDouble() ?? 0.0
                : 0.0,
      },
      'destination': {
        'address': rideJson['destination']['address'] ?? 'Unknown address',
        'latitude':
            destCoords != null && destCoords.length > 1
                ? destCoords[1]?.toDouble() ?? 0.0
                : 0.0,
        'longitude':
            destCoords != null && destCoords.length > 0
                ? destCoords[0]?.toDouble() ?? 0.0
                : 0.0,
      },
      'customerId':
          rideJson['customerId'] is String
              ? rideJson['customerId']
              : rideJson['customerId']?['_id'] ?? 'unknown',
      'driverId':
          rideJson['driverId'] is String
              ? rideJson['driverId']
              : rideJson['driverId']?['_id'],
      'status': rideJson['status'] ?? 'unknown',
      'fareEstimate':
          (rideJson['fareEstimate'] ?? rideJson['fareFinal'] ?? 0).toDouble(),
      'distance': (rideJson['distance'] ?? 1.0).toDouble() * 1000,
      'duration':
          (rideJson['duration']?['total'] ?? rideJson['totalDuration'] ?? 300),
      'createdAt': rideJson['createdAt'] ?? DateTime.now().toIso8601String(),
      'rideType': rideJson['vehicleType'] ?? 'car',
      'paymentMethod': rideJson['paymentMethod'] ?? 'cash',
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử chuyến đi'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // Filter tabs
          Container(
            color: Colors.blue,
            child: Row(
              children: [
                _buildFilterTab('all', 'Tất cả'),
                _buildFilterTab('completed', 'Hoàn thành'),
                _buildFilterTab('cancelled', 'Đã hủy'),
              ],
            ),
          ),

          // Content
          Expanded(
            child:
                _isLoading && _rides.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : _rides.isEmpty
                    ? _buildEmptyState()
                    : RefreshIndicator(
                      onRefresh: _loadRideHistory,
                      child: ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: _rides.length + (_hasMoreData ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _rides.length) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          return _buildRideCard(_rides[index]);
                        },
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterTab(String value, String label) {
    final isSelected = _selectedFilter == value;
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() => _selectedFilter = value);
          _loadRideHistory();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(8),
              topRight: Radius.circular(8),
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.blue : Colors.white,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history, size: 64, color: Colors.grey.shade400),
          const SizedBox(height: 16),
          Text(
            'Chưa có chuyến đi nào',
            style: TextStyle(
              fontSize: 18,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedFilter == 'all'
                ? 'Các chuyến đi của bạn sẽ hiển thị ở đây'
                : 'Không có chuyến đi ${_selectedFilter == 'completed' ? 'hoàn thành' : 'đã hủy'} nào',
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildRideCard(Ride ride) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: () => _showRideDetails(ride),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header with status and date
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: ride.statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: ride.statusColor.withOpacity(0.3),
                      ),
                    ),
                    child: Text(
                      ride.statusText,
                      style: TextStyle(
                        color: ride.statusColor,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    _formatDate(ride.createdAt.toString()),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Route info
              Row(
                children: [
                  Column(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Container(
                        width: 2,
                        height: 30,
                        color: Colors.grey.shade300,
                      ),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.rectangle,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          ride.pickup.address,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 24),
                        Text(
                          ride.destination.address,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Ride details
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        ride.rideType == 'bike'
                            ? Icons.motorcycle
                            : Icons.directions_car,
                        size: 16,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        ride.rideType == 'bike' ? 'Xe máy' : 'Ô tô',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 16,
                        color: Colors.grey.shade600,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${((ride.duration ?? 300) / 60).toInt()}p',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      Icon(Icons.route, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        '${((ride.distance ?? 1000) / 1000).toStringAsFixed(1)}km',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${ride.fareEstimate.toStringAsFixed(0)} VND',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.blue,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRideDetails(Ride ride) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder:
          (context) => DraggableScrollableSheet(
            initialChildSize: 0.7,
            maxChildSize: 0.9,
            minChildSize: 0.5,
            builder:
                (context, scrollController) => SingleChildScrollView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Chi tiết chuyến đi',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Status
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: ride.statusColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: ride.statusColor.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info, color: ride.statusColor),
                            const SizedBox(width: 8),
                            Text(
                              'Trạng thái: ${ride.statusText}',
                              style: TextStyle(
                                color: ride.statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Route details
                      _buildDetailSection('Thông tin tuyến đường', [
                        _buildDetailRow('Điểm đón', ride.pickup.address),
                        _buildDetailRow('Điểm đến', ride.destination.address),
                        _buildDetailRow(
                          'Khoảng cách',
                          '${((ride.distance ?? 1000) / 1000).toStringAsFixed(1)} km',
                        ),
                        _buildDetailRow(
                          'Thời gian',
                          '${((ride.duration ?? 300) / 60).toInt()} phút',
                        ),
                      ]),

                      const SizedBox(height: 16),

                      // Ride info
                      _buildDetailSection('Thông tin chuyến đi', [
                        _buildDetailRow(
                          'Loại xe',
                          ride.rideType == 'bike' ? 'Xe máy' : 'Ô tô',
                        ),
                        _buildDetailRow(
                          'Cước phí',
                          '${ride.fareEstimate.toStringAsFixed(0)} VND',
                        ),
                        _buildDetailRow(
                          'Thanh toán',
                          ride.paymentMethod == 'cash'
                              ? 'Tiền mặt'
                              : 'Chuyển khoản',
                        ),
                        _buildDetailRow(
                          'Thời gian đặt',
                          _formatDateTime(ride.createdAt.toString()),
                        ),
                      ]),

                      const SizedBox(height: 20),

                      // Actions
                      if (ride.status == 'completed') ...[
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(context);
                              _showReRideDialog(ride);
                            },
                            icon: const Icon(Icons.refresh),
                            label: const Text('Đặt lại chuyến này'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.blue,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
          ),
    );
  }

  Widget _buildDetailSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 14, color: Colors.grey.shade600),
          ),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  void _showReRideDialog(Ride ride) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Đặt lại chuyến đi'),
            content: Text(
              'Bạn có muốn đặt lại chuyến đi từ ${ride.pickup.address} đến ${ride.destination.address}?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context); // Close history screen
                  // Navigate to home with pre-filled locations
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đã điền sẵn địa điểm đặt chuyến'),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                child: const Text('Đặt lại'),
              ),
            ],
          ),
    );
  }

  String _formatDate(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      final now = DateTime.now();
      final difference = now.difference(date).inDays;

      if (difference == 0) {
        return 'Hôm nay';
      } else if (difference == 1) {
        return 'Hôm qua';
      } else if (difference < 7) {
        return '$difference ngày trước';
      } else {
        return '${date.day}/${date.month}/${date.year}';
      }
    } catch (e) {
      return 'N/A';
    }
  }

  String _formatDateTime(String dateStr) {
    try {
      final date = DateTime.parse(dateStr);
      return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')} - ${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'N/A';
    }
  }
}
