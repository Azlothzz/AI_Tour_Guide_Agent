import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'llm_service.dart';
import 'destination_model.dart';
import 'facility_detail_sheet.dart';
import 'services/location_service.dart';

class FacilitiesScreen extends StatefulWidget {
  const FacilitiesScreen({super.key});

  @override
  State<FacilitiesScreen> createState() => _FacilitiesScreenState();
}

class _FacilitiesScreenState extends State<FacilitiesScreen> {
  final LLMService _llm = LLMService();
  final FlutterTts _tts = FlutterTts();
  List<CampusLocation> _allFacilities = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadFacilities();
    _tts.setLanguage("en-US");
    _tts.setSpeechRate(0.55);
  }

  Future<void> _loadFacilities() async {
    setState(() => _loading = true);

    try {
      final locations = await LocationService().getAllLocations();
      setState(() {
        _allFacilities = locations.where((l) => l.id != 'default').toList();
      });
    } catch (e) {
      print('Firebase load failed, using hardcoded: $e');
      final locations = CampusLocation.polyULocations;
      setState(() {
        _allFacilities = locations.where((l) => l.id != 'default').toList();
      });
    }

    setState(() => _loading = false);
  }

  Future<void> _speakIntro(CampusLocation loc) async {
    final intro = await _llm.generateNarrative(
      "You are the PolyU AI narrator. Give a short, friendly 1-sentence introduction: "
          "This is the ${loc.name}.",
    );
    await _tts.speak(intro);
  }

  @override
  Widget build(BuildContext context) {
    // New dedicated sections
    final canteens = _allFacilities.where((l) => l.category.contains('Dining') || l.name.contains('Canteen')).toList();
    final banks = _allFacilities.where((l) => l.category == 'Bank' || l.name.contains('HSBC') || l.name.contains('Bank')).toList();
    final convenience = _allFacilities.where((l) => l.category == 'Convenience').toList();
    final study = _allFacilities.where((l) => l.category.contains('Facility') && l.name.contains('Library')).toList();

    final sports = _allFacilities.where((l) =>
    l.category == 'Recreational' ||
        l.name.contains('Sports') ||
        l.name.contains('Pool') ||
        l.name.contains('Gym')).toList();

    final health = _allFacilities.where((l) =>
    l.category == 'Health' ||
        l.name.contains('Health') ||
        l.name.contains('Medical')).toList();

    // Everything else (Auditorium, Innovation Tower, etc.)
    final others = _allFacilities.where((l) =>
    !['Dining', 'Bank', 'Convenience'].contains(l.category) &&
        !l.id.startsWith('core_') &&
        !sports.contains(l) &&
        !health.contains(l) &&
        !study.contains(l)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Campus Facilities'), backgroundColor: Colors.orange),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSection('🍽️ Canteens', canteens),
            _buildSection('🏦 Banks & ATMs', banks),
            _buildSection('🛒 Convenience', convenience),
            _buildSection('📚 Study Areas', study),
            _buildSection('🏋️ Sports Facilities', sports),           // ← NEW
            _buildSection('🩺 Health Services', health),             // ← NEW
            _buildSection('🏢 Other Facilities', others),
          ],
        ),
      ),
    );
  }

  Widget _buildSection(String title, List<CampusLocation> items) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        ),
        ...items.map((loc) => Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: ListTile(
            leading: const Icon(Icons.place, color: Colors.orange),
            title: Text(loc.name, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(loc.storyContent, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: const Icon(Icons.arrow_forward_ios, size: 18),
            onTap: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => FacilityDetailSheet(location: loc),
              );
              _speakIntro(loc);
            },
          ),
        )),
      ],
    );
  }
}