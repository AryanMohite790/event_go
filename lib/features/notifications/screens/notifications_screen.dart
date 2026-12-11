import 'package:material_ui/material_ui.dart';

import '../models/notification_model.dart';
import '../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  final String currentUserId;

  const NotificationsScreen({
    super.key,
    required this.currentUserId,
  });

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<NotificationModel> _notifications = [];

  bool _isLoading = true;
  bool _hasError = false;

  int get _unreadCount =>
      _notifications.where((notification) => !notification.isRead).length;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  // LOAD NOTIFICATIONS
  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final notifications =
          await NotificationService.instance.getNotificationsByUser(
        widget.currentUserId,
      );

      if (!mounted) return;

      setState(() {
        _notifications = notifications;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    }
  }

  // MARK ALL AS READ
  Future<void> _markAllAsRead() async {
    try {
      await NotificationService.instance.markAllAsRead(
        widget.currentUserId,
      );

      await _loadNotifications();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All notifications marked as read'),
        ),
      );
    } catch (e) {
      _showError('Could not mark notifications as read.');
    }
  }

  // MARK ONE AS READ
  Future<void> _markAsRead(String notificationId) async {
    try {
      await NotificationService.instance.markAsRead(notificationId);
      await _loadNotifications();
    } catch (e) {
      _showError('Could not mark notification as read.');
    }
  }

  // DELETE NOTIFICATION
  Future<void> _deleteNotification(String notificationId) async {
    try {
      await NotificationService.instance.deleteNotification(
        notificationId,
      );

      await _loadNotifications();
    } catch (e) {
      _showError('Could not delete notification.');
    }
  }

  void _showError(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  IconData _notificationIcon(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.eventPublished:
        return Icons.event_available;
      case AppNotificationType.registrationConfirmed:
        return Icons.confirmation_number;
      case AppNotificationType.staffInvitation:
        return Icons.group_add;
      case AppNotificationType.ticketCheckedIn:
        return Icons.verified;
      case AppNotificationType.general:
        return Icons.notifications;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          if (!_isLoading && _unreadCount > 0)
            TextButton(
              onPressed: _markAllAsRead,
              child: const Text('Read all'),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _hasError
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Could not load notifications.'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadNotifications,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              : _notifications.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.notifications_none,
                            size: 65,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No notifications yet',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'You are all caught up!',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadNotifications,
                      child: ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _notifications.length,
                        itemBuilder: (context, index) {
                          final notification = _notifications[index];

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            color: notification.isRead
                                ? null
                                : Theme.of(context)
                                    .colorScheme
                                    .primaryContainer
                                    .withValues(alpha: 0.35),
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(14),
                              leading: CircleAvatar(
                                backgroundColor: const Color(0xFFE0E7FF),
                                child: Icon(
                                  _notificationIcon(notification.type),
                                  color: const Color(0xFF4F46E5),
                                ),
                              ),
                              title: Text(
                                notification.title,
                                style: TextStyle(
                                  fontWeight: notification.isRead
                                      ? FontWeight.w500
                                      : FontWeight.bold,
                                ),
                              ),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(notification.message),
                                    const SizedBox(height: 7),
                                    Text(
                                      _formatDate(notification.createdAt),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey,
                                      ),
                                    ),
                                    if (!notification.isRead)
                                      const Padding(
                                        padding: EdgeInsets.only(top: 5),
                                        child: Text(
                                          'UNREAD',
                                          style: TextStyle(
                                            color: Colors.indigo,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'read') {
                                    _markAsRead(
                                      notification.notificationId,
                                    );
                                  } else if (value == 'delete') {
                                    _deleteNotification(
                                      notification.notificationId,
                                    );
                                  }
                                },
                                itemBuilder: (context) => [
                                  if (!notification.isRead)
                                    const PopupMenuItem(
                                      value: 'read',
                                      child: Text('Mark as read'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text('Delete'),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}
