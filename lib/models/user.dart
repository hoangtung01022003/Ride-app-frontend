class User {
  final String id;
  final String name;
  final String email;
  final String phone;
  final String role;
  final VehicleInfo? vehicleInfo;
  final double? rating; // Thêm field rating
  final DateTime createdAt;
  final DateTime updatedAt;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.phone,
    required this.role,
    this.vehicleInfo,
    this.rating, // Thêm vào constructor
    required this.createdAt,
    required this.updatedAt,
  });

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['_id'] ?? json['id'] ?? '',
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      role: json['role'] ?? 'customer',
      vehicleInfo:
          json['vehicleInfo'] != null
              ? VehicleInfo.fromJson(json['vehicleInfo'])
              : null,
      rating: _parseDouble(json['rating']), // Safe parsing cho rating
      createdAt:
          json['createdAt'] != null
              ? DateTime.parse(json['createdAt'])
              : DateTime.now(),
      updatedAt:
          json['updatedAt'] != null
              ? DateTime.parse(json['updatedAt'])
              : DateTime.now(),
    );
  }

  // Helper method để parse double an toàn
  static double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) {
      return double.tryParse(value);
    }
    return null;
  }

  Map<String, dynamic> toJson() {
    return {
      '_id': id,
      'name': name,
      'email': email,
      'phone': phone,
      'role': role,
      'vehicleInfo': vehicleInfo?.toJson(),
      'rating': rating, // Include rating
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  User copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? role,
    VehicleInfo? vehicleInfo,
    double? rating, // Thêm vào copyWith
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      vehicleInfo: vehicleInfo ?? this.vehicleInfo,
      rating: rating ?? this.rating, // Include rating
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  bool get isDriver => role == 'driver';
  bool get isCustomer => role == 'customer';

  @override
  String toString() {
    return 'User(id: $id, name: $name, email: $email, role: $role)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is User && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}

class VehicleInfo {
  final String vehicleType; // Sửa từ 'type' sang 'vehicleType'
  final String brand;
  final String model;
  final String color;
  final String licensePlate;

  VehicleInfo({
    required this.vehicleType, // Sửa từ 'type' sang 'vehicleType'
    required this.brand,
    required this.model,
    required this.color,
    required this.licensePlate,
  });

  factory VehicleInfo.fromJson(Map<String, dynamic> json) {
    return VehicleInfo(
      vehicleType:
          json['vehicleType'] ?? json['type'] ?? '', // Support cả 2 fields
      brand: json['brand'] ?? '',
      model: json['model'] ?? '',
      color: json['color'] ?? '',
      licensePlate: json['licensePlate'] ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'vehicleType': vehicleType, // Sửa từ 'type' sang 'vehicleType'
      'brand': brand,
      'model': model,
      'color': color,
      'licensePlate': licensePlate,
    };
  }

  VehicleInfo copyWith({
    String? vehicleType, // Sửa từ 'type' sang 'vehicleType'
    String? brand,
    String? model,
    String? color,
    String? licensePlate,
  }) {
    return VehicleInfo(
      vehicleType:
          vehicleType ?? this.vehicleType, // Sửa từ 'type' sang 'vehicleType'
      brand: brand ?? this.brand,
      model: model ?? this.model,
      color: color ?? this.color,
      licensePlate: licensePlate ?? this.licensePlate,
    );
  }

  // Getter để backward compatibility
  String get type => vehicleType;

  @override
  String toString() {
    return 'VehicleInfo(vehicleType: $vehicleType, brand: $brand, model: $model, licensePlate: $licensePlate)';
  }
}
