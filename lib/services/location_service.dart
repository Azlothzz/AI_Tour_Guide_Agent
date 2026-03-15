import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:polyu_guide/destination_model.dart'; // Adjust path if needed

class LocationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<List<CampusLocation>> getAllLocations() async {
    try {
      final querySnapshot = await _firestore.collection('locations').get();

      List<CampusLocation> locations = [];

      for (var doc in querySnapshot.docs) {
        final location = CampusLocation.fromMap(doc.data());

        // Fetch floors subcollection
        final floorsSnapshot = await doc.reference.collection('floors').get();

        List<Floor> floors = floorsSnapshot.docs.map((floorDoc) {
          return Floor.fromMap(floorDoc.data());
        }).toList();

        // Attach floors using copyWith
        locations.add(location.copyWith(floors: floors));
      }

      return locations;
    } catch (e) {
      print('Error loading locations: $e');
      return CampusLocation.polyULocations; // Fallback to hardcoded
    }
  }
}