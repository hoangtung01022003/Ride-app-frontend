import 'package:flutter/material.dart';
import '../../services/api_service.dart';

class DriverStatsScreen extends StatefulWidget {
  const DriverStatsScreen({super.key});

  @override
  State<DriverStatsScreen> createState() => _DriverStatsScreenState();
}

class _DriverStatsScreenState extends State<DriverStatsScreen> {
  bool _isLoading = false;
  Map<String, dynamic> _statsData = {};

  @override
  void initState() {
    super.initState();
    _loadDriverStats();
  }

  Future<void> _loadDriverStats() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final response = await ApiService.getDriverStats();

      if (response['success'] == true && response['data'] != null) {
        setState(() {
          _statsData = response['data'];
        });
        print(
          '✅ Driver stats loaded: ${_statsData['overview']['totalRides']} rides',
        );
      } else {
        throw Exception(response['message'] ?? 'Failed to load driver stats');
      }
    } catch (e) {
      print('❌ Error loading driver stats: $e');

      if (mounted) {
        String errorMessage = 'Lỗi tải thống kê';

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
              onPressed: () => _loadDriverStats(),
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
        title: const Text('Thống kê tài xế'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: RefreshIndicator(
        onRefresh: _loadDriverStats,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child:
              _isLoading
                  ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: CircularProgressIndicator(),
                    ),
                  )
                  : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Overview stats
                      _buildOverviewCard(),

                      const SizedBox(height: 16),

                      // Performance metrics
                      _buildPerformanceCard(),

                      const SizedBox(height: 16),

                      // Earnings summary
                      _buildEarningsCard(),

                      const SizedBox(height: 16),

                      // Vehicle type stats
                      if (_statsData['vehicleTypeStats'] != null)
                        _buildVehicleStatsCard(),

                      const SizedBox(height: 16),

                      // Monthly trends
                      if (_statsData['monthlyStats'] != null)
                        _buildMonthlyTrendsCard(),

                      const SizedBox(height: 16),

                      // Top routes
                      if (_statsData['topRoutes'] != null)
                        _buildTopRoutesCard(),
                    ],
                  ),
        ),
      ),
    );
  }

  Widget _buildOverviewCard() {
    final overview = _statsData['overview'] ?? {};

    return Card(
      color: Colors.green.shade50,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.dashboard, color: Colors.green.shade600),
                const SizedBox(width: 8),
                Text(
                  'Tổng quan hoạt động',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.green.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Tổng chuyến đi',
                    (overview['totalRides'] ?? 0).toString(),
                    Icons.directions_car,
                    Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    'Hoàn thành',
                    (overview['completedRides'] ?? 0).toString(),
                    Icons.check_circle,
                    Colors.green,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildStatItem(
                    'Đã hủy',
                    (overview['cancelledRides'] ?? 0).toString(),
                    Icons.cancel,
                    Colors.red,
                  ),
                ),
                Expanded(
                  child: _buildStatItem(
                    'Tỷ lệ hoàn thành',
                    '${(overview['completionRate'] ?? 0).toStringAsFixed(1)}%',
                    Icons.trending_up,
                    Colors.orange,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPerformanceCard() {
    final overview = _statsData['overview'] ?? {};

    return Card(
      color: Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.speed, color: Colors.blue.shade600),
                const SizedBox(width: 8),
                Text(
                  'Hiệu suất',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Rating
            if (overview['averageRating'] != null &&
                overview['averageRating'] > 0) ...[
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.star, color: Colors.amber.shade600, size: 32),
                    const SizedBox(width: 12),
                    Column(
                      children: [
                        Text(
                          '${overview['averageRating'].toStringAsFixed(1)}',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: Colors.amber.shade800,
                          ),
                        ),
                        Text(
                          'Đánh giá trung bình',
                          style: TextStyle(
                            color: Colors.amber.shade700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Other performance metrics
            Row(
              children: [
                Expanded(
                  child: _buildMetricItem(
                    'Thời gian phản hồi',
                    '${(overview['averageResponseTime'] ?? 0).toStringAsFixed(1)}s',
                    Colors.blue,
                  ),
                ),
                Expanded(
                  child: _buildMetricItem(
                    'Tỷ lệ chấp nhận',
                    '${(overview['acceptanceRate'] ?? 0).toStringAsFixed(1)}%',
                    Colors.green,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEarningsCard() {
    final overview = _statsData['overview'] ?? {};

    return Card(
      color: Colors.purple.shade50,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.account_balance_wallet,
                  color: Colors.purple.shade600,
                ),
                const SizedBox(width: 8),
                Text(
                  'Thu nhập',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Colors.purple.shade800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Total earnings
            Center(
              child: Column(
                children: [
                  Text(
                    '${(overview['totalEarnings'] ?? 0).toStringAsFixed(0)} VND',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: Colors.purple.shade800,
                    ),
                  ),
                  Text(
                    'Tổng thu nhập',
                    style: TextStyle(
                      color: Colors.purple.shade600,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _buildMetricItem(
                    'Thu nhập/chuyến',
                    '${(overview['averageEarningsPerRide'] ?? 0).toStringAsFixed(0)} VND',
                    Colors.purple,
                  ),
                ),
                Expanded(
                  child: _buildMetricItem(
                    'Thu nhập/giờ',
                    '${(overview['averageEarningsPerHour'] ?? 0).toStringAsFixed(0)} VND',
                    Colors.indigo,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVehicleStatsCard() {
    final vehicleStats = _statsData['vehicleTypeStats'] as List? ?? [];

    if (vehicleStats.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Thống kê theo loại xe',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            ...vehicleStats.map((vehicle) {
              final vehicleType = vehicle['_id'] ?? 'unknown';
              final rides = vehicle['rides'] ?? 0;
              final earnings = vehicle['earnings'] ?? 0;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        vehicleType == 'bike'
                            ? Icons.motorcycle
                            : Icons.directions_car,
                        color:
                            vehicleType == 'bike' ? Colors.orange : Colors.blue,
                        size: 32,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              vehicleType == 'bike' ? 'Xe máy' : 'Ô tô',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              '$rides chuyến',
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${earnings.toStringAsFixed(0)} VND',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildMonthlyTrendsCard() {
    final monthlyStats = _statsData['monthlyStats'] as List? ?? [];

    if (monthlyStats.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Xu hướng 6 tháng gần nhất',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            SizedBox(
              height: 200,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children:
                      monthlyStats.map<Widget>((month) {
                        final rides = month['rides'] ?? 0;
                        final earnings = month['earnings'] ?? 0;
                        final monthData = month['_id'] ?? {};
                        final monthNum = monthData['month'] ?? 1;
                        final year = monthData['year'] ?? 2024;

                        final maxRides = monthlyStats.fold<int>(
                          0,
                          (max, m) =>
                              (m['rides'] ?? 0) > max ? (m['rides'] ?? 0) : max,
                        );
                        final height =
                            maxRides > 0 ? (rides / maxRides * 150) + 20 : 20.0;

                        return Container(
                          width: 60,
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          child: Column(
                            children: [
                              Text(
                                '${earnings.toStringAsFixed(0)}',
                                style: const TextStyle(fontSize: 8),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                height: height,
                                decoration: BoxDecoration(
                                  color: Colors.green.shade400,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$monthNum/$year',
                                style: const TextStyle(fontSize: 10),
                              ),
                              Text(
                                '$rides chuyến',
                                style: const TextStyle(fontSize: 8),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopRoutesCard() {
    final topRoutes = _statsData['topRoutes'] as List? ?? [];

    if (topRoutes.isEmpty) return const SizedBox.shrink();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tuyến đường thường đi',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            ...topRoutes.take(5).map((route) {
              final from = route['pickup'] ?? 'Unknown';
              final to = route['destination'] ?? 'Unknown';
              final count = route['count'] ?? 0;
              final earnings = route['totalEarnings'] ?? 0;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.route, size: 16, color: Colors.blue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '$from → $to',
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '$count chuyến',
                            style: TextStyle(
                              color: Colors.grey.shade600,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '${earnings.toStringAsFixed(0)} VND',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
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
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 24),
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildMetricItem(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(fontSize: 12, color: color.withOpacity(0.7)),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
