import 'package:flutter/material.dart';
import 'dart:async';
import '../plugins/map4d_plugin.dart';
import '../models/ride.dart';
import '../services/auth_service.dart';

class LocationSearchDialog extends StatefulWidget {
  final String title;
  final String initialQuery;
  final Function(RideLocation) onLocationSelected;

  const LocationSearchDialog({
    super.key,
    required this.title,
    this.initialQuery = '',
    required this.onLocationSelected,
  });

  @override
  State<LocationSearchDialog> createState() => _LocationSearchDialogState();
}

class _LocationSearchDialogState extends State<LocationSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  List<Map<String, dynamic>> _searchResults = [];
  List<Map<String, dynamic>> _suggestions = [];
  bool _isSearching = false;
  bool _showSuggestions = true;
  Timer? _debounceTimer;
  double? _currentLat;
  double? _currentLng;

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery;
    _initializeLocation();
    _loadInitialData();

    // Auto focus on search field
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _initializeLocation() async {
    try {
      final locationData = await AuthService.getCurrentUserLocation();
      if (locationData != null && mounted) {
        setState(() {
          _currentLat = locationData['lat'];
          _currentLng = locationData['lng'];
        });
      }
    } catch (e) {
      print('Error getting current location: $e');
    }
  }

  Future<void> _loadInitialData() async {
    if (widget.initialQuery.isNotEmpty) {
      _performSearch(widget.initialQuery);
    } else {
      _loadRecentAndFavorites();
    }
  }

  Future<void> _loadRecentAndFavorites() async {
    try {
      final recentAndFavorites = await Map4DPlugin.instance
          .getAutocompleteSuggestions(
            '',
            currentLat: _currentLat,
            currentLng: _currentLng,
          );

      if (mounted) {
        setState(() {
          _searchResults = recentAndFavorites;
          _showSuggestions = true;
        });
      }
    } catch (e) {
      print('Error loading recent and favorites: $e');
    }
  }

  void _onSearchChanged(String query) {
    // Cancel previous timer
    _debounceTimer?.cancel();

    if (query.trim().isEmpty) {
      _loadRecentAndFavorites();
      return;
    }

    // Show immediate suggestions for quick feedback
    _getAutocompleteSuggestions(query);

    // Debounce search for full results
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted && _searchController.text == query) {
        _performSearch(query);
      }
    });
  }

  Future<void> _getAutocompleteSuggestions(String query) async {
    try {
      final suggestions = await Map4DPlugin.instance.getAutocompleteSuggestions(
        query,
        currentLat: _currentLat,
        currentLng: _currentLng,
      );

      if (mounted) {
        setState(() {
          _suggestions = suggestions;
          _showSuggestions = true;
        });
      }
    } catch (e) {
      print('Error getting autocomplete suggestions: $e');
    }
  }

  Future<void> _performSearch(String query) async {
    if (!mounted) return;

    setState(() {
      _isSearching = true;
      _showSuggestions = false;
    });

    try {
      final results = await Map4DPlugin.instance.searchPlaces(
        query,
        currentLat: _currentLat,
        currentLng: _currentLng,
        limit: 15,
      );

      if (mounted) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSearching = false;
        });
        _showErrorSnackBar('Lỗi tìm kiếm: ${e.toString()}');
      }
    }
  }

  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  void _selectLocation(Map<String, dynamic> locationData) {
    // Handle template suggestions
    if (locationData['isTemplate'] == true) {
      final templateQuery = locationData['address'].replaceAll(' gần đây', '');
      _searchController.text = templateQuery;
      _performSearch(templateQuery);
      return;
    }

    // Handle normal location selection
    final location = RideLocation(
      address: locationData['address'],
      latitude: locationData['latitude'],
      longitude: locationData['longitude'],
    );

    widget.onLocationSelected(location);
  }

  Widget _buildSearchHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        children: [
          // Title and close button
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.grey),
                onPressed: () => Navigator.pop(context),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Search field with Grab-style design
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color:
                    _searchFocusNode.hasFocus
                        ? Colors.blue
                        : Colors.grey.shade300,
                width: _searchFocusNode.hasFocus ? 2 : 1,
              ),
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              decoration: InputDecoration(
                hintText: 'Nhập tên đường, địa điểm...',
                hintStyle: TextStyle(color: Colors.grey.shade600),
                prefixIcon: Icon(
                  Icons.search,
                  color:
                      _searchFocusNode.hasFocus
                          ? Colors.blue
                          : Colors.grey.shade600,
                ),
                suffixIcon:
                    _searchController.text.isNotEmpty
                        ? IconButton(
                          icon: const Icon(Icons.clear, color: Colors.grey),
                          onPressed: () {
                            _searchController.clear();
                            _loadRecentAndFavorites();
                            _searchFocusNode.requestFocus();
                          },
                        )
                        : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
              style: const TextStyle(fontSize: 16),
              onChanged: _onSearchChanged,
              onSubmitted: _performSearch,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          // Use current location button
          Expanded(
            child: _buildQuickActionButton(
              icon: Icons.my_location,
              label: 'Vị trí hiện tại',
              color: Colors.blue,
              onTap: () async {
                try {
                  final locationData =
                      await AuthService.getCurrentUserLocation();
                  if (locationData != null) {
                    final address = await Map4DPlugin.instance
                        .getAddressFromCoordinates(
                          locationData['lat'],
                          locationData['lng'],
                        );

                    final location = RideLocation(
                      address: address,
                      latitude: locationData['lat'],
                      longitude: locationData['lng'],
                    );

                    widget.onLocationSelected(location);
                  }
                } catch (e) {
                  _showErrorSnackBar('Không thể lấy vị trí hiện tại');
                }
              },
            ),
          ),

          const SizedBox(width: 12),

          // Choose on map button
          Expanded(
            child: _buildQuickActionButton(
              icon: Icons.map,
              label: 'Chọn trên bản đồ',
              color: Colors.green,
              onTap: () {
                Navigator.pop(context);
                // This will trigger map selection mode in the parent
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Chạm vào bản đồ để chọn vị trí'),
                    backgroundColor: Colors.green,
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActionButton({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsList() {
    if (_isSearching) {
      return const Expanded(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Đang tìm kiếm...', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    if (_showSuggestions && _suggestions.isNotEmpty) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Text(
                'Gợi ý tìm kiếm',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: _suggestions.length,
                itemBuilder:
                    (context, index) =>
                        _buildLocationItem(_suggestions[index], true),
              ),
            ),
          ],
        ),
      );
    }

    if (_searchResults.isEmpty) {
      return Expanded(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.search_off, size: 64, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              Text(
                _searchController.text.isEmpty
                    ? 'Nhập từ khóa để tìm kiếm'
                    : 'Không tìm thấy địa điểm nào',
                style: TextStyle(fontSize: 16, color: Colors.grey.shade600),
              ),
              if (_searchController.text.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Thử tìm kiếm với từ khóa khác',
                  style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Text(
              _searchController.text.isEmpty
                  ? 'Gần đây & Yêu thích'
                  : 'Kết quả tìm kiếm',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: _searchResults.length,
              itemBuilder:
                  (context, index) =>
                      _buildLocationItem(_searchResults[index], false),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationItem(Map<String, dynamic> item, bool isSuggestion) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _selectLocation(item),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // Icon based on type
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: _getIconColor(item['type']).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _getIconData(item['icon'] ?? item['type']),
                    color: _getIconColor(item['type']),
                    size: 20,
                  ),
                ),

                const SizedBox(width: 12),

                // Address and details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item['address'],
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color:
                              item['isTemplate'] == true
                                  ? Colors.blue
                                  : Colors.black87,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),

                      if (item['type'] != null && !isSuggestion) ...[
                        const SizedBox(height: 4),
                        Text(
                          _getTypeLabel(item['type']),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],

                      // Show distance if available
                      if (_currentLat != null &&
                          _currentLng != null &&
                          !isSuggestion) ...[
                        const SizedBox(height: 4),
                        Text(
                          _getDistanceText(item),
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                // Arrow or action icon
                Icon(
                  item['isTemplate'] == true
                      ? Icons.search
                      : Icons.arrow_forward_ios,
                  color: Colors.grey.shade400,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _getIconData(String? iconType) {
    switch (iconType) {
      case 'my_location':
      case 'current_location':
        return Icons.my_location;
      case 'home':
        return Icons.home;
      case 'work':
        return Icons.work;
      case 'hospital':
        return Icons.local_hospital;
      case 'school':
        return Icons.school;
      case 'shopping':
      case 'store':
        return Icons.shopping_cart;
      case 'restaurant':
        return Icons.restaurant;
      case 'hotel':
        return Icons.hotel;
      case 'airport':
        return Icons.flight;
      case 'bridge':
        return Icons.badge;
      case 'beach':
        return Icons.beach_access;
      case 'temple':
        return Icons.temple_buddhist;
      case 'market':
        return Icons.store;
      case 'bank':
        return Icons.account_balance;
      case 'search':
        return Icons.search;
      default:
        return Icons.place;
    }
  }

  Color _getIconColor(String? type) {
    switch (type) {
      case 'current_location':
        return Colors.blue;
      case 'home':
        return Colors.green;
      case 'work':
        return Colors.orange;
      case 'hospital':
        return Colors.red;
      case 'school':
        return Colors.purple;
      case 'restaurant':
        return Colors.brown;
      case 'hotel':
        return Colors.indigo;
      case 'airport':
        return Colors.cyan;
      case 'suggestion':
        return Colors.blue;
      default:
        return Colors.grey.shade600;
    }
  }

  String _getTypeLabel(String? type) {
    switch (type) {
      case 'landmark':
        return 'Địa danh';
      case 'hospital':
        return 'Bệnh viện';
      case 'school':
        return 'Trường học';
      case 'shopping':
        return 'Trung tâm mua sắm';
      case 'restaurant':
        return 'Nhà hàng';
      case 'hotel':
        return 'Khách sạn';
      case 'airport':
        return 'Sân bay';
      case 'beach':
        return 'Bãi biển';
      case 'temple':
        return 'Chùa';
      case 'market':
        return 'Chợ';
      case 'street':
        return 'Địa chỉ';
      default:
        return 'Địa điểm';
    }
  }

  String _getDistanceText(Map<String, dynamic> item) {
    if (_currentLat == null || _currentLng == null) return '';

    try {
      // Calculate distance using the same formula as in Map4DPlugin
      const double earthRadius = 6371000; // meters
      final lat1 = _currentLat!;
      final lng1 = _currentLng!;
      final lat2 = item['latitude'];
      final lng2 = item['longitude'];

      final dLat = (lat2 - lat1) * (3.14159265359 / 180);
      final dLng = (lng2 - lng1) * (3.14159265359 / 180);

      final a = 0.5 - 0.5 * (dLat * dLat + dLng * dLng);
      final distance = earthRadius * 2 * (a > 0 ? (a < 1 ? a.abs() : 1) : 0);

      if (distance < 1000) {
        return '${distance.round()}m';
      } else {
        return '${(distance / 1000).toStringAsFixed(1)}km';
      }
    } catch (e) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      insetPadding: const EdgeInsets.all(0),
      child: Container(
        width: MediaQuery.of(context).size.width,
        height: MediaQuery.of(context).size.height,
        color: Colors.grey.shade50,
        child: SafeArea(
          child: Column(
            children: [
              _buildSearchHeader(),
              _buildQuickActions(),
              const Divider(height: 1),
              _buildResultsList(),
            ],
          ),
        ),
      ),
    );
  }
}
