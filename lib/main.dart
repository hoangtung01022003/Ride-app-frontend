import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'services/auth_service.dart';
import 'services/socket_service.dart';
import 'views/auth/login_screen.dart';
import 'views/customer/customer_home_screen.dart';
import 'views/driver/driver_home_screen.dart';
import 'utils/constants.dart';

void main() {
  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Color(AppConstants.primaryColor),
        ),
        useMaterial3: true,
        appBarTheme: const AppBarTheme(centerTitle: true, elevation: 2),
        cardTheme: const CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
      home: const SplashScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  bool _isInitializing = true;
  String _statusMessage = 'Đang khởi tạo ứng dụng...';

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    try {
      if (!mounted) return;

      setState(() {
        _statusMessage = 'Đang kiểm tra kết nối...';
      });

      // Delay nhỏ để UI có thể render
      await Future.delayed(const Duration(milliseconds: 500));

      if (!mounted) return;

      setState(() {
        _statusMessage = 'Đang kiểm tra đăng nhập...';
      });

      // Kiểm tra trạng thái đăng nhập với timeout
      final isLoggedIn = await Future.any([
        AuthService.checkLoginStatus(),
        Future.delayed(
          const Duration(seconds: 5),
          () => false,
        ), // Timeout sau 5s
      ]);

      if (!mounted) return;

      if (isLoggedIn) {
        setState(() {
          _statusMessage = 'Đang kết nối socket...';
        });

        // Kết nối socket với timeout và error handling
        try {
          await Future.any([
            SocketService.connect(),
            Future.delayed(const Duration(seconds: 3)), // Timeout sau 3s
          ]);
        } catch (e) {
          print('Socket connection failed: $e');
          // Tiếp tục mà không cần socket
        }

        if (!mounted) return;

        setState(() {
          _statusMessage = 'Đang điều hướng...';
        });

        // Delay nhỏ để hiển thị message
        await Future.delayed(const Duration(milliseconds: 300));

        if (!mounted) return;

        // Điều hướng dựa trên role của user
        final user = AuthService.currentUser;
        Widget targetScreen;

        if (user?.role == 'customer') {
          targetScreen = const CustomerHomeScreen();
        } else if (user?.role == 'driver') {
          targetScreen = const DriverHomeScreen();
        } else {
          targetScreen = const LoginScreen();
        }

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => targetScreen),
        );
      } else {
        // Chưa đăng nhập
        if (!mounted) return;

        setState(() {
          _statusMessage = 'Chuyển đến đăng nhập...';
        });

        await Future.delayed(const Duration(milliseconds: 500));

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const LoginScreen()),
        );
      }
    } catch (e) {
      print('Error during app initialization: $e');

      if (!mounted) return;

      setState(() {
        _statusMessage = 'Có lỗi xảy ra, đang khởi động lại...';
      });

      await Future.delayed(const Duration(seconds: 1));

      if (!mounted) return;

      // Fallback to login screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isInitializing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // App Logo
            Container(
              height: 150,
              width: 150,
              decoration: BoxDecoration(
                color: Colors.blue,
                borderRadius: BorderRadius.circular(75),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: const Icon(
                Icons.directions_car,
                size: 80,
                color: Colors.white,
              ),
            ),

            const SizedBox(height: 32),

            // App Name
            Text(
              AppConstants.appName,
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.blue.shade800,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              'Ứng dụng đặt xe thông minh',
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(color: Colors.grey.shade600),
            ),

            const SizedBox(height: 48),

            // Loading Indicator với animation
            if (_isInitializing) ...[
              SizedBox(
                width: 200,
                child: LinearProgressIndicator(
                  backgroundColor: Colors.blue.shade100,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.blue),
                ),
              ),

              const SizedBox(height: 16),

              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  _statusMessage,
                  key: ValueKey(_statusMessage),
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 14),
                  textAlign: TextAlign.center,
                ),
              ),
            ],

            // Error handling button
            if (!_isInitializing && mounted) ...[
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _isInitializing = true;
                    _statusMessage = 'Đang thử lại...';
                  });
                  _initializeApp();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
              ),
            ],

            const SizedBox(height: 100),

            // Version Info
            Text(
              'Phiên bản ${AppConstants.appVersion}',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
