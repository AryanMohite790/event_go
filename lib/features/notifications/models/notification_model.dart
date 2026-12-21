enum AppNotificationType {
  eventPublished,
  registrationConfirmed,
  staffInvitation,
  ticketCheckedIn,
  newFollower,
  followRequest,
  followRequestAccepted,
  general,
}

class NotificationModel {
  final String notificationId;
  final String userId;
  final String title;
  final String message;
  final AppNotificationType type;
  final DateTime createdAt;
  final bool isRead;
  final String? eventId;
  final String? actorUserId;

  const NotificationModel({
    required this.notificationId,
    required this.userId,
    required this.title,
    required this.message,
    required this.type,
    required this.createdAt,
    this.isRead = false,
    this.eventId,
    this.actorUserId,
  });

  NotificationModel copyWith({
    String? notificationId,
    String? userId,
    String? title,
    String? message,
    AppNotificationType? type,
    DateTime? createdAt,
    bool? isRead,
    String? eventId,
    String? actorUserId,
  }) {
    return NotificationModel(
      notificationId: notificationId ?? this.notificationId,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      isRead: isRead ?? this.isRead,
      eventId: eventId ?? this.eventId,
      actorUserId: actorUserId ?? this.actorUserId,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'notificationId': notificationId,
      'userId': userId,
      'title': title,
      'message': message,
      'type': type.name,
      'createdAt': createdAt.toIso8601String(),
      'isRead': isRead,
      'eventId': eventId,
      'actorUserId': actorUserId,
    };
  }

  factory NotificationModel.fromMap(Map<String, dynamic> map) {
    final rawType = map['type']?.toString();

    final notificationType = switch (rawType) {
      'eventPublished' ||
      'event_published' => AppNotificationType.eventPublished,

      'registrationConfirmed' ||
      'registration_confirmed' => AppNotificationType.registrationConfirmed,

      'staffInvitation' ||
      'staff_invitation' => AppNotificationType.staffInvitation,

      'ticketCheckedIn' ||
      'ticket_checked_in' => AppNotificationType.ticketCheckedIn,

      'newFollower' || 'new_follower' => AppNotificationType.newFollower,

      'followRequest' || 'follow_request' => AppNotificationType.followRequest,

      'followRequestAccepted' ||
      'follow_request_accepted' => AppNotificationType.followRequestAccepted,

      _ => AppNotificationType.general,
    };

    return NotificationModel(
      notificationId: map['notificationId']?.toString() ?? '',
      userId: map['userId']?.toString() ?? '',
      title: map['title']?.toString() ?? 'Notification',
      message: map['message']?.toString() ?? '',
      type: notificationType,
      createdAt:
          DateTime.tryParse(map['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      isRead: map['isRead'] as bool? ?? false,
      eventId: map['eventId']?.toString(),
      actorUserId: map['actorUserId']?.toString(),
    );
  }
}
