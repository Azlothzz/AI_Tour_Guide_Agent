// building_indoor_screen.dart (unchanged)
import 'package:flutter/material.dart';
import 'destination_model.dart';

class BuildingIndoorScreen extends StatefulWidget {
  final CampusLocation building;

  const BuildingIndoorScreen({super.key, required this.building});

  @override
  State<BuildingIndoorScreen> createState() => _BuildingIndoorScreenState();
}

class _BuildingIndoorScreenState extends State<BuildingIndoorScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedFloorIndex = 0;
  int? _selectedFacilityIndex;  // NEW: Track selected facility for marking on map

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: widget.building.floors.length,
      vsync: this,
      initialIndex: _selectedFloorIndex,
    );

    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _selectedFloorIndex = _tabController.index;
          _selectedFacilityIndex = null;  // Reset selection when changing floors
        });
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final building = widget.building;
    if (building.floors.isEmpty) {
      return Scaffold(appBar: AppBar(title: Text('${building.name} Indoor Guide')), body: Center(child: Text('No indoor data available')));
    }

    final floor = building.floors[_selectedFloorIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text('${building.name} Indoor Guide'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Container(
            color: Colors.red[700],  // Dark red background to match app theme
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white60,
              labelStyle: const TextStyle(fontWeight: FontWeight.bold),
              unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.normal),
              indicatorColor: Colors.white,
              indicatorWeight: 3.0,
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: building.floors.map((f) => Tab(text: f.level)).toList(),
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: LayoutBuilder(  // NEW: Use LayoutBuilder to get dimensions for positioning markers
                    builder: (context, constraints) {
                      return InteractiveViewer(
                        child: Stack(
                          children: [
                            Image.asset(
                              floor.imageUrl,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) {
                                return const Center(
                                  child: Icon(Icons.error, color: Colors.red, size: 100),
                                );
                              },
                            ),
                            // NEW: Overlay marker if a facility is selected and has a position
                            if (_selectedFacilityIndex != null)
                              ..._buildFacilityMarkers(floor, constraints),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: floor.facilities.length,
                    itemBuilder: (context, i) {
                      final fac = floor.facilities[i];
                      final isSelected = i == _selectedFacilityIndex;
                      return ListTile(
                        leading: const Icon(Icons.place, color: Colors.red),
                        title: Text(fac.name),
                        subtitle: Text(fac.description),
                        tileColor: isSelected ? Colors.red.withOpacity(0.1) : null,  // Highlight selected
                        onTap: () {
                          setState(() {
                            // Toggle selection: deselect if already selected
                            _selectedFacilityIndex = (i == _selectedFacilityIndex) ? null : i;
                          });
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // NEW: Helper to build positioned markers
  List<Widget> _buildFacilityMarkers(Floor floor, BoxConstraints constraints) {
    final fac = floor.facilities[_selectedFacilityIndex!];
    if (fac.position == null) return [];

    final markerSize = 40.0;  // Size of the icon
    return [
      Positioned(
        left: fac.position!.dx * constraints.maxWidth - (markerSize / 2),  // Center the icon horizontally
        top: fac.position!.dy * constraints.maxHeight - markerSize,  // Anchor above the point vertically
        child: Icon(
          Icons.location_pin,
          size: markerSize,
          color: Colors.red,
        ),
      ),
    ];
  }
}