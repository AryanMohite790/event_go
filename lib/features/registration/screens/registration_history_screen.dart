import 'package:flutter/material.dart';

import '../models/registration_model.dart';
import '../services/registration_service.dart';
import '../../events/services/event_service.dart';

class RegistrationHistoryScreen extends StatefulWidget {
  final String currentUserId;

  const RegistrationHistoryScreen({super.key, required this.currentUserId});

  @override
  State<RegistrationHistoryScreen> createState() =>
      _RegistrationHistoryScreenState();
}

class _RegistrationHistoryScreenState extends State<RegistrationHistoryScreen> {
  List<RegistrationModel> _registrations = [];
  final Map<String, String> _eventTitles = {};

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final registrations = await RegistrationService.instance
          .getRegistrationHistory(widget.currentUserId);

      final Map<String, String> titles = {};

      final eventIds = registrations
          .map((registration) => registration.eventId)
          .toSet();

      for (final eventId in eventIds) {
        final event = await EventService.instance.getEventById(eventId);

        titles[eventId] = event?.title ?? 'Event unavailable';
      }

      if (!mounted) return;

      setState(() {
        _registrations = registrations;

        _eventTitles
          ..clear()
          ..addAll(titles);

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            'Unable to load registration history. Please try again.';
        _isLoading = false;
      });
    }
  }

  Color _getStatusColor(RegistrationStatus status) {
    switch (status) {
      case RegistrationStatus.checkedIn:
        return Colors.green;
      case RegistrationStatus.cancelled:
        return Colors.red;
      case RegistrationStatus.registered:
        return Colors.indigo;
    }
  }

  String _getStatusText(RegistrationStatus status) {
    switch (status) {
      case RegistrationStatus.checkedIn:
        return 'Checked In';
      case RegistrationStatus.cancelled:
        return 'Cancelled';
      case RegistrationStatus.registered:
        return 'Registered';
    }
  }

  Widget _buildEmptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.history, size: 65, color: Colors.grey),
          SizedBox(height: 12),
          Text(
            'No registration history found.',
            style: TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildRegistrationCard(RegistrationModel registration) {
    final statusColor = _getStatusColor(registration.status);

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _eventTitles[registration.eventId] ?? 'Event unavailable',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text('Attendee: ${registration.attendeeName}'),
            const SizedBox(height: 5),
            Text('Registration ID: ${registration.registrationId}'),
            const SizedBox(height: 5),
            Text(
              'Date: ${registration.registeredAt.day}/'
              '${registration.registeredAt.month}/'
              '${registration.registeredAt.year}',
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                _getStatusText(registration.status),
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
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
        title: const Text('Registration History'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadHistory,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 55,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _loadHistory,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : _registrations.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
              onRefresh: _loadHistory,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _registrations.length,
                itemBuilder: (context, index) {
                  return _buildRegistrationCard(_registrations[index]);
                },
              ),
            ),
    );
  }
}
