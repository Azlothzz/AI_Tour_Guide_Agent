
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
    };

    final polyline = await _mapService.getRoutePolyline(
      LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      location.coordinates,
      waypoints: waypointMap[location.id] ?? null,
    );

    if (sessionId != _activeSessionId) return;

    setState(() {
      _routePolyline = polyline;
    });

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

                        final offerMatch = RegExp(r'\[OFFER_GUIDE:\s*([a-zA-Z0-9_]+)\]').firstMatch(rawResponse);
                        String? locationId = offerMatch?.group(1)?.trim();

                        String cleanResponse = rawResponse
                            .replaceAll(RegExp(r'\[OFFER_GUIDE:\s*[a-zA-Z0-9_]+\]'), '')
                            .trim();

                        if (sessionId == _activeSessionId && mounted) {
                          // ==================== SEPARATED LOGIC (Landmarks vs Professors) ====================
                          final lower = cleanResponse.toLowerCase();

                          // 1. Check if this is a professor reply
                          final profMatch = RegExp(
                            r"(?:Professor|Prof\.?)\s+([A-Za-z\s]+?)(?:'s office| is located| on the)",
                            caseSensitive: false,
                          ).firstMatch(cleanResponse);

                          bool isProfessor = profMatch != null;

                          if (isProfessor) {
                            // Professors: speak normally
                            setState(() => _currentNarrative = cleanResponse);
                            _speak(cleanResponse);
                            _lastSpokenNarrative = cleanResponse;
                          }
                          // Else: any landmark → completely silent (no text, no voice)
                          // ================================================================================

                          // Get location ID (robust fallback for "Library", "library", "auditorium", etc.)
                          if (locationId == null) {
                            for (var loc in _allLocations) {
                              if (loc.id == 'default') continue;
                              final locLower = loc.id.toLowerCase();
                              final nameLower = loc.name.toLowerCase();
                              if (lower.contains(locLower) ||
                                  lower.contains(nameLower) ||
                                  (loc.id == 'library' && lower.contains('library')) ||
                                  (loc.id == 'library' && lower.contains('pao'))) {
                                locationId = loc.id;
                                break;
                              }
                            }
                          }

                          if (locationId != null) {
                            final location = _allLocations.firstWhereOrNull((loc) =>
                            loc.id == locationId ||
                                loc.id.contains(locationId!) ||
                                loc.name.toLowerCase().contains(locationId.toLowerCase())
                            );

                            if (location != null) {
                              setState(() => _selectedDestinationId = location.id);

                              _mapController?.animateCamera(
                                CameraUpdate.newLatLng(location.coordinates),
                              );

                              // ✅ IMPORTANT: differentiate professor vs landmark
                              if (isProfessor) {
                                // Show professor name in popup
                                _showGuideConfirmation(location, cleanResponse);

                                // ALSO speak + show text (you lost this before!)
                                setState(() => _currentNarrative = cleanResponse);
                                _speak(cleanResponse);
                                _lastSpokenNarrative = cleanResponse;

                              } else {
                                // Landmarks: silent + popup only (your intended behavior)
                                _showGuideConfirmation(location, cleanResponse);
                              }
                            }
                          }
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
        title: const Text('PolyU AI Tour Guide'),
        actions: [
          // ← NEW: Vision camera moved here (top-right)
          IconButton(
            icon: const Icon(Icons.camera_alt, color: Colors.white, size: 28),
            tooltip: 'Scan Landmark',
            onPressed: () async {
              final location = await _visionService.scanLandmark(_allLocations, context);
              if (location != null) {
                _onDestinationSelected(location);

                Future.delayed(const Duration(milliseconds: 800), () {
                  if (mounted) _showLeaveEchoSheet(location);
                });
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

          IconButton(
            icon: const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 28),
            tooltip: 'Echoes Wall',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const EchoesWallScreen()),
              );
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
          // 1. Big "Ask the Guide" — stays at bottom center (unchanged)
          Positioned(
            bottom: 28,                     // ← raised from 20 to 80 (perfect gap under dropdown)
            left: 0,
            right: 0,
            child: Center(
              child: FloatingActionButton.extended(
                heroTag: "narrator",
                onPressed: _showChatDialog,
                backgroundColor: Colors.redAccent,
                elevation: 6,               // ← nicer shadow
                label: const Text('Ask the Guide'),
                icon: const Icon(Icons.mic, color: Colors.white),
              ),
            ),
          ),

          // 2. Right column — now MUCH cleaner and higher up
          Positioned(
            bottom: 180,           // ← raised from 100 to 180 (big breathing room)
            right: 16,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // My Location button
                FloatingActionButton.small(
                  heroTag: "location",
                  onPressed: _goToCurrentLocation,
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.red,
                  elevation: 4,                    // ← subtle shadow for polish
                  child: const Icon(Icons.my_location),
                ),

                const SizedBox(height: 24),        // ← increased from 12 to 24 (more space)

                // 3D / 2D toggle button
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