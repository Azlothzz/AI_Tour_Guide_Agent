
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:math' as math;
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';
import 'package:collection/collection.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:ui' as ui;
import 'package:dio/dio.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'landmark_detail_bottom_sheet.dart';
import 'destination_model.dart';
import 'map_service.dart';
import 'llm_service.dart';
import 'narrator_service.dart';
import 'profile_settings_screen.dart';
import 'services/location_service.dart';
import 'vision_service.dart';
import 'echoes_service.dart';
import 'echoes_wall_screen.dart';
import 'weather_service.dart';
import 'crowd_service.dart';
import 'shuttle_service.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await FirebaseAuth.instance.signInAnonymously();
    print('✅ Signed in anonymously - User ID: ${FirebaseAuth.instance.currentUser?.uid}');
  } catch (e) {
    print('⚠️ Anonymous sign-in failed (probably not enabled yet): $e');
    // App continues anyway
  }

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  try {
    final doc = await FirebaseFirestore.instance.collection('locations').doc('Library').get();
    if (doc.exists) {
      print('Firestore read SUCCESS! Library name: ${doc.data()?['name']}');
    } else {
      print('Document not found');
    }
  } catch (e) {
    print('Read error: $e');
  }
  // Optional test: Write a small document to confirm connection
  // You can remove this block after confirming it works
  try {
    await FirebaseFirestore.instance
        .collection('test_connection')
        .doc('status')
        .set({
      'message': 'Firebase connected successfully from PolyU Guide!',
      'timestamp': FieldValue.serverTimestamp(),
      'app_version': 'dev',
      'student_id': '22103518D',
      'date': DateTime.now().toIso8601String(),
    });
    print('Firestore test write SUCCESS! Check Firebase Console → Firestore → test_connection/status');
  } catch (e) {
    print('Firestore connection FAILED: $e');
  }

  // ==================== ECHO CLEANUP (15-day rule) ====================
  try {
    await EchoesService().deleteOldEchoes();
    print('✅ Old echoes cleaned up (15-day rule applied)');
  } catch (e) {
    print('Echo cleanup skipped: $e');
  }
  // ==================== END CLEANUP ====================

  // Load your .env file (keep this)
  await dotenv.load(fileName: ".env");

  // Start the app
  runApp(const PolyUTourApp());
}

class PolyUTourApp extends StatelessWidget {
  const PolyUTourApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PolyU AI Tour Guide',
      theme: ThemeData(
        primarySwatch: Colors.red,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.red,
          foregroundColor: Colors.white,
        ),
      ),
      home: const MapScreen(),
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final Completer<void> _mapInitialized = Completer<void>();
  final MapService _mapService = MapService();
  final NarratorService _narratorService = NarratorService();
  final LLMService _llmService = LLMService();
  final LocationService _locationService = LocationService();
  late final Future<List<CampusLocation>> _locationsFuture;
  final VisionService _visionService = VisionService();

  DateTime? _lastNarrationTime;
  GoogleMapController? _mapController;
  String _mapStyle = '';
  String? _selectedDestinationId;
  CampusLocation? _selectedDestination;   // ← NEW
  List<CampusLocation> _allLocations = []; // ← NEW (fixes "locations" error)
  Polyline? _routePolyline;
  List<LatLng> _fullRoutePoints = [];
  Position? _currentPosition;
  bool _is3DMode = true;
  double _userHeading = 0.0;                    // ← NEW
  BitmapDescriptor? _userLocationIcon;          // ← NEW
  Marker? _userLocationMarker;                  // ← NEW

  String _currentNarrative = "Welcome! The AI Narrator is ready.";
  String _lastSpokenNarrative = "";

  late FlutterTts _tts;
  late stt.SpeechToText _speech;
  bool _isListening = false;

  int _activeSessionId = 0;

  late StreamSubscription<Position> _positionSubscription;

  @override
  void initState() {
    super.initState();
    _loadMapStyle();
    _locationsFuture = _locationService.getAllLocations();
    _loadCustomMarkerIcons();
    _loadUserArrowIcon();
    _tts = FlutterTts();
    _speech = stt.SpeechToText();
    _checkLocationPermission();

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,      // better arrow direction
        distanceFilter: 8,
      ),
    ).listen((Position position) {
      _currentPosition = position;
      if (position.heading >= 0) {
        _userHeading = position.heading;
      }

      _updateUserMarker();
      _trimRouteToCurrentPosition(position);

      // ← SMART THROTTLE: only narrate every 15 seconds
      if (_lastNarrationTime == null ||
          DateTime.now().difference(_lastNarrationTime!) >= const Duration(seconds: 15)) {
        _updateNarrative();
        _lastNarrationTime = DateTime.now();
      }

      _mapController?.animateCamera(
        CameraUpdate.newLatLng(
          LatLng(position.latitude, position.longitude),
        ),
      );
    });
  }

  int _startNewAction() {
    _activeSessionId++;
    _tts.stop();
    return _activeSessionId;
  }

  void _speak(String text) async {
    await _tts.speak(text);
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }


  Future<void> _checkLocationPermission() async {
    bool locationServiceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!locationServiceEnabled) return;
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.always || permission == LocationPermission.whileInUse) {
      await _goToCurrentLocation();
    }
  }

  Future<void> _goToCurrentLocation() async {
    try {
      Position position = await _mapService.getCurrentLocation();
      setState(() => _currentPosition = position);

      if (_mapController != null) {
        _mapController!.animateCamera(CameraUpdate.newCameraPosition(
          CameraPosition(target: LatLng(position.latitude, position.longitude), zoom: 17.0),
        ));
      }

      if (_userLocationIcon != null) {
        _updateUserMarker();
      }

      // ←←← FORCE TRIM ON MANUAL LOCATION CHANGE (emulator fix)
      Future.delayed(const Duration(milliseconds: 300), () {
        if (_currentPosition != null) {
          _trimRouteToCurrentPosition(_currentPosition!);
        }
      });

    } catch (e) {
      debugPrint('Error: $e');
    }
  }

  void _onDestinationSelected(CampusLocation? location) async {
    if (location == null || location.id == 'default' || _currentPosition == null) return;

    final int sessionId = _startNewAction();

    setState(() {
      _selectedDestination = location;
      _selectedDestinationId = location.id;
    });

    // ←←← SMART WAYPOINT MAP (add more buildings anytime)
    const waypointMap = {
      'innovation_tower': [LatLng(22.30561519683864, 114.17915828225787)],   // central plaza
      'seven_eleven':    [LatLng(22.304616462118535, 114.17923589337497)],   // internal path near 7-Eleven
      'library':         [LatLng(22.303410984782165, 114.17989673033321)],   // podium shortcut
      'u_garden':        [LatLng(22.3029, 114.1795)],   // dining area path
      'sports_hall':     [LatLng(22.3050, 114.1798)],   // sports centre shortcut
      'industrial_centre':     [LatLng(22.305526530200126, 114.18062745801605)],

      'core_p': [LatLng(22.303675553804542, 114.1804083808579)],   // same as above
      'core_a': [LatLng(22.30420, 114.17980)],
      'core_h': [LatLng(22.303861803366726, 114.17870955577114)],
    };

    final polyline = await _mapService.getRoutePolyline(
      LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      location.coordinates,
      waypoints: waypointMap[location.id] ?? null,
    );

    if (polyline != null) {
      _fullRoutePoints = polyline.points;           // ← SAVE FULL ROUTE (NEW)
      setState(() => _routePolyline = polyline);
    }

    if (sessionId != _activeSessionId) return;

    _triggerProactiveNarrative(sessionId);
  }

  Future<void> _triggerProactiveNarrative(int sessionId) async {
    if (_currentPosition == null) return;

    final narrative = await _narratorService.generateNarrative(
      currentPosition: _currentPosition!,
      destination: _selectedDestination,
    );

    if (sessionId == _activeSessionId && mounted) {
      setState(() {
        _currentNarrative = narrative;
      });

      if (narrative != _lastSpokenNarrative) {
        _speak(narrative);
        _lastSpokenNarrative = narrative;
      }
    }
  }

  Future<void> _updateNarrative() async {
    final int sessionId = _startNewAction();
    await _triggerProactiveNarrative(sessionId);
  }

  void _showChatDialog() {
    String userInput = '';
    String aiResponse = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: TextField(
                  onChanged: (value) => userInput = value,
                  decoration: const InputDecoration(
                    hintText: 'Type your question...',
                    border: OutlineInputBorder(),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: Icon(_isListening ? Icons.mic : Icons.mic_none, color: Colors.red),
                    onPressed: () async {
                      if (!_isListening) {
                        bool available = await _speech.initialize();
                        if (available) {
                          setModalState(() { _isListening = true; });
                          _speech.listen(onResult: (result) {
                            setModalState(() { userInput = result.recognizedWords; });
                          });
                        }
                      } else {
                        _speech.stop();
                        setModalState(() { _isListening = false; });
                      }
                    },
                  ),
                  ElevatedButton(
                    onPressed: () async {
                      if (userInput.isNotEmpty && _currentPosition != null) {
                        final int sessionId = _startNewAction();

                        final fullContext = await _narratorService.getFullContext(_currentPosition!);
                        String rawResponse = await _llmService.getLLMResponse(userInput, fullContext);

                        final offerMatch = RegExp(
                          r'\[OFFER_GUIDE:\s*([a-zA-Z0-9_]+)\]',
                          caseSensitive: false,
                        ).firstMatch(rawResponse);

                        String? locationId = offerMatch?.group(1)?.trim();

                        String cleanResponse = rawResponse
                            .replaceAll(
                          RegExp(r'\[OFFER_GUIDE:\s*[a-zA-Z0-9_]+\]', caseSensitive: false),
                          '',
                        )
                            .trim();

                        final lower = cleanResponse.toLowerCase();

                        // Professor detection
                        final profMatch = RegExp(
                          r"(?:Professor|Prof\.?)\s+([A-Za-z\s]+?)(?:'s office| is located| on the)",
                          caseSensitive: false,
                        ).firstMatch(cleanResponse);

                        bool isProfessor = profMatch != null;

                        // ==================== PROFESSOR FALLBACK (Ngai Grace fix) ====================
                        if (locationId == null && profMatch != null) {
                          final capturedName = profMatch.group(1)!.trim().toLowerCase();
                          if (capturedName.contains('ngai') || capturedName.contains('grace')) {
                            locationId = 'core_h';
                          } else if (capturedName.contains('pang') ||
                              capturedName.contains('waiman') ||
                              capturedName.contains('aiman')) {
                            locationId = 'core_p';
                          }
                        }
                        // ==================== END PROFESSOR FALLBACK ====================

                        if (sessionId == _activeSessionId && mounted) {
                          if (isProfessor) {
                            setState(() => _currentNarrative = cleanResponse);
                            _speak(cleanResponse);
                            _lastSpokenNarrative = cleanResponse;
                          }

                          // ==================== SAFE LOCATION LOOKUP (no more null error) ====================
                          if (locationId != null) {
                            final String idLower = locationId.toLowerCase();   // ← non-nullable local

                            var location = _allLocations.firstWhereOrNull((loc) =>
                            loc.id.toLowerCase() == idLower ||
                                loc.id.toLowerCase().contains(idLower) ||
                                loc.name.toLowerCase().contains(idLower) ||
                                idLower.contains(loc.id.toLowerCase()));

                            // Extra safety for "core h" / "core p"
                            if (location == null && idLower.contains('core')) {
                              location = _allLocations.firstWhereOrNull((loc) =>
                              loc.name.toLowerCase().contains('core h') ||
                                  loc.name.toLowerCase().contains('core p'));
                            }

                            if (location != null) {
                              setState(() => _selectedDestinationId = location!.id);

                              _mapController?.animateCamera(
                                CameraUpdate.newLatLng(location.coordinates),
                              );

                              if (isProfessor) {
                                _showGuideConfirmation(location, cleanResponse);
                                setState(() => _currentNarrative = cleanResponse);
                                _speak(cleanResponse);
                                _lastSpokenNarrative = cleanResponse;
                              } else {
                                _showGuideConfirmation(location, cleanResponse);
                              }
                            }
                          }
                          // ==================== END SAFE LOOKUP ====================
                        }
                      }
                    },
                    child: const Text('Send'),
                  ),
                ],
              ),
              if (aiResponse.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Text('AI: $aiResponse', style: const TextStyle(fontStyle: FontStyle.italic)),
                ),
            ],
          ),
        ),
      ),
    );
  }


  Future<void> _showLandmarkDetailsAndNavigate(CampusLocation location) async {
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Waiting for your location...')),
      );
      return;
    }

    final bool? shouldNavigate = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LandmarkDetailBottomSheet(location: location),
    );

    if (shouldNavigate == true) {
      setState(() {
        _selectedDestination = location;
        _selectedDestinationId = location.id;
      });

      // ←←← USE THE SAME SMART ROUTING HERE
      final polyline = await _mapService.getRoutePolyline(
        LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        location.coordinates,
        waypoints: {
          'innovation_tower': [LatLng(22.30561519683864, 114.17915828225787)],
          'seven_eleven':     [LatLng(22.304616462118535, 114.17923589337497)],
          'library':          [LatLng(22.30341, 114.17990)],
          'u_garden':         [LatLng(22.3029, 114.1795)],
          'sports_hall':      [LatLng(22.3050, 114.1798)],
          'industrial_centre': [LatLng(22.305526530200126, 114.18062745801605)],
        }[location.id] ?? null,
      );

      setState(() {
        _routePolyline = polyline;
      });

      if (_mapController != null) {
        final bounds = LatLngBounds(
          southwest: LatLng(
            math.min(_currentPosition!.latitude, location.coordinates.latitude),
            math.min(_currentPosition!.longitude, location.coordinates.longitude),
          ),
          northeast: LatLng(
            math.max(_currentPosition!.latitude, location.coordinates.latitude),
            math.max(_currentPosition!.longitude, location.coordinates.longitude),
          ),
        );
        _mapController!.animateCamera(CameraUpdate.newLatLngBounds(bounds, 100));
      }
    }
  }

  void _showGuideConfirmation(CampusLocation location, String cleanResponse) {

    // Auto-detect professor name from AI reply
    String displayName = location.name;

    // Safe regex to catch "Prof. Pang WaiMan", "Professor Lee", etc.
    final profMatch = RegExp(
      r"(?:Professor|Prof\.?)\s+([A-Za-z\s]+?)(?:'s office| is located| on the)",
      caseSensitive: false,
    ).firstMatch(cleanResponse);

    if (profMatch != null && profMatch.group(1) != null) {
    displayName = "Prof. ${profMatch.group(1)!.trim()}";
    }

    showDialog(
    context: context,
    builder: (context) => AlertDialog(
    title: const Text('Guide You There?'),
    content: Text('Do you want me to guide you to $displayName?'),
    actions: [
    TextButton(
    onPressed: () => Navigator.pop(context),
    child: const Text('No'),
    ),
    TextButton(
    onPressed: () {
    Navigator.pop(context);
    _onDestinationSelected(location);
    },
    child: const Text('Yes'),
    ),
    ],
    ),
    );
    }

  void _showLeaveEchoSheet(CampusLocation location) {
    final controller = TextEditingController();
    bool isRecording = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setModalState) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("Leave an Echo at ${location.name}",
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                const Text("Record a 10-second tip for future students (anonymous)"),
                const SizedBox(height: 16),

                ElevatedButton.icon(
                  onPressed: () async {
                    setModalState(() => isRecording = !isRecording);
                    if (isRecording) {
                      await _speech.listen(onResult: (result) {
                        controller.text = result.recognizedWords;
                      });
                    } else {
                      await _speech.stop();
                    }
                  },
                  icon: Icon(isRecording ? Icons.stop : Icons.mic),
                  label: Text(isRecording ? "Stop Recording" : "Start Recording"),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                ),

                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  decoration: const InputDecoration(labelText: "Or type your tip"),
                ),

                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: () async {
                    if (controller.text.trim().isNotEmpty) {
                      await EchoesService().saveEcho(location.id, controller.text.trim());
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("✅ Echo saved! Future students will hear it.")),
                      );
                    }
                    Navigator.pop(ctx);
                  },
                  child: const Text("Save Echo"),
                )
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showMoreFeaturesSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'More Features',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),

            // Weather (kept as card)
            FutureBuilder<Map<String, dynamic>>(
              future: WeatherService().getCurrentWeather(),
              builder: (context, snapshot) {
                final weather = snapshot.data ?? {'temperature': 27, 'condition': 'Partly Cloudy'};
                return Card(
                  elevation: 3,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: ListTile(
                    leading: const Icon(Icons.wb_sunny, color: Colors.orange, size: 36),
                    title: Text('${weather['temperature']}°C • ${weather['condition']}'),
                    subtitle: const Text('Hong Kong (PolyU Campus)'),
                    trailing: const Icon(Icons.refresh, color: Colors.grey),
                    onTap: () => setState(() {}),
                  ),
                );
              },
            ),

            const SizedBox(height: 12),

            // === CROWD LEVELS BUTTON ===
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: const Icon(Icons.people, color: Colors.purple, size: 32),
                title: const Text('Crowd Levels Now'),
                subtitle: const Text('See how busy each place is'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);           // close current sheet
                  _showCrowdLevelsSheet();          // open dedicated crowd sheet
                },
              ),
            ),

            const SizedBox(height: 12),

            // === CAMPUS SHUTTLE BUS BUTTON ===
            Card(
              elevation: 3,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: ListTile(
                leading: const Icon(Icons.directions_bus, color: Colors.blue, size: 32),
                title: const Text('Campus Shuttle Buses'),
                subtitle: const Text('Live departure times'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);
                  _showShuttleTimesSheet();
                },
              ),
            ),

            const SizedBox(height: 12),

            // Echoes Wall + Profile
            Row(
              children: [
                Expanded(
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.chat_bubble_outline, color: Colors.red),
                      title: const Text('Echoes Wall'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const EchoesWallScreen()));
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.person, color: Colors.red),
                      title: const Text('Profile'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileSettingsScreen()));
                      },
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

// Helper for crowd rows
  // New: Dedicated Crowd Levels Screen
  void _showCrowdLevelsSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Crowd Levels Now', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            StreamBuilder<Map<String, String>>(
              stream: CrowdService().getAllCrowdLevels(),
              builder: (context, snapshot) {
                final data = snapshot.data ?? {};
                return Column(
                  children: [
                    _buildCrowdRow('Library', data['library'] ?? 'Low'),
                    _buildCrowdRow('U Garden', data['u_garden'] ?? 'Low'),
                    _buildCrowdRow('7-Eleven', data['seven_eleven'] ?? 'Low'),
                    _buildCrowdRow('Innovation Tower', data['innovation_tower'] ?? 'Low'),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

// New: Dedicated Shuttle Times Screen
  void _showShuttleTimesSheet() {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Campus Shuttle Buses', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            StreamBuilder<Map<String, dynamic>>(
              stream: ShuttleService().getLiveShuttles(),
              builder: (context, snapshot) {
                final shuttles = snapshot.data ?? {};
                return Column(
                  children: shuttles.entries.map((entry) {
                    final data = entry.value as Map;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(child: Text(data['name'], style: const TextStyle(fontSize: 16))),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(data['nextIn'], style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                              Text(data['frequency'], style: const TextStyle(fontSize: 13, color: Colors.grey)),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // Helper for crowd rows (used in the dedicated crowd sheet)
  Widget _buildCrowdRow(String place, String level) {
    Color color = Colors.green;
    if (level == 'Medium') color = Colors.orange;
    if (level == 'High') color = Colors.red;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Text(place, style: const TextStyle(fontSize: 15)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              level,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Future<CampusLocation?> _getCurrentEchoTarget() async {
    if (_selectedDestination != null) {
      return _selectedDestination;           // use selected destination first
    }

    if (_currentPosition == null) return null;

    final allLocs = await _locationService.getAllLocations();
    CampusLocation? nearest;
    double minDistance = double.infinity;

    for (var loc in allLocs) {
      if (loc.id == 'default') continue;
      final dist = Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        loc.coordinates.latitude,
        loc.coordinates.longitude,
      );
      if (dist < minDistance && dist < 80) {   // within ~80m
        minDistance = dist;
        nearest = loc;
      }
    }
    return nearest;
  }
  // ==================== END ====================

  Set<Marker> _buildDestinationMarker() {

    if (_selectedDestinationId == null) return {};

    final selected = _allLocations.firstWhereOrNull((l) => l.id == _selectedDestinationId);
    if (selected == null) return {};

    return {
      Marker(
        markerId: const MarkerId('destination'),
        position: selected.coordinates,
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        infoWindow: InfoWindow(
          title: 'Destination: ${selected.name}',
        ),
      ),
    };
  }

  Map<String, BitmapDescriptor> _customMarkerIcons = {};

  void _trimRouteToCurrentPosition(Position current) {
    if (_fullRoutePoints.length < 2 || _routePolyline == null) return;

    double minDistance = double.infinity;
    int closestIndex = 0;

    for (int i = 0; i < _fullRoutePoints.length; i++) {
      final dist = Geolocator.distanceBetween(
        current.latitude,
        current.longitude,
        _fullRoutePoints[i].latitude,
        _fullRoutePoints[i].longitude,
      );
      if (dist < minDistance) {
        minDistance = dist;
        closestIndex = i;
      }
    }

    // Keep only the path ahead of you
    final remainingPoints = _fullRoutePoints.sublist(closestIndex);

    setState(() {
      _routePolyline = Polyline(
        polylineId: const PolylineId('route_path'),
        points: remainingPoints,
        color: Colors.blue,
        width: 6,
      );
      _fullRoutePoints = remainingPoints;   // update saved route
    });
  }

  Future<void> _loadCustomMarkerIcons() async {
    final locations = await _locationsFuture;
    for (var loc in locations) {
      if (loc.id != 'default' && loc.imageUrl.isNotEmpty) {
        _customMarkerIcons[loc.id] = await _createCircleMarker(loc);
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadMapStyle() async {
    try {
      final String styleString = await rootBundle.loadString('assets/map_style_polyu.json');
      _mapStyle = styleString;

      if (_mapController != null) {
        await _mapController!.setMapStyle(_mapStyle);
        debugPrint('✅ Clean PolyU Campus Style Applied');
      }
    } catch (e) {
      debugPrint('❌ Map style failed: $e');
    }
  }

  Future<BitmapDescriptor> _createCircleMarker(CampusLocation loc) async {
    try {
      // 1. Download the real building photo
      final response = await Dio().get(
        loc.imageUrl,
        options: Options(responseType: ResponseType.bytes),
      );
      final imageBytes = response.data as Uint8List;

      final codec = await ui.instantiateImageCodec(imageBytes);
      final frame = await codec.getNextFrame();
      final photo = frame.image;

      // 2. Create canvas for the marker
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      const size = 120.0;

      // White outer ring
      final outerPaint = Paint()..color = Colors.white;
      canvas.drawCircle(const Offset(60, 60), 58, outerPaint);

      // Colored border ring
      final color = _getMarkerColor(loc.category);
      final borderPaint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8;
      canvas.drawCircle(const Offset(60, 60), 54, borderPaint);

      // Clip photo into perfect circle
      final clipPath = Path()..addOval(Rect.fromCircle(center: const Offset(60, 60), radius: 46));
      canvas.save();
      canvas.clipPath(clipPath);
      canvas.drawImageRect(
        photo,
        Rect.fromLTWH(0, 0, photo.width.toDouble(), photo.height.toDouble()),
        Rect.fromCircle(center: const Offset(60, 60), radius: 46),
        Paint(),
      );
      canvas.restore();

      final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

      return BitmapDescriptor.fromBytes(bytes);
    } catch (e) {
      debugPrint('Failed to load image for ${loc.name}: $e');
      return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed); // fallback
    }
  }

  void _updateUserMarker() {
    if (_currentPosition == null || _userLocationIcon == null) return;

    _userLocationMarker = Marker(
      markerId: const MarkerId('user_location'),
      position: LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      icon: _userLocationIcon!,
      rotation: _userHeading,
      anchor: const Offset(0.5, 0.5),   // center of the arrow
      zIndex: 200,                      // always on top
    );

    if (mounted) setState(() {});
  }

  Future<void> _loadUserArrowIcon() async {
    _userLocationIcon = await _createArrowIcon();
    if (mounted) setState(() {});
  }

  Future<BitmapDescriptor> _createArrowIcon() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const double size = 80.0;

    // Red navigation arrow (matches your app theme)
    final paint = Paint()
      ..color = Colors.red.withOpacity(0.95)   // ← CHANGED TO RED
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(size / 2, 8)           // tip
      ..lineTo(18, 62)
      ..lineTo(size - 18, 62)
      ..close();

    // Small base rectangle
    canvas.drawRect(Rect.fromLTWH(28, 55, size - 56, 12), paint);
    canvas.drawPath(path, paint);

    final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
    final bytes = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();

    return BitmapDescriptor.fromBytes(bytes);
  }

  Color _getMarkerColor(String category) {
    final cat = category.toLowerCase();
    if (cat.contains('dining') || cat.contains('cafe') || cat.contains('canteen')) return Colors.orange;
    if (cat.contains('study') || cat.contains('library')) return Colors.blue;
    if (cat.contains('sports') || cat.contains('recreational')) return Colors.green;
    if (cat.contains('academic') || cat.contains('innovation')) return Colors.purple;
    if (cat.contains('events') || cat.contains('auditorium')) return Colors.pink;
    return Colors.red;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'PolyU AI Tour Guide',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
        titleSpacing: 12,                    // ← pulls title closer to left
        centerTitle: false,
        toolbarHeight: 56,
        actions: [
          // ← NEW: Vision camera moved here (top-right)
          IconButton(
            icon: const Icon(Icons.camera_alt, color: Colors.white, size: 28),
            tooltip: 'Scan Landmark',
            onPressed: () async {
              final location = await _visionService.scanLandmark(_allLocations, context);
              if (location != null) {
                _onDestinationSelected(location);
                // No more automatic Echo popup
              }
            },
          ),

          IconButton(
            icon: const Icon(Icons.mic, color: Colors.white, size: 28),
            tooltip: 'Leave an Echo',
            onPressed: () async {
              final target = await _getCurrentEchoTarget();
              if (target != null) {
                _showLeaveEchoSheet(target);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Move closer to a building or select one first')),
                );
              }
            },
          ),

          // Original settings button
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ProfileSettingsScreen()),
              ).then((_) => _updateNarrative());
            },
          ),
        ],
      ),
      body: FutureBuilder<List<CampusLocation>>(
        future: _locationsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.red));
          } else if (snapshot.hasError) {
            return Center(child: Text('Error loading locations: ${snapshot.error}'));
          } else {
            final locations = snapshot.data ?? CampusLocation.polyULocations;
            _allLocations = locations;
            return Stack(
              children: [
                GoogleMap(
                  onMapCreated: (GoogleMapController controller) {
                    _mapController = controller;
                    if (!_mapInitialized.isCompleted) {
                      _mapInitialized.complete();
                      _goToCurrentLocation();
                    }

                    if (_mapStyle.isNotEmpty) {
                      _mapController!.setMapStyle(_mapStyle);
                      debugPrint('✅ No-label style applied');
                    }
                  },
                  initialCameraPosition: const CameraPosition(
                    target: LatLng(22.3034, 114.1800),
                    zoom: 17.8,
                    tilt: 52.0,
                    bearing: 340.0,
                  ),
                  myLocationEnabled: false,
                  myLocationButtonEnabled: true,
                  mapType: _is3DMode ? MapType.hybrid : MapType.normal,
                  buildingsEnabled: _is3DMode,
                  tiltGesturesEnabled: true,
                  rotateGesturesEnabled: true,

                  polylines: _routePolyline != null ? {_routePolyline!} : {},
                  markers: {
                    if (_userLocationMarker != null) _userLocationMarker!,
                    ..._allLocations
                        .where((loc) => loc.id != 'default' && !loc.id.startsWith('core_'))
                        .map((loc) => Marker(
                      markerId: MarkerId(loc.id),
                      position: loc.coordinates,
                      icon: _customMarkerIcons[loc.id] ?? BitmapDescriptor.defaultMarker,
                      infoWindow: InfoWindow(
                        title: loc.name,
                        snippet: 'Tap for details',
                        onTap: () => _showLandmarkDetailsAndNavigate(loc),
                      ),
                    )),
                    if (_selectedDestinationId != null) ..._buildDestinationMarker(),
                  },
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    color: Colors.red.withOpacity(0.9),
                    padding: const EdgeInsets.symmetric(vertical: 12.0, horizontal: 16.0),
                    child: SafeArea(
                      child: Text(
                        _currentNarrative,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.0,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 110,                    // ← raised from 80 to 160 (big breathing room)
                  left: 16,
                  right: 16,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12.0),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.15),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 4),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: _selectedDestinationId,
                        hint: const Text('Select a Destination'),
                        icon: const Icon(Icons.arrow_downward, color: Colors.red),
                        elevation: 16,
                        style: const TextStyle(color: Colors.black87, fontSize: 16),
                        onChanged: (String? newId) {
                          if (newId == null || newId == 'default') return;
                          final selectedLocation = _allLocations.firstWhereOrNull(
                                (loc) => loc.id == newId,
                          );
                          if (selectedLocation != null) {
                            _onDestinationSelected(selectedLocation);
                          }
                        },
                        items: _allLocations
                            .where((loc) => loc.id != 'default' && !loc.id.startsWith('core_') || loc.id == _selectedDestinationId)
                            .map<DropdownMenuItem<String>>((CampusLocation location) {
                          return DropdownMenuItem<String>(
                            value: location.id,
                            child: Text(location.name),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
        },
      ),
      floatingActionButton: Stack(
        children: [
          // Ask the Guide (center bottom)
          Positioned(
            bottom: 28,
            left: 0,
            right: 0,
            child: Center(
              child: FloatingActionButton.extended(
                heroTag: "narrator",
                onPressed: _showChatDialog,
                backgroundColor: Colors.redAccent,
                elevation: 6,
                label: const Text('Ask the Guide'),
                icon: const Icon(Icons.mic, color: Colors.white),
              ),
            ),
          ),

          // Right column - now symmetric with Hamburger on top
          Positioned(
            bottom: 160,           // adjusted slightly for better spacing
            right: 16,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // NEW: Hamburger Menu (top of column)
                FloatingActionButton.small(
                  heroTag: "hamburger",
                  onPressed: _showMoreFeaturesSheet,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.red,
                  elevation: 4,
                  child: const Icon(Icons.menu, size: 26),
                ),

                const SizedBox(height: 16),

                // My Location
                FloatingActionButton.small(
                  heroTag: "location",
                  onPressed: _goToCurrentLocation,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.red,
                  elevation: 4,
                  child: const Icon(Icons.my_location),
                ),

                const SizedBox(height: 16),

                // 3D / 2D Toggle
                FloatingActionButton.small(
                  heroTag: "toggle3d",
                  onPressed: () {
                    setState(() => _is3DMode = !_is3DMode);
                    _goToCurrentLocation();
                  },
                  backgroundColor: _is3DMode ? Colors.deepPurple : Colors.grey[700],
                  elevation: 4,
                  child: Icon(
                    _is3DMode ? Icons.view_in_ar : Icons.map,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}