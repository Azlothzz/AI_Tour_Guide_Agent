import 'package:flutter/material.dart';
import 'destination_model.dart';

class LandmarkDetailScreen extends StatelessWidget {
  final CampusLocation location;

  const LandmarkDetailScreen({super.key, required this.location});

  @override
  Widget build(BuildContext context) {
    final hasIndoor = location.floors.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(location.name),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (location.imageUrl.isNotEmpty)
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                location.imageUrl,
                fit: BoxFit.cover,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const Center(child: CircularProgressIndicator(color: Colors.red));
                },
                errorBuilder: (context, error, stackTrace) {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.image_not_supported, size: 80, color: Colors.grey),
                        SizedBox(height: 8),
                        Text('Image failed to load', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  );
                },
              ),
            )
          else
            const SizedBox(
              height: 250,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.image, size: 80, color: Colors.grey),
                    SizedBox(height: 8),
                    Text('No image available'),
                  ],
                ),
              ),
            ),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Text(
              location.storyContent,
              style: const TextStyle(fontSize: 16, height: 1.5),
            ),
          ),

          const Spacer(),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(120, 50),
                      ),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(120, 50),
                      ),
                      child: const Text('Go'),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // NEW: Indoor Guide Button
                if (hasIndoor)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _showIndoorGuide(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.indigo,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      icon: const Icon(Icons.explore),
                      label: const Text('Indoor Guide (Floors & Facilities)', style: TextStyle(fontSize: 16)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showIndoorGuide(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => IndoorGuideBottomSheet(location: location),
    );
  }
}

// Simple reusable bottom sheet for indoor guide
class IndoorGuideBottomSheet extends StatefulWidget {
  final CampusLocation location;
  const IndoorGuideBottomSheet({super.key, required this.location});

  @override
  State<IndoorGuideBottomSheet> createState() => _IndoorGuideBottomSheetState();
}

class _IndoorGuideBottomSheetState extends State<IndoorGuideBottomSheet> {
  int selectedFloorIndex = 0;

  @override
  Widget build(BuildContext context) {
    final floors = widget.location.floors;
    final currentFloor = floors[selectedFloorIndex];

    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Text(
            "${widget.location.name} – Indoor Guide",
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),

          // Floor tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: List.generate(floors.length, (i) {
                final isSelected = i == selectedFloorIndex;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(floors[i].level),
                    selected: isSelected,
                    onSelected: (_) => setState(() => selectedFloorIndex = i),
                    selectedColor: Colors.red,
                    labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black),
                  ),
                );
              }),
            ),
          ),

          const SizedBox(height: 12),

          // Floor plan image
          Expanded(
            child: Image.network(
              currentFloor.imageUrl,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Icon(Icons.image_not_supported, size: 120),
            ),
          ),

          // Facilities list
          Expanded(
            child: ListView.builder(
              itemCount: currentFloor.facilities.length,
              itemBuilder: (context, i) {
                final f = currentFloor.facilities[i];
                return ListTile(
                  leading: const Icon(Icons.place, color: Colors.red),
                  title: Text(f.name),
                  subtitle: Text(f.description),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}