import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:ui' show Offset;

/// Indoor floor data
class Facility {
  final String name;
  final String description;
  final String? icon;
  final Offset? position;  // ← Added for polyline/pin positions (normalized 0-1 on image)

  const Facility({
    required this.name,
    required this.description,
    this.icon,
    this.position,
  });

  factory Facility.fromMap(Map<String, dynamic> map) {
    final posMap = map['position'] as Map<String, dynamic>?;

    double dx = 0.0;
    double dy = 0.0;

    if (posMap != null) {
      // Support BOTH old style (dx/dy) and new Firebase style (x/y)
      dx = double.tryParse(posMap['x']?.toString() ?? posMap['dx']?.toString() ?? '0') ?? 0.0;
      dy = double.tryParse(posMap['y']?.toString() ?? posMap['dy']?.toString() ?? '0') ?? 0.0;
    }

    return Facility(
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      icon: map['icon'],
      position: posMap != null ? Offset(dx, dy) : null,
    );
  }
}

class Floor {
  final String level;
  final String imageUrl;        // ← Now uses assets/
  final List<Facility> facilities;

  const Floor({
    required this.level,
    required this.imageUrl,
    required this.facilities,
  });

  factory Floor.fromMap(Map<String, dynamic> map) {
    return Floor(
      level: map['level'] ?? '',
      imageUrl: map['imageUrl'] ?? '',
      facilities: (map['facilities'] as List<dynamic>? ?? [])
          .map((f) => Facility.fromMap(f as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// Updated CampusLocation with indoor support + menuSummary for Facilities screen
class CampusLocation {
  final String id;
  final String name;
  final LatLng coordinates;
  final String category;
  final String storyContent;
  final String imageUrl;
  final List<Floor> floors;
  final String? menuSummary;          // ← NEW: for canteens & facilities screen
  final List<String> dishImageUrls;
  final String blockLocation;

  const CampusLocation({
    required this.id,
    required this.name,
    required this.coordinates,
    required this.category,
    required this.storyContent,
    required this.imageUrl,
    this.floors = const [],
    this.menuSummary,                 // ← NEW
    this.dishImageUrls = const [],
    this.blockLocation = '',
  });

  CampusLocation copyWith({
    List<Floor>? floors,
    String? menuSummary,              // ← NEW
    List<String>? dishImageUrls,
    String? blockLocation,
  }) {
    return CampusLocation(
      id: id,
      name: name,
      coordinates: coordinates,
      category: category,
      storyContent: storyContent,
      imageUrl: imageUrl,
      floors: floors ?? this.floors,
      menuSummary: menuSummary ?? this.menuSummary,   // ← NEW
      dishImageUrls: dishImageUrls ?? this.dishImageUrls,
      blockLocation: blockLocation ?? this.blockLocation,
    );
  }

  factory CampusLocation.fromMap(Map<String, dynamic> map) {
    print('Parsing location ID: ${map['id'] ?? map['Id'] ?? 'unknown'}');

    // Support BOTH "coordinates" and "Coordinates" (Firestore Console often capitalises)
    final coordsMap = (map['coordinates'] ?? map['Coordinates']) as Map<String, dynamic>?;

    double lat = 0.0;
    double lng = 0.0;

    if (coordsMap != null) {
      // Support both lowercase and Capital keys inside the map
      final latKey = coordsMap['latitude'] ?? coordsMap['Latitude'];
      final lngKey = coordsMap['longitude'] ?? coordsMap['Longitude'];

      lat = double.tryParse(latKey?.toString() ?? '0') ?? 0.0;
      lng = double.tryParse(lngKey?.toString() ?? '0') ?? 0.0;

      print('✅ Parsed coordinates for ${map['id']}: Lat $lat, Lng $lng');
    } else {
      print('⚠️ WARNING: No coordinates map found for ${map['id'] ?? 'unknown'} → using (0,0)');
    }

    return CampusLocation(
      id: map['id'] ?? map['Id'] ?? 'unknown',
      name: map['name'] ?? map['Name'] ?? '',
      coordinates: LatLng(lat, lng),
      category: map['category'] ?? map['Category'] ?? '',
      storyContent: map['storyContent'] ?? map['StoryContent'] ?? map['storycontent'] ?? '',
      imageUrl: map['imageUrl'] ?? map['ImageUrl'] ?? '',
      floors: [],  // Floors loaded separately
      menuSummary: map['menuSummary'] ?? '',   // ← NEW
      dishImageUrls: List<String>.from(map['dishImageUrls'] ?? []),
      blockLocation: map['blockLocation'] ?? '',
    );
  }

  static const List<CampusLocation> polyULocations = [
    CampusLocation(
      id: 'default',
      name: 'Select a Destination',
      coordinates: LatLng(0, 0),
      category: 'N/A',
      storyContent: "",
      imageUrl: "",
    ),
    CampusLocation(
      id: 'entrance',
      name: 'Main Entrance',
      coordinates: LatLng(22.302824, 114.178302),
      category: 'Academic',
      storyContent: "The iconic main gate, marking the start of your PolyU journey. The Z-Block is home to the Faculty of Engineering.",
      imageUrl: "https://www.polyu.edu.hk/publications/excelximpact/f/excel_article/869/1420p800/AB81.png",
    ),
    CampusLocation(
      id: 'library',
      name: 'Library',
      coordinates: LatLng(22.3034, 114.1799),
      category: 'Facility',
      storyContent: "The Pao Yue-kong Library spans seven levels with extensive study and collaboration spaces.",
      imageUrl: "https://www.lib.polyu.edu.hk/history-2025/slides/2020b-2.jpg",
      floors: [
        // 6/F - Forum, Bubble, Group Rooms, Terrace, etc.
        Floor(
          level: "6/F",
          imageUrl: "assets/library_6fn.png",  // Update to your actual asset path
          facilities: [
            Facility(
              name: "Forum",
              description: "Video wall + terraced seating for 60+ people",
              position: Offset(0.50, 0.60),  // Bottom-rightish in screenshot
            ),
            Facility(
              name: "Group Rooms",
              description: "Bookable rooms with monitors and whiteboards",
              position: Offset(0.45, 0.50),
            ),
          ],
        ),
        Floor(
          level: "5/F",
          imageUrl: "assets/library_5fn.png",
          facilities: [
            Facility(
              name: "Quiet Study Areas",
              description: "Individual desks and carrels",
              position: Offset(0.18, 0.40),
            ),
            Facility(
              name: "Large Book D-G",
              description: "Large book collection section D-G",
              position: Offset(0.80, 0.63),
            ),
          ],
        ),

        // 4/F - i-Space, Digital Makerspace, Quiet Study (added 2 extras: Digital Visualisation Room, Group Study)
        Floor(
          level: "4/F",
          imageUrl: "assets/library_4fn.png",
          facilities: [
            Facility(
              name: "i-Space",
              description: "Computers, digital facilities. Quiet/collaboration areas.",
              position: Offset(0.20, 0.50),
            ),
            Facility(
              name: "Digital Visualization Room",
              description: "Tech support, 3D printing, makers tools",
              position: Offset(0.10, 0.15),
            ),
          ],
        ),

        // 3/F - Learning Labs, Quiet/Group Study, AV Carrels (added 2 extras: Online Meeting Rooms, Quiet Study)
        Floor(
          level: "3/F",
          imageUrl: "assets/library_3fn.png",
          facilities: [
            Facility(
              name: "Computers & Study Areas",
              description: "Quiet/group study with PCs",
              position: Offset(0.22, 0.65),
            ),
            Facility(
              name: "Learning Labs",
              description: "Learning Lab 1, 2, 3 for hands-on sessions",
              position: Offset(0.50, 0.70),
            ),
          ],
        ),

        // 1/F - 24-Hour Study Centre, Group Rooms, Seminar Rooms
        Floor(
          level: "1/F",
          imageUrl: "assets/library_1fn.png",
          facilities: [
            Facility(
              name: "24-Hour Study Centre",
              description: "PCs, printers, scanners, multi-purpose",
              position: Offset(0.40, 0.50),
            ),
            Facility(
              name: "Group Rooms",
              description: "Bookable collaborative spaces",
              position: Offset(0.65, 0.40),
            ),
          ],
        ),
        Floor(
          level: "P/F (Podium)",
          imageUrl: "assets/library_pfn.png",
          facilities: [
            Facility(
              name: "Main Entrance & Service Counter",
              description: "Information desk and self-check machines",
              position: Offset(0.35, 0.75),
            ),
            Facility(
              name: "Self-service machines",
              description: "",  // Empty in screenshot; add details if needed (e.g., for checkouts)
              position: Offset(0.3, 0.25),  // Approximate: Nearby printing area
            ),
            Facility(
              name: "AV Collection & New Books",
              description: "Media resources and recent publications",
              position: Offset(0.4, 0.3),
            ),
          ],
        ),
        Floor(
          level: "G/F",
          imageUrl: "assets/library_gfn.png",
          facilities: [
            Facility(name: "Main Entrance & Service Counter", description: "Information desk and self-check machines", position: Offset(0.2, 0.8)),
            Facility(name: "Group Study Rooms", description: "Bookable group discussion rooms", position: Offset(0.5, 0.3)),
            Facility(name: "Special Collections", description: "Rare books and archives", position: Offset(0.8, 0.6)),
          ],
        ),
      ],
    ),
    CampusLocation(
      id: 'sports_hall',
      name: 'Sports Center',
      coordinates: LatLng(22.305332, 114.179998),
      category: 'Recreational',
      storyContent: "Home to the main indoor sports facilities, including basketball courts and a swimming pool.",
      imageUrl: "https://www.polyu.edu.hk/sao/-/media/department/sao/content/srss/facilities/sports-facilities/photo/ssc-basketball-court-3.jpg?h=450&w=600",
    ),
    CampusLocation(
      id: 'innovation_tower',
      name: 'Jockey Club Innovation Tower',
      coordinates: LatLng(22.305247, 114.179348),
      category: 'Academic',
      storyContent: "Designed by Zaha Hadid, this futuristic building is home to the School of Design and is a masterpiece of modern architecture.",
      imageUrl: "https://upload.wikimedia.org/wikipedia/commons/thumb/1/18/Wikimania_2013_04404.JPG/1200px-Wikimania_2013_04404.JPG",
    ),
    CampusLocation(
      id: 'auditorium',
      name: 'Jockey Club Auditorium',
      coordinates: LatLng(22.304820, 114.180458),
      category: 'Events',
      storyContent: "A multi-purpose venue with a seating capacity of over 1,000. It is a landmark for cultural activities at PolyU and is known for its classic red-brick architecture and semi-circular design.",
      imageUrl: "https://fpf.ccidahk.gov.hk/common/images/location/00813/00813f.jpg", // Note: This is for a similar theater; replace if needed with a more accurate search
    ),
    CampusLocation(
      id: 'seven_eleven',
      name: '7-Eleven',
      coordinates: LatLng(22.3044, 114.1793),
      category: 'Convenience',
      storyContent: "A 24/7 convenience store on campus for quick snacks, drinks, and essentials.",
      imageUrl: "https://www.polyu.edu.hk/fo/-/media/department/fo/content/suppliers-and-visitors/other-campus-wide-facilities/711.jpg",
    ),
    CampusLocation(
      id: 'industrial_centre',
      name: 'Industrial Centre',
      coordinates: LatLng(22.3056, 114.1807),
      category: 'Academic',
      storyContent: "A hands-on learning hub for engineering students with workshops and labs.",
      imageUrl: "https://www.polyu.edu.hk/ic/ic/-/media/department/ic/setting/ic-thumbnail.jpg",
      floors: [
        // 5/F - Fashion Maker Lab, IE Maker Lab, 3D Printing Facility, etc.
        Floor(
          level: "5/F",
          imageUrl: "assets/ic_5f.png",
          facilities: [
            Facility(
              name: "Fashion Maker Lab",
              description: "Workshop for fashion design and prototyping",
              position: Offset(0.40, 0.50),  // Placeholder - adjust based on your image
            ),
            Facility(
              name: "Innovation Entrepreneurship Maker Lab (IE Maker Lab)",
              description: "Space for innovation and entrepreneurship projects",
              position: Offset(0.60, 0.60),
            ),
            Facility(
              name: "University Research Facility in 3D Printing",
              description: "Advanced 3D printing research lab",
              position: Offset(0.30, 0.40),
            ),
            Facility(
              name: "Student Project Corner",
              description: "Dedicated area for student projects",
              position: Offset(0.50, 0.70),
            ),
          ],
        ),

        Floor(
          level: "4/F",
          imageUrl: "assets/ic_4f.png",
          facilities: [
            Facility(
              name: "Artificial Intelligence & Robotics Lab (AIR Lab)",
              description: "Lab for AI and robotics development",
              position: Offset(0.45, 0.55),  // Placeholder
            ),
            Facility(
              name: "Plastics & Food Waste Innovation Maker Lab",
              description: "Innovation lab for sustainable materials",
              position: Offset(0.35, 0.45),
            ),
            Facility(
              name: "CNC Machining Workshop",
              description: "Area for CNC milling and turning",
              position: Offset(0.65, 0.65),  // Extra based on facilities list
            ),
            Facility(
              name: "Project Bases",
              description: "Workspaces for temporary projects",
              position: Offset(0.25, 0.35),
            ),
          ],
        ),

        // 3/F - Assuming general workshops; add based on typical IC setup
        Floor(
          level: "3/F",
          imageUrl: "assets/ic_3f.png",
          facilities: [
            Facility(
              name: "Surface Engineering Lab",
              description: "Lab for surface treatments and coatings",
              position: Offset(0.50, 0.50),  // Placeholder
            ),
            Facility(
              name: "Material Processing Workshop",
              description: "Workshop for material testing and processing",
              position: Offset(0.40, 0.60),
            ),
            Facility(
              name: "3D Scanning Facility",
              description: "Area for 3D scanning and modeling",
              position: Offset(0.60, 0.40),  // Extra
            ),
            Facility(
              name: "EDM Workshop",
              description: "Electrical Discharge Machining for hard metals",
              position: Offset(0.30, 0.70),  // Extra
            ),
          ],
        ),

        // 1/F - Materials Testing, Performance Structure Workshops
        Floor(
          level: "1/F",
          imageUrl: "assets/ic_1f.png",
          facilities: [
            Facility(
              name: "Materials Testing and Processing Workshop",
              description: "Workshop for materials testing and processing",
              position: Offset(0.40, 0.50),  // Placeholder
            ),
            Facility(
              name: "Performance Structure Workshop",
              description: "Workshop for structural performance testing",
              position: Offset(0.60, 0.60),
            ),
            Facility(
              name: "CNC Turn-Mill Centre",
              description: "9-Axis CNC for complex parts",
              position: Offset(0.30, 0.40),
            ),
            Facility(
              name: "Project Workspaces",
              description: "Bases for fabrication projects",
              position: Offset(0.50, 0.70),
            ),
          ],
        ),

        // G/F - Maker Labs, general facilities
        Floor(
          level: "G/F",
          imageUrl: "assets/ic_gf.png",
          facilities: [
            Facility(
              name: "007 Maker Lab",
              description: "General maker lab for projects",
              position: Offset(0.45, 0.55),  // Placeholder
            ),
            Facility(
              name: "3D Printer - Bambu X1 Carbon",
              description: "High-speed 3D printing station",
              position: Offset(0.35, 0.45),
            ),
            Facility(
              name: "5G SIM Router Area",
              description: "Connectivity hub for projects",
              position: Offset(0.55, 0.65),
            ),
            Facility(
              name: "Student Workstations",
              description: "Work areas for hands-on engineering",
              position: Offset(0.25, 0.35),
            ),
          ],
        ),

        // P/F (Podium) - Assuming entrance/main areas; add general facilities
        Floor(
          level: "P/F",
          imageUrl: "assets/ic_pf.png",
          facilities: [
            Facility(
              name: "Main Entrance & Reception",
              description: "Entry point and information desk",
              position: Offset(0.50, 0.80),  // Placeholder, often bottom
            ),
            Facility(
              name: "General Workshop Area",
              description: "Multi-purpose engineering workspace",
              position: Offset(0.40, 0.50),
            ),
            Facility(
              name: "Pygame/Chess Development Lab",
              description: "Area for game development and simulations",
              position: Offset(0.60, 0.60),  // Based on available libs, but fictional
            ),
            Facility(
              name: "Multimedia Facilities",
              description: "MIDI and audio processing setups",
              position: Offset(0.30, 0.40),
            ),
          ],
        ),
      ],
    ),



    CampusLocation(
      id: 'core_p',
      name: 'Core P (Anita Chan Lai Ling Building)',
      coordinates: LatLng(22.303675553804542, 114.1804083808579),
      category: 'Academic',
      storyContent: "Core P houses many academic offices and research labs. Perfect for meeting professors.",
      imageUrl: "",
    ),
    CampusLocation(
      id: 'core_h',
      name: 'Core H',
      coordinates: LatLng(22.3038, 114.1787),  // exact from Firebase
      category: 'Academic',
      storyContent: "Core H is an academic building housing various departments and offices, including Prof. NGAI Grace's office at HJ628 on 6/F.",
      imageUrl: "",
    ),
    CampusLocation(
      id: 'core_q',
      name: 'Core Q',
      coordinates: LatLng(22.30510, 114.17920),
      category: 'Academic',
      storyContent: "Core Q academic building.",
      imageUrl: "",
    ),

    CampusLocation(
      id: 'u_garden',
      name: 'U Garden',
      coordinates: LatLng(22.302837, 114.179484),
      category: 'Dining',
      storyContent: "The largest dining facility on campus, famous for its inexpensive Cantonese cuisine.",
      imageUrl: "https://pbs.twimg.com/media/GgwnVIabIAAlmzF.jpg", // keep your current main photo
      menuSummary: "Popular items: Cantonese BBQ Pork Rice (\$38), Lemon Tea (\$12), Fried Noodles (\$35). Open 7:30am–8pm.",
      dishImageUrls: [
        "assets/dishes/chasiu.jpg",
        "assets/dishes/milktea.jpg",
        "assets/dishes/friednoodles.jpg",
      ],
      blockLocation: "U Block",
    ),

    // Do the same for VS Canteen and S Canteen (copy the dishImageUrls block)

    CampusLocation(
      id: 'vs_canteen',
      name: 'VS Canteen',
      coordinates: LatLng(22.3047, 114.1790),
      category: 'Dining',
      storyContent: "A popular student canteen in V block offering quick meals and snacks for busy days.",
      imageUrl: "https://hongkongfp.com/wp-content/uploads/2019/11/DSC04695.jpg",
      menuSummary: "Today's specials: Baked Pork Chop Rice (\$45), Chicken Wings (\$28), Milk Tea (\$18). Open 8am–8pm.",
      dishImageUrls: [
        "assets/dishes/chickenrice.jpg",
        "assets/dishes/icetea.jpg",
        "assets/dishes/beefcurry.jpg",
      ],
      blockLocation: "V Block",
    ),

    CampusLocation(
      id: 's_canteen',
      name: 'S Canteen',
      coordinates: LatLng(22.3049, 114.1799),
      category: 'Dining',
      storyContent: "Student canteen in S block providing affordable local and international food options.",
      imageUrl: "https://pbs.twimg.com/media/F_nBn53agAA3yzE.jpg",
      menuSummary: "Popular items: Japanese Curry (\$42), Thai Green Curry (\$48), Fresh Juice (\$22). Open 7am–9pm.",
      dishImageUrls: [
        "assets/dishes/hotpot.jpg",
        "assets/dishes/burger.jpg",
        "assets/dishes/buffet.jpg",
      ],
      blockLocation: "S Block",
    ),

    CampusLocation(
      id: 'hsbc',
      name: 'HSBC Bank',
      coordinates: LatLng(22.3045, 114.1792),
      category: 'Bank',
      storyContent: "Full HSBC branch with ATM, counter service and foreign exchange right on campus.",
      imageUrl: "https://www.hsbc.com.hk/content/dam/hsbc/hk/images/branch/branch-polyu.jpg",
      menuSummary: null,
      blockLocation: "V Block",
    ),
    CampusLocation(
      id: 'bank_of_china',
      name: 'Bank of China',
      coordinates: LatLng(22.3038, 114.1795),
      category: 'Bank',
      storyContent: "Bank of China with 24/7 ATM and foreign exchange services.",
      imageUrl: "",
      menuSummary: null,
      blockLocation: "V Block",
    ),
  ];
}