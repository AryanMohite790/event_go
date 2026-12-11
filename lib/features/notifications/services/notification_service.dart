import 'dart:math';

import '../../../core/services/local_storage_service.dart';
import '../models/notification_model.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();
  static const _key = 'notifications';
  final _storage = LocalStorageService.instance;

  String _generateId() =>
      'NOT-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(9999)}';

  Future<NotificationModel> addNotification({
    required String userId,
    required String actorUserId,
    String? eventId,
    required String title,
    required String message,
    AppNotificationType type = AppNotificationType.general,
  }) async {
    if (userId.trim().isEmpty || title.trim().isEmpty) {
      throw ArgumentError('A recipient and title are required.');
    }
    final notification = NotificationModel(
      notificationId: _generateId(),
      userId: userId,
      actorUserId: actorUserId,
      eventId: eventId,
      title: title,
      message: message,
      type: type,
      createdAt: DateTime.now(),
    );
    await _storage.updateData(_key, (items) {
      items.add(notification.toMap());
    });
    return notification;
  }

  Future<List<NotificationModel>> getNotificationsByUser(String userId) async {
    final items = _storage
        .getData(_key)
        .map(NotificationModel.fromMap)
        .where((item) => item.userId == userId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return items;
  }

  Future<int> getUnreadCount(String userId) async =>
      (await getNotificationsByUser(userId))
          .where((item) => !item.isRead)
          .length;

  Future<bool> markAsRead(String notificationId) async => _storage.updateData(
        _key,
        (items) {
          final index = items
              .indexWhere((item) => item['notificationId'] == notificationId);
          if (index < 0) return false;
          items[index] = NotificationModel.fromMap(items[index])
              .copyWith(isRead: true)
              .toMap();
          return true;
        },
      );

  Future<void> markAllAsRead(String userId) async =>
      _storage.updateData(_key, (items) {
        for (var i = 0; i < items.length; i++) {
          if (items[i]['userId'] == userId) {
            items[i] = NotificationModel.fromMap(items[i])
                .copyWith(isRead: true)
                .toMap();
          }
        }
      });

  Future<bool> deleteNotification(String notificationId) async =>
      _storage.updateData(
        _key,
        (items) {
          final oldLength = items.length;
          items.removeWhere((item) => item['notificationId'] == notificationId);
          return items.length != oldLength;
        },
      );

  Future<void> clearNotifications(String userId) async =>
      _storage.updateData(_key, (items) {
        items.removeWhere((item) => item['userId'] == userId);
      });
}
