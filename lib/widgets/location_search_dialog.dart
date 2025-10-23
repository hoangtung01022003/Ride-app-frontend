// Tạo file mới cho LocationSearchDialog
import 'package:flutter/material.dart';
import '../plugins/map4d_plugin.dart';
import '../models/ride.dart';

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
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;

  // Địa điểm phổ biến ở Đà Nẵng
  final List<Map<String, dynamic>> _popularPlaces = [
    {
      'address': 'Cầu Rồng, Hải Châu, Đà Nẵng',
      'latitude': 16.061370,
      'longitude': 108.229204,
    },
    {
      'address': 'Bãi biển Mỹ Khê, Ngũ Hành Sơn, Đà Nẵng',
      'latitude': 16.040361,
      'longitude': 108.248138,
    },
    {
      'address': 'Chùa Linh Ứng, Sơn Trà, Đà Nẵng',
      'latitude': 16.106052,
      'longitude': 108.267170,
    },
    {
      'address': 'Bến Ninh Kiều, Hải Châu, Đà Nẵng',
      'latitude': 16.070187,
      'longitude': 108.210567,
    },
    {
      'address': 'Vincom Plaza Đà Nẵng, Thanh Khê, Đà Nẵng',
      'latitude': 16.071503,
      'longitude': 108.224139,
    },
    {
      'address': 'Sân bay Quốc tế Đà Nẵng',
      'latitude': 16.043922,
      'longitude': 108.196831,
    },
    {
      'address': 'Bệnh viện C Đà Nẵng, Hải Châu',
      'latitude': 16.068140,
      'longitude': 108.207280,
    },
    {
      'address': 'Trường ĐH Bách Khoa Đà Nẵng',
      'latitude': 16.074662,
      'longitude': 108.151817,
    },
  ];

  @override
  void initState() {
    super.initState();
    _searchController.text = widget.initialQuery;
    // Hiển thị địa điểm phổ biến ban đầu
    _searchResults = List.from(_popularPlaces);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchPlaces(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = List.from(_popularPlaces);
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    try {
      // Tìm kiếm trong địa điểm phổ biến trước
      final localResults =
          _popularPlaces
              .where(
                (place) => place['address'].toLowerCase().contains(
                  query.toLowerCase(),
                ),
              )
              .toList();

      // Gọi Map4D API để tìm thêm
      final apiResults = await Map4DPlugin.instance.searchPlaces(query);

      // Kết hợp kết quả
      final combinedResults = <Map<String, dynamic>>[...localResults];

      for (final result in apiResults) {
        // Tránh duplicate
        final isDuplicate = combinedResults.any(
          (existing) =>
              (existing['latitude'] - result['latitude']).abs() < 0.001 &&
              (existing['longitude'] - result['longitude']).abs() < 0.001,
        );

        if (!isDuplicate) {
          combinedResults.add(result);
        }
      }

      setState(() {
        _searchResults =
            combinedResults.take(10).toList(); // Giới hạn 10 kết quả
      });
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Lỗi tìm kiếm: $e')));
    } finally {
      setState(() {
        _isSearching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Search field
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Nhập tên đường, địa điểm...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon:
                    _searchController.text.isNotEmpty
                        ? IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchController.clear();
                            _searchPlaces('');
                          },
                        )
                        : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onChanged: (value) {
                // Debounce search
                Future.delayed(const Duration(milliseconds: 500), () {
                  if (_searchController.text == value) {
                    _searchPlaces(value);
                  }
                });
              },
              onSubmitted: _searchPlaces,
            ),

            const SizedBox(height: 16),

            // Results
            Expanded(
              child:
                  _isSearching
                      ? const Center(child: CircularProgressIndicator())
                      : _searchResults.isEmpty
                      ? const Center(
                        child: Text(
                          'Không tìm thấy địa điểm nào',
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                      : ListView.builder(
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final result = _searchResults[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: Colors.blue.shade100,
                              child: Icon(
                                Icons.location_on,
                                color: Colors.blue.shade700,
                              ),
                            ),
                            title: Text(
                              result['address'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              'Lat: ${result['latitude'].toStringAsFixed(4)}, '
                              'Lng: ${result['longitude'].toStringAsFixed(4)}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            onTap: () {
                              final location = RideLocation(
                                address: result['address'],
                                latitude: result['latitude'],
                                longitude: result['longitude'],
                              );
                              widget.onLocationSelected(location);
                            },
                          );
                        },
                      ),
            ),

            // Tip
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.blue),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bạn cũng có thể chọn "Chọn trên bản đồ" để chạm vào bản đồ',
                      style: TextStyle(fontSize: 12, color: Colors.blue),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
