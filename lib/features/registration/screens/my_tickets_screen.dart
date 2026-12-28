import 'package:flutter/material.dart';

import '../services/ticket_service.dart';
import '../services/registration_service.dart';
import '../../events/services/event_service.dart';
import '../models/ticket_model.dart';
import 'digital_ticket_screen.dart';

class MyTicketsScreen extends StatefulWidget {
  final String currentUserId;

  const MyTicketsScreen({super.key, required this.currentUserId});

  @override
  State<MyTicketsScreen> createState() => _MyTicketsScreenState();
}

class _MyTicketsScreenState extends State<MyTicketsScreen> {
  List<TicketModel> _tickets = [];
  final Map<String, String> _eventTitles = {};

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  Future<void> _loadTickets() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final allTickets = await TicketService.instance.getTicketsByUser(
        widget.currentUserId,
      );

      // Only show tickets whose registrations are still active.
      final registrations = await RegistrationService.instance
          .getRegistrationHistory(widget.currentUserId);
      final activeRegistrationIds = registrations
          .where((registration) => registration.status.name != 'cancelled')
          .map((registration) => registration.registrationId)
          .toSet();
      final tickets = allTickets
          .where((ticket) => activeRegistrationIds.contains(ticket.registrationId))
          .toList();

      final Map<String, String> titles = {};

      for (final ticket in tickets) {
        final event = await EventService.instance.getEventById(ticket.eventId);

        titles[ticket.eventId] = event?.title ?? 'Event unavailable';
      }

      if (!mounted) return;

      setState(() {
        _tickets = tickets;
        _eventTitles
          ..clear()
          ..addAll(titles);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = 'Unable to load your tickets. Please try again.';
        _isLoading = false;
      });
    }
  }

  Future<void> _cancelTicket(TicketModel ticket) async {
    if (ticket.isUsed) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A checked-in ticket cannot be cancelled.')),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel ticket?'),
        content: const Text(
          'Are you sure you want to cancel your registration for this event?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep ticket'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel ticket'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final cancelled = await RegistrationService.instance.cancelRegistration(
        registrationId: ticket.registrationId,
        userId: widget.currentUserId,
      );

      if (!mounted) return;

      if (!cancelled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ticket could not be cancelled.')),
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ticket cancelled successfully.')),
      );
      await _loadTickets();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to cancel ticket: $error')),
      );
    }
  }

  Widget _emptyState() {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.confirmation_number_outlined,
            size: 65,
            color: Colors.grey,
          ),
          SizedBox(height: 15),
          Text(
            'No tickets yet',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 6),
          Text(
            'Your event tickets will appear here.',
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tickets'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadTickets,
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
                      onPressed: _loadTickets,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : _tickets.isEmpty
          ? _emptyState()
          : RefreshIndicator(
              onRefresh: _loadTickets,
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _tickets.length,
                itemBuilder: (context, index) {
                  final ticket = _tickets[index];

                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFFE0E7FF),
                        child: Icon(
                          Icons.confirmation_number,
                          color: Color(0xFF4F46E5),
                        ),
                      ),
                      title: Text(
                        _eventTitles[ticket.eventId] ?? 'Event unavailable',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Attendee: ${ticket.attendeeName}'),
                            const SizedBox(height: 4),
                            Text('Ticket ID: ${ticket.ticketId}'),
                            const SizedBox(height: 7),
                            Text(
                              ticket.isUsed ? 'Used' : 'Unused',
                              style: TextStyle(
                                color: ticket.isUsed
                                    ? Colors.green
                                    : Colors.orange,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.arrow_forward_ios, size: 16),
                          const SizedBox(height: 6),
                          TextButton(
                            onPressed: ticket.isUsed
                                ? null
                                : () => _cancelTicket(ticket),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.red,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: const Size(0, 32),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DigitalTicketScreen(ticket: ticket),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
    );
  }
}
