class TicketModel {
  final String ticketId;
  final String registrationId;
  final String eventId;
  final String userId;
  final String attendeeName;
  final String qrCodeData;
  final DateTime issuedAt;
  final bool isUsed;

  const TicketModel({
    required this.ticketId,
    required this.registrationId,
    required this.eventId,
    required this.userId,
    required this.attendeeName,
    required this.qrCodeData,
    required this.issuedAt,
    this.isUsed = false,
  });

  TicketModel copyWith({
    String? ticketId,
    String? registrationId,
    String? eventId,
    String? userId,
    String? attendeeName,
    String? qrCodeData,
    DateTime? issuedAt,
    bool? isUsed,
  }) {
    return TicketModel(
      ticketId: ticketId ?? this.ticketId,
      registrationId: registrationId ?? this.registrationId,
      eventId: eventId ?? this.eventId,
      userId: userId ?? this.userId,
      attendeeName: attendeeName ?? this.attendeeName,
      qrCodeData: qrCodeData ?? this.qrCodeData,
      issuedAt: issuedAt ?? this.issuedAt,
      isUsed: isUsed ?? this.isUsed,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'ticketId': ticketId,
      'registrationId': registrationId,
      'eventId': eventId,
      'userId': userId,
      'attendeeName': attendeeName,
      'qrCodeData': qrCodeData,
      'issuedAt': issuedAt.toIso8601String(),
      'isUsed': isUsed,
    };
  }

  factory TicketModel.fromMap(Map<String, dynamic> map) {
    return TicketModel(
      ticketId: map['ticketId'] as String,
      registrationId: map['registrationId'] as String,
      eventId: map['eventId'] as String,
      userId: map['userId'] as String,
      attendeeName: map['attendeeName'] as String,
      qrCodeData: map['qrCodeData'] as String,
      issuedAt: DateTime.parse(map['issuedAt'] as String),
      isUsed: map['isUsed'] as bool? ?? false,
    );
  }
}
