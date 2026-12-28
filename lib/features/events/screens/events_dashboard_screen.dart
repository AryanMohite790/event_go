import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';
import '../../profile/services/user_profile_service.dart';
import '../../registration/services/registration_service.dart';
import '../../analytics/screens/analytics_dashboard_screen.dart';
import '../../analytics/screens/event_analytics_screen.dart';
import '../../certificates/screens/certificate_verification_screen.dart';
import '../models/event_model.dart';
import '../services/event_service.dart';
import '../services/community_service.dart';
import 'create_event_screen.dart';
import 'event_details_screen.dart';

class EventsDashboardScreen extends StatefulWidget {
  final String currentUserId;

  const EventsDashboardScreen({super.key, required this.currentUserId});

  @override
  State<EventsDashboardScreen> createState() => _EventsDashboardScreenState();
}

class _EventsDashboardScreenState extends State<EventsDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  List<EventModel> _exploreEvents = [];
  List<EventModel> _joinedEvents = [];

  Map<String, String> _communityNames = {};

  bool _isLoading = true;
  bool _hasOwnedEvents = false;
  bool _isCancelling = false;
  String? _errorMessage;
  RealtimeChannel? _eventsChannel;
  Timer? _refreshDebounce;
  int _loadGeneration = 0;

  static const Color _primaryColor = Color(0xFFF04465);

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadEvents();
    _subscribeToEventChanges();
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    final channel = _eventsChannel;
    if (channel != null) {
      unawaited(
        SupabaseService.client.removeChannel(channel).then<void>((_) {}),
      );
    }
    _tabController.dispose();
    super.dispose();
  }

  void _subscribeToEventChanges() {
    _eventsChannel = SupabaseService.client
        .channel('events-dashboard-${widget.currentUserId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'events',
          callback: (_) => _queueEventRefresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'registrations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: widget.currentUserId,
          ),
          callback: (_) => _queueEventRefresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'community_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: widget.currentUserId,
          ),
          callback: (_) => _queueEventRefresh(),
        )
        .subscribe();
  }

  void _queueEventRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) _loadEvents();
    });
  }

  // ------------------------------------------------------------
  // LOAD EVENTS
  // ------------------------------------------------------------

  Future<void> _loadEvents() async {
    final generation = ++_loadGeneration;
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        EventService.instance.getEventsByHost(widget.currentUserId),
        EventService.instance.getPublishedEvents(),
      ]);

      final Map<String, EventModel> exploreMap = {};

      for (final event in results[0]) {
        exploreMap[event.eventId] = event;
      }

      for (final event in results[1]) {
        exploreMap[event.eventId] = event;
      }

      final exploreEvents = exploreMap.values.toList()
        ..sort((a, b) => a.startDate.compareTo(b.startDate));

      final authUserId = SupabaseService.client.auth.currentUser?.id;

      final List<EventModel> joinedEvents = [];

      if (authUserId != null && authUserId.isNotEmpty) {
        final evgId = UserProfileService.evgIdFor(authUserId);

        final registrations = await RegistrationService.instance
            .getRegistrationsByUser(evgId);

        final eventIds = registrations
            .map((registration) => registration.eventId)
            .toSet();

        for (final eventId in eventIds) {
          final event = await EventService.instance.getEventById(eventId);

          if (event != null) {
            joinedEvents.add(event);
          }
        }

        // Community members should also see events published by
        // communities they have joined, even before registering.
        final memberCommunities = await CommunityService.instance
            .getCommunitiesByMember(evgId);

        for (final community in memberCommunities) {
          final communityEvents = await EventService.instance
              .getEventsByCommunity(community.communityId);

          for (final event in communityEvents) {
            if (event.status == EventStatus.published) {
              joinedEvents.add(event);
            }
          }
        }
      }

      joinedEvents.sort((a, b) => a.startDate.compareTo(b.startDate));

      final allEvents = <EventModel>{...exploreEvents, ...joinedEvents};

      final Map<String, String> communityNames = {};

      for (final event in allEvents) {
        final communityId = event.communityId;

        if (communityId == null ||
            communityId.isEmpty ||
            communityNames.containsKey(communityId)) {
          continue;
        }

        final community = await CommunityService.instance.getCommunityById(
          communityId,
        );

        communityNames[communityId] =
            community?.name ?? 'Community unavailable';
      }

      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _exploreEvents = exploreEvents;
        _joinedEvents = joinedEvents;
        _hasOwnedEvents = results[0].isNotEmpty;
        _communityNames = communityNames;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load events. Please try again.';
      });
    }
  }

  // ------------------------------------------------------------
  // NAVIGATION
  // ------------------------------------------------------------

  bool _isMyEvent(EventModel event) {
    return event.hostUserId == widget.currentUserId;
  }

  Future<void> _openAnalytics() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AnalyticsDashboardScreen(hostUserId: widget.currentUserId),
      ),
    );
  }

  Future<void> _openEventAnalytics(EventModel event) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => EventAnalyticsScreen(event: event)),
    );
  }

  // Certificate verification navigation.
  Future<void> _openCertificateVerification() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CertificateVerificationScreen()),
    );
  }

  Future<void> _openCreateEvent() async {
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              CreateEventScreen(currentUserId: widget.currentUserId),
        ),
      );

      if (mounted) {
        await _loadEvents();
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to open Create Event. Please try again.'),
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

  // ------------------------------------------------------------
  // PUBLISH EVENT
  // ------------------------------------------------------------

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

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to publish event: $e')));
    }
  }

  // ------------------------------------------------------------
  // CANCEL EVENT
  // ------------------------------------------------------------

  Future<void> _cancelEvent(EventModel event) async {
    if (_isCancelling) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Cancel Event?'),
          content: Text('Are you sure you want to cancel "${event.title}"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep Event'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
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

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to cancel event: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isCancelling = false;
        });
      }
    }
  }

  // ------------------------------------------------------------
  // EVENT STATUS
  // ------------------------------------------------------------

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

  // ------------------------------------------------------------
  // EVENT INFORMATION
  // ------------------------------------------------------------

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        children: [
          Icon(icon, size: 18, color: Colors.grey),
          const SizedBox(width: 9),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
        ],
      ),
    );
  }

  Widget _buildEventImage(EventModel event) {
    final imageUrl = event.imageUrl?.trim();

    if (imageUrl == null || imageUrl.isEmpty) {
      return _imagePlaceholder();
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        imageUrl,
        width: double.infinity,
        height: 185,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;

          return Container(
            height: 185,
            width: double.infinity,
            color: Colors.grey.withValues(alpha: 0.10),
            child: const Center(child: CircularProgressIndicator()),
          );
        },
        errorBuilder: (context, error, stackTrace) {
          return _imagePlaceholder();
        },
      ),
    );
  }

  Widget _imagePlaceholder() {
    return Container(
      height: 185,
      width: double.infinity,
      decoration: BoxDecoration(
        color: _primaryColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.event, size: 48, color: _primaryColor),
          SizedBox(height: 8),
          Text(
            'Event.Go',
            style: TextStyle(fontWeight: FontWeight.w600, color: _primaryColor),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // EVENT CARD
  // ------------------------------------------------------------

  Widget _buildEventCard(EventModel event) {
    final isOwner = _isMyEvent(event);
    final communityId = event.communityId;

    final communityName = communityId == null || communityId.isEmpty
        ? 'Independent Event'
        : _communityNames[communityId] ?? 'Community unavailable';

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                  _buildEventImage(event),
                  const SizedBox(height: 14),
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
                  _infoRow(Icons.groups_outlined, communityName),
                  _infoRow(Icons.location_on_outlined, event.venue),
                  _infoRow(
                    Icons.calendar_month_outlined,
                    '${event.startDate.day}/'
                    '${event.startDate.month}/'
                    '${event.startDate.year}',
                  ),
                  _infoRow(Icons.people_outline, 'Capacity: ${event.capacity}'),
                  _infoRow(
                    Icons.visibility_outlined,
                    'Visibility: ${event.visibility.name.toUpperCase()}',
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
                  foregroundColor: _primaryColor,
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
                  style: FilledButton.styleFrom(backgroundColor: _primaryColor),
                ),
              ),

            if (isOwner &&
                (event.status == EventStatus.draft ||
                    event.status == EventStatus.published))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _cancelEvent(event),
                  icon: const Icon(Icons.cancel_outlined, color: Colors.red),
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
                      color: _primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 18,
                    color: _primaryColor,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // EMPTY STATE
  // ------------------------------------------------------------

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    bool showCreateButton = false,
  }) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 110),
        Icon(icon, size: 75, color: _primaryColor.withValues(alpha: 0.35)),
        const SizedBox(height: 18),
        Center(
          child: Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(subtitle, textAlign: TextAlign.center),
          ),
        ),
        if (showCreateButton) ...[
          const SizedBox(height: 25),
          Center(
            child: ElevatedButton.icon(
              onPressed: _openCreateEvent,
              icon: const Icon(Icons.add),
              label: const Text('Create Event'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ------------------------------------------------------------
  // EVENT LISTS
  // ------------------------------------------------------------

  Widget _buildEventList(List<EventModel> events) {
    if (events.isEmpty) {
      return _buildEmptyState(
        icon: Icons.event_available_rounded,
        title: 'No events available',
        subtitle: 'Published events will appear here.',
        showCreateButton: true,
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: events.length,
      itemBuilder: (context, index) {
        return _buildEventCard(events[index]);
      },
    );
  }

  Widget _buildJoinedEvents() {
    if (_joinedEvents.isEmpty) {
      return _buildEmptyState(
        icon: Icons.confirmation_num_outlined,
        title: 'No joined events yet',
        subtitle: 'When you register for an event, it will appear here.',
      );
    }

    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      itemCount: _joinedEvents.length,
      itemBuilder: (context, index) {
        return _buildEventCard(_joinedEvents[index]);
      },
    );
  }

  // ------------------------------------------------------------
  // ERROR STATE
  // ------------------------------------------------------------

  Widget _buildErrorState() {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 150),
        Center(child: Text(_errorMessage ?? 'Something went wrong.')),
        const SizedBox(height: 15),
        Center(
          child: ElevatedButton(
            onPressed: _loadEvents,
            child: const Text('Retry'),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // MAIN BUILD
  // ------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Events',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),

        // Certificate verification and analytics.
        actions: [
          IconButton(
            onPressed: _openCertificateVerification,
            tooltip: 'Verify Certificate',
            icon: const Icon(Icons.qr_code_scanner),
          ),
          if (_hasOwnedEvents)
            IconButton(
              onPressed: _openAnalytics,
              tooltip: 'Overall Analytics',
              icon: const Icon(Icons.analytics_outlined),
            ),
        ],

        bottom: TabBar(
          controller: _tabController,
          labelColor: _primaryColor,
          indicatorColor: _primaryColor,
          tabs: const [
            Tab(icon: Icon(Icons.explore_outlined), text: 'Explore Events'),
            Tab(
              icon: Icon(Icons.confirmation_num_outlined),
              text: 'Joined Events',
            ),
          ],
        ),
      ),

      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateEvent,
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Create Event'),
      ),

      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? RefreshIndicator(onRefresh: _loadEvents, child: _buildErrorState())
          : TabBarView(
              controller: _tabController,
              children: [
                RefreshIndicator(
                  onRefresh: _loadEvents,
                  child: _buildEventList(_exploreEvents),
                ),
                RefreshIndicator(
                  onRefresh: _loadEvents,
                  child: _buildJoinedEvents(),
                ),
              ],
            ),
    );
  }
}
