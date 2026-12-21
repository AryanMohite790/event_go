import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../profile/screens/public_user_profile_screen.dart';
import '../../profile/services/user_profile_service.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';

class NotificationsScreen extends StatefulWidget {
  final String currentUserId;

  const NotificationsScreen({super.key, required this.currentUserId});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final SupabaseClient _client = Supabase.instance.client;
  final UserProfileService _profileService = UserProfileService.instance;

  List<NotificationModel> _notifications = [];

  final Set<String> _processingIds = {};

  bool _isLoading = true;
  bool _hasError = false;
  bool _isUpdating = false;
  bool _isFetching = false;
  bool _reloadPending = false;

  String? _evgId;

  RealtimeChannel? _channel;
  Timer? _reloadTimer;

  int get _unreadCount => _notifications.where((item) => !item.isRead).length;

  @override
  void initState() {
    super.initState();
    _initializeNotifications();
  }

  Future<void> _initializeNotifications() async {
    final user = _client.auth.currentUser;

    if (user == null) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _hasError = true;
      });
      return;
    }

    _evgId = 'EVG-${user.id.toUpperCase()}';

    _subscribeToNotifications();
    await _loadNotifications();
  }

  void _subscribeToNotifications() {
    final evgId = _evgId;
    if (evgId == null) return;

    _channel = _client
        .channel('notifications_$evgId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: evgId,
          ),
          callback: (_) => _scheduleReload(),
        )
        .subscribe();
  }

  void _scheduleReload() {
    _reloadTimer?.cancel();

    _reloadTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        _loadNotifications();
      }
    });
  }

  Future<void> _loadNotifications() async {
    if (!mounted) return;

    final evgId = _evgId;

    if (evgId == null) {
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
      return;
    }

    if (_isFetching) {
      _reloadPending = true;
      return;
    }

    _isFetching = true;

    setState(() {
      _isLoading = _notifications.isEmpty;
      _hasError = false;
    });

    try {
      final notifications = await NotificationService.instance
          .getNotificationsByUser(evgId);

      if (!mounted) return;

      setState(() {
        _notifications = notifications;
        _isLoading = false;
        _hasError = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _hasError = true;
        _isLoading = false;
      });
    } finally {
      _isFetching = false;

      if (mounted && _reloadPending) {
        _reloadPending = false;
        _loadNotifications();
      }
    }
  }

  Future<void> _markAllAsRead() async {
    if (_isUpdating || _evgId == null) return;

    setState(() => _isUpdating = true);

    try {
      await NotificationService.instance.markAllAsRead(_evgId!);
      await _loadNotifications();

      if (!mounted) return;

      _showMessage('All notifications marked as read.');
    } catch (e) {
      _showError('Could not mark notifications as read.');
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  Future<void> _markAsRead(String notificationId) async {
    try {
      await NotificationService.instance.markAsRead(notificationId);
      await _loadNotifications();
    } catch (e) {
      _showError('Could not mark notification as read.');
    }
  }

  Future<void> _deleteNotification(String notificationId) async {
    try {
      await NotificationService.instance.deleteNotification(notificationId);

      await _loadNotifications();
    } catch (e) {
      _showError('Could not delete notification.');
    }
  }

  // ACCEPT OR REJECT A FOLLOW REQUEST
  Future<void> _respondToFollowRequest(
    NotificationModel notification, {
    required bool accept,
  }) async {
    final notificationId = notification.notificationId;
    final followerEvgId = notification.actorUserId;

    if (followerEvgId == null || followerEvgId.isEmpty) {
      _showError('Could not identify the person who sent this request.');
      return;
    }

    if (_processingIds.contains(notificationId)) return;

    setState(() {
      _processingIds.add(notificationId);
    });

    try {
      await _profileService.respondToFollowRequest(
        followerEvgId: followerEvgId,
        accept: accept,
      );

      await NotificationService.instance.markAsRead(notificationId);
      await _loadNotifications();

      if (!mounted) return;

      _showMessage(
        accept ? 'Follow request accepted!' : 'Follow request rejected.',
      );
    } catch (e) {
      if (!mounted) return;

      _showError(
        accept
            ? 'Could not accept this follow request.'
            : 'Could not reject this follow request.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _processingIds.remove(notificationId);
        });
      }
    }
  }

  // OPEN THE PERSON'S PROFILE
  Future<void> _openUserProfile(NotificationModel notification) async {
    final actorId = notification.actorUserId;

    if (actorId == null || actorId.isEmpty) {
      _showError('This profile is unavailable.');
      return;
    }

    if (!notification.isRead) {
      await _markAsRead(notification.notificationId);
    }

    if (!mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PublicUserProfileScreen(userEvgId: actorId),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  void _showError(String message) {
    _showMessage(message);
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

      case AppNotificationType.newFollower:
        return Icons.person_add_alt_1;

      case AppNotificationType.followRequest:
        return Icons.person_add;

      case AppNotificationType.followRequestAccepted:
        return Icons.how_to_reg;

      case AppNotificationType.general:
        return Icons.notifications;
    }
  }

  Color _notificationColor(AppNotificationType type) {
    switch (type) {
      case AppNotificationType.newFollower:
        return Colors.green;

      case AppNotificationType.followRequest:
        return Colors.orange;

      case AppNotificationType.followRequestAccepted:
        return Colors.blue;

      default:
        return Theme.of(context).colorScheme.primary;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _reloadTimer?.cancel();

    if (_channel != null) {
      _client.removeChannel(_channel!);
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (!_isLoading && _unreadCount > 0)
            TextButton(
              onPressed: _isUpdating ? null : _markAllAsRead,
              child: _isUpdating
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Read all'),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
          ? _buildErrorState()
          : _notifications.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: _notifications.length,
                itemBuilder: (context, index) {
                  final notification = _notifications[index];

                  return _buildNotificationCard(notification, colorScheme);
                },
              ),
            ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.error_outline, size: 50),
          const SizedBox(height: 12),
          const Text('Could not load notifications.'),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _loadNotifications,
            child: const Text('Try again'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: _loadNotifications,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          SizedBox(
            height: MediaQuery.of(context).size.height * 0.65,
            child: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.notifications_none, size: 65, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'No notifications yet',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'You are all caught up!',
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(
    NotificationModel notification,
    ColorScheme colorScheme,
  ) {
    final type = notification.type;
    final isFollowRequest = type == AppNotificationType.followRequest;
    final isProcessing = _processingIds.contains(notification.notificationId);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: notification.isRead
          ? null
          : colorScheme.primaryContainer.withValues(alpha: 0.35),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: notification.actorUserId != null
            ? () => _openUserProfile(notification)
            : notification.isRead
            ? null
            : () => _markAsRead(notification.notificationId),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: _notificationColor(type)
                    .withValues(alpha: 0.12),
                child: Icon(
                  _notificationIcon(type),
                  color: _notificationColor(type),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      style: TextStyle(
                        fontWeight: notification.isRead
                            ? FontWeight.w500
                            : FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(notification.message),
                    const SizedBox(height: 7),
                    Text(
                      _formatDate(notification.createdAt),
                      style: const TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                    if (!notification.isRead) ...[
                      const SizedBox(height: 5),
                      const Text(
                        'UNREAD',
                        style: TextStyle(
                          color: Colors.indigo,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],

                    // ACCEPT / REJECT BUTTONS
                    if (isFollowRequest) ...[
                      const SizedBox(height: 12),
                      if (isProcessing)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      else
                        Wrap(
                          spacing: 9,
                          runSpacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => _respondToFollowRequest(
                                notification,
                                accept: true,
                              ),
                              child: const Text('Accept'),
                            ),
                            OutlinedButton(
                              onPressed: () => _respondToFollowRequest(
                                notification,
                                accept: false,
                              ),
                              child: const Text('Reject'),
                            ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'read') {
                    _markAsRead(notification.notificationId);
                  } else if (value == 'delete') {
                    _deleteNotification(notification.notificationId);
                  }
                },
                itemBuilder: (context) => [
                  if (!notification.isRead)
                    const PopupMenuItem(
                      value: 'read',
                      child: Text('Mark as read'),
                    ),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
