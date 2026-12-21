import 'package:flutter/material.dart';

import '../services/notification_service.dart';

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  final NotificationService _service = NotificationService.instance;

  bool _isLoading = true;

  final Set<String> _savingPreferences = {};

  Map<String, bool> _preferences = {
    'event_published': true,
    'registration_confirmed': true,
    'staff_invitation': true,
    'ticket_checked_in': true,
    'general': true,
  };

  final List<Map<String, dynamic>> _items = [
    {
      'key': 'event_published',
      'title': 'New Events',
      'subtitle': 'Get notified when new events are published.',
      'icon': Icons.event_available_outlined,
    },
    {
      'key': 'registration_confirmed',
      'title': 'Registration Updates',
      'subtitle': 'Receive confirmation when your registration succeeds.',
      'icon': Icons.confirmation_number_outlined,
    },
    {
      'key': 'staff_invitation',
      'title': 'Staff Invitations',
      'subtitle': 'Get notified when someone invites you to join their team.',
      'icon': Icons.group_add_outlined,
    },
    {
      'key': 'ticket_checked_in',
      'title': 'Ticket Check-ins',
      'subtitle': 'Receive updates when tickets are checked in.',
      'icon': Icons.qr_code_scanner_outlined,
    },
    {
      'key': 'general',
      'title': 'General Notifications',
      'subtitle': 'Receive other important Event.Go updates.',
      'icon': Icons.notifications_active_outlined,
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    try {
      final preferences = await _service.getNotificationPreferences();

      if (!mounted) return;

      setState(() {
        _preferences = preferences;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not load settings: $e')));
    }
  }

  Future<void> _changePreference(String key, bool value) async {
    if (_savingPreferences.contains(key)) return;

    final previousValue = _preferences[key] ?? true;

    setState(() {
      _preferences[key] = value;
      _savingPreferences.add(key);
    });

    try {
      await _service.updateNotificationPreference(type: key, enabled: value);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _preferences[key] = previousValue;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not save setting: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _savingPreferences.remove(key);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadPreferences,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'Notification Preferences',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    'Choose which notifications you want to receive '
                    'from Event.Go.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),

                  const SizedBox(height: 20),

                  ..._items.map((item) {
                    final key = item['key'] as String;

                    final isSaving = _savingPreferences.contains(key);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        secondary: Icon(
                          item['icon'] as IconData,
                          color: colors.primary,
                        ),
                        title: Text(
                          item['title'] as String,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(item['subtitle'] as String),
                        value: _preferences[key] ?? true,
                        onChanged: isSaving
                            ? null
                            : (value) {
                                _changePreference(key, value);
                              },
                      ),
                    );
                  }),

                  const SizedBox(height: 12),

                  Text(
                    'Your preferences are saved to your Event.Go account.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
