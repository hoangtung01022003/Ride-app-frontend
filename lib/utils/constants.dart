class AppConfig {
  // API Configuration - Sử dụng 10.0.2.2 cho Android Emulator
  // 10.0.2.2 là IP đặc biệt trỏ tới localhost của máy host
  static const String apiBaseUrl = 'http://10.0.2.2:5000/api';
  static const String socketUrl = 'http://10.0.2.2:5000';

  // API Endpoints
  static const String loginEndpoint = '/auth/login';
  static const String registerEndpoint = '/auth/register';
  static const String profileEndpoint = '/auth/me';
  static const String ridesEndpoint = '/rides';

  // Socket Events
  static const String rideCreated = 'ride_created';
  static const String rideAccepted = 'ride_accepted';
  static const String rideStatusChanged = 'ride_status_changed';
  static const String rideCancelled = 'ride_cancelled';
  static const String rideCompleted = 'ride_completed';
  static const String rideNoLongerAvailable = 'ride_no_longer_available';

  // SharedPreferences Keys
  static const String tokenKey = 'auth_token';
  static const String userKey = 'user_data';
  static const String roleKey = 'user_role';

  // Map Configuration
  static const double defaultZoom = 15.0;
  static const int locationUpdateInterval =
      15; // Tăng lên 15s để giảm tải server

  // Socket Configuration - Optimized for better performance
  static const int socketTimeout = 10000; // Tăng lên 10 seconds
  static const int socketReconnectionDelay = 3000; // Tăng lên 3 seconds
  static const int socketMaxReconnectAttempts = 3; // Giảm xuống 3 attempts
  static const int socketHeartbeatInterval = 45000; // Tăng lên 45 seconds

  // Performance Configuration - Giảm buffer overflow
  static const int maxImageBuffers = 2; // Giảm xuống 2 buffers
  static const int imageCompressionQuality = 60; // Giảm xuống 60% quality
  static const bool enableDebugLogging = true;
  static const bool enableSocketLogging = false; // Tắt để giảm spam logs

  // Network Configuration - Timeout optimization
  static const int httpTimeout = 20000; // Tăng lên 20 seconds
  static const int connectionRetryDelay = 5000; // Tăng lên 5 seconds
  static const int maxRetryAttempts = 2; // Giảm xuống 2 attempts

  // App Configuration
  static const String appName = 'RideApp Mongo';
  static const String appVersion = '1.0.0';

  // Environment
  static const bool isDevelopment = true;
  static const bool enableLogging = true;

  // UI Performance - Reduce image processing
  static const bool enableAnimations = true;
  static const int animationDuration = 200; // Giảm xuống 200ms
  static const double cacheImageSize = 50.0; // Giảm cache size

  // Memory Management
  static const int maxCacheSize = 100; // Limit cache entries
  static const bool enableMemoryOptimization = true;
  static const int garbageCollectionInterval = 30000; // 30 seconds
}

class AppConstants {
  // API Configuration - sử dụng từ AppConfig
  static String get baseUrl => AppConfig.apiBaseUrl;
  static String get socketUrl => AppConfig.socketUrl;

  // API Endpoints
  static String get loginEndpoint => AppConfig.loginEndpoint;
  static String get registerEndpoint => AppConfig.registerEndpoint;
  static String get profileEndpoint => AppConfig.profileEndpoint;
  static String get ridesEndpoint => AppConfig.ridesEndpoint;

  // Socket Events
  static String get rideCreated => AppConfig.rideCreated;
  static String get rideAccepted => AppConfig.rideAccepted;
  static String get rideStatusChanged => AppConfig.rideStatusChanged;
  static String get rideCancelled => AppConfig.rideCancelled;
  static String get rideCompleted => AppConfig.rideCompleted;
  static String get rideNoLongerAvailable => AppConfig.rideNoLongerAvailable;

  // SharedPreferences Keys
  static String get tokenKey => AppConfig.tokenKey;
  static String get userKey => AppConfig.userKey;
  static String get roleKey => AppConfig.roleKey;

  // Map Configuration
  static double get defaultZoom => AppConfig.defaultZoom;
  static int get locationUpdateInterval => AppConfig.locationUpdateInterval;

  // App Configuration
  static String get appName => AppConfig.appName;
  static String get appVersion => AppConfig.appVersion;

  // Ride Types
  static const List<String> rideTypes = ['motorbike', 'car', 'taxi'];
  static const List<String> paymentMethods = ['cash', 'momo', 'banking'];

  // Colors
  static const int primaryColor = 0xFF2196F3;
  static const int secondaryColor = 0xFF4CAF50;
  static const int errorColor = 0xFFF44336;
  static const int warningColor = 0xFFFF9800;
}
