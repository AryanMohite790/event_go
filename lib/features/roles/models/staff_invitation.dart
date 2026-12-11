enum InvitationStatus {
  pending,
  accepted,
  rejected,
  cancelled,
}

class StaffInvitation {
  final String invitationId;
  final String eventId;
  final String hostUserId;
  final String invitedUserId;
  final InvitationStatus status;
  final DateTime createdAt;

  const StaffInvitation({
    required this.invitationId,
    required this.eventId,
    required this.hostUserId,
    required this.invitedUserId,
    required this.status,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'invitationId': invitationId,
      'eventId': eventId,
      'hostUserId': hostUserId,
      'invitedUserId': invitedUserId,
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory StaffInvitation.fromMap(Map<String, dynamic> map) {
    return StaffInvitation(
      invitationId: map['invitationId'] as String,
      eventId: map['eventId'] as String,
      hostUserId: map['hostUserId'] as String,
      invitedUserId: map['invitedUserId'] as String,
      status: InvitationStatus.values.firstWhere(
        (value) => value.name == map['status'],
        orElse: () => InvitationStatus.pending,
      ),
      createdAt: DateTime.parse(map['createdAt'] as String),
    );
  }
}
