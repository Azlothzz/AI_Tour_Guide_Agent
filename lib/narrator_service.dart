// narrator_service.dart
import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import 'destination_model.dart';
import 'event_model.dart';
import 'llm_service.dart';
import 'events_service.dart';
import 'map_service.dart';
import 'user_profile_service.dart';
import '/services/location_service.dart';
import 'professors_service.dart';
import 'echoes_service.dart';           // ← NEW

class NarratorService {
  final LLMService _llmService = LLMService();
  final MapService _mapService = MapService();
  final EventsService _eventsService = EventsService();
  final UserProfileService _profileService = UserProfileService();
  final LocationService _locationService = LocationService();
  final ProfessorsService _professorsService = ProfessorsService();

  /// ==================== ECHOES FEATURE ====================
  Future<String> _getEchoesContext(String? buildingId) async {
    if (buildingId == null || buildingId == 'default') return "";

    final echoes = await EchoesService().getRecentEchoes(buildingId);
    if (echoes.isEmpty) return "";

    final rawTips = echoes.map((e) => e.rawText).join("\n");

    final summary = await _llmService.generateNarrative(
        "You are a friendly PolyU student. Summarize these recent anonymous student tips into 1-2 natural spoken sentences (keep the vibe casual and helpful):\n$rawTips"
    );

    return "\nStudent Echoes:\n$summary";
  }
  /// ==================== END ECHOES ====================

  Future<String> _getStaticContext(Position currentPosition) async {
    List<CampusLocation> allLocations = [];
    try {
      allLocations = await _locationService.getAllLocations();
    } catch (e) {
      debugPrint('Failed to load locations for narrator: $e');
      allLocations = CampusLocation.polyULocations;
    }

    List<CampusLocation> nearbyLocations = [];
    for (var location in allLocations) {
      if (location.coordinates.latitude != 0) {
        double distanceMeters = Geolocator.distanceBetween(
          currentPosition.latitude,
          currentPosition.longitude,
          location.coordinates.latitude,
          location.coordinates.longitude,
        );
        if (distanceMeters <= 50) {
          nearbyLocations.add(location);
        }
      }
    }

    String context = "Static Context (Nearby POIs):\n";
    if (nearbyLocations.isEmpty) {
      context += "No known landmarks within 50m.\n";
    } else {
      for (var location in nearbyLocations) {
        context += "- Location: ${location.name}, Category: ${location.category}, Story: ${location.storyContent}\n";
      }
    }
    return context;
  }

  Future<String> _getDynamicContext(List<String> userPreferences) async {
    List<CampusEvent> allEvents = [];
    try {
      allEvents = await _eventsService.fetchCurrentEvents();
    } catch (e) {
      debugPrint("EventsService fetch failed: $e");
      return "Dynamic Context (Current Events - System is offline)";
    }

    final filteredEvents = allEvents.where((event) {
      if (userPreferences.isEmpty) return true;
      final lowerPrefs = userPreferences.map((p) => p.toLowerCase()).toSet();
      final lowerTitle = event.title.toLowerCase();
      final lowerDesc = event.description.toLowerCase();
      return lowerPrefs.any((pref) => lowerTitle.contains(pref) || lowerDesc.contains(pref));
    }).toList();

    String context = "Dynamic Context (Current Events - Filtered by Preferences: ${userPreferences.join(', ')}):\n";
    if (filteredEvents.isEmpty) {
      context += "No current or upcoming events matching user interests detected.\n";
    } else {
      for (var event in filteredEvents) {
        context += "- Event: ${event.title}, Location: ${event.locationName}, Time: ${event.time}, Detail: ${event.description}\n";
      }
    }
    return context;
  }

  String _buildNarrativePrompt({
    required String fullContext,
    required CampusLocation? destination,
    required List<String> userPreferences,
    required Position currentPosition,
  }) {
    String systemPrompt = "You are a friendly, knowledgeable, and proactive PolyU campus tour guide AI. "
        "Generate a single, highly concise (1-2 sentence) audio narration. "
        "Prioritize guidance, recommendations, or alerts matching the user's primary interests.";

    String specificContext = "\nUser Profile & Goal:\n";
    specificContext += "Current GPS: Lat ${currentPosition.latitude.toStringAsFixed(4)}, Lon ${currentPosition.longitude.toStringAsFixed(4)}\n";
    specificContext += "User's primary interests: ${userPreferences.join(', ')}.\n";
    if (destination != null && destination.id != 'default') {
      specificContext += "Selected destination: ${destination.name}.\n";
    }

    String instruction = "\nGenerate one short, compelling narrative sentence based only on the context below. "
        "Do not explain or add extra text.";

    return systemPrompt + specificContext + instruction + "\n\n--- FULL CONTEXT ---\n" + fullContext;
  }

  Future<String> _getProfessorContext() async {
    final professors = await _professorsService.fetchAllProfessors();
    String context = "=== PROFESSORS & OFFICES (use these exact names and buildingIds) ===\n";
    for (var p in professors) {
      context += "- Professor ${p.name}: Office ${p.office} (${p.floor}) in building ${p.buildingId}\n";
    }
    return context;
  }

  /// ==================== UPDATED generateNarrative (with Echoes) ====================
  Future<String> generateNarrative({
    required Position currentPosition,
    required CampusLocation? destination,
  }) async {
    List<String> userPreferences = ['Academic', 'Dining'];
    try {
      userPreferences = await _profileService.getPreferences();
    } catch (e) {
      debugPrint("Failed to load preferences. Using defaults. Error: $e");
    }

    final staticContext = await _getStaticContext(currentPosition);
    final dynamicContext = await _getDynamicContext(userPreferences);

    // === ECHOES FEATURE ===
    String echoesContext = "";
    if (destination != null && destination.id != 'default') {
      echoesContext = await _getEchoesContext(destination.id);
    } else {
      // fallback: nearest building
      final allLocs = await _locationService.getAllLocations();
      final nearby = allLocs.where((l) => Geolocator.distanceBetween(
        currentPosition.latitude,
        currentPosition.longitude,
        l.coordinates.latitude,
        l.coordinates.longitude,
      ) < 60).take(1);
      if (nearby.isNotEmpty) {
        echoesContext = await _getEchoesContext(nearby.first.id);
      }
    }

    final fullContext = "$staticContext\n$dynamicContext\n$echoesContext";

    final prompt = _buildNarrativePrompt(
      fullContext: fullContext,
      destination: destination,
      userPreferences: userPreferences,
      currentPosition: currentPosition,
    );

    return await _llmService.generateNarrative(prompt);
  }
  /// ==================== END UPDATED ====================

  Future<String> getFullContext(Position currentPosition) async {
    List<String> userPreferences = ['Academic', 'Dining'];
    try {
      userPreferences = await _profileService.getPreferences();
    } catch (e) {
      debugPrint("Failed to load preferences: $e");
    }

    // === NEW: Load ALL locations (not just nearby) ===
    final allLocations = await _locationService.getAllLocations();

    String locationsSummary = "=== ALL CAMPUS LOCATIONS (use exact ID) ===\n";
    for (var loc in allLocations) {
      if (loc.id != 'default') {
        locationsSummary += "- ${loc.name} (ID: ${loc.id}) – Category: ${loc.category}\n";
      }
    }

    final staticContext = await _getStaticContext(currentPosition);   // keep nearby for proactive narration
    final dynamicContext = await _getDynamicContext(userPreferences);
    final professorContext = await _getProfessorContext();
    print('🔍 Professors sent to LLM:\n$professorContext');

    return """
Current GPS: ${currentPosition.latitude.toStringAsFixed(4)}, ${currentPosition.longitude.toStringAsFixed(4)}
User interests: ${userPreferences.join(', ')}

$locationsSummary

$staticContext

$dynamicContext

$professorContext
""";
  }
}