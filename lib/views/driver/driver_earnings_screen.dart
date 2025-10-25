import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';

class DriverEarningsScreen extends StatefulWidget {
  const DriverEarningsScreen({super.key});

  @override
  State<DriverEarningsScreen> createState() => _DriverEarningsScreenState();
}

class _DriverEarningsScreenState extends State<DriverEarningsScreen> {
  bool _isLoading = false;
  Map<String, dynamic> _earningsData = {};
  String _selectedPeriod = 'today'; // today, week, month, year
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _loadEarningsData();
  }

  Future<void> _loadEarningsData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Use the correct API endpoint for driver earnings
      final response = await ApiService.getDriverDetailedEarnings(
        period: _selectedPeriod,
        date: _selectedDate,
      );

      if (response['success'] == true && response['data'] != null) {
        final summaryData = response['data']['summary'];

        setState(() {
          _earningsData =
              response['data']['summary'] ?? {}; // Use summary data instead

          // Map backend field names to frontend expectations
          _earningsData['averagePerRide'] =
              _earningsData['averageEarningPerRide'] ?? 0;
          _earningsData['totalEarnings'] = _earningsData['totalEarnings'] ?? 0;
          _earningsData['totalRides'] = _earningsData['totalRides'] ?? 0;

          // Set default values for missing fields
          _earningsData['onlineHours'] = _earningsData['onlineHours'] ?? 8.0;
          _earningsData['earningsPerHour'] =
              _earningsData['totalEarnings'] != null &&
                      _earningsData['totalEarnings'] > 0 &&
                      _earningsData['onlineHours'] != null
                  ? (_earningsData['totalEarnings'] /
                      _earningsData['onlineHours'])
                  : 0;
        });
      } else {
        // Set empty data to show 0 values
        setState(() {
          _earningsData = {
            'totalEarnings': 0,
            'totalRides': 0,
            'averagePerRide': 0,
            'onlineHours': 8.0,
            'earningsPerHour': 0,
          };
        });

        // Show info message instead of error
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'ℹ️ Chưa có dữ liệu thu nhập cho ${_getPeriodText().toLowerCase()}',
              ),
              backgroundColor: Colors.blue,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }
    } catch (e) {
      // Set empty data
      setState(() {
        _earningsData = {
          'totalEarnings': 0,
          'totalRides': 0,
          'averagePerRide': 0,
          'onlineHours': 8.0,
          'earningsPerHour': 0,
        };
      });

      if (mounted) {
        String errorMessage = 'Lỗi tải dữ liệu thu nhập';

        if (e.toString().contains('401') || e.toString().contains('403')) {
          errorMessage = 'Phiên đăng nhập hết hạn, vui lòng đăng nhập lại';
        } else if (e.toString().contains('network') ||
            e.toString().contains('Connection')) {
          errorMessage = 'Lỗi kết nối mạng, vui lòng kiểm tra internet';
        } else if (e.toString().contains('500')) {
          errorMessage = 'Lỗi server, vui lòng thử lại sau';
        } else {
          errorMessage = 'Chưa có dữ liệu thu nhập cho thời gian này';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMessage'),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Thử lại',
              textColor: Colors.white,
              onPressed: () => _loadEarningsData(),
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
        title: const Text('Thu nhập'),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _loadEarningsData,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Period selector
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.grey.withOpacity(0.1),
                      spreadRadius: 0,
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Chọn thời gian',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(child: _buildPeriodButton('today', 'Hôm nay')),
                        const SizedBox(width: 8),
                        Expanded(child: _buildPeriodButton('week', 'Tuần')),
                        const SizedBox(width: 8),
                        Expanded(child: _buildPeriodButton('month', 'Tháng')),
                        const SizedBox(width: 8),
                        Expanded(child: _buildPeriodButton('year', 'Năm')),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              if (_isLoading)
                Container(
                  height: 300,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(color: Colors.green),
                        SizedBox(height: 16),
                        Text('Đang tải dữ liệu...'),
                      ],
                    ),
                  ),
                )
              else ...[
                // Total earnings card - Main highlight
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.green.shade400, Colors.green.shade600],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.green.withOpacity(0.3),
                        spreadRadius: 0,
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 40,
                        color: Colors.white,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Tổng thu nhập',
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.white70,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${NumberFormat('#,###').format(_earningsData['totalEarnings'] ?? 0)} VNĐ',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _getPeriodText(),
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Statistics grid
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.1,
                  children: [
                    _buildStatCard(
                      'Số chuyến',
                      '${_earningsData['totalRides'] ?? 0}',
                      'chuyến',
                      Icons.directions_car_outlined,
                      Colors.blue,
                    ),
                    _buildStatCard(
                      'Thu nhập/chuyến',
                      '${NumberFormat('#,###').format(_earningsData['averagePerRide'] ?? 0)}',
                      'VNĐ',
                      Icons.trending_up_outlined,
                      Colors.orange,
                    ),
                    _buildStatCard(
                      'Giờ online',
                      '${(_earningsData['onlineHours'] ?? 0).toStringAsFixed(1)}',
                      'giờ',
                      Icons.access_time_outlined,
                      Colors.purple,
                    ),
                    _buildStatCard(
                      'Thu nhập/giờ',
                      '${NumberFormat('#,###').format(_earningsData['earningsPerHour'] ?? 0)}',
                      'VNĐ',
                      Icons.schedule_outlined,
                      Colors.teal,
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // Performance tip card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blue.shade100),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.lightbulb_outline,
                              color: Colors.blue.shade600,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Mẹo tăng thu nhập',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.blue.shade800,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _buildTipItem(
                        'Hoạt động vào giờ cao điểm (7-9h, 17-19h)',
                      ),
                      _buildTipItem('Tập trung ở khu vực đông đúc'),
                      _buildTipItem('Duy trì đánh giá cao từ khách hàng'),
                      _buildTipItem('Sẵn sàng nhận chuyến xa để tăng thu nhập'),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPeriodButton(String value, String label) {
    final isSelected = _selectedPeriod == value;
    return GestureDetector(
      onTap: () {
        if (_selectedPeriod != value) {
          setState(() {
            _selectedPeriod = value;
          });
          _loadEarningsData();
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? Colors.green : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? Colors.green : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey.shade700,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            fontSize: 14,
          ),
        ),
      ),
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
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 0,
            blurRadius: 10,
            offset: const Offset(0, 2),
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
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            unit,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildTipItem(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(top: 6, right: 12),
            decoration: BoxDecoration(
              color: Colors.blue.shade400,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 14,
                color: Colors.blue.shade700,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getPeriodText() {
    switch (_selectedPeriod) {
      case 'today':
        return 'Hôm nay ${DateFormat('dd/MM/yyyy').format(_selectedDate)}';
      case 'week':
        return 'Tuần này';
      case 'month':
        return 'Tháng ${_selectedDate.month}/${_selectedDate.year}';
      case 'year':
        return 'Năm ${_selectedDate.year}';
      default:
        return '';
    }
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );

    if (date != null) {
      setState(() {
        _selectedDate = date;
      });
      _loadEarningsData();
    }
  }
}
