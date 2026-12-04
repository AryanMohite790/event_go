import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/models/app_models.dart';
import '../../core/services/firestore_refs.dart';

class TicketService {
  Future<String> registerForEvent({
    required EventModel event,
    required UserModel user,
  }) async {
    final existing = await FirestoreRefs.tickets
        .where('eventId', isEqualTo: event.eventId)
        .where('userId', isEqualTo: user.uid)
        .limit(1)
        .get();
    if (existing.docs.isNotEmpty) {
      return 'You already have a ticket for this event.';
    }

    final eventRef = FirestoreRefs.events.doc(event.eventId);
    final ticketRef = FirestoreRefs.tickets.doc();

    await FirestoreRefs.db.runTransaction((tx) async {
      final snap = await tx.get(eventRef);
      if (!snap.exists) throw Exception('Event not found');
      final currentCount = (snap.data()!['registeredCount'] ?? 0) as int;
      final cap = (snap.data()!['capacity'] ?? 0) as int;
      if (currentCount >= cap) {
        throw Exception('Event is at full capacity');
      }

      final ticket = TicketModel(
        ticketId: ticketRef.id,
        eventId: event.eventId,
        eventTitle: event.title,
        venue: event.venue,
        userId: user.uid,
        userName: user.name,
        checkedIn: false,
        registeredAt: DateTime.now(),
      );

      tx.set(ticketRef, ticket.toMap());
      tx.update(eventRef, {'registeredCount': FieldValue.increment(1)});
    });

    return 'Registered! Check "My Tickets" for your QR code.';
  }

  Future<String> checkInTicket(String ticketId) async {
    final docRef = FirestoreRefs.tickets.doc(ticketId.trim());
    final snap = await docRef.get();
    if (!snap.exists) return 'Invalid ticket QR code.';
    final already = snap.data()!['checkedIn'] == true;
    if (already) return 'Ticket already checked in.';
    await docRef.update({'checkedIn': true});
    return 'Check-in successful for ${snap.data()!['userName']}!';
  }
}

class MyTicketsScreen extends StatelessWidget {
  final UserModel currentUser;
  const MyTicketsScreen({super.key, required this.currentUser});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tickets'),
        actions: [
          if (currentUser.isOrganizer)
            IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: 'Scan Ticket QR',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const QrScannerScreen()),
                );
              },
            ),
        ],
      ),
      body: StreamBuilder(
        stream: FirestoreRefs.tickets
            .where('userId', isEqualTo: currentUser.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snapshot.data?.docs ?? [];
          if (docs.isEmpty) {
            return const Center(child: Text('No tickets yet. Register for an event!'));
          }
          final tickets =
              docs.map((d) => TicketModel.fromMap(d.data(), d.id)).toList();

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: tickets.length,
            itemBuilder: (context, index) {
              final t = tickets[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(t.eventTitle, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 4),
                      Text('Venue: ${t.venue} • Attendee: ${t.userName}'),
                      const SizedBox(height: 12),
                      QrImageView(
                        data: t.ticketId,
                        size: 160,
                      ),
                      const SizedBox(height: 8),
                      Chip(
                        label: Text(t.checkedIn ? 'CHECKED IN' : 'VALID TICKET'),
                        backgroundColor:
                            t.checkedIn ? Colors.green.shade100 : Colors.blue.shade100,
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final _ticketService = TicketService();
  bool _processing = false;
  String? _statusMessage;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_processing) return;
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;

    setState(() => _processing = true);
    final result = await _ticketService.checkInTicket(code);
    if (mounted) {
      setState(() {
        _statusMessage = result;
        _processing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan Attendee QR')),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(onDetect: _onDetect),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Text(
              _statusMessage ?? 'Point camera at a ticket QR code',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}