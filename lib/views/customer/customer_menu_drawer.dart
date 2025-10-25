import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../auth/login_screen.dart';
import 'profile_screen.dart';
import 'ride_history_screen.dart';
import 'customer_stats_screen.dart';
import 'settings_screen.dart';
import 'support_screen.dart';

class CustomerMenuDrawer extends StatelessWidget {
  const CustomerMenuDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.currentUser;

    return Drawer(
      child: Column(
        children: [
          // Header với thông tin user
          UserAccountsDrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.blue.shade600, Colors.blue.shade400],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            currentAccountPicture: CircleAvatar(
              backgroundColor: Colors.white,
              child: Icon(Icons.person, size: 40, color: Colors.blue.shade600),
            ),
            accountName: Text(
              user?.name ?? 'Khách hàng',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            accountEmail: Text(
              user?.email ?? '',
              style: const TextStyle(fontSize: 14),
            ),
            otherAccountsPictures: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.green,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.verified, color: Colors.white, size: 20),
              ),
            ],
          ),

          // Menu items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildMenuItem(
                  context,
                  icon: Icons.history,
                  title: 'Lịch sử chuyến đi',
                  subtitle: 'Xem các chuyến đã thực hiện',
                  onTap:
                      () =>
                          _navigateToScreen(context, const RideHistoryScreen()),
                ),

                _buildMenuItem(
                  context,
                  icon: Icons.analytics_outlined,
                  title: 'Thống kê cá nhân',
                  subtitle: 'Xem thống kê chi tiết và địa điểm yêu thích',
                  onTap:
                      () => _navigateToScreen(
                        context,
                        const CustomerStatsScreen(),
                      ),
                  iconColor: Colors.purple,
                ),

                _buildMenuItem(
                  context,
                  icon: Icons.person_outline,
                  title: 'Thông tin cá nhân',
                  subtitle: 'Cập nhật hồ sơ của bạn',
                  onTap:
                      () => _navigateToScreen(context, const ProfileScreen()),
                ),

                _buildMenuItem(
                  context,
                  icon: Icons.payment,
                  title: 'Phương thức thanh toán',
                  subtitle: 'Quản lý ví và thẻ',
                  onTap: () => _showComingSoon(context),
                ),

                _buildMenuItem(
                  context,
                  icon: Icons.favorite_border,
                  title: 'Địa điểm yêu thích',
                  subtitle: 'Nhà, công ty, địa điểm thường đi',
                  onTap: () => _showComingSoon(context),
                ),

                _buildMenuItem(
                  context,
                  icon: Icons.settings,
                  title: 'Cài đặt',
                  subtitle: 'Thông báo, bảo mật, ứng dụng',
                  onTap:
                      () => _navigateToScreen(context, const SettingsScreen()),
                ),

                _buildMenuItem(
                  context,
                  icon: Icons.help_outline,
                  title: 'Hỗ trợ',
                  subtitle: 'Trợ giúp và liên hệ',
                  onTap:
                      () => _navigateToScreen(context, const SupportScreen()),
                ),

                const Divider(),

                _buildMenuItem(
                  context,
                  icon: Icons.info_outline,
                  title: 'Về ứng dụng',
                  subtitle: 'Phiên bản 1.0.0',
                  onTap: () => _showAboutDialog(context),
                ),
              ],
            ),
          ),

          // Footer với logout
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: Colors.grey.shade300)),
            ),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _handleLogout(context),
                icon: const Icon(Icons.logout),
                label: const Text('Đăng xuất'),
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
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? iconColor,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (iconColor ?? Colors.blue).withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: iconColor ?? Colors.blue, size: 24),
      ),
      title: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: Colors.grey,
      ),
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    );
  }

  void _navigateToScreen(BuildContext context, Widget screen) {
    Navigator.pop(context); // Close drawer
    Navigator.push(context, MaterialPageRoute(builder: (context) => screen));
  }

  void _showComingSoon(BuildContext context) {
    Navigator.pop(context); // Close drawer
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.info, color: Colors.white),
            const SizedBox(width: 8),
            const Text('Tính năng đang phát triển'),
          ],
        ),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    Navigator.pop(context); // Close drawer
    showAboutDialog(
      context: context,
      applicationName: 'Ride App',
      applicationVersion: '1.0.0',
      applicationIcon: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.blue,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(Icons.directions_car, color: Colors.white, size: 32),
      ),
      children: [
        const Text('Ứng dụng đặt xe tiện lợi và an toàn.'),
        const SizedBox(height: 8),
        const Text('© 2024 Ride App. All rights reserved.'),
      ],
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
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
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Đăng xuất'),
              ),
            ],
          ),
    );

    if (shouldLogout == true) {
      await AuthService.logout();
      if (context.mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }
}
