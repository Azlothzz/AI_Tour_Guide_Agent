// echoes_wall_screen.dart
import 'package:flutter/material.dart';
import 'echoes_service.dart';
import 'echo_model.dart';
import 'destination_model.dart'; // for CampusLocation names

class EchoesWallScreen extends StatefulWidget {
  const EchoesWallScreen({super.key});

  @override
  State<EchoesWallScreen> createState() => _EchoesWallScreenState();
}

class _EchoesWallScreenState extends State<EchoesWallScreen> {
  List<CampusEcho> _echoes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEchoes();
  }

  Future<void> _loadEchoes() async {
    final list = await EchoesService().getAllRecentEchoes();
    setState(() {
      _echoes = list;
      _isLoading = false;
    });
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Echoes Wall'),
        backgroundColor: Colors.red,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadEchoes,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Colors.red))
          : _echoes.isEmpty
          ? const Center(
        child: Text(
          'No echoes yet.\nBe the first to leave one!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, color: Colors.grey),
        ),
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _echoes.length,
        itemBuilder: (context, index) {
          final echo = _echoes[index];
          final building = echo.buildingId; // you can map to nice name later

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: const Icon(Icons.chat_bubble, color: Colors.red, size: 32),
              title: Text(
                building.toUpperCase(),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              subtitle: Text(
                echo.rawText,
                style: const TextStyle(fontSize: 15, height: 1.4),
              ),
              trailing: Text(
                _timeAgo(echo.timestamp),
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ),
          );
        },
      ),
    );
  }
}