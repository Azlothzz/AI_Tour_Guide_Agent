import 'package:flutter/material.dart';
import 'destination_model.dart';
import 'building_indoor_screen.dart';

class LandmarkDetailBottomSheet extends StatelessWidget {
  final CampusLocation location;

  const LandmarkDetailBottomSheet({super.key, required this.location});

  @override
  Widget build(BuildContext context) {
    final hasIndoor = location.floors.isNotEmpty;

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              if (location.imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    location.imageUrl,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return const Icon(Icons.image_not_supported, size: 150);
                    },
                  ),
                ),

              const SizedBox(height: 16),
              Text(
                location.name,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Chip(
                label: Text(location.category),
                backgroundColor: Colors.red.withOpacity(0.2),
                labelStyle: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 8),
              Text(
                location.storyContent,
                style: const TextStyle(fontSize: 16, height: 1.5),
              ),

              // ← NEW MENU SUMMARY SECTION (exactly as you requested)
              if (location.menuSummary != null && location.menuSummary!.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('📋 Today\'s Popular Items', style: TextStyle(fontWeight: FontWeight.bold)),
                Text(location.menuSummary!, style: const TextStyle(fontSize: 15)),
              ],

              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        side: const BorderSide(color: Colors.grey),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Cancel', style: TextStyle(fontSize: 16)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Text('Go →', style: TextStyle(fontSize: 16, color: Colors.white)),
                    ),
                  ),
                ],
              ),

              // Indoor Guide Button (only if floors exist)
              if (hasIndoor)
                const SizedBox(height: 16),
              if (hasIndoor)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showIndoorGuide(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.indigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.explore),
                    label: const Text('Indoor Guide (Floors & Facilities)', style: TextStyle(fontSize: 16)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showIndoorGuide(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => BuildingIndoorScreen(building: location)),
    );
  }
}