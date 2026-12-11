import 'event_role.dart';

class EventUserRole {
  final String userId;
  final String eventId;
  final EventRole role;

  const EventUserRole({
    required this.userId,
    required this.eventId,
    required this.role,
  });

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'eventId': eventId,
      'role': role.name,
    };
  }

  factory EventUserRole.fromMap(Map<String, dynamic> map) {
    return EventUserRole(
      userId: map['userId'] as String,
      eventId: map['eventId'] as String,
      role: EventRole.values.firstWhere(
        (value) => value.name == map['role'],
        orElse: () => EventRole.staff,
      ),
    );
  }
}
