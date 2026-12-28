import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/registration_model.dart';
import '../services/registration_service.dart';
import '../../events/models/event_model.dart';
import '../../events/services/event_service.dart';

class AttendanceDashboardScreen extends StatefulWidget {
  final String eventId;

  const AttendanceDashboardScreen({super.key, required this.eventId});

  @override
  State<AttendanceDashboardScreen> createState() =>
      _AttendanceDashboardScreenState();
}

class _AttendanceDashboardScreenState extends State<AttendanceDashboardScreen> {
  EventModel? _event;
  List<RegistrationModel> _registrations = [];

  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _attendanceChannel;
  Timer? _refreshDebounce;
  int _loadGeneration = 0;

  int get _total => _registrations.length;

  int get _checkedIn => _registrations
      .where((r) => r.status == RegistrationStatus.checkedIn)
      .length;

  int get _remaining => _total - _checkedIn;

  @override
  void initState() {
    super.initState();
    _loadAttendance();
    _subscribeToAttendanceChanges();
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    final channel = _attendanceChannel;
    if (channel != null) {
      unawaited(
        Supabase.instance.client.removeChannel(channel).then<void>((_) {}),
      );
    }
    super.dispose();
  }

  void _subscribeToAttendanceChanges() {
    _attendanceChannel = Supabase.instance.client
        .channel('attendance-${widget.eventId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'registrations',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'event_id',
            value: widget.eventId,
          ),
          callback: (_) => _queueAttendanceRefresh(),
        )
        .subscribe();
  }

  void _queueAttendanceRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _loadAttendance();
    });
  }

  Future<void> _loadAttendance() async {
    final generation = ++_loadGeneration;
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final event = await EventService.instance.getEventById(widget.eventId);

      final registrations = await RegistrationService.instance
          .getRegistrationsByEvent(widget.eventId);

      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _event = event;
        _registrations = registrations;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Attendance')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null && _event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Attendance')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_errorMessage!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _loadAttendance,
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_event == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Attendance')),
        body: const Center(child: Text('Event not found')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Attendance Dashboard'),
        actions: [
          IconButton(
            onPressed: _loadAttendance,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadAttendance,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_isLoading) const LinearProgressIndicator(),
            Text(
              _event!.title,
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildStatCard(
                    'Registered',
                    _total.toString(),
                    Icons.people,
                    Colors.indigo,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildStatCard(
                    'Checked In',
                    _checkedIn.toString(),
                    Icons.verified,
                    Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _buildStatCard(
              'Remaining',
              _remaining.toString(),
              Icons.pending_actions,
              Colors.orange,
            ),
            const SizedBox(height: 28),
            const Text(
              'Attendee List',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            if (_registrations.isEmpty)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: Text('No registrations yet')),
              )
            else
              ..._registrations.map(_buildAttendeeCard),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: color.withValues(alpha: 0.25)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendeeCard(RegistrationModel registration) {
    final isCheckedIn = registration.status == RegistrationStatus.checkedIn;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isCheckedIn
              ? Colors.green.withValues(alpha: 0.12)
              : Colors.indigo.withValues(alpha: 0.12),
          child: Icon(
            isCheckedIn ? Icons.check_circle : Icons.person,
            color: isCheckedIn ? Colors.green : Colors.indigo,
          ),
        ),
        title: Text(
          registration.attendeeName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(registration.attendeeEmail),
            Text(
              'ID: ${registration.registrationId}',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        trailing: Text(
          isCheckedIn ? 'Checked In' : 'Registered',
          style: TextStyle(
            color: isCheckedIn ? Colors.green : Colors.orange,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
