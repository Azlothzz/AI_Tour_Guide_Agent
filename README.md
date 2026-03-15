# PolyU AI Tour Guide

**Mobile App Tour Guide with Vision and LLM for University Campus**

A beautiful, intelligent Flutter-based mobile app that turns navigating The Hong Kong Polytechnic University (PolyU) into an engaging, conversational experience. Real-time AI narration, camera-based landmark recognition, personalized recommendations, indoor floor guides, and smart routing — all in one app.

![App Banner](https://via.placeholder.com/800x400/ c8102e/ffffff?text=PolyU+AI+Tour+Guide)  
*(Replace with a nice screenshot of the app in 3D mode)*

## ✨ Key Features

- **Real-time AI Narrator** — Proactive voice narration that updates as you walk (throttled every 15s)
- **Vision Recognition** — Point your camera at any building → instant landmark detection + narration (Google ML Kit + smart keyword matching)
- **Conversational Chat** — "Ask the Guide" voice/text chat powered by Azure GPT-4o
- **Personalization** — Choose interests (Dining, Study Areas, Events, Sports, etc.) → events and narration adapt automatically
- **Indoor Floor Guides** — Full interactive floor plans for **Library** and **Industrial Centre** with swipeable floors, zoomable images, and clickable facility pins
- **Smart Routing** — Walking routes with campus shortcuts (waypoints) for more natural paths
- **Custom 3D Map** — Clean PolyU-branded map style + toggle between 2D and 3D/hybrid mode
- **User Arrow Marker** — Real-time heading arrow that follows your direction
- **Custom Photo Markers** — Every landmark shows a circular photo of the actual building
- **Dynamic Events** — Live campus events from Firestore (with smart fallback)

## 🛠 Tech Stack

- **Flutter** (cross-platform iOS + Android)
- **Google Maps Flutter** + custom style + 3D buildings
- **Firebase** (Firestore, Auth, anonymous login)
- **Azure OpenAI (GPT-4o)** via `openai_dart`
- **Google ML Kit Text Recognition** (Vision)
- **Flutter TTS + Speech-to-Text**
- **Geolocator** (real-time position + heading)
- **Dio** (route API calls)

## 📁 Code Structure & Key Files

All source code is in the `lib/` folder.

| File | Purpose |
|------|--------|
| `main.dart` | App entry + main map screen (GoogleMap, narration, chat, 3D toggle, user arrow) |
| `destination_model.dart` | Core data models (`CampusLocation`, `Floor`, `Facility`) + all PolyU landmarks + floor plans |
| `building_indoor_screen.dart` | Beautiful interactive indoor guide (tabs, InteractiveViewer, facility pins) |
| `landmark_detail_bottom_sheet.dart` | Modern bottom sheet with image, story, category badge + "Indoor Guide" button |
| `vision_service.dart` | Camera/Gallery scanning with smart OCR + keyword matching |
| `narrator_service.dart` | Builds rich context (location, preferences, events) and sends to LLM |
| `llm_service.dart` | Azure GPT-4o integration + mock fallback |
| `map_service.dart` | Google Directions API with smart waypoints |
| `user_profile_service.dart` | Firestore preferences (interests) |
| `profile_settings_screen.dart` | Interest selection UI |
| `location_service.dart` | Loads locations + floors from Firestore |
| `events_service.dart` | Dynamic campus events |

## 🚀 How to Run

```bash
flutter clean
flutter pub get
flutter run
