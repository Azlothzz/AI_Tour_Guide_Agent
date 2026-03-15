import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

const List<String> availableInterests = [
  'Dining',
  'Study Areas',
  'Academic',
  'Events',
  'Sports & Fitness',
  'Administrative',
  'Historical Sites',
];

class UserProfileService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get userId => _auth.currentUser?.uid;

  // Auto sign-in anonymously if not signed in
  Future<void> _ensureSignedIn() async {
    if (_auth.currentUser == null) {
      await _auth.signInAnonymously();
    }
  }

  Future<List<String>> getPreferences() async {
    await _ensureSignedIn();
    final uid = userId!;

    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      if (doc.exists && doc.data()?['interests'] != null) {
        return List<String>.from(doc.data()!['interests']);
      }
    } catch (e) {
      print('Error fetching preferences: $e');
    }
    return ['Academic', 'Dining']; // default
  }

  Future<void> setPreferences(List<String> interests) async {
    await _ensureSignedIn();
    final uid = userId!;

    try {
      await _firestore.collection('users').doc(uid).set({
        'interests': interests,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      print('✅ Preferences saved to Firestore for user: $uid');
    } catch (e) {
      print('Error saving preferences: $e');
    }
  }
}