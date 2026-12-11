enum RegistrationStatus {
  registered,
  cancelled,
  checkedIn,
}

class RegistrationModel {
  final String registrationId;
  final String eventId;
  final String userId;
  final String attendeeName;
  final String attendeeEmail;
  final DateTime registeredAt;
  final RegistrationStatus status;

  const RegistrationModel({
    required this.registrationId,
    required this.eventId,
    required this.userId,
    required this.attendeeName,
    required this.attendeeEmail,
    required this.registeredAt,
    this.status = RegistrationStatus.registered,
  });

  RegistrationModel copyWith({
    String? registrationId,
    String? eventId,
    String? userId,
    String? attendeeName,
    String? attendeeEmail,
    DateTime? registeredAt,
    RegistrationStatus? status,
  }) {
    return RegistrationModel(
      registrationId: registrationId ?? this.registrationId,
      eventId: eventId ?? this.eventId,
      userId: userId ?? this.userId,
      attendeeName: attendeeName ?? this.attendeeName,
      attendeeEmail: attendeeEmail ?? this.attendeeEmail,
      registeredAt: registeredAt ?? this.registeredAt,
      status: status ?? this.status,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'registrationId': registrationId,
      'eventId': eventId,
      'userId': userId,
      'attendeeName': attendeeName,
      'attendeeEmail': attendeeEmail,
      'registeredAt': registeredAt.toIso8601String(),
      'status': status.name,
    };
  }

  factory RegistrationModel.fromMap(Map<String, dynamic> map) {
    return RegistrationModel(
      registrationId: map['registrationId'] as String,
      eventId: map['eventId'] as String,
      userId: map['userId'] as String,
      attendeeName: map['attendeeName'] as String,
      attendeeEmail: map['attendeeEmail'] as String,
      registeredAt: DateTime.parse(
        map['registeredAt'] as String,
      ),
      status: RegistrationStatus.values.firstWhere(
        (status) => status.name == map['status'],
        orElse: () => RegistrationStatus.registered,
      ),
    );
  }
}
