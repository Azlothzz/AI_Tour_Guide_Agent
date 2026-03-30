// settings_screen.dart
import 'package:flutter/material.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.red,
      ),
      body: ListView(
        children: [
          // ───── USER GUIDE (first & most important) ─────
          ListTile(
            leading: const Icon(Icons.book_outlined, color: Colors.red, size: 28),
            title: const Text('User Guide', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Learn every feature of the app'),
            onTap: () => _showUserGuide(context),
          ),

          const Divider(height: 1),

          // About
          ListTile(
            leading: const Icon(Icons.info_outline, color: Colors.red),
            title: const Text('About the App'),
            subtitle: const Text('Version 1.0.0 • FYP 2025'),
            onTap: () => _showAbout(context),
          ),

          // Version
          ListTile(
            leading: const Icon(Icons.code, color: Colors.red),
            title: const Text('App Version'),
            subtitle: const Text('1.0.0 (Build 1)'),
          ),

          // Report Issue
          ListTile(
            leading: const Icon(Icons.bug_report_outlined, color: Colors.red),
            title: const Text('Report an Issue'),
            subtitle: const Text('Help us improve the app'),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Report feature coming soon!')),
              );
            },
          ),

          // Privacy (placeholder)
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined, color: Colors.red),
            title: const Text('Privacy & Data'),
            subtitle: const Text('How we handle your location & echoes'),
            onTap: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Privacy section coming soon')),
              );
            },
          ),

          const Divider(),

          // Optional future items you can add anytime
          // ListTile(leading: Icon(Icons.delete), title: Text('Clear Cache'), ...),
          // ListTile(leading: Icon(Icons.logout), title: Text('Sign Out'), ...),
        ],
      ),
    );
  }

  // ───── CLEAN USER GUIDE (all features explained) ─────
  void _showUserGuide(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('PolyU AI Tour Guide – User Guide'),
        content: const SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('🎯 Main Features', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              SizedBox(height: 12),

              Text('📍 Real-time AI Narrator\n'
                  '   • Proactive voice guidance as you walk\n'
                  '   • Updates every few minutes with useful info'),

              SizedBox(height: 12),
              Text('📸 AI Vision Scan (Top-right camera icon)\n'
                  '   • Point camera at any building → GPT-4o instantly tells you what it is + fun facts'),

              SizedBox(height: 12),
              Text('🗺️ Smart Walking Routes\n'
                  '   • Tap any marker or dropdown → perfect route with campus shortcuts'),

              SizedBox(height: 12),
              Text('🏠 Indoor Navigation\n'
                  '   • Tap any building → “Indoor Guide” button\n'
                  '   • Floor plans, zoomable, facility pins & descriptions'),

              SizedBox(height: 12),
              Text('💬 Ask the Guide (Big mic button)\n'
                  '   • Voice or text chat with the AI narrator'),

              SizedBox(height: 12),
              Text('🗣️ Leave an Echo (Mic icon in AppBar)\n'
                  '   • Record or type anonymous tips for future students'),

              SizedBox(height: 12),
              Text('📢 Echoes Wall\n'
                  '   • Read what other students left behind'),

              SizedBox(height: 12),
              Text('🍽️ Facilities Screen\n'
                  '   • Canteens, banks, study areas with menus & photos'),

              SizedBox(height: 12),
              Text('🚦 Live Info\n'
                  '   • Crowd levels, shuttle bus times, current weather'),

              SizedBox(height: 12),
              Text('👤 Personalization\n'
                  '   • Tap “More Features” (hamburger) → Profile to set your interests'),

              SizedBox(height: 20),
              Text('Just explore and have fun! The app learns your preferences and becomes smarter every time you use it.',
                  style: TextStyle(fontStyle: FontStyle.italic)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it!', style: TextStyle(color: Colors.red, fontSize: 16)),
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showAboutDialog(
      context: context,
      applicationName: 'PolyU AI Tour Guide',
      applicationVersion: '1.0.0',
      applicationIcon: const Icon(Icons.school, size: 48, color: Colors.red),
      children: [
        const Text('Final Year Project 2025\n'
            'Built by ZHEN ZHANG Alex (22103518D)\n\n'
            'Features: Vision + LLM + Indoor Maps + Echoes + Live Campus Data'),
      ],
    );
  }
}