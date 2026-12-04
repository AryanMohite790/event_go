import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role; // "attendee" or "organizer"

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
  });

  bool get isOrganizer => role == 'organizer';

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'name': name,
        'email': email,
        'role': role,
      };

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      uid: map['uid'] ?? id,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      role: map['role'] ?? 'attendee',
    );
  }
}

class CommunityModel {
  final String communityId;
  final String name;
  final String createdBy;

  CommunityModel({
    required this.communityId,
    required this.name,
    required this.createdBy,
  });

  Map<String, dynamic> toMap() => {
        'communityId': communityId,
        'name': name,
        'createdBy': createdBy,
      };

  factory CommunityModel.fromMap(Map<String, dynamic> map, String id) {
    return CommunityModel(
      communityId: map['communityId'] ?? id,
      name: map['name'] ?? '',
      createdBy: map['createdBy'] ?? '',
    );
  }
}

class EventModel {
  final String eventId;
  final String communityId;
  final String communityName;
  final String title;
  final String description;
  final DateTime dateTime;
  final String venue;
  final int capacity;
  final int registeredCount;
  final String createdBy;

  EventModel({
    required this.eventId,
    required this.communityId,
    required this.communityName,
    required this.title,
    required this.description,
    required this.dateTime,
    required this.venue,
    required this.capacity,
    required this.registeredCount,
    required this.createdBy,
  });

  bool get isFull => registeredCount >= capacity;

  Map<String, dynamic> toMap() => {
        'eventId': eventId,
        'communityId': communityId,
        'communityName': communityName,
        'title': title,
        'description': description,
        'dateTime': Timestamp.fromDate(dateTime),
        'venue': venue,
        'capacity': capacity,
        'registeredCount': registeredCount,
        'createdBy': createdBy,
      };

  factory EventModel.fromMap(Map<String, dynamic> map, String id) {
    final ts = map['dateTime'];
    return EventModel(
      eventId: map['eventId'] ?? id,
      communityId: map['communityId'] ?? '',
      communityName: map['communityName'] ?? 'General',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      dateTime: ts is Timestamp ? ts.toDate() : DateTime.now(),
      venue: map['venue'] ?? '',
      capacity: (map['capacity'] ?? 0) as int,
      registeredCount: (map['registeredCount'] ?? 0) as int,
      createdBy: map['createdBy'] ?? '',
    );
  }
}

class TicketModel {
  final String ticketId;
  final String eventId;
  final String eventTitle;
  final String venue;
  final String userId;
  final String userName;
  final bool checkedIn;
  final DateTime registeredAt;

  TicketModel({
    required this.ticketId,
    required this.eventId,
    required this.eventTitle,
    required this.venue,
    required this.userId,
    required this.userName,
    required this.checkedIn,
    required this.registeredAt,
  });

  Map<String, dynamic> toMap() => {
        'ticketId': ticketId,
        'eventId': eventId,
        'eventTitle': eventTitle,
        'venue': venue,
        'userId': userId,
        'userName': userName,
        'checkedIn': checkedIn,
        'registeredAt': Timestamp.fromDate(registeredAt),
      };

  factory TicketModel.fromMap(Map<String, dynamic> map, String id) {
    final ts = map['registeredAt'];
    return TicketModel(
      ticketId: map['ticketId'] ?? id,
      eventId: map['eventId'] ?? '',
      eventTitle: map['eventTitle'] ?? '',
      venue: map['venue'] ?? '',
      userId: map['userId'] ?? '',
      userName: map['userName'] ?? '',
      checkedIn: map['checkedIn'] ?? false,
      registeredAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }
}