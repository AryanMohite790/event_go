enum EventStatus {
  draft,
  published,
  cancelled,
  completed,
}

class EventModel {
  final String eventId;
  final String communityId;
  final String hostUserId;
  final String title;
  final String description;
  final String category;
  final String venue;
  final DateTime startDate;
  final DateTime endDate;
  final int capacity;
  final EventStatus status;
  final DateTime createdAt;

  const EventModel({
    required this.eventId,
    required this.communityId,
    required this.hostUserId,
    required this.title,
    required this.description,
    required this.category,
    required this.venue,
    required this.startDate,
    required this.endDate,
    required this.capacity,
    this.status = EventStatus.draft,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'eventId': eventId,
      'communityId': communityId,
      'hostUserId': hostUserId,
      'title': title,
      'description': description,
      'category': category,
      'venue': venue,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'capacity': capacity,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory EventModel.fromMap(Map<String, dynamic> map) {
    return EventModel(
      eventId: map['eventId'],
      communityId: map['communityId'],
      hostUserId: map['hostUserId'],
      title: map['title'],
      description: map['description'],
      category: map['category'],
      venue: map['venue'],
      startDate: DateTime.parse(map['startDate']),
      endDate: DateTime.parse(map['endDate']),
      capacity: map['capacity'],
      status: EventStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => EventStatus.draft,
      ),
      createdAt: DateTime.parse(map['createdAt']),
    );
  }

  EventModel copyWith({
    String? title,
    String? description,
    String? category,
    String? venue,
    DateTime? startDate,
    DateTime? endDate,
    int? capacity,
    EventStatus? status,
  }) {
    return EventModel(
      eventId: eventId,
      communityId: communityId,
      hostUserId: hostUserId,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      venue: venue ?? this.venue,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      capacity: capacity ?? this.capacity,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }
}
