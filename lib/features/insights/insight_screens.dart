import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/app_models.dart';
import '../../core/services/firestore_refs.dart';
import '../tickets/ticket_screens.dart';

class EventDetailScreen extends StatefulWidget {
  final EventModel event;
  final UserModel currentUser;
  const EventDetailScreen({
    super.key,
    required this.event,
    required this.currentUser,
  });

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  final _ticketService = TicketService();
  bool _registering = false;

  Future<void> _register() async {
    setState(() => _registering = true);
    try {
      final msg = await _ticketService.registerForEvent(
        event: widget.event,
        user: widget.currentUser,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.event.title)),
      body: StreamBuilder(
        stream: FirestoreRefs.events.doc(widget.event.eventId).snapshots(),
        builder: (context, snapshot) {
          final ev = snapshot.data?.exists == true
              ? EventModel.fromMap(snapshot.data!.data()!, snapshot.data!.id)
              : widget.event;

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(label: Text(ev.communityName)),
                const SizedBox(height: 12),
                Text(ev.title, style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text('Venue: ${ev.venue}'),
                Text('When: ${DateFormat('dd MMM yyyy, hh:mm a').format(ev.dateTime)}'),
                Text('Spots: ${ev.registeredCount} / ${ev.capacity} registered'),
                const SizedBox(height: 16),
                Text(ev.description.isEmpty ? 'No description provided.' : ev.description),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: (_registering || ev.isFull) ? null : _register,
                    child: Text(
                      ev.isFull
                          ? 'Event Full'
                          : (_registering ? 'Registering...' : 'Register & Get QR Ticket'),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class OrganizerStatsScreen extends StatelessWidget {
  const OrganizerStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Attendance Summary')),
      body: StreamBuilder(
        stream: FirestoreRefs.events.snapshots(),
        builder: (context, eventSnap) {
          final eventDocs = eventSnap.data?.docs ?? [];
          if (eventDocs.isEmpty) {
            return const Center(child: Text('No events to report yet.'));
          }
          final events =
              eventDocs.map((d) => EventModel.fromMap(d.data(), d.id)).toList();

          return StreamBuilder(
            stream: FirestoreRefs.tickets.snapshots(),
            builder: (context, ticketSnap) {
              final tickets = (ticketSnap.data?.docs ?? [])
                  .map((d) => TicketModel.fromMap(d.data(), d.id))
                  .toList();

              return ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: events.length,
                itemBuilder: (context, idx) {
                  final ev = events[idx];
                  final evTickets = tickets.where((t) => t.eventId == ev.eventId);
                  final checkedInCount = evTickets.where((t) => t.checkedIn).length;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      title: Text(ev.title),
                      subtitle: Text(
                        'Registered: ${ev.registeredCount}/${ev.capacity} • '
                        'Checked In: $checkedInCount',
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}