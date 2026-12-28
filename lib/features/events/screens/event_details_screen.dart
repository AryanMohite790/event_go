import 'package:flutter/material.dart';

import '../models/event_model.dart';
import '../services/community_service.dart';
import '../services/event_service.dart';
import '../../roles/services/role_management_service.dart';
import '../../registration/screens/event_registration_screen.dart';
import '../../registration/screens/qr_scanner_screen.dart';
import '../../registration/screens/attendance_dashboard_screen.dart';
import '../../registration/services/registration_service.dart';
import '../../registration/models/registration_model.dart';
import '../../certificates/screens/manage_certificates_screen.dart';
import 'edit_event_screen.dart';

class EventDetailsScreen extends StatefulWidget {
  final String eventId;
  final String currentUserId;

  const EventDetailsScreen({
    super.key,
    required this.eventId,
    required this.currentUserId,
  });

  @override
  State<EventDetailsScreen> createState() => _EventDetailsScreenState();
}

class _EventDetailsScreenState extends State<EventDetailsScreen> {
  EventModel? _event;
  String _communityName = 'Loading community...';

  bool _isLoading = true;
  bool _isDeleting = false;
  bool _canScanTickets = false;
  bool _canViewAnalytics = false;
  bool _hasActiveRegistration = false;

  @override
  void initState() {
    super.initState();
    _loadEvent();
  }

  Future<void> _loadEvent() async {
    setState(() {
      _isLoading = true;
      _canScanTickets = false;
      _canViewAnalytics = false;
      _hasActiveRegistration = false;
    });

    try {
      final event = await EventService.instance.getEventById(widget.eventId);

      if (!mounted) return;

      if (event == null) {
        setState(() {
          _event = null;
          _isLoading = false;
          _canScanTickets = false;
          _canViewAnalytics = false;
        });
        return;
      }

      setState(() {
        _event = event;
        _communityName = event.communityId == null
            ? 'Independent Event'
            : 'Loading community...';
      });

      if (event.communityId != null) {
        try {
          final community = await CommunityService.instance.getCommunityById(
            event.communityId!,
          );

          if (!mounted) return;

          _communityName = community?.name ?? 'Community unavailable';
        } catch (_) {
          _communityName = 'Community unavailable';
        }
      }

      final isHost = event.hostUserId == widget.currentUserId;
      bool hasActiveRegistration = false;

      if (!isHost) {
        try {
          final registrations = await RegistrationService.instance
              .getRegistrationsByUser(widget.currentUserId);
          hasActiveRegistration = registrations.any(
            (registration) =>
                registration.eventId == event.eventId &&
                registration.status != RegistrationStatus.cancelled,
          );
        } catch (_) {
          hasActiveRegistration = false;
        }
      }

      bool canScan = isHost;
      bool canViewAnalytics = isHost;

      if (event.status == EventStatus.published && !isHost) {
        try {
          final access = await Future.wait<bool>([
            RoleManagementService.instance.canScanTickets(
              eventId: event.eventId,
            ),
            RoleManagementService.instance.canViewAnalytics(
              eventId: event.eventId,
            ),
          ]);
          canScan = access[0];
          canViewAnalytics = access[1];
        } catch (_) {
          canScan = false;
          canViewAnalytics = false;
        }
      }

      if (!mounted) return;

      setState(() {
        _canScanTickets = canScan;
        _canViewAnalytics = canViewAnalytics;
        _hasActiveRegistration = hasActiveRegistration;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _event = null;
        _communityName = 'Community unavailable';
        _canScanTickets = false;
        _canViewAnalytics = false;
        _isLoading = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to load event: $e')));
    }
  }

  Future<void> _editEvent() async {
    final event = _event;
    if (event == null) return;

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            EditEventScreen(event: event, currentUserId: widget.currentUserId),
      ),
    );

    if (!mounted) return;

    await _loadEvent();

    if (result == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Event updated successfully!')),
      );
    }
  }

  Future<void> _deleteEvent() async {
    if (_isDeleting) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Event?'),
        content: const Text(
          'Are you sure you want to permanently delete this event?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _isDeleting = true);

    try {
      final deleted = await EventService.instance.deleteEvent(
        eventId: widget.eventId,
        hostUserId: widget.currentUserId,
      );

      if (!mounted) return;

      if (deleted) {
        Navigator.pop(context, true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to delete this event.')),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to delete event: $e')));
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  Future<void> _registerForEvent() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventRegistrationScreen(
          eventId: widget.eventId,
          currentUserId: widget.currentUserId,
        ),
      ),
    );

    if (!mounted) return;
    await _loadEvent();
  }

  void _openQrScanner() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QrScannerScreen(eventId: widget.eventId),
      ),
    );
  }

  void _openAttendanceDashboard() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AttendanceDashboardScreen(eventId: widget.eventId),
      ),
    );
  }

  void _openManageCertificates(EventModel event) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ManageCertificatesScreen(
          eventId: event.eventId,
          eventTitle: event.title,
        ),
      ),
    );
  }

  Color _statusColor(EventStatus status) {
    switch (status) {
      case EventStatus.draft:
        return Colors.orange;
      case EventStatus.published:
        return Colors.green;
      case EventStatus.cancelled:
        return Colors.red;
      case EventStatus.completed:
        return Colors.blue;
    }
  }

  Widget _buildEventCover(EventModel event) {
    final imageUrl = event.imageUrl?.trim();

    if (imageUrl == null || imageUrl.isEmpty) {
      return _buildCoverPlaceholder(event);
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Image.network(
        imageUrl,
        width: double.infinity,
        height: 230,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;

          return Container(
            height: 230,
            width: double.infinity,
            color: Colors.indigo.withValues(alpha: 0.08),
            child: const Center(child: CircularProgressIndicator()),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return _buildCoverPlaceholder(event);
        },
      ),
    );
  }

  Widget _buildCoverPlaceholder(EventModel event) {
    return Container(
      width: double.infinity,
      height: 230,
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF312E81), Color(0xFF4F46E5), Color(0xFF818CF8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.event_available_rounded,
            size: 42,
            color: Colors.white,
          ),
          const SizedBox(height: 18),
          Text(
            event.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(event.category, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: Chip(
              backgroundColor: Colors.white,
              label: Text(
                event.status.name.toUpperCase(),
                style: TextStyle(
                  color: _statusColor(event.status),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final event = _event;

    if (_isLoading && event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event Details')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Event Details')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Event not found or has been deleted.'),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _loadEvent, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final isHost = event.hostUserId == widget.currentUserId;
    final isPublished = event.status == EventStatus.published;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Details'),
        actions: [
          if (isHost)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') _editEvent();
                if (value == 'delete') _deleteEvent();
              },
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit Event')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    'Delete Event',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ],
            ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildEventCover(event),
                const SizedBox(height: 26),

                const Text(
                  'About Event',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Text(
                  event.description.isEmpty
                      ? 'No description available.'
                      : event.description,
                  style: const TextStyle(height: 1.6),
                ),

                const SizedBox(height: 26),
                const Text(
                  'Event Information',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),

                _infoTile(
                  Icons.confirmation_number_outlined,
                  'Event ID',
                  event.eventId,
                ),
                _infoTile(Icons.groups_outlined, 'Community', _communityName),
                _infoTile(
                  Icons.visibility_outlined,
                  'Visibility',
                  event.visibility.name.toUpperCase(),
                ),
                _infoTile(Icons.location_on_outlined, 'Venue', event.venue),
                _infoTile(
                  Icons.calendar_today_outlined,
                  'Start Date',
                  _formatDate(event.startDate),
                ),
                _infoTile(
                  Icons.event_outlined,
                  'End Date',
                  _formatDate(event.endDate),
                ),
                _infoTile(
                  Icons.people_outline,
                  'Maximum Capacity',
                  '${event.capacity} attendees',
                ),

                // Organizer certificate management.
                if (isHost) ...[
                  const SizedBox(height: 25),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: () => _openManageCertificates(event),
                      icon: const Icon(Icons.workspace_premium_outlined),
                      label: const Text(
                        'Manage Certificates',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],

                if ((isHost || _canViewAnalytics) && isPublished) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: _openAttendanceDashboard,
                      icon: const Icon(Icons.analytics_outlined),
                      label: const Text(
                        'Attendance & Analytics',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],

                if ((isHost || _canScanTickets) && isPublished) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: OutlinedButton.icon(
                      onPressed: _openQrScanner,
                      icon: const Icon(Icons.qr_code_scanner),
                      label: const Text(
                        'Scan Attendee QR',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],

                if (!isHost && isPublished) ...[
                  const SizedBox(height: 25),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: _registerForEvent,
                      icon: const Icon(Icons.confirmation_number_outlined),
                      label: Text(
                        _hasActiveRegistration ? 'View Ticket' : 'Register for Event',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],

                if (isHost &&
                    (event.status == EventStatus.draft || isPublished)) ...[
                  const SizedBox(height: 25),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _editEvent,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit Event'),
                    ),
                  ),
                ],
              ],
            ),
          ),

          if (_isDeleting)
            Container(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _infoTile(IconData icon, String title, String value) {
    return Card(
      margin: const EdgeInsets.only(bottom: 11),
      child: ListTile(
        leading: Icon(icon, color: const Color(0xFF4F46E5)),
        title: Text(title, style: const TextStyle(fontSize: 12)),
        subtitle: Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}
