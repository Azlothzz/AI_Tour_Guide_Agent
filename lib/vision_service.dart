import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'llm_service.dart';   // your existing service

class VisionService {
  final ImagePicker _picker = ImagePicker();
  final LLMService _llm = LLMService();

  Future<String?> scanLandmark(BuildContext context) async {
    final source = await _showSourceDialog(context);
    if (source == null) return null;

    final XFile? photo = await _picker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1200,
    );
    if (photo == null) return null;

    // Convert to base64
    final bytes = await photo.readAsBytes();
    final base64Image = base64Encode(bytes);

    // Show loading feedback
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Analyzing with GPT-4o Vision...')),
    );

    final narration = await _llm.analyzeLandmarkWithVision(base64Image);

    // Show + speak
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(narration), duration: const Duration(seconds: 6)),
    );

    return narration;
  }

  Future<ImageSource?> _showSourceDialog(BuildContext context) async {
    return showDialog<ImageSource>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AI Vision Scan'),
        content: const Text('📸 Camera = best accuracy\n🖼️ Gallery = quick testing'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, ImageSource.camera), child: const Text('📸 Camera')),
          TextButton(onPressed: () => Navigator.pop(ctx, ImageSource.gallery), child: const Text('🖼️ Gallery')),
        ],
      ),
    );
  }
}