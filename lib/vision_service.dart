import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'destination_model.dart';

class VisionService {
  final ImagePicker _picker = ImagePicker();
  final TextRecognizer _textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

  Future<ImageSource?> _showSourceDialog(BuildContext context) async {
    return showDialog<ImageSource>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Choose Image Source'),
        content: const Text('Camera = real device\nGallery = easy testing on emulator'),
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

    final XFile? photo = await _picker.pickImage(source: source, imageQuality: 85);
    if (photo == null) return null;

    final inputImage = InputImage.fromFilePath(photo.path);
    final recognizedText = await _textRecognizer.processImage(inputImage);
    String rawText = recognizedText.text.toLowerCase().trim();

    debugPrint('=== VISION OCR RESULT ===');
    debugPrint('Raw text: "$rawText"');
    debugPrint('========================');

    // Strong, exclusive keywords (with real OCR garbage you saw)
    final keywordMap = {
      'entrance': ['entrance', 'main entrance', 'main gate', 'gate', 'z block'],
      'auditorium': [
        'auditorium', 'alditorum', 's0ckeycidt', 'jockeycidt', 'club auditorium',
        'jockey club auditorium', 'theatre', 'hall', 'anniversary'  // for the sign you saw
      ],
      'innovation_tower': ['innovation tower', 'jockey club innovation tower', 'zaha hadid', 'design tower'],
      'library': ['library', 'pao yue kong', 'pao yue-kong'],
      'u_garden': ['u garden'],
      'sports_hall': ['sports centre', 'sports center', 'sports hall'],
      'seven_eleven': ['7-eleven', 'seven eleven', '711'],
    };

    CampusLocation? bestMatch;
    int bestScore = -1;
    String debugScores = "";

    for (var loc in allLocations) {
      if (loc.id == 'default') continue;

      int score = 0;

      // 1. Exact ID match = instant win
      if (rawText.contains(loc.id)) {
        score = 300;
      }

      // 2. Keyword match (very high weight)
      final keywords = keywordMap[loc.id] ?? [];
      for (var kw in keywords) {
        if (rawText.contains(kw)) {
          score += 100;   // extremely high now
        }
      }

      // 3. Full name match
      if (rawText.contains(loc.name.toLowerCase())) {
        score += 60;
      }

      debugScores += "${loc.name}: $score | ";

      if (score > bestScore) {
        bestScore = score;
        bestMatch = loc;
      }
    }

    debugPrint('SCORES: $debugScores');
    debugPrint('BEST MATCH: ${bestMatch?.name} (score: $bestScore)');

    if (bestMatch != null && bestScore >= 80) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('✅ Found: ${bestMatch.name}'), backgroundColor: Colors.green),
      );
      return bestMatch;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not recognize clearly. Try closer photo.')),
    );
    return null;
  }

  void dispose() {
    _textRecognizer.close();
  }
}