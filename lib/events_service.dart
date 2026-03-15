import 'package:cloud_firestore/cloud_firestore.dart';
import 'event_model.dart';
import 'dart:core';

class EventsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<CampusEvent>> fetchCurrentEvents() async {
    try {
      final now = Timestamp.now();
      final querySnapshot = await _firestore.collection('events')
          .where('startTime', isGreaterThanOrEqualTo: now)  // Filter upcoming
          .orderBy('startTime')
          .get();
      return querySnapshot.docs.map((doc) => CampusEvent.fromMap(doc.data())).toList();
    } catch (e) {
      print('Error fetching events: $e');
      // Fallback to hardcoded logic
      final now = DateTime.now();
      if (now.weekday == DateTime.monday) {
        return [
          const CampusEvent(
            title: 'Student Orientation Talk',
            locationName: 'Main Entrance',
            time: '10:00 AM - 12:00 PM',
            description: 'A welcome talk for new students at the iconic Z-Block entrance. Expect high traffic.',
          ),
          const CampusEvent(
            title: 'Career Fair Prep Workshop',
            locationName: 'Library (L-Core)',
            time: '3:00 PM - 4:30 PM',
            description: 'A resume building workshop happening on the 3rd floor study area of the library.',
          ),
        ];
      } else if (now.hour >= 11 && now.hour <= 14) {
        return [
          const CampusEvent(
            title: 'Buy-One-Get-One-Free Lunch Special',
            locationName: 'University Cafe',
            time: '12:00 PM - 2:00 PM',
            description: 'Cantonese BBQ Pork special today! Lineups are expected to be long.',
          ),
        ];
      } else {
        return [
          const CampusEvent(
            title: 'Quiet Study Hours',
            locationName: 'Library (L-Core)',
            time: 'All Day',
            description: 'Extended quiet study hours in the Library. Please minimize noise.',
          ),
        ];
      }
    }
  }
}