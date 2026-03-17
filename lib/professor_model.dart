class Professor {
  final String name;
  final String office;
  final String buildingId;   // must match CampusLocation.id (e.g. 'innovation_tower')
  final String floor;

  const Professor({
    required this.name,
    required this.office,
    required this.buildingId,
    required this.floor,
  });

  factory Professor.fromMap(Map<String, dynamic> map) {
    return Professor(
      name: map['name'] ?? '',
      office: map['office'] ?? '',
      buildingId: map['buildingId'] ?? '',
      floor: map['floor'] ?? '',
    );
  }

  static const List<Professor> polyUProfessors = [
    Professor(
      name: "Prof. PANG WaiMan",
      office: "PQ821",
      buildingId: "core_p",
      floor: "8/F",
    ),
    Professor(
      name: "Prof. LEE Kam-pui Jonathan",
      office: "W402d",
      buildingId: "industrial_centre",
      floor: "4/F",
    ),
  ];
}