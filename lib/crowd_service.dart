// crowd_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class CrowdService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<Map<String, String>> getAllCrowdLevels() {
    return _firestore.collection('crowd_levels').snapshots().map((snapshot) {
      Map<String, String> levels = {};
      for (var doc in snapshot.docs) {
        levels[doc.id] = doc.data()['level']?.toString() ?? 'Low';
      }
      return levels;
    });
  }
}