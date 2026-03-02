# PolyU AI Tour Guide

**Mobile App Tour Guide with Vision and LLM for University Campus**

A Flutter-based cross-platform mobile application that provides an intelligent, AI-powered tour guide for The Hong Kong Polytechnic University (PolyU) campus. Features real-time navigation, context-aware narration, voice chat, personalization, and dynamic campus events.

**Status (January 2026)**: Functional prototype with real DeepSeek LLM integration. Vision component planned.


Code Structure & Key Files

All source code is in the `lib/` folder.

**main.dart**: App entry point and main screen. Contains the interactive Google Map, state management (position, route, destination), UI layout (dropdown, FABs), location stream, narration triggers, and chat dialog. Core logic for event-based narration and routing. 
**destination_model.dart**: Defines the `CampusLocation` class. Contains the list of 10+ PolyU landmarks with IDs, names, coordinates, categories, stories, and image URLs. Centralized data source for all landmarks. 
**map_service.dart**: Handles navigation: fetches walking routes via Google Directions API, draws polylines, and provides current location helper. 
**llm_service.dart**: Manages LLM interaction with DeepSeek API (via `openai_dart`). Includes `generateNarrative` (for proximity/destination narration) and `getLLMResponse` (for chat). Supports mock mode fallback. 
**narrator_service.dart**: Builds rich context prompts by combining user location, preferences, nearby landmarks, current time, and dynamic events. Sends context to LLMService. 
**events_service.dart**: Provides time-based mock campus events (e.g., Monday lunch specials, quiet hours) that are injected into narration context. 
**user_profile_service.dart** : Manages user interest preferences using SharedPreferences (categories: Dining, Study Areas, Events, etc.). 
**profile_settings_screen.dart**: UI for selecting and saving user interests (checkboxes). 
**landmark_detail_bottom_sheet.dart**: Modern bottom sheet UI shown on marker tap: displays landmark image, story, category badge, and Cancel/Go buttons. 

---

pubspec.yaml – Key Dependencies

```yaml
dependencies:
  flutter:
    sdk: flutter
  google_maps_flutter: ^2.5.0       
  geolocator: ^11.0.0               
  openai_dart: ^0.5.0                  
  flutter_tts: ^4.2.3                 
  speech_to_text: ^7.3.0             
  dio: ^5.4.0                         
  shared_preferences: ^2.2.2         
  flutter_dotenv: ^5.1.0               
  cupertino_icons: ^1.0.8

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.0