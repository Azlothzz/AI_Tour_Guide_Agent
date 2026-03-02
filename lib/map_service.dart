
import 'package:dio/dio.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart'; // Make sure this import is present
import 'package:flutter/foundation.dart'; // For debugPrint
import 'package:flutter/material.dart';

const String googleApiKey = "AIzaSyD1VIYvlU4vqQdwQXezZfrohjtRg21wxfU";

class MapService {
  final Dio _dio = Dio();

  Future<Polyline?> getRoutePolyline(
    LatLng origin,
    LatLng destination,
  ) async {
    final url = 'https://maps.googleapis.com/maps/api/directions/json?'
        'origin=${origin.latitude},${origin.longitude}'
        '&destination=${destination.latitude},${destination.longitude}'
        '&mode=walking'
        '&key=$googleApiKey';

    try {
      final response = await _dio.get(url);

      if (response.statusCode == 200) {
        final data = response.data;

        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final encodedPolyline = data['routes'][0]['overview_polyline']['points'] as String;

          final List<LatLng> decodedPoints = _decodePolyline(encodedPolyline);

          final Polyline routePolyline = Polyline(
            polylineId: const PolylineId('route_path'),
            points: decodedPoints,
            color: Colors.blue,
            width: 6,
          );

          return routePolyline;
        }
      }
    } catch (e) {
      debugPrint('Error fetching directions: $e');
    }
    return null;
  }

  List<LatLng> _decodePolyline(String encoded) {
    List<LatLng> points = [];
    int index = 0, len = encoded.length;
    int lat = 0, lng = 0;

    while (index < len) {
      int b, shift = 0, result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlat = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20);
      int dlng = ((result & 1) != 0 ? ~(result >> 1) : (result >> 1));
      lng += dlng;

      points.add(LatLng((lat / 1E5), (lng / 1E5)));
    }
    return points;
  }

  Future<Position> getCurrentLocation() async {
    try {
      return await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
    } catch (e) {
      debugPrint('Error fetching current location: $e');
      rethrow;
    }
  }
}