import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'destination_model.dart';

class VisionService {
  final ImagePicker _picker = ImagePicker();
  final ImageLabeler _labeler = ImageLabeler(
    options: ImageLabelerOptions(confidenceThreshold: 0.5),
  );

  Future<ImageSource?> _showSourceDialog(BuildContext context) async {
    return showDialog<ImageSource>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Choose Source'),
        content: const Text('📸 Camera = best accuracy\n🖼️ Gallery = easier testing'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ImageSource.camera), child: const Text('📸 Camera')),
          TextButton(onPressed: () => Navigator.pop(ctx, ImageSource.gallery), child: const Text('🖼️ Gallery')),
        ],
      ),
    );
  }

  Future<CampusLocation?> scanLandmark(List<CampusLocation> allLocations, BuildContext context) async {
    final source = await _showSourceDialog(context);
    if (source == null) return null;

    final XFile? photo = await _picker.pickImage(source: source, imageQuality: 95);
    if (photo == null) return null;

    final inputImage = InputImage.fromFilePath(photo.path);
    final labels = await _labeler.processImage(inputImage);

    String rawLabels = labels.map((l) => '${l.label} (${l.confidence.toStringAsFixed(2)})').join(', ');
    debugPrint('=== VISION IMAGE LABELS ===\n$rawLabels\n========================');

    // Label → PolyU location mapping (no text OCR anymore!)
    final labelMap = {
      'innovation_tower': ['tower', 'skyscraper', 'glass', 'modern', 'curved', 'building'],
      'entrance': ['gate', 'entrance', 'sign', 'university', 'building', 'outdoor'],
      'auditorium': ['hall', 'theater', 'auditorium', 'building'],
      'library': ['library', 'book', 'study', 'building'],
      'u_garden': ['garden', 'park', 'plants', 'outdoor'],
      'sports_hall': ['sports', 'stadium', 'arena', 'hall'],
      'industrial_centre': ['industrial', 'workshop', 'factory'],
      'seven_eleven': ['store', 'shop', 'convenience'],
    };

    CampusLocation? bestMatch;
    double bestScore = 0.0;

    for (var loc in allLocations) {
      if (loc.id == 'default') continue;

      double score = 0.0;
      final keywords = labelMap[loc.id] ?? [];

      for (var label in labels) {
        final labelLower = label.label.toLowerCase();
        for (var kw in keywords) {
          if (labelLower.contains(kw)) {
            score += label.confidence * 120; // boost for matching labels
          }
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestMatch = loc;
      }
    }

    debugPrint('FINAL MATCH → ${bestMatch?.name ?? "NONE"} (score: ${bestScore.toStringAsFixed(1)})');

    if (bestMatch != null && bestScore >= 40) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ Recognized: ${bestMatch.name}'), backgroundColor: Colors.green),
      );
      return bestMatch;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not recognize clearly. Try a clearer photo.')),
    );
    return null;
  }

  void dispose() {
    _labeler.close();
  }
}