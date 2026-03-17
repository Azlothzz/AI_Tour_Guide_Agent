// echoes_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'echo_model.dart';

class EchoesService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<void> saveEcho(String buildingId, String transcribedText) async {
    try {
      await _firestore.collection('echoes').add(
        CampusEcho(
          id: '',
          buildingId: buildingId,
          rawText: transcribedText,
          timestamp: DateTime.now(),
        ).toMap(),
      );
    } catch (e) {
      print('Error saving echo: $e');
    }
  }

  Future<List<CampusEcho>> getRecentEchoes(String buildingId) async {
    try {
      final snapshot = await _firestore
          .collection('echoes')
          .where('buildingId', isEqualTo: buildingId)
          .orderBy('timestamp', descending: true)
          .limit(5)
          .get();

      return snapshot.docs.map((doc) => CampusEcho.fromMap(doc.data(), doc.id)).toList();
    } catch (e) {
      print('Error fetching echoes: $e');
      return [];
    }
  }

  /// NEW: Get ALL recent echoes across campus (for Echoes Wall)
  Future<List<CampusEcho>> getAllRecentEchoes() async {
    try {
      final snapshot = await _firestore
          .collection('echoes')
          .orderBy('timestamp', descending: true)
          .limit(30)                    // last 30 echoes
          .get();

      return snapshot.docs.map((doc) => CampusEcho.fromMap(doc.data(), doc.id)).toList();
    } catch (e) {
      print('Error fetching all echoes: $e');
      return [];
    }
  }

  Future<void> deleteOldEchoes() async {
    final cutoff = Timestamp.fromDate(DateTime.now().subtract(const Duration(days: 15)));
    final snapshot = await _firestore
        .collection('echoes')
        .where('timestamp', isLessThan: cutoff)
        .get();

    for (var doc in snapshot.docs) {
      await doc.reference.delete();
    }
    print('🧹 Cleaned up old echoes (older than 15 days)');
  }
}