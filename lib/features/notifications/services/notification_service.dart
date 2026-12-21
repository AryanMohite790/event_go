import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/row_mapper.dart';
import '../../../core/services/supabase_service.dart';
import '../models/notification_model.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const String _table = 'notifications';

  SupabaseClient get _db => SupabaseService.client;

  String get _currentEvgId {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw StateError('Please log in to continue.');
    }

    return 'EVG-${user.id.toUpperCase()}';
  }

  String _generateId() {
    return 'NOT-${DateTime.now().microsecondsSinceEpoch}-'
        '${Random.secure().nextInt(999999)}';
  }

  void _validateUser(String userId) {
    if (userId.trim() != _currentEvgId) {
      throw ArgumentError('You can only access your own notifications.');
    }
  }

  // --------------------------------------------------
  // CREATE NOTIFICATION
  // --------------------------------------------------

  Future<NotificationModel> addNotification({
    required String userId,
    required String actorUserId,
    String? eventId,
    required String title,
    required String message,
    AppNotificationType type = AppNotificationType.general,
  }) async {
    final currentId = _currentEvgId;

    if (userId.trim() != currentId || actorUserId.trim() != currentId) {
      throw ArgumentError(
        'You can only create notifications for your own account.',
      );
    }

    if (title.trim().isEmpty) {
      throw ArgumentError('Notification title is required.');
    }

    final notification = NotificationModel(
      notificationId: _generateId(),
      userId: currentId,
      actorUserId: currentId,
      eventId: eventId,
      title: title.trim(),
      message: message.trim(),
      type: type,
      createdAt: DateTime.now(),
    );

    await SupabaseService.guard(
      () => _db.from(_table).insert(RowMapper.toRow(notification.toMap())),
    );

    return notification;
  }

  // --------------------------------------------------
  // GET USER NOTIFICATIONS
  // --------------------------------------------------

  Future<List<NotificationModel>> getNotificationsByUser(String userId) async {
    _validateUser(userId);

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select()
          .eq('user_id', _currentEvgId)
          .order('created_at', ascending: false),
    );

    return rows
        .map((row) => NotificationModel.fromMap(RowMapper.fromRow(row)))
        .toList();
  }

  // --------------------------------------------------
  // GET UNREAD COUNT
  // --------------------------------------------------

  Future<int> getUnreadCount(String userId) async {
    _validateUser(userId);

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select('notification_id')
          .eq('user_id', _currentEvgId)
          .eq('is_read', false),
    );

    return rows.length;
  }

  // --------------------------------------------------
  // MARK SINGLE NOTIFICATION AS READ
  // --------------------------------------------------

  Future<bool> markAsRead(String notificationId) async {
    if (notificationId.trim().isEmpty) {
      return false;
    }

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .update({'is_read': true})
          .eq('notification_id', notificationId)
          .eq('user_id', _currentEvgId)
          .select('notification_id'),
    );

    return rows.isNotEmpty;
  }

  // --------------------------------------------------
  // MARK ALL NOTIFICATIONS AS READ
  // --------------------------------------------------

  Future<void> markAllAsRead(String userId) async {
    _validateUser(userId);

    await SupabaseService.guard(
      () => _db
          .from(_table)
          .update({'is_read': true})
          .eq('user_id', _currentEvgId)
          .eq('is_read', false),
    );
  }

  // --------------------------------------------------
  // DELETE SINGLE NOTIFICATION
  // --------------------------------------------------

  Future<bool> deleteNotification(String notificationId) async {
    if (notificationId.trim().isEmpty) {
      return false;
    }

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .delete()
          .eq('notification_id', notificationId)
          .eq('user_id', _currentEvgId)
          .select('notification_id'),
    );

    return rows.isNotEmpty;
  }

  // --------------------------------------------------
  // CLEAR ALL NOTIFICATIONS
  // --------------------------------------------------

  Future<void> clearNotifications(String userId) async {
    _validateUser(userId);

    await SupabaseService.guard(
      () => _db.from(_table).delete().eq('user_id', _currentEvgId),
    );
  }

  // ==================================================
  // NOTIFICATION PREFERENCES
  // ==================================================

  // GET PREFERENCES

  Future<Map<String, bool>> getNotificationPreferences() async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw StateError('Please log in to continue.');
    }

    final row = await SupabaseService.guard(
      () => _db
          .from('notification_preferences')
          .select()
          .eq('user_id', user.id)
          .maybeSingle(),
    );

    return {
      'event_published': row?['event_published'] as bool? ?? true,
      'registration_confirmed': row?['registration_confirmed'] as bool? ?? true,
      'staff_invitation': row?['staff_invitation'] as bool? ?? true,
      'ticket_checked_in': row?['ticket_checked_in'] as bool? ?? true,
      'general': row?['general'] as bool? ?? true,
    };
  }

  // UPDATE ONE PREFERENCE

  Future<void> updateNotificationPreference({
    required String type,
    required bool enabled,
  }) async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw StateError('Please log in to continue.');
    }

    const allowedTypes = {
      'event_published',
      'registration_confirmed',
      'staff_invitation',
      'ticket_checked_in',
      'general',
    };

    if (!allowedTypes.contains(type)) {
      throw ArgumentError('Invalid notification preference.');
    }

    await SupabaseService.guard(
      () => _db.from('notification_preferences').upsert({
        'user_id': user.id,
        type: enabled,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id'),
    );
  }
}
