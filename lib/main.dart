
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'dart:math' as math;

import 'landmark_detail_bottom_sheet.dart';
import 'destination_model.dart';
import 'map_service.dart';
import 'llm_service.dart';
import 'narrator_service.dart';
import 'profile_settings_screen.dart';

Future<void> main() async {
  await dotenv.load(fileName: ".env");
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
  final MapService _mapService = MapService();
  final NarratorService _narratorService = NarratorService();
  final LLMService _llmService = LLMService();

  GoogleMapController? _mapController;
  CampusLocation? _selectedDestination;
  Polyline? _routePolyline;
  Position? _currentPosition;

  String _currentNarrative = "Welcome! The AI Narrator is ready.";
  String _lastSpokenNarrative = "";

  late FlutterTts _tts;
  late stt.SpeechToText _speech;
  bool _isListening = false;

  int _activeSessionId = 0;

  @override
  void initState() {
    super.initState();
    _tts = FlutterTts();
    _speech = stt.SpeechToText();
    _checkLocationPermission();

    Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen((Position position) {
      _currentPosition = position;
      _updateNarrative();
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
    } catch (e) {
      debugPrint('Error: $e');
    }
  }

  void _onDestinationSelected(CampusLocation? location) async {
    if (location == null || location.id == 'default' || _currentPosition == null) return;

    final int sessionId = _startNewAction();

    setState(() {
      _selectedDestination = location;
    });

    final polyline = await _mapService.getRoutePolyline(
      LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
      location.coordinates,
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
                        aiResponse = await _llmService.getLLMResponse(userInput, fullContext);

                        if (sessionId == _activeSessionId && mounted) {
                          setModalState(() {});
                          setState(() {
                            _currentNarrative = aiResponse;
                          });
                          _speak(aiResponse);

                          _lastSpokenNarrative = aiResponse;

                          final match = RegExp(r'\[GUIDE_TO: (\w+)\]').firstMatch(aiResponse);
                          if (match != null) {
                            final locationId = match.group(1);
                            final location = CampusLocation.polyULocations.firstWhere(
                                  (loc) => loc.id == locationId,
                              orElse: () => CampusLocation.polyULocations.first,
                            );
                            if (location.id != 'default') {
                              _showGuideConfirmation(location);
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
      });

      final polyline = await _mapService.getRoutePolyline(
        LatLng(_currentPosition!.latitude, _currentPosition!.longitude),
        location.coordinates,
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

  void _showGuideConfirmation(CampusLocation location) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Guide You There?'),
        content: Text('Do you want me to guide you to ${location.name}?'),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('PolyU AI Tour Guide'),
        actions: [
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
      body: Stack(
        children: [
          GoogleMap(
            onMapCreated: (GoogleMapController controller) {
              _mapController = controller;
              _goToCurrentLocation();
            },
            initialCameraPosition: const CameraPosition(
              target: LatLng(22.3034, 114.1800),
              zoom: 17.0,
            ),
            myLocationEnabled: true,
            myLocationButtonEnabled: true,
            mapType: MapType.normal,
            polylines: _routePolyline != null ? {_routePolyline!} : {},
            markers: {
              ...CampusLocation.polyULocations
                  .where((loc) => loc.id != 'default')
                  .map((loc) => Marker(
                markerId: MarkerId(loc.id),
                position: loc.coordinates,
                infoWindow: InfoWindow(
                  title: loc.name,
                  snippet: 'Tap for details',
                  onTap: () => _showLandmarkDetailsAndNavigate(loc),
                ),
              )),
              if (_selectedDestination != null)
                Marker(
                  markerId: const MarkerId('destination'),
                  position: _selectedDestination!.coordinates,
                  icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
                  infoWindow: InfoWindow(title: 'Destination: ${_selectedDestination!.name}'),
                ),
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
            bottom: 80,
            left: 16,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8.0),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 5,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12.0),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<CampusLocation>(
                  isExpanded: true,
                  value: _selectedDestination ?? CampusLocation.polyULocations.first,
                  icon: const Icon(Icons.arrow_downward, color: Colors.red),
                  elevation: 16,
                  style: const TextStyle(color: Colors.black87, fontSize: 16),
                  onChanged: _onDestinationSelected,
                  items: CampusLocation.polyULocations
                      .map<DropdownMenuItem<CampusLocation>>((CampusLocation location) {
                    return DropdownMenuItem<CampusLocation>(
                      value: location,
                      child: Text(location.name),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          FloatingActionButton.small(
            heroTag: "location",
            onPressed: _goToCurrentLocation,
            backgroundColor: Colors.white,
            foregroundColor: Colors.red,
            child: const Icon(Icons.my_location),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.extended(
            heroTag: "narrator",
            onPressed: _showChatDialog,
            backgroundColor: Colors.redAccent,
            label: const Text('Ask the Guide'),
            icon: const Icon(Icons.mic, color: Colors.white),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}