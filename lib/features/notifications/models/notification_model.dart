enum AppNotificationType {
  eventPublished,
  registrationConfirmed,
  staffInvitation,
  ticketCheckedIn,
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

  // New security-related fields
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
    return NotificationModel(
      notificationId: map['notificationId'] as String,
      userId: map['userId'] as String,
      title: map['title'] as String,
      message: map['message'] as String,
      type: AppNotificationType.values.firstWhere(
        (type) => type.name == map['type'],
        orElse: () => AppNotificationType.general,
      ),
      createdAt: DateTime.parse(map['createdAt'] as String),
      isRead: map['isRead'] as bool? ?? false,
      eventId: map['eventId'] as String?,
      actorUserId: map['actorUserId'] as String?,
    );
  }
}
