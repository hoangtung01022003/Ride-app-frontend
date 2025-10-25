import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/ride.dart';
import '../../services/api_service.dart';

class DriverRideHistoryScreen extends StatefulWidget {
  const DriverRideHistoryScreen({super.key});

  @override
  State<DriverRideHistoryScreen> createState() =>
      _DriverRideHistoryScreenState();
}

class _DriverRideHistoryScreenState extends State<DriverRideHistoryScreen> {
  List<Ride> _rides = [];
  bool _isLoading = false;
  String _selectedFilter = 'all'; // all, completed, cancelled
  DateTimeRange? _selectedDateRange;

  @override
  void initState() {
    super.initState();
    _loadRideHistory();
  }

  Future<void> _loadRideHistory() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Use the correct API endpoint for driver ride history
      final response = await ApiService.getDriverRideHistory(
        status: _selectedFilter == 'all' ? null : _selectedFilter,
        startDate: _selectedDateRange?.start,
        endDate: _selectedDateRange?.end,
      );

      if (response['success'] == true && response['data'] != null) {
        final ridesData = response['data']['rides'] ?? response['data'];
        setState(() {
          _rides =
              (ridesData as List)
                  .map((rideJson) => Ride.fromJson(rideJson))
                  .toList();
        });
        print('✅ Driver ride history loaded: ${_rides.length} rides');
      } else {
        throw Exception(response['message'] ?? 'Failed to load ride history');
      }
    } catch (e) {
      print('❌ Error loading driver ride history: $e');

      if (mounted) {
        String errorMessage = 'Lỗi tải lịch sử';

        if (e.toString().contains('401') || e.toString().contains('403')) {
          errorMessage = 'Phiên đăng nhập hết hạn, vui lòng đăng nhập lại';
        } else if (e.toString().contains('network') ||
            e.toString().contains('Connection')) {
          errorMessage = 'Lỗi kết nối mạng, vui lòng kiểm tra internet';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMessage'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Thử lại',
              textColor: Colors.white,
              onPressed: () => _loadRideHistory(),
            ),
          ),
        );
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Lịch sử chuyến đi'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: _showFilterDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter chips
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('all', 'Tất cả'),
                  const SizedBox(width: 8),
                  _buildFilterChip('completed', 'Hoàn thành'),
                  const SizedBox(width: 8),
                  _buildFilterChip('cancelled', 'Đã hủy'),
                  const SizedBox(width: 16),
                  if (_selectedDateRange != null)
                    Chip(
                      label: Text(
                        '${_formatDate(_selectedDateRange!.start.toString())} - ${_formatDate(_selectedDateRange!.end.toString())}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                      backgroundColor: Colors.green.shade400,
                      deleteIcon: const Icon(
                        Icons.close,
                        size: 16,
                        color: Colors.white,
                      ),
                      onDeleted: () {
                        setState(() {
                          _selectedDateRange = null;
                        });
                        _loadRideHistory();
                      },
                    ),
                ],
              ),
            ),
          ),

          // Statistics card
          if (_rides.isNotEmpty)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.green.shade100, Colors.green.shade50],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.green.withOpacity(0.1),
                    spreadRadius: 0,
                    blurRadius: 10,
                    offset: const Offset(0, 2),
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
                    Colors.green.shade600,
                  ),
                  _buildStatItem(
                    'Hoàn thành',
                    _rides
                        .where((r) => r.status == 'completed')
                        .length
                        .toString(),
                    Icons.check_circle,
                    Colors.green.shade700,
                  ),
                  _buildStatItem(
                    'Đã hủy',
                    _rides
                        .where((r) => r.status == 'cancelled')
                        .length
                        .toString(),
                    Icons.cancel,
                    Colors.red.shade400,
                  ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          // Rides list
          Expanded(
            child:
                _isLoading
                    ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: Colors.green),
                          SizedBox(height: 16),
                          Text('Đang tải lịch sử...'),
                        ],
                      ),
                    )
                    : _rides.isEmpty
                    ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: Colors.green.shade50,
                              borderRadius: BorderRadius.circular(50),
                            ),
                            child: Icon(
                              Icons.history,
                              size: 64,
                              color: Colors.green.shade300,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Chưa có chuyến đi nào',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: Colors.green.shade700,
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
                        ],
                      ),
                    )
                    : RefreshIndicator(
                      color: Colors.green,
                      onRefresh: _loadRideHistory,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _rides.length,
                        itemBuilder: (context, index) {
                          final ride = _rides[index];
                          return _buildRideCard(ride);
                        },
                      ),
                    ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilter == value;
    return FilterChip(
      label: Text(
        label,
        style: TextStyle(
          color: isSelected ? Colors.white : Colors.green.shade700,
          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      selected: isSelected,
      onSelected: (selected) {
        setState(() {
          _selectedFilter = value;
        });
        _loadRideHistory();
      },
      selectedColor: Colors.green,
      backgroundColor: Colors.white,
      side: BorderSide(color: Colors.green.shade300),
      showCheckmark: false,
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
          child: Icon(icon, color: color, size: 28),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildRideCard(Ride ride) {
    Color statusColor;
    IconData statusIcon;

    switch (ride.status) {
      case 'completed':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'cancelled':
        statusColor = Colors.red;
        statusIcon = Icons.cancel;
        break;
      default:
        statusColor = Colors.orange;
        statusIcon = Icons.access_time;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 0,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(statusIcon, color: statusColor, size: 24),
        ),
        title: Text(
          '${ride.fareEstimate.toStringAsFixed(0)} VNĐ',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 16,
                  color: Colors.green.shade600,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    ride.pickup.address,
                    style: const TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(Icons.flag_outlined, size: 16, color: Colors.red.shade400),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    ride.destination.address,
                    style: const TextStyle(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDateTime(ride.createdAt.toString()),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(statusIcon, size: 12, color: statusColor),
                      const SizedBox(width: 4),
                      Text(
                        ride.statusText,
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
          ],
        ),
        trailing: Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: Colors.green.shade400,
        ),
        onTap: () => _showRideDetails(ride),
      ),
    );
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Lọc chuyến đi'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: const Text('Chọn khoảng thời gian'),
                  subtitle:
                      _selectedDateRange != null
                          ? Text(
                            '${_formatDate(_selectedDateRange!.start.toString())} - ${_formatDate(_selectedDateRange!.end.toString())}',
                          )
                          : const Text('Tất cả thời gian'),
                  trailing: const Icon(Icons.date_range),
                  onTap: () async {
                    final dateRange = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime.now().subtract(
                        const Duration(days: 365),
                      ),
                      lastDate: DateTime.now(),
                      initialDateRange: _selectedDateRange,
                    );
                    if (dateRange != null) {
                      setState(() {
                        _selectedDateRange = dateRange;
                      });
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  setState(() {
                    _selectedDateRange = null;
                    _selectedFilter = 'all';
                  });
                  Navigator.pop(context);
                  _loadRideHistory();
                },
                child: const Text('Xóa bộ lọc'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _loadRideHistory();
                },
                child: const Text('Áp dụng'),
              ),
            ],
          ),
    );
  }

  void _showRideDetails(Ride ride) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text('Chi tiết chuyến #${ride.id.substring(0, 8)}'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow('Trạng thái', ride.statusText),
                  _buildDetailRow(
                    'Cước phí',
                    '${ride.fareEstimate.toStringAsFixed(0)} VND',
                  ),
                  _buildDetailRow('Khoảng cách', ride.distanceText),
                  _buildDetailRow(
                    'Thời gian tạo',
                    _formatDateTime(ride.createdAt.toString()),
                  ),
                  const Divider(),
                  const Text(
                    'Điểm đón:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(ride.pickup.address),
                  const SizedBox(height: 8),
                  const Text(
                    'Điểm đến:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  Text(ride.destination.address),
                  if (ride.customerId.isNotEmpty) ...[
                    const Divider(),
                    _buildDetailRow('Khách hàng', ride.customerId),
                  ],
                ],
              ),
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
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const Text(': '),
          Expanded(child: Text(value)),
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
        return DateFormat('dd/MM/yyyy').format(date);
      }
    } catch (e) {
      return 'N/A';
    }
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
