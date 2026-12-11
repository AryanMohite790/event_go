import 'package:material_ui/material_ui.dart';

import '../models/event_model.dart';
import '../services/event_service.dart';
import '../services/community_service.dart';
import '../../analytics/screens/analytics_dashboard_screen.dart';
import '../../analytics/screens/event_analytics_screen.dart';
import 'create_event_screen.dart';
import 'event_details_screen.dart';

class EventsDashboardScreen extends StatefulWidget {
  final String currentUserId;

  const EventsDashboardScreen({
    super.key,
    required this.currentUserId,
  });

  @override
  State<EventsDashboardScreen> createState() => _EventsDashboardScreenState();
}

class _EventsDashboardScreenState extends State<EventsDashboardScreen> {
  List<EventModel> _events = [];
  Map<String, String> _communityNames = {};

  bool _isLoading = true;
  bool _isCancelling = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadEvents();
  }

  // Load own events and all published events.
  Future<void> _loadEvents() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final myEvents = await EventService.instance.getEventsByHost(
        widget.currentUserId,
      );

      final publishedEvents = await EventService.instance.getPublishedEvents();

      final Map<String, EventModel> eventsMap = {};

      for (final event in myEvents) {
        eventsMap[event.eventId] = event;
      }

      for (final event in publishedEvents) {
        eventsMap[event.eventId] = event;
      }

      final events = eventsMap.values.toList();

      events.sort(
        (a, b) => a.startDate.compareTo(b.startDate),
      );

      final Map<String, String> communityNames = {};

      for (final event in events) {
        if (!communityNames.containsKey(event.communityId)) {
          final community = await CommunityService.instance.getCommunityById(
            event.communityId,
          );

          communityNames[event.communityId] =
              community?.name ?? 'Community unavailable';
        }
      }

      if (!mounted) return;

      setState(() {
        _events = events;
        _communityNames = communityNames;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load events. Please try again.';
      });
    }
  }

  bool _isMyEvent(EventModel event) {
    return event.hostUserId == widget.currentUserId;
  }

  Future<void> _openAnalytics() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AnalyticsDashboardScreen(
          hostUserId: widget.currentUserId,
        ),
      ),
    );
  }

  Future<void> _openEventAnalytics(EventModel event) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventAnalyticsScreen(event: event),
      ),
    );
  }

  Future<void> _openCreateEvent() async {
    try {
      final communities =
          await CommunityService.instance.getCommunitiesByCreator(
        widget.currentUserId,
      );

      if (!mounted) return;

      if (communities.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Create a community before creating an event.',
            ),
          ),
        );
        return;
      }

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CreateEventScreen(
            currentUserId: widget.currentUserId,
          ),
        ),
      );

      if (mounted) {
        await _loadEvents();
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Unable to check your communities. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _openEventDetails(EventModel event) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventDetailsScreen(
          eventId: event.eventId,
          currentUserId: widget.currentUserId,
        ),
      ),
    );

    if (mounted) {
      await _loadEvents();
    }
  }

  Future<void> _publishEvent(EventModel event) async {
    try {
      final success = await EventService.instance.publishEvent(
        eventId: event.eventId,
        hostUserId: widget.currentUserId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Event published successfully!'
                : 'Unable to publish this event.',
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );

      await _loadEvents();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to publish event: $e'),
        ),
      );
    }
  }

  Future<void> _cancelEvent(EventModel event) async {
    if (_isCancelling) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Cancel Event?'),
          content: Text(
            'Are you sure you want to cancel "${event.title}"?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Keep Event'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text('Cancel Event'),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    setState(() {
      _isCancelling = true;
    });

    try {
      final success = await EventService.instance.cancelEvent(
        eventId: event.eventId,
        hostUserId: widget.currentUserId,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success
                ? 'Event cancelled successfully.'
                : 'Unable to cancel this event.',
          ),
          backgroundColor: success ? Colors.green : Colors.red,
        ),
      );

      await _loadEvents();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to cancel event: $e'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCancelling = false;
        });
      }
    }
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

  String _statusText(EventStatus status) {
    return status.name[0].toUpperCase() + status.name.substring(1);
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Icon(
            icon,
            size: 18,
            color: Colors.grey,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(EventModel event) {
    final isOwner = _isMyEvent(event);

    final communityName =
        _communityNames[event.communityId] ?? 'Community unavailable';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => _openEventDetails(event),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          event.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _statusColor(event.status)
                              .withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _statusText(event.status),
                          style: TextStyle(
                            color: _statusColor(event.status),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    event.description.isEmpty
                        ? 'No description added.'
                        : event.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 14),
                  _infoRow(
                    Icons.groups_outlined,
                    communityName,
                  ),
                  _infoRow(
                    Icons.location_on_outlined,
                    event.venue,
                  ),
                  _infoRow(
                    Icons.calendar_month_outlined,
                    '${event.startDate.day}/${event.startDate.month}/${event.startDate.year}',
                  ),
                  _infoRow(
                    Icons.people_outline,
                    'Capacity: ${event.capacity}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (isOwner)
              OutlinedButton.icon(
                onPressed: () => _openEventAnalytics(event),
                icon: const Icon(Icons.analytics_outlined),
                label: const Text('View Event Analytics'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF4F46E5),
                  minimumSize: const Size(double.infinity, 44),
                ),
              ),
            if (isOwner && event.status == EventStatus.draft)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _publishEvent(event),
                  icon: const Icon(Icons.publish),
                  label: const Text('Publish Event'),
                ),
              ),
            if (isOwner &&
                (event.status == EventStatus.draft ||
                    event.status == EventStatus.published))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _cancelEvent(event),
                  icon: const Icon(
                    Icons.cancel_outlined,
                    color: Colors.red,
                  ),
                  label: const Text(
                    'Cancel Event',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
              ),
            const Divider(),
            InkWell(
              onTap: () => _openEventDetails(event),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'View Details',
                    style: TextStyle(
                      color: Color(0xFF4F46E5),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: Color(0xFF4F46E5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'My Events',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: _openAnalytics,
            tooltip: 'Overall Analytics',
            icon: const Icon(Icons.analytics_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateEvent,
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Create Event'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadEvents,
        child: _isLoading
            ? ListView(
                children: const [
                  SizedBox(height: 250),
                  Center(
                    child: CircularProgressIndicator(),
                  ),
                ],
              )
            : _errorMessage != null
                ? ListView(
                    children: [
                      const SizedBox(height: 150),
                      Center(
                        child: Text(_errorMessage!),
                      ),
                      const SizedBox(height: 15),
                      Center(
                        child: ElevatedButton(
                          onPressed: _loadEvents,
                          child: const Text('Retry'),
                        ),
                      ),
                    ],
                  )
                : _events.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 120),
                          Icon(
                            Icons.event_available_rounded,
                            size: 75,
                            color: Colors.indigo.shade200,
                          ),
                          const SizedBox(height: 18),
                          const Center(
                            child: Text(
                              'No published events available',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Center(
                            child: Text(
                              'Published events will appear here.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 25),
                          Center(
                            child: ElevatedButton.icon(
                              onPressed: _openCreateEvent,
                              icon: const Icon(Icons.add),
                              label: const Text('Create Event'),
                            ),
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _events.length,
                        itemBuilder: (context, index) {
                          return _buildEventCard(_events[index]);
                        },
                      ),
      ),
    );
  }
}
