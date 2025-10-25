import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';

class CustomerStatsScreen extends StatefulWidget {
  const CustomerStatsScreen({super.key});

  @override
  State<CustomerStatsScreen> createState() => _CustomerStatsScreenState();
}

class _CustomerStatsScreenState extends State<CustomerStatsScreen> {
  bool _isLoading = false;
  Map<String, dynamic> _statsData = {};
  Map<String, dynamic> _favoriteLocations = {};

  @override
  void initState() {
    super.initState();
    _loadCustomerStats();
    _loadFavoriteLocations();
  }

  Future<void> _loadCustomerStats() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      // Add timeout to prevent hanging
      final response = await ApiService.getCustomerStats().timeout(
        const Duration(seconds: 10),
      );

      if (response['success'] == true && response['data'] != null) {
        if (mounted) {
          setState(() {
            _statsData = response['data'];
          });
        }
        print(
          '✅ Customer stats loaded: ${_statsData['overview']?['totalRides'] ?? 0} rides',
        );
      } else {
        throw Exception(response['message'] ?? 'Failed to load customer stats');
      }
    } catch (e) {
      print('❌ Error loading customer stats: $e');

      // Set default stats to prevent empty screen
      if (mounted) {
        setState(() {
          _statsData = {
            'overview': {
              'totalRides': 0,
              'completedRides': 0,
              'cancelledRides': 0,
              'totalSpent': 0,
              'averageRideCost': 0,
              'averageGivenRating': 0.0,
              'givenFeedbacks': 0,
            },
          };
        });

        String errorMessage = 'Lỗi tải thống kê';
        if (e.toString().contains('TimeoutException')) {
          errorMessage = 'Kết nối quá chậm, vui lòng thử lại';
        } else if (e.toString().contains('401') ||
            e.toString().contains('403')) {
          errorMessage = 'Phiên đăng nhập hết hạn, vui lòng đăng nhập lại';
        } else if (e.toString().contains('network') ||
            e.toString().contains('Connection')) {
          errorMessage = 'Lỗi kết nối mạng, vui lòng kiểm tra internet';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMessage'),
            backgroundColor: const Color(0xFFF44336),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Thử lại',
              textColor: Colors.white,
              onPressed: () => _loadCustomerStats(),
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

  Future<void> _loadFavoriteLocations() async {
    if (!mounted) return;

    try {
      // Add timeout to prevent hanging
      final response = await ApiService.getCustomerFavoriteLocations().timeout(
        const Duration(seconds: 10),
      );

      if (response['success'] == true && response['data'] != null) {
        if (mounted) {
          setState(() {
            _favoriteLocations = response['data'];
          });
        }
      }
    } catch (e) {
      print('Error loading favorite locations: $e');
      // Don't show error to user for favorite locations, it's not critical
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thống kê cá nhân'),
        backgroundColor: const Color(0xFF2E7D32), // Material Green 800
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF1F8E9), // Light Green 50
      body: RefreshIndicator(
        color: const Color(0xFF4CAF50),
        onRefresh: () async {
          await Future.wait([_loadCustomerStats(), _loadFavoriteLocations()]);
        },
        child:
            _isLoading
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
                        'Đang tải thống kê...',
                        style: TextStyle(color: Color(0xFF2E7D32)),
                      ),
                    ],
                  ),
                )
                : SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Main overview card
                      _buildMainOverviewCard(),

                      const SizedBox(height: 20),

                      // Stats grid
                      _buildStatsGrid(),

                      const SizedBox(height: 20),

                      // Spending summary
                      _buildSpendingSummaryCard(),

                      const SizedBox(height: 20),

                      // Vehicle preferences
                      if (_statsData['vehicleTypeStats'] != null)
                        _buildVehiclePreferencesCard(),

                      const SizedBox(height: 20),

                      // Recent activity summary (no charts)
                      _buildRecentActivityCard(),

                      const SizedBox(height: 20),

                      // Favorite locations
                      if (_favoriteLocations.isNotEmpty)
                        _buildFavoriteLocationsCard(),
                    ],
                  ),
                ),
      ),
    );
  }

  Widget _buildMainOverviewCard() {
    final overview = _statsData['overview'] ?? {};
    final totalRides = overview['totalRides'] ?? 0;
    final completedRides = overview['completedRides'] ?? 0;
    final completionRate =
        totalRides > 0 ? (completedRides / totalRides * 100) : 0;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF66BB6A), Color(0xFF4CAF50)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF4CAF50).withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.analytics_outlined, color: Colors.white, size: 28),
              SizedBox(width: 12),
              Text(
                'Thống kê tổng quan',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: _buildMainStatItem(
                  'Tổng chuyến',
                  totalRides.toString(),
                  Icons.directions_car_outlined,
                ),
              ),
              Container(
                width: 1,
                height: 50,
                color: Colors.white.withOpacity(0.3),
              ),
              Expanded(
                child: _buildMainStatItem(
                  'Hoàn thành',
                  completedRides.toString(),
                  Icons.check_circle_outline,
                ),
              ),
              Container(
                width: 1,
                height: 50,
                color: Colors.white.withOpacity(0.3),
              ),
              Expanded(
                child: _buildMainStatItem(
                  'Tỷ lệ',
                  '${completionRate.toStringAsFixed(0)}%',
                  Icons.trending_up,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMainStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 28),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.9)),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildStatsGrid() {
    final overview = _statsData['overview'] ?? {};

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.1,
      children: [
        _buildStatCard(
          'Chuyến đã hủy',
          '${overview['cancelledRides'] ?? 0}',
          'chuyến',
          Icons.cancel_outlined,
          const Color(0xFFF44336),
        ),
        _buildStatCard(
          'Đánh giá đã cho',
          '${overview['givenFeedbacks'] ?? 0}',
          'đánh giá',
          Icons.star_outline,
          const Color(0xFFFF9800),
        ),
        _buildStatCard(
          'Đánh giá TB',
          '${(overview['averageGivenRating'] ?? 0.0).toStringAsFixed(1)}',
          '⭐',
          Icons.grade,
          const Color(0xFFFFEB3B),
        ),
        _buildStatCard(
          'Tổng chi tiêu',
          '${NumberFormat('#,###').format(overview['totalSpent'] ?? 0)}',
          'VNĐ',
          Icons.account_balance_wallet_outlined,
          const Color(0xFF2E7D32),
        ),
      ],
    );
  }

  Widget _buildStatCard(
    String label,
    String value,
    String unit,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1B5E20),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            unit,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSpendingSummaryCard() {
    final overview = _statsData['overview'] ?? {};
    final totalSpent = overview['totalSpent'] ?? 0;
    final averageCost = overview['averageRideCost'] ?? 0;

    return Container(
      padding: const EdgeInsets.all(24),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.account_balance_wallet,
                  color: Color(0xFF2E7D32),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Tóm tắt chi tiêu',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B5E20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFE8F5E8),
                        const Color(0xFFC8E6C9),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.money,
                        color: Color(0xFF2E7D32),
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${NumberFormat('#,###').format(totalSpent)}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1B5E20),
                        ),
                      ),
                      const Text(
                        'VNĐ',
                        style: TextStyle(
                          color: Color(0xFF2E7D32),
                          fontSize: 12,
                        ),
                      ),
                      const Text(
                        'Tổng chi tiêu',
                        style: TextStyle(
                          color: Color(0xFF2E7D32),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFE3F2FD),
                        const Color(0xFFBBDEFB),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.receipt_long,
                        color: Color(0xFF1976D2),
                        size: 32,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${NumberFormat('#,###').format(averageCost)}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0D47A1),
                        ),
                      ),
                      const Text(
                        'VNĐ',
                        style: TextStyle(
                          color: Color(0xFF1976D2),
                          fontSize: 12,
                        ),
                      ),
                      const Text(
                        'TB/chuyến',
                        style: TextStyle(
                          color: Color(0xFF1976D2),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVehiclePreferencesCard() {
    final vehicleStats = _statsData['vehicleTypeStats'] as List? ?? [];

    if (vehicleStats.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(24),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.directions_car,
                  color: Color(0xFF2E7D32),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Loại xe ưa thích',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B5E20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ...vehicleStats.map((vehicle) {
            final vehicleType = vehicle['_id'] ?? 'unknown';
            final count = vehicle['count'] ?? 0;
            final totalSpent = vehicle['totalSpent'] ?? 0;
            final isTopChoice = vehicleStats.first == vehicle;

            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color:
                    isTopChoice
                        ? const Color(0xFFE8F5E8)
                        : const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(12),
                border:
                    isTopChoice
                        ? Border.all(color: const Color(0xFF4CAF50), width: 2)
                        : null,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color:
                          vehicleType == 'bike'
                              ? const Color(0xFFFF9800).withOpacity(0.1)
                              : const Color(0xFF2196F3).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      vehicleType == 'bike'
                          ? Icons.two_wheeler
                          : Icons.directions_car,
                      color:
                          vehicleType == 'bike'
                              ? const Color(0xFFFF9800)
                              : const Color(0xFF2196F3),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              vehicleType == 'bike' ? 'Xe máy' : 'Ô tô',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: Color(0xFF1B5E20),
                              ),
                            ),
                            if (isTopChoice) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4CAF50),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'Ưa thích',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$count chuyến • ${NumberFormat('#,###').format(totalSpent)} VNĐ',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRecentActivityCard() {
    final monthlyStats = _statsData['monthlyStats'] as List? ?? [];

    return Container(
      padding: const EdgeInsets.all(24),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.timeline,
                  color: Color(0xFF2E7D32),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Hoạt động gần đây',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B5E20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          if (monthlyStats.isNotEmpty) ...[
            // Show recent months as simple list instead of chart
            ...monthlyStats.take(3).map((month) {
              final ridesCount = month['ridesCount'] ?? 0;
              final totalSpent = month['totalSpent'] ?? 0;
              final monthData = month['_id'] ?? {};
              final monthNum = monthData['month'] ?? 1;
              final year = monthData['year'] ?? 2024;

              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F9FA),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tháng $monthNum/$year',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                        Text(
                          '$ridesCount chuyến đi',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '${NumberFormat('#,###').format(totalSpent)} VNĐ',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF2E7D32),
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text(
                  'Chưa có dữ liệu hoạt động',
                  style: TextStyle(color: Color(0xFF757575)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildFavoriteLocationsCard() {
    final pickups = _favoriteLocations['frequentPickups'] as List? ?? [];
    final destinations =
        _favoriteLocations['frequentDestinations'] as List? ?? [];

    return Container(
      padding: const EdgeInsets.all(24),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.favorite_outline,
                  color: Color(0xFF2E7D32),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Địa điểm thường đi',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B5E20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          if (pickups.isNotEmpty) ...[
            const Text(
              'Điểm đón thường dùng:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF4CAF50),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            ...pickups.take(3).map((location) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E8),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on,
                      size: 20,
                      color: Color(0xFF4CAF50),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        location['address'] ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF1B5E20),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4CAF50),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${location['count']} lần',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],

          if (destinations.isNotEmpty) ...[
            const SizedBox(height: 20),
            const Text(
              'Điểm đến thường dùng:',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFFF44336),
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            ...destinations.take(3).map((location) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.flag, size: 20, color: Color(0xFFF44336)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        location['address'] ?? 'Unknown',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF1B5E20),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF44336),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${location['count']} lần',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],

          if (pickups.isEmpty && destinations.isEmpty) ...[
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: Text(
                  'Chưa có địa điểm yêu thích',
                  style: TextStyle(color: Color(0xFF757575)),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
