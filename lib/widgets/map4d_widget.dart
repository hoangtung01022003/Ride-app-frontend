import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class Map4DWidget extends StatefulWidget {
  final double initialLat;
  final double initialLng;
  final double initialZoom;
  final Function()? onMapCreated;
  final Function(Map<String, dynamic>)? onMapReady;
  final Function(Map<String, dynamic>)? onMarkerClick;
  final Function(double lat, double lng)? onMapTap;
  final bool enableMarkerClickListener;
  final bool enableMapTap;

  const Map4DWidget({
    super.key,
    required this.initialLat,
    required this.initialLng,
    this.initialZoom = 12.0,
    this.onMapCreated,
    this.onMapReady,
    this.onMarkerClick,
    this.onMapTap,
    this.enableMarkerClickListener = false,
    this.enableMapTap = false,
  });

  @override
  State<Map4DWidget> createState() => _Map4DWidgetState();
}

class _Map4DWidgetState extends State<Map4DWidget> with WidgetsBindingObserver {
  bool _isMapReady = false;
  bool _isDisposed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    // Handle app lifecycle to prevent crashes
    switch (state) {
      case AppLifecycleState.paused:
        // App going to background
        break;
      case AppLifecycleState.resumed:
        // App coming back from background
        break;
      case AppLifecycleState.detached:
        // App being terminated
        break;
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isDisposed) {
      return Container(
        color: Colors.grey.shade200,
        child: const Center(child: Text('Map đã bị hủy')),
      );
    }

    return Stack(
      children: [
        // Map4D Native View với error handling
        Container(
          color: Colors.grey.shade100,
          child: AndroidView(
            viewType: 'map4d_native_view',
            layoutDirection: TextDirection.ltr,
            creationParams: {
              'initialLat': widget.initialLat,
              'initialLng': widget.initialLng,
              'initialZoom': widget.initialZoom,
              'enableMarkerClickListener': widget.enableMarkerClickListener,
              'enableMapTap': widget.enableMapTap,
            },
            creationParamsCodec: const StandardMessageCodec(),
            onPlatformViewCreated: (int id) {
              if (_isDisposed) return;

              try {
                widget.onMapCreated?.call();

                // Delay để đảm bảo native view đã render
                Future.delayed(const Duration(seconds: 3), () {
                  if (!_isDisposed && mounted) {
                    setState(() {
                      _isMapReady = true;
                    });

                    widget.onMapReady?.call({
                      'success': true,
                      'message': 'Map4D Native ready',
                      'viewId': id,
                    });
                  }
                });
              } catch (e) {
                print('Error in onPlatformViewCreated: $e');
                if (mounted && !_isDisposed) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Lỗi khởi tạo Map4D: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
          ),
        ),

        // Loading overlay
        if (!_isMapReady)
          Container(
            color: Colors.white.withOpacity(0.8),
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Đang tải Map4D...'),
                ],
              ),
            ),
          ),

        // Gesture detector overlay - chỉ active khi enableMapTap = true
        if (_isMapReady && widget.enableMapTap && widget.onMapTap != null)
          Positioned.fill(
            child: GestureDetector(
              onTapUp: (details) {
                if (_isDisposed) return;

                try {
                  // Convert screen coordinates to lat/lng for testing
                  final renderBox = context.findRenderObject() as RenderBox?;
                  if (renderBox != null) {
                    final size = renderBox.size;
                    final center = Offset(size.width / 2, size.height / 2);
                    final tapOffset = details.localPosition - center;

                    // Simple coordinate conversion for demo
                    final lat =
                        widget.initialLat + (tapOffset.dy / size.height) * 0.01;
                    final lng =
                        widget.initialLng + (tapOffset.dx / size.width) * 0.01;

                    widget.onMapTap!(lat, lng);
                  }
                } catch (e) {
                  print('Error in map tap: $e');
                }
              },
              child: Container(color: Colors.transparent),
            ),
          ),
      ],
    );
  }
}
