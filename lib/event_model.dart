class CampusEvent {
  final String title;
  final String locationName;
  final String time; 
  final String description;

  const CampusEvent({
    required this.title,
    required this.locationName,
    required this.time,
    required this.description,
  });

  factory CampusEvent.fromMap(Map<String, dynamic> map) {
    return CampusEvent(
      title: map['title'] ?? '',
      locationName: map['locationName'] ?? '',
      time: map['time'] ?? '',  // Or convert Timestamp if needed: (map['startTime'] as Timestamp?)?.toDate().toString() ?? ''
      description: map['description'] ?? '',
    );
  }
}