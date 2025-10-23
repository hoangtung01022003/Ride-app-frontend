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
  static const int locationUpdateInterval = 5; // seconds

  // App Configuration
  static const String appName = 'RideApp Mongo';
  static const String appVersion = '1.0.0';

  // Environment
  static const bool isDevelopment = true;
  static const bool enableLogging = true;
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
