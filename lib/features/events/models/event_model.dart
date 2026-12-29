enum EventStatus { draft, published, cancelled, completed }

enum EventVisibility { public, community, private }

class EventModel {
  final String eventId;
  final String? communityId;
  final String hostUserId;
  final String title;
  final String description;
  final String category;
  final String venue;
  final double? latitude;
  final double? longitude;
  final String? imageUrl;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime? registrationDeadline;
  final int capacity;
  final EventStatus status;
  final EventVisibility visibility;
  final DateTime createdAt;

  const EventModel({
    required this.eventId,
    this.communityId,
    required this.hostUserId,
    required this.title,
    required this.description,
    required this.category,
    required this.venue,
    this.latitude,
    this.longitude,
    this.imageUrl,
    required this.startDate,
    required this.endDate,
    this.registrationDeadline,
    required this.capacity,
    this.status = EventStatus.draft,
    this.visibility = EventVisibility.public,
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
      'latitude': latitude,
      'longitude': longitude,
      'image_url': imageUrl,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'registrationDeadline': registrationDeadline?.toIso8601String(),
      'capacity': capacity,
      'status': status.name,
      'visibility': visibility.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory EventModel.fromMap(Map<String, dynamic> map) {
    return EventModel(
      eventId: (map['eventId'] ?? map['event_id']) as String,
      communityId: (map['communityId'] ?? map['community_id']) as String?,
      hostUserId: (map['hostUserId'] ?? map['host_user_id']) as String,
      title: map['title'] as String,
      description: map['description'] as String,
      category: map['category'] as String,
      venue: map['venue'] as String,
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      imageUrl: (map['image_url'] ?? map['imageUrl']) as String?,
      startDate: DateTime.parse(
        (map['startDate'] ?? map['start_date']).toString(),
      ),
      endDate: DateTime.parse((map['endDate'] ?? map['end_date']).toString()),
      registrationDeadline: (map['registrationDeadline'] ?? map['registration_deadline']) == null
          ? null
          : DateTime.parse((map['registrationDeadline'] ?? map['registration_deadline']).toString()),
      capacity: ((map['capacity'] as num)).toInt(),
      status: EventStatus.values.firstWhere(
        (e) => e.name == map['status'],
        orElse: () => EventStatus.draft,
      ),
      visibility: EventVisibility.values.firstWhere(
        (e) => e.name == map['visibility'],
        orElse: () => EventVisibility.public,
      ),
      createdAt: DateTime.parse(
        (map['createdAt'] ?? map['created_at']).toString(),
      ),
    );
  }

  EventModel copyWith({
    String? communityId,
    bool clearCommunityId = false,
    String? title,
    String? description,
    String? category,
    String? venue,
    double? latitude,
    double? longitude,
    bool clearLocation = false,
    String? imageUrl,
    bool clearImage = false,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? registrationDeadline,
    int? capacity,
    EventStatus? status,
    EventVisibility? visibility,
  }) {
    return EventModel(
      eventId: eventId,
      communityId: clearCommunityId ? null : communityId ?? this.communityId,
      hostUserId: hostUserId,
      title: title ?? this.title,
      description: description ?? this.description,
      category: category ?? this.category,
      venue: venue ?? this.venue,
      latitude: clearLocation ? null : latitude ?? this.latitude,
      longitude: clearLocation ? null : longitude ?? this.longitude,
      imageUrl: clearImage ? null : imageUrl ?? this.imageUrl,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      registrationDeadline: registrationDeadline ?? this.registrationDeadline,
      capacity: capacity ?? this.capacity,
      status: status ?? this.status,
      visibility: visibility ?? this.visibility,
      createdAt: createdAt,
    );
  }
}
