import 'package:flutter/material.dart';
import '../../services/socket_service.dart';
import '../../services/auth_service.dart';

class SocketTestScreen extends StatefulWidget {
  const SocketTestScreen({super.key});

  @override
  State<SocketTestScreen> createState() => _SocketTestScreenState();
}

class _SocketTestScreenState extends State<SocketTestScreen> {
  final List<String> _logs = [];
  bool _isConnected = false;

  @override
  void initState() {
    super.initState();
    _setupSocketListeners();
    _checkConnection();
  }

  void _checkConnection() {
    setState(() {
      _isConnected = SocketService.isConnected;
    });
  }

  void _addLog(String message) {
    setState(() {
      _logs.insert(
        0,
        '${DateTime.now().toString().substring(11, 19)}: $message',
      );
      if (_logs.length > 50) {
        _logs.removeLast();
      }
    });
  }

  void _setupSocketListeners() {
    SocketService.setupRideListeners(
      onRideCreated: (data) {
        _addLog('🚗 RIDE_CREATED: ${data.toString()}');
      },
      onRideAccepted: (data) {
        _addLog('✅ RIDE_ACCEPTED: ${data.toString()}');
      },
      onRideCompleted: (data) {
        _addLog('🏁 RIDE_COMPLETED: ${data.toString()}');
      },
      onRideStatusChanged: (data) {
        _addLog('🔄 RIDE_STATUS_CHANGED: ${data.toString()}');
      },
      onRideCancelled: (data) {
        _addLog('❌ RIDE_CANCELLED: ${data.toString()}');
      },
      onRideNoLongerAvailable: (data) {
        _addLog('⚠️ RIDE_NO_LONGER_AVAILABLE: ${data.toString()}');
      },
    );

    // Additional socket events
    SocketService.on('connect', (_) {
      _addLog('🔗 Socket connected');
      _checkConnection();
    });

    SocketService.on('disconnect', (_) {
      _addLog('🔌 Socket disconnected');
      _checkConnection();
    });

    SocketService.on('authenticated', (data) {
      _addLog('🔐 Authenticated: ${data.toString()}');
    });

    SocketService.on('unauthorized', (data) {
      _addLog('🚫 Unauthorized: ${data.toString()}');
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Socket Test'),
        backgroundColor: _isConnected ? Colors.green : Colors.red,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _checkConnection,
          ),
        ],
      ),
      body: Column(
        children: [
          // Connection Status
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: _isConnected ? Colors.green.shade50 : Colors.red.shade50,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _isConnected ? Icons.wifi : Icons.wifi_off,
                      color: _isConnected ? Colors.green : Colors.red,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isConnected ? 'Đã kết nối' : 'Chưa kết nối',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: _isConnected ? Colors.green : Colors.red,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'URL: ${SocketService.socket?.io.uri ?? 'N/A'}',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  'User: ${AuthService.currentUser?.name ?? 'Not logged in'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),

          // Control Buttons
          Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ElevatedButton(
                  onPressed: () {
                    SocketService.connect();
                    _addLog('📞 Attempting to connect...');
                    Future.delayed(
                      const Duration(seconds: 1),
                      _checkConnection,
                    );
                  },
                  child: const Text('Connect'),
                ),
                ElevatedButton(
                  onPressed: () {
                    SocketService.disconnect();
                    _addLog('📞 Disconnected manually');
                    _checkConnection();
                  },
                  child: const Text('Disconnect'),
                ),
                ElevatedButton(
                  onPressed: () {
                    SocketService.reconnect();
                    _addLog('🔄 Reconnecting...');
                    Future.delayed(
                      const Duration(seconds: 2),
                      _checkConnection,
                    );
                  },
                  child: const Text('Reconnect'),
                ),
                ElevatedButton(
                  onPressed: () {
                    _logs.clear();
                    setState(() {});
                  },
                  child: const Text('Clear Logs'),
                ),
              ],
            ),
          ),

          // Test Emit Buttons
          const Divider(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Test Events (Emit to Server):',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ElevatedButton(
                      onPressed: () {
                        SocketService.emit('test_event', {
                          'message': 'Hello from Flutter',
                          'timestamp': DateTime.now().toIso8601String(),
                        });
                        _addLog('📤 Sent test_event');
                      },
                      child: const Text('Test Event'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        SocketService.updateLocation(10.762622, 106.660172);
                        _addLog('📍 Sent location update');
                      },
                      child: const Text('Location Update'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        SocketService.joinRoom('test_room_123');
                        _addLog('🏠 Joined test room');
                      },
                      child: const Text('Join Room'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Logs
          const Divider(),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Socket Event Logs:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child:
                          _logs.isEmpty
                              ? const Text(
                                'No events received yet...\n\nConnect to socket and wait for events from backend.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontStyle: FontStyle.italic,
                                ),
                              )
                              : ListView.builder(
                                itemCount: _logs.length,
                                itemBuilder: (context, index) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 4),
                                    child: Text(
                                      _logs[index],
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  );
                                },
                              ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    SocketService.cleanupRideListeners();
    super.dispose();
  }
}
