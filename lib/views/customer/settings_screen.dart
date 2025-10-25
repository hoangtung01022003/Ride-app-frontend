import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;
  bool _emailNotifications = false;
  bool _locationServices = true;
  bool _darkMode = false;
  String _language = 'vi';
  String _currency = 'VND';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cài đặt'),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: ListView(
        children: [
          // Notifications section
          _buildSection('Thông báo', [
            _buildSwitchTile(
              'Thông báo đẩy',
              'Nhận thông báo về chuyến đi',
              Icons.notifications,
              _pushNotifications,
              (value) => setState(() => _pushNotifications = value),
            ),
            _buildSwitchTile(
              'Thông báo email',
              'Nhận email về ưu đãi và cập nhật',
              Icons.email,
              _emailNotifications,
              (value) => setState(() => _emailNotifications = value),
            ),
          ]),

          // Privacy section
          _buildSection('Quyền riêng tư', [
            _buildSwitchTile(
              'Dịch vụ vị trí',
              'Cho phép ứng dụng truy cập vị trí',
              Icons.location_on,
              _locationServices,
              (value) => setState(() => _locationServices = value),
            ),
          ]),

          // Appearance section
          _buildSection('Giao diện', [
            _buildSwitchTile(
              'Chế độ tối',
              'Sử dụng giao diện tối',
              Icons.dark_mode,
              _darkMode,
              (value) => setState(() => _darkMode = value),
            ),
            _buildDropdownTile(
              'Ngôn ngữ',
              'Chọn ngôn ngữ hiển thị',
              Icons.language,
              _language,
              {'vi': 'Tiếng Việt', 'en': 'English'},
              (value) => setState(() => _language = value!),
            ),
            _buildDropdownTile(
              'Đơn vị tiền tệ',
              'Chọn đơn vị tiền tệ',
              Icons.attach_money,
              _currency,
              {'VND': 'Việt Nam Đồng (VND)', 'USD': 'US Dollar (USD)'},
              (value) => setState(() => _currency = value!),
            ),
          ]),

          // Account section
          _buildSection('Tài khoản', [
            _buildActionTile(
              'Đồng bộ dữ liệu',
              'Đồng bộ dữ liệu với cloud',
              Icons.sync,
              () => _showSyncDialog(),
            ),
            _buildActionTile(
              'Xuất dữ liệu',
              'Tải xuống dữ liệu cá nhân',
              Icons.download,
              () => _showExportDialog(),
            ),
            _buildActionTile(
              'Xóa cache',
              'Xóa dữ liệu tạm thời',
              Icons.cleaning_services,
              () => _showClearCacheDialog(),
            ),
          ]),

          // App info section
          _buildSection('Thông tin ứng dụng', [
            _buildInfoTile('Phiên bản', '1.0.0', Icons.info),
            _buildActionTile(
              'Điều khoản sử dụng',
              'Xem điều khoản và điều kiện',
              Icons.description,
              () => _showTermsDialog(),
            ),
            _buildActionTile(
              'Chính sách bảo mật',
              'Xem chính sách bảo mật',
              Icons.privacy_tip,
              () => _showPrivacyDialog(),
            ),
          ]),

          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.blue,
              letterSpacing: 0.5,
            ),
          ),
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(children: children),
        ),
      ],
    );
  }

  Widget _buildSwitchTile(
    String title,
    String subtitle,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeThumbColor: Colors.blue,
      ),
    );
  }

  Widget _buildDropdownTile(
    String title,
    String subtitle,
    IconData icon,
    String value,
    Map<String, String> options,
    ValueChanged<String?> onChanged,
  ) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: DropdownButton<String>(
        value: value,
        onChanged: onChanged,
        items:
            options.entries.map((entry) {
              return DropdownMenuItem(
                value: entry.key,
                child: Text(entry.value),
              );
            }).toList(),
      ),
    );
  }

  Widget _buildActionTile(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      onTap: onTap,
    );
  }

  Widget _buildInfoTile(String title, String value, IconData icon) {
    return ListTile(
      leading: Icon(icon, color: Colors.blue),
      title: Text(title),
      trailing: Text(
        value,
        style: TextStyle(
          color: Colors.grey.shade600,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  void _showSyncDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Đồng bộ dữ liệu'),
            content: const Text(
              'Đồng bộ dữ liệu với cloud để backup và phục hồi?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('🔄 Đang đồng bộ dữ liệu...'),
                      backgroundColor: Colors.blue,
                    ),
                  );
                },
                child: const Text('Đồng bộ'),
              ),
            ],
          ),
    );
  }

  void _showExportDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Xuất dữ liệu'),
            content: const Text(
              'Tải xuống dữ liệu cá nhân theo định dạng JSON?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('📁 Đang chuẩn bị file tải xuống...'),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
                child: const Text('Xuất'),
              ),
            ],
          ),
    );
  }

  void _showClearCacheDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Xóa cache'),
            content: const Text(
              'Xóa tất cả dữ liệu tạm thời để giải phóng dung lượng?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Hủy'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('🧹 Đã xóa cache thành công'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
                child: const Text('Xóa'),
              ),
            ],
          ),
    );
  }

  void _showTermsDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Điều khoản sử dụng'),
            content: SingleChildScrollView(
              child: Text(
                'Đây là điều khoản sử dụng mẫu...\n\n'
                '1. Chấp nhận điều khoản\n'
                '2. Sử dụng dịch vụ\n'
                '3. Quyền và nghĩa vụ\n'
                '4. Thanh toán\n'
                '5. Bảo mật thông tin\n'
                '...',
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

  void _showPrivacyDialog() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Chính sách bảo mật'),
            content: SingleChildScrollView(
              child: Text(
                'Chính sách bảo mật mẫu...\n\n'
                '1. Thu thập thông tin\n'
                '2. Sử dụng thông tin\n'
                '3. Chia sẻ thông tin\n'
                '4. Bảo mật dữ liệu\n'
                '5. Quyền của người dùng\n'
                '...',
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
}
