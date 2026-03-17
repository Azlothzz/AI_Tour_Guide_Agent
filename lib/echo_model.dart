// echo_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class CampusEcho {
  final String id;
  final String buildingId;
  final String rawText;           // transcribed voice text
  final DateTime timestamp;
  final String? llmSummary;       // optional – we’ll fill this later

  const CampusEcho({
    required this.id,
    required this.buildingId,
    required this.rawText,
    required this.timestamp,
    this.llmSummary,
  });

  factory CampusEcho.fromMap(Map<String, dynamic> map, String docId) {
    return CampusEcho(
      id: docId,
      buildingId: map['buildingId'] ?? '',
      rawText: map['rawText'] ?? '',
      timestamp: (map['timestamp'] as Timestamp?)?.toDate() ?? DateTime.now(),
      llmSummary: map['llmSummary'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'buildingId': buildingId,
      'rawText': rawText,
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}