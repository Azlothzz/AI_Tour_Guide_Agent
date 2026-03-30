import 'package:flutter/material.dart';
import 'destination_model.dart';
import 'building_indoor_screen.dart';

class FacilityDetailSheet extends StatelessWidget {
  final CampusLocation location;

  const FacilityDetailSheet({super.key, required this.location});

  @override
  Widget build(BuildContext context) {
    final hasIndoor = location.floors.isNotEmpty;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 20, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 16),

              if (location.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.network(location.imageUrl, height: 180, width: double.infinity, fit: BoxFit.cover),
                ),

              const SizedBox(height: 20),
              Text(location.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Chip(label: Text(location.category), backgroundColor: Colors.orange.withOpacity(0.2), labelStyle: const TextStyle(color: Colors.orange)),

              const SizedBox(height: 12),
              Text(location.storyContent, style: const TextStyle(fontSize: 16, height: 1.5)),

              // ==================== LOCATION SECTION (now shows Block name) ====================
              const SizedBox(height: 20),
              const Text('📍 Location on Campus', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.location_on, color: Colors.red, size: 28),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      location.blockLocation.isNotEmpty
                          ? location.blockLocation
                          : "The Hong Kong Polytechnic University",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              // =================================================================================

              // Popular Dishes
              if (location.dishImageUrls.isNotEmpty) ...[
                const SizedBox(height: 24),
                const Text("Popular Dishes", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 130,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: location.dishImageUrls.length,
                    itemBuilder: (context, i) => Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.asset(
                          location.dishImageUrls[i],
                          width: 140,
                          height: 130,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported, size: 40),
                        ),
                      ),
                    ),
                  ),
                ),
              ],

              // Menu
              if (location.menuSummary != null && location.menuSummary!.isNotEmpty) ...[
                const SizedBox(height: 24),
                const Text('📋 Today\'s Popular Items', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(location.menuSummary!, style: const TextStyle(fontSize: 15)),
              ],

              const SizedBox(height: 30),

              if (hasIndoor)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => BuildingIndoorScreen(building: location))),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.indigo, padding: const EdgeInsets.symmetric(vertical: 16)),
                    icon: const Icon(Icons.explore),
                    label: const Text('Indoor Guide (Floors & Facilities)'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}