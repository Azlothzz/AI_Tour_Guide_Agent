import 'package:flutter/material.dart';
import 'destination_model.dart';

class BuildingIndoorScreen extends StatefulWidget {
  final CampusLocation building;
  const BuildingIndoorScreen({super.key, required this.building});

  @override
  State<BuildingIndoorScreen> createState() => _BuildingIndoorScreenState();
}

class _BuildingIndoorScreenState extends State<BuildingIndoorScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  int _selectedFloorIndex = 0;
  int? _selectedFacilityIndex;

  @override
  void initState() {
    super.initState();
    final floorCount = widget.building.floors.length;
    _tabController = TabController(
      length: floorCount > 0 ? floorCount : 1,
      vsync: this,
      initialIndex: 0,
    );
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _selectedFloorIndex = _tabController.index;
          _selectedFacilityIndex = null;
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
    final floors = widget.building.floors;

    if (floors.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text('${widget.building.name} Indoor Guide')),
        body: const Center(child: Text('No floor plans loaded yet\nCheck Firebase')),
      );
    }

    final floor = floors[_selectedFloorIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.building.name} Indoor Guide'),
        backgroundColor: Colors.red,
      ),
      body: Column(
        children: [
          // Floor tabs
          Container(
            color: Colors.red[700],
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              labelColor: Colors.white,
              tabs: floors.map((f) => Tab(text: f.level)).toList(),
            ),
          ),

          // Lowered image (42% of screen — perfect balance)
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.42,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    return InteractiveViewer(
                      minScale: 0.8,
                      maxScale: 4.0,
                      child: Stack(
                        children: [
                          Image.asset(
                            floor.imageUrl.startsWith('assets/')
                                ? floor.imageUrl
                                : 'assets/${floor.imageUrl}',
                            fit: BoxFit.contain,
                            width: double.infinity,
                            height: double.infinity,
                            errorBuilder: (context, error, stackTrace) => Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.image_not_supported,
                                      size: 80, color: Colors.grey),
                                  Text('Missing image:\n${floor.imageUrl}'),
                                ],
                              ),
                            ),
                          ),
                          if (_selectedFacilityIndex != null)
                            ..._buildFacilityMarkers(floor, constraints),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),

          const SizedBox(height: 8),

          // Facilities list (clean cards)
          Expanded(
            child: Container(
              color: Colors.grey[50],
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                itemCount: floor.facilities.length,
                itemBuilder: (context, i) {
                  final fac = floor.facilities[i];
                  final isSelected = i == _selectedFacilityIndex;
                  return Card(
                    elevation: isSelected ? 4 : 1,
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    child: ListTile(
                      leading: Icon(Icons.place,
                          color: isSelected ? Colors.red : Colors.grey[600]),
                      title: Text(fac.name,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(fac.description),
                      tileColor: isSelected
                          ? Colors.red.withAlpha(20)  // ← fixed deprecation
                          : null,
                      onTap: () => setState(() =>
                      _selectedFacilityIndex = isSelected ? null : i),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ← This method was missing — now restored
  List<Widget> _buildFacilityMarkers(Floor floor, BoxConstraints constraints) {
    final fac = floor.facilities[_selectedFacilityIndex!];
    if (fac.position == null) return [];

    const double pinSize = 45.0;
    return [
      Positioned(
        left: fac.position!.dx * constraints.maxWidth - (pinSize / 2),
        top: fac.position!.dy * constraints.maxHeight - pinSize,
        child: const Icon(Icons.location_on, size: pinSize, color: Colors.red),
      ),
    ];
  }
}