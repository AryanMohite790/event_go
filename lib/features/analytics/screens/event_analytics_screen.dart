import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../features/events/models/event_model.dart';
import '../../../features/registration/models/registration_model.dart';
import '../../../features/registration/services/registration_service.dart';
import 'event_report_screen.dart';

class EventAnalyticsScreen extends StatefulWidget {
  final EventModel event;

  const EventAnalyticsScreen({super.key, required this.event});

  @override
  State<EventAnalyticsScreen> createState() => _EventAnalyticsScreenState();
}

class _EventAnalyticsScreenState extends State<EventAnalyticsScreen> {
  List<RegistrationModel> _registrations = [];

  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _channel;
  Timer? _refreshDebounce;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _loadRegistrations();
    _subscribeToRegistrationChanges();
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    final channel = _channel;
    if (channel != null) {
      unawaited(
        Supabase.instance.client.removeChannel(channel).then<void>((_) {}),
      );
    }
    super.dispose();
  }

  void _subscribeToRegistrationChanges() {
    _channel = Supabase.instance.client
        .channel('event-analytics-${widget.event.eventId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'registrations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'event_id',
            value: widget.event.eventId,
          ),
          callback: (_) {
            _refreshDebounce?.cancel();
            _refreshDebounce = Timer(const Duration(milliseconds: 350), () {
              if (mounted) _loadRegistrations();
            });
          },
        )
        .subscribe();
  }

  Future<void> _loadRegistrations() async {
    final generation = ++_loadGeneration;
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final registrations = await RegistrationService.instance
          .getRegistrationsByEvent(widget.event.eventId);

      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _registrations = registrations;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load registrations. Please try again.';
      });
    }
  }

  void _openReport() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventReportScreen(eventId: widget.event.eventId),
      ),
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: Icon(icon, color: color, size: 30),
        title: Text(title),
        trailing: Text(
          value,
          style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    final totalRegistrations = _registrations.length;

    final checkedIn = _registrations
        .where(
          (registration) => registration.status == RegistrationStatus.checkedIn,
        )
        .length;

    final pending = totalRegistrations - checkedIn;

    final percentage = totalRegistrations == 0
        ? 0.0
        : checkedIn / totalRegistrations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Analytics'),
        actions: [
          IconButton(
            onPressed: _loadRegistrations,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh analytics',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadRegistrations,
        child: _isLoading && _registrations.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 250),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _errorMessage != null && _registrations.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 150),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(_errorMessage!, textAlign: TextAlign.center),
                    ),
                  ),
                  Center(
                    child: ElevatedButton(
                      onPressed: _loadRegistrations,
                      child: const Text('Retry'),
                    ),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_isLoading) const LinearProgressIndicator(),
                  Text(
                    widget.event.title,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.event.venue,
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  _statCard(
                    'Total Registrations',
                    '$totalRegistrations',
                    Icons.people_alt_outlined,
                    Colors.blue,
                  ),
                  _statCard(
                    'Checked In',
                    '$checkedIn',
                    Icons.how_to_reg,
                    Colors.green,
                  ),
                  _statCard(
                    'Not Checked In',
                    '$pending',
                    Icons.pending_actions,
                    Colors.orange,
                  ),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Text(
                            'Attendance Rate',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            '${(percentage * 100).toStringAsFixed(1)}%',
                            style: const TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.bold,
                              color: Colors.indigo,
                            ),
                          ),
                          const SizedBox(height: 15),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: LinearProgressIndicator(
                              value: percentage.clamp(0.0, 1.0),
                              minHeight: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _openReport,
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Generate PDF Report'),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Registration Details',
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (_registrations.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: Text('No registrations yet.')),
                      ),
                    )
                  else
                    ..._registrations.map(
                      (registration) => Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(
                              registration.attendeeName.isEmpty
                                  ? '?'
                                  : registration.attendeeName[0].toUpperCase(),
                            ),
                          ),
                          title: Text(registration.attendeeName),
                          subtitle: Text(registration.attendeeEmail),
                          trailing: Icon(
                            registration.status == RegistrationStatus.checkedIn
                                ? Icons.check_circle
                                : Icons.schedule,
                            color:
                                registration.status ==
                                    RegistrationStatus.checkedIn
                                ? Colors.green
                                : Colors.orange,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
