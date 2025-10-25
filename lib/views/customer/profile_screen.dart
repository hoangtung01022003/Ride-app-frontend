import 'package:flutter/material.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  bool _isEditing = false;
  bool _isLoading = false;
  Map<String, dynamic> _userStats = {};

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
    _loadUserStats();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      // Add timeout to prevent hanging
      final response = await ApiService.getCustomerProfile().timeout(
        const Duration(seconds: 10),
      );

      if (response['success'] == true && response['data'] != null) {
        final userData = response['data'];
        if (mounted) {
          setState(() {
            _nameController.text = userData['name'] ?? '';
            _phoneController.text = userData['phone'] ?? '';
            _emailController.text = userData['email'] ?? '';
          });
        }
      } else {
        // Fallback to local user data
        _loadLocalUserProfile();
      }
    } catch (e) {
      print('Error loading customer profile: $e');
      // Fallback to local user data
      _loadLocalUserProfile();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Không thể tải hồ sơ từ server, sử dụng dữ liệu local',
            ),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 3),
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

  Future<void> _loadUserStats() async {
    if (!mounted) return;

    try {
      // Add timeout to prevent hanging
      final response = await ApiService.getCustomerStats().timeout(
        const Duration(seconds: 10),
      );

      if (response['success'] == true && response['data'] != null) {
        if (mounted) {
          setState(() {
            _userStats = response['data']['overview'] ?? {};
          });
        }
      }
    } catch (e) {
      print('Error loading customer stats: $e');
      // Set default stats
      if (mounted) {
        setState(() {
          _userStats = {
            'totalRides': 0,
            'completedRides': 0,
            'totalSpent': 0,
            'averageGivenRating': 0.0,
          };
        });
      }
    }
  }

  void _loadLocalUserProfile() {
    final user = AuthService.currentUser;
    if (user != null && mounted) {
      setState(() {
        _nameController.text = user.name;
        _phoneController.text = user.phone;
        _emailController.text = user.email;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông tin cá nhân'),
        backgroundColor: const Color(
          0xFF2196F3,
        ), // Blue 500 - đồng bộ với theme
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (!_isEditing)
            IconButton(
              onPressed: () => setState(() => _isEditing = true),
              icon: const Icon(Icons.edit),
            )
          else ...[
            TextButton(
              onPressed: _isLoading ? null : _cancelEditing,
              child: const Text('Hủy', style: TextStyle(color: Colors.white)),
            ),
            TextButton(
              onPressed: _isLoading ? null : _saveProfile,
              child: const Text('Lưu', style: TextStyle(color: Colors.white)),
            ),
          ],
        ],
      ),
      backgroundColor: const Color(
        0xFFE3F2FD,
      ), // Light Blue 50 - đồng bộ với theme
      body:
          _isLoading
              ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Color(0xFF2196F3), // Blue 500 - đồng bộ với theme
                      ),
                    ),
                    SizedBox(height: 16),
                    Text('Đang tải thông tin...'),
                  ],
                ),
              )
              : RefreshIndicator(
                color: const Color(0xFF4CAF50),
                onRefresh: () async {
                  await Future.wait([_loadUserProfile(), _loadUserStats()]);
                },
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        // Avatar section
                        Center(
                          child: Stack(
                            children: [
                              Container(
                                width: 120,
                                height: 120,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    colors: [
                                      Color(0xFF66BB6A),
                                      Color(0xFF4CAF50),
                                    ], // Green 400 to 500
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF4CAF50,
                                      ).withOpacity(0.3),
                                      blurRadius: 20,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.person,
                                  size: 60,
                                  color: Colors.white,
                                ),
                              ),
                              if (_isEditing)
                                Positioned(
                                  bottom: 0,
                                  right: 0,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF2E7D32),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt,
                                      color: Colors.white,
                                      size: 20,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 30),

                        // User info section
                        _buildInfoCard([
                          _buildProfileField(
                            label: 'Họ và tên',
                            controller: _nameController,
                            icon: Icons.person_outline,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Vui lòng nhập họ tên';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          _buildProfileField(
                            label: 'Số điện thoại',
                            controller: _phoneController,
                            icon: Icons.phone_outlined,
                            keyboardType: TextInputType.phone,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Vui lòng nhập số điện thoại';
                              }
                              if (!RegExp(
                                r'^[0-9]{10,11}$',
                              ).hasMatch(value.trim())) {
                                return 'Số điện thoại không hợp lệ';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          _buildProfileField(
                            label: 'Email',
                            controller: _emailController,
                            icon: Icons.email_outlined,
                            keyboardType: TextInputType.emailAddress,
                            enabled: false, // Email thường không cho phép sửa
                          ),
                        ]),

                        const SizedBox(height: 24),

                        // Statistics section
                        _buildStatsCard(),

                        const SizedBox(height: 24),

                        // Additional options
                        _buildOptionsCard(),
                      ],
                    ),
                  ),
                ),
              ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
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
                  Icons.info_outline,
                  color: Color(0xFF2E7D32),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Thông tin cơ bản',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1B5E20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          ...children,
        ],
      ),
    );
  }

  Widget _buildProfileField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      enabled: _isEditing && enabled,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: const Color(0xFF4CAF50)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFF4CAF50), width: 2),
        ),
        filled: !_isEditing || !enabled,
        fillColor: !_isEditing || !enabled ? const Color(0xFFF5F5F5) : null,
        labelStyle: TextStyle(
          color: _isEditing && enabled ? const Color(0xFF4CAF50) : Colors.grey,
        ),
      ),
    );
  }

  Widget _buildStatsCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2196F3), Color(0xFF1976D2)], // Blue gradient
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2196F3).withOpacity(0.3),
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
              Icon(Icons.analytics_outlined, color: Colors.white, size: 24),
              SizedBox(width: 8),
              Text(
                'Thống kê cá nhân',
                style: TextStyle(
                  fontSize: 18,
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
                child: _buildStatItem(
                  'Chuyến đi',
                  '${_userStats['totalRides'] ?? 0}',
                  Icons.directions_car,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white.withOpacity(0.3),
              ),
              Expanded(
                child: _buildStatItem(
                  'Hoàn thành',
                  '${_userStats['completedRides'] ?? 0}',
                  Icons.check_circle,
                ),
              ),
              Container(
                width: 1,
                height: 40,
                color: Colors.white.withOpacity(0.3),
              ),
              Expanded(
                child: _buildStatItem(
                  'Đánh giá',
                  '${(_userStats['averageGivenRating'] ?? 0.0).toStringAsFixed(1)} ⭐',
                  Icons.star,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: Colors.white, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Text(
          label,
          style: TextStyle(fontSize: 12, color: Colors.white.withOpacity(0.8)),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildOptionsCard() {
    return Container(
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE3F2FD), // Light Blue 50
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.settings,
                  color: Color(0xFF1976D2), // Blue 700
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Cài đặt tài khoản',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0D47A1), // Blue 900
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildOptionItem(
            icon: Icons.security,
            title: 'Đổi mật khẩu',
            subtitle: 'Thay đổi mật khẩu đăng nhập',
            onTap: () => _showChangePasswordDialog(),
            color: const Color(0xFF2196F3),
          ),
          _buildOptionItem(
            icon: Icons.verified_user,
            title: 'Xác thực tài khoản',
            subtitle: 'Xác thực danh tính để tăng độ tin cậy',
            onTap: () => _showVerificationDialog(),
            color: const Color(0xFF2196F3),
          ),
          _buildOptionItem(
            icon: Icons.notifications,
            title: 'Cài đặt thông báo',
            subtitle: 'Quản lý thông báo và cảnh báo',
            onTap: () => _showNotificationSettings(),
            color: const Color(0xFF2196F3),
          ),
          _buildOptionItem(
            icon: Icons.delete_outline,
            title: 'Xóa tài khoản',
            subtitle: 'Xóa vĩnh viễn tài khoản và dữ liệu',
            onTap: () => _showDeleteAccountDialog(),
            color: const Color(0xFFF44336),
            dangerous: true,
          ),
        ],
      ),
    );
  }

  Widget _buildOptionItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required Color color,
    bool dangerous = false,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: color),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w500,
          color: dangerous ? color : const Color(0xFF0D47A1), // Blue 900
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(color: Color(0xFF757575)),
      ),
      trailing: Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: color.withOpacity(0.7),
      ),
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
    );
  }

  void _cancelEditing() {
    setState(() => _isEditing = false);
    _loadUserProfile(); // Reset to original values
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      // Prepare update data
      final updateData = {
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        // Note: email is typically not updated via this API
      };

      // Call backend API with timeout to prevent hanging
      final response = await ApiService.updateCustomerProfile(
        updateData,
      ).timeout(const Duration(seconds: 15));

      if (response['success'] == true) {
        // Update local user data if available
        final updatedUserData = response['data'];
        if (updatedUserData != null) {
          // You might want to update AuthService.currentUser here
          print('✅ Profile updated successfully: ${updatedUserData['name']}');
        }

        if (mounted) {
          setState(() {
            _isEditing = false;
            _isLoading = false;
          });

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Cập nhật thông tin thành công'),
              backgroundColor: Color(0xFF4CAF50),
            ),
          );

          // Reload profile data to ensure UI is in sync
          _loadUserProfile();
        }
      } else {
        throw Exception(response['message'] ?? 'Cập nhật thất bại');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);

        String errorMessage = 'Lỗi cập nhật hồ sơ';
        if (e.toString().contains('TimeoutException')) {
          errorMessage = 'Kết nối quá chậm, vui lòng thử lại';
        } else if (e.toString().contains('401') ||
            e.toString().contains('403')) {
          errorMessage = 'Phiên đăng nhập hết hạn, vui lòng đăng nhập lại';
        } else if (e.toString().contains('400')) {
          errorMessage = 'Dữ liệu không hợp lệ, vui lòng kiểm tra lại';
        } else if (e.toString().contains('network') ||
            e.toString().contains('Connection')) {
          errorMessage = 'Lỗi kết nối mạng, vui lòng thử lại';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ $errorMessage'),
            backgroundColor: const Color(0xFFF44336),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'Thử lại',
              textColor: Colors.white,
              onPressed: () => _saveProfile(),
            ),
          ),
        );
      }
    }
  }

  void _showChangePasswordDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Đổi mật khẩu'),
            content: const Text('Tính năng đang phát triển'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đóng'),
              ),
            ],
          ),
    );
  }

  void _showVerificationDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Xác thực tài khoản'),
            content: const Text('Tính năng đang phát triển'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đóng'),
              ),
            ],
          ),
    );
  }

  void _showNotificationSettings() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Cài đặt thông báo'),
            content: const Text('Tính năng đang phát triển'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Đóng'),
              ),
            ],
          ),
    );
  }

  void _showDeleteAccountDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Xóa tài khoản'),
            content: const Text(
              'Bạn có chắc chắn muốn xóa tài khoản? '
              'Hành động này không thể hoàn tác.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF44336),
                ),
                child: const Text('Xóa'),
              ),
            ],
          ),
    );
  }
}
