// shuttle_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class ShuttleService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<Map<String, dynamic>> getLiveShuttles() {
    return _firestore.collection('shuttle_routes').snapshots().map((snapshot) {
      Map<String, dynamic> routes = {};
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final Timestamp? ts = data['nextDeparture'] as Timestamp?;
        final DateTime departure = ts?.toDate() ?? DateTime.now().add(const Duration(minutes: 15));

        final int minutes = departure.difference(DateTime.now()).inMinutes;
        final String nextIn = minutes > 0 ? "in $minutes min" : "Now";

        routes[doc.id] = {
          'name': data['name'] ?? doc.id,
          'nextIn': nextIn,
          'frequency': data['frequency'] ?? 'every 15 min',
        };
      }
      return routes;
    });
  }
}