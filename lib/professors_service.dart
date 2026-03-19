import 'package:cloud_firestore/cloud_firestore.dart';
import 'professor_model.dart';

class ProfessorsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<Professor>> fetchAllProfessors() async {
    try {
      final snapshot = await _firestore.collection('professors').get();
      print('✅ Firebase SUCCESS: Loaded ${snapshot.docs.length} professors');

      return snapshot.docs.map((doc) => Professor.fromMap(doc.data())).toList();
    } catch (e) {
      print('⚠️ Firebase professors failed → using hardcoded professors');
      print('Error: $e');
      return Professor.polyUProfessors;   // ← keeps your safety net
    }
  }
}