import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  runApp(const EventGoLocalApp());
}

class UserModel {
  final String uid;
  final String name;
  final String email;
  final String role; // "attendee" or "organizer"

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
  });

  bool get isOrganizer => role == 'organizer';
}

class CommunityModel {
  final String communityId;
  final String name;
  final String createdBy;

  CommunityModel({
    required this.communityId,
    required this.name,
    required this.createdBy,
  });
}

class EventModel {
  final String eventId;
  final String communityId;
  final String communityName;
  final String title;
  final String description;
  final DateTime dateTime;
  final String venue;
  final int capacity;
  int registeredCount;
  final String createdBy;

  EventModel({
    required this.eventId,
    required this.communityId,
    required this.communityName,
    required this.title,
    required this.description,
    required this.dateTime,
    required this.venue,
    required this.capacity,
    required this.registeredCount,
    required this.createdBy,
  });

  bool get isFull => registeredCount >= capacity;
}

class TicketModel {
  final String ticketId;
  final String eventId;
  final String eventTitle;
  final String venue;
  final String userId;
  final String userName;
  bool checkedIn;
  final DateTime registeredAt;

  TicketModel({
    required this.ticketId,
    required this.eventId,
    required this.eventTitle,
    required this.venue,
    required this.userId,
    required this.userName,
    required this.checkedIn,
    required this.registeredAt,
  });
}

class LocalStore extends ChangeNotifier {
  UserModel? currentUser = UserModel(
    uid: 'u_demo_1',
    name: 'Aryan (Demo)',
    email: 'aryan@eventgo.local',
    role: 'organizer',
  );

  final List<CommunityModel> communities = [
    CommunityModel(
      communityId: 'c1',
      name: 'Polytechnic Tech Club',
      createdBy: 'u_demo_1',
    ),
    CommunityModel(
      communityId: 'c2',
      name: 'Campus Cultural Bubble',
      createdBy: 'u_demo_1',
    ),
  ];

  final List<EventModel> events = [
    EventModel(
      eventId: 'e1',
      communityId: 'c1',
      communityName: 'Polytechnic Tech Club',
      title: 'Flutter & Cloud Sprint',
      description: 'Hands-on team coding session and app architecture review.',
      dateTime: DateTime.now().add(const Duration(days: 1, hours: 2)),
      venue: 'Seminar Hall A',
      capacity: 60,
      registeredCount: 1,
      createdBy: 'u_demo_1',
    ),
    EventModel(
      eventId: 'e2',
      communityId: 'c2',
      communityName: 'Campus Cultural Bubble',
      title: 'Open Mic & Rap Showcase',
      description: 'Original tracks, poetry, and live performances.',
      dateTime: DateTime.now().add(const Duration(days: 3, hours: 4)),
      venue: 'Open Auditorium',
      capacity: 100,
      registeredCount: 0,
      createdBy: 'u_demo_1',
    ),
  ];

  final List<TicketModel> tickets = [
    TicketModel(
      ticketId: 'TKT-DEMO-101',
      eventId: 'e1',
      eventTitle: 'Flutter & Cloud Sprint',
      venue: 'Seminar Hall A',
      userId: 'u_demo_1',
      userName: 'Aryan (Demo)',
      checkedIn: false,
      registeredAt: DateTime.now(),
    ),
  ];

  int _seq = 102;

  void signInLocal({
    required String name,
    required String email,
    required String role,
  }) {
    final cleanName = name.trim().isEmpty ? 'Event.Go User' : name.trim();
    final cleanEmail = email.trim().isEmpty
        ? 'user@eventgo.local'
        : email.trim();
    currentUser = UserModel(
      uid: 'u_${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      email: cleanEmail,
      role: role,
    );
    notifyListeners();
  }

  void switchRole(String role) {
    if (currentUser == null) return;
    currentUser = UserModel(
      uid: currentUser!.uid,
      name: currentUser!.name,
      email: currentUser!.email,
      role: role,
    );
    notifyListeners();
  }

  void signOut() {
    currentUser = null;
    notifyListeners();
  }

  void addCommunity(String name) {
    final clean = name.trim();
    if (clean.isEmpty || currentUser == null) return;
    communities.add(
      CommunityModel(
        communityId: 'c_${DateTime.now().millisecondsSinceEpoch}',
        name: clean,
        createdBy: currentUser!.uid,
      ),
    );
    notifyListeners();
  }

  void addEvent({
    required CommunityModel? community,
    required String title,
    required String venue,
    required int capacity,
    required String description,
    required DateTime dateTime,
  }) {
    if (currentUser == null) return;
    final targetCommunity = community ?? communities.first;
    events.insert(
      0,
      EventModel(
        eventId: 'e_${DateTime.now().millisecondsSinceEpoch}',
        communityId: targetCommunity.communityId,
        communityName: targetCommunity.name,
        title: title.trim(),
        description: description.trim(),
        dateTime: dateTime,
        venue: venue.trim(),
        capacity: capacity < 1 ? 10 : capacity,
        registeredCount: 0,
        createdBy: currentUser!.uid,
      ),
    );
    notifyListeners();
  }

  String registerForEvent(EventModel event) {
    final user = currentUser;
    if (user == null) return 'Please sign in first.';

    final already = tickets.any(
      (t) => t.eventId == event.eventId && t.userId == user.uid,
    );
    if (already) return 'You already have a ticket for ${event.title}.';
    if (event.isFull) return 'This event is already at full capacity.';

    event.registeredCount += 1;
    final newTicket = TicketModel(
      ticketId: 'TKT-${_seq++}',
      eventId: event.eventId,
      eventTitle: event.title,
      venue: event.venue,
      userId: user.uid,
      userName: user.name,
      checkedIn: false,
      registeredAt: DateTime.now(),
    );
    tickets.insert(0, newTicket);
    notifyListeners();
    return 'Ticket ${newTicket.ticketId} issued! Open the Tickets tab to view your QR.';
  }

  String checkInTicket(String rawCode) {
    final code = rawCode.trim();
    final idx = tickets.indexWhere(
      (t) => t.ticketId.toLowerCase() == code.toLowerCase(),
    );
    if (idx == -1) return 'No ticket found for ID: $code';
    final ticket = tickets[idx];
    if (ticket.checkedIn)
      return '${ticket.userName} (${ticket.ticketId}) is already checked in.';
    ticket.checkedIn = true;
    notifyListeners();
    return 'Checked in ${ticket.userName} for ${ticket.eventTitle}!';
  }
}

class EventGoLocalApp extends StatefulWidget {
  const EventGoLocalApp({super.key});

  @override
  State<EventGoLocalApp> createState() => _EventGoLocalAppState();
}

class _EventGoLocalAppState extends State<EventGoLocalApp> {
  final LocalStore store = LocalStore();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return MaterialApp(
          title: 'Event.Go V1 (Local)',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
          home: store.currentUser == null
              ? LocalAuthScreen(store: store)
              : MainShell(store: store),
        );
      },
    );
  }
}

class LocalAuthScreen extends StatefulWidget {
  final LocalStore store;
  const LocalAuthScreen({super.key, required this.store});

  @override
  State<LocalAuthScreen> createState() => _LocalAuthScreenState();
}

class _LocalAuthScreenState extends State<LocalAuthScreen> {
  final _nameCtrl = TextEditingController(text: 'Aryan');
  final _emailCtrl = TextEditingController(text: 'aryan@eventgo.local');
  String _role = 'organizer';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Event.Go — Quick Local Login')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Your Name',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _emailCtrl,
              decoration: const InputDecoration(
                labelText: 'Email (optional for local mode)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _role,
              decoration: const InputDecoration(
                labelText: 'Select Role',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'organizer',
                  child: Text('Organizer (Create Events, Scan QR, Stats)'),
                ),
                DropdownMenuItem(
                  value: 'attendee',
                  child: Text('Attendee (Browse Feed, Register, View QR)'),
                ),
              ],
              onChanged: (v) => setState(() => _role = v ?? 'attendee'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  widget.store.signInLocal(
                    name: _nameCtrl.text,
                    email: _emailCtrl.text,
                    role: _role,
                  );
                },
                child: const Text('Enter Event.Go'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MainShell extends StatefulWidget {
  final LocalStore store;
  const MainShell({super.key, required this.store});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = widget.store.currentUser!;
    final pages = <Widget>[
      FeedTab(store: widget.store),
      TicketsTab(store: widget.store),
      if (user.isOrganizer) StatsTab(store: widget.store),
      ProfileTab(store: widget.store),
    ];

    final items = <NavigationDestination>[
      const NavigationDestination(icon: Icon(Icons.explore), label: 'Feed'),
      const NavigationDestination(
        icon: Icon(Icons.qr_code_2),
        label: 'Tickets',
      ),
      if (user.isOrganizer)
        const NavigationDestination(
          icon: Icon(Icons.bar_chart),
          label: 'Stats',
        ),
      const NavigationDestination(icon: Icon(Icons.person), label: 'Profile'),
    ];

    final safeIndex = _index.clamp(0, pages.length - 1);

    return Scaffold(
      body: pages[safeIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: items,
      ),
    );
  }
}

class FeedTab extends StatefulWidget {
  final LocalStore store;
  const FeedTab({super.key, required this.store});

  @override
  State<FeedTab> createState() => _FeedTabState();
}

class _FeedTabState extends State<FeedTab> {
  String? _selectedCommunityId;

  void _openNewCommunityDialog() {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Community Bubble'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'e.g., Robotics Club'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              widget.store.addCommunity(ctrl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.store.currentUser!;
    final filteredEvents = _selectedCommunityId == null
        ? widget.store.events
        : widget.store.events
              .where((e) => e.communityId == _selectedCommunityId)
              .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event.Go — Community Feed'),
        actions: [
          if (user.isOrganizer) ...[
            IconButton(
              icon: const Icon(Icons.group_add),
              tooltip: 'New Community',
              onPressed: _openNewCommunityDialog,
            ),
            IconButton(
              icon: const Icon(Icons.add),
              tooltip: 'Create Event',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CreateEventPage(store: widget.store),
                  ),
                );
              },
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: const Text('All'),
                    selected: _selectedCommunityId == null,
                    onSelected: (_) =>
                        setState(() => _selectedCommunityId = null),
                  ),
                ),
                ...widget.store.communities.map(
                  (c) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(c.name),
                      selected: _selectedCommunityId == c.communityId,
                      onSelected: (_) => setState(
                        () => _selectedCommunityId =
                            _selectedCommunityId == c.communityId
                            ? null
                            : c.communityId,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: filteredEvents.isEmpty
                ? const Center(child: Text('No events in this bubble yet.'))
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: filteredEvents.length,
                    itemBuilder: (context, idx) {
                      final ev = filteredEvents[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        child: ListTile(
                          title: Text(
                            ev.title,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text(
                            '${ev.communityName} • ${ev.venue}\n'
                            '${DateFormat('dd MMM, hh:mm a').format(ev.dateTime)} • '
                            '${ev.registeredCount}/${ev.capacity} spots',
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => EventDetailPage(
                                  store: widget.store,
                                  event: ev,
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class CreateEventPage extends StatefulWidget {
  final LocalStore store;
  const CreateEventPage({super.key, required this.store});

  @override
  State<CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends State<CreateEventPage> {
  final _titleCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  final _capCtrl = TextEditingController(text: '50');
  final _descCtrl = TextEditingController();
  CommunityModel? _selectedCommunity;

  @override
  void initState() {
    super.initState();
    if (widget.store.communities.isNotEmpty) {
      _selectedCommunity = widget.store.communities.first;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Event')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            DropdownButtonFormField<CommunityModel>(
              value: _selectedCommunity,
              decoration: const InputDecoration(
                labelText: 'Community Bubble',
                border: OutlineInputBorder(),
              ),
              items: widget.store.communities
                  .map((c) => DropdownMenuItem(value: c, child: Text(c.name)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedCommunity = v),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(
                labelText: 'Event Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _venueCtrl,
              decoration: const InputDecoration(
                labelText: 'Venue',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _capCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Capacity',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () {
                  if (_titleCtrl.text.trim().isEmpty ||
                      _venueCtrl.text.trim().isEmpty)
                    return;
                  widget.store.addEvent(
                    community: _selectedCommunity,
                    title: _titleCtrl.text,
                    venue: _venueCtrl.text,
                    capacity: int.tryParse(_capCtrl.text.trim()) ?? 50,
                    description: _descCtrl.text,
                    dateTime: DateTime.now().add(const Duration(days: 2)),
                  );
                  Navigator.pop(context);
                },
                child: const Text('Publish Event'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EventDetailPage extends StatelessWidget {
  final LocalStore store;
  final EventModel event;
  const EventDetailPage({super.key, required this.store, required this.event});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: Text(event.title)),
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(label: Text(event.communityName)),
                const SizedBox(height: 12),
                Text(
                  event.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text('Venue: ${event.venue}'),
                Text(
                  'Time: ${DateFormat('dd MMM yyyy, hh:mm a').format(event.dateTime)}',
                ),
                Text(
                  'Registration: ${event.registeredCount} / ${event.capacity}',
                ),
                const SizedBox(height: 16),
                Text(
                  event.description.isEmpty
                      ? 'No description.'
                      : event.description,
                ),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: event.isFull
                        ? null
                        : () {
                            final msg = store.registerForEvent(event);
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(msg)));
                          },
                    child: Text(
                      event.isFull
                          ? 'Event Full'
                          : 'Register & Generate QR Ticket',
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class TicketsTab extends StatelessWidget {
  final LocalStore store;
  const TicketsTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final user = store.currentUser!;
    final myTickets = store.tickets.where((t) => t.userId == user.uid).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Tickets'),
        actions: [
          if (user.isOrganizer)
            IconButton(
              icon: const Icon(Icons.qr_code_scanner),
              tooltip: 'Scan QR Code',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => QrCheckInPage(store: store),
                  ),
                );
              },
            ),
        ],
      ),
      body: myTickets.isEmpty
          ? const Center(
              child: Text('No tickets yet. Tap an event in Feed to register.'),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: myTickets.length,
              itemBuilder: (context, idx) {
                final t = myTickets[idx];
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          t.eventTitle,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text('Ticket ID: ${t.ticketId} • ${t.venue}'),
                        const SizedBox(height: 12),
                        QrImageView(data: t.ticketId, size: 150),
                        const SizedBox(height: 8),
                        Chip(
                          label: Text(
                            t.checkedIn ? 'CHECKED IN' : 'ACTIVE TICKET',
                          ),
                          backgroundColor: t.checkedIn
                              ? Colors.green.shade100
                              : Colors.indigo.shade100,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class QrCheckInPage extends StatefulWidget {
  final LocalStore store;
  const QrCheckInPage({super.key, required this.store});

  @override
  State<QrCheckInPage> createState() => _QrCheckInPageState();
}

class _QrCheckInPageState extends State<QrCheckInPage> {
  final _manualCtrl = TextEditingController(text: 'TKT-DEMO-101');
  String _status = 'Scan a ticket QR or test with a ticket ID below.';
  bool _locked = false;

  void _handleCode(String code) {
    if (_locked || code.trim().isEmpty) return;
    setState(() {
      _locked = true;
      _status = widget.store.checkInTicket(code);
    });
    Future.delayed(const Duration(seconds: 1), () {
      if (mounted) setState(() => _locked = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isWeb = kIsWeb;

    return Scaffold(
      appBar: AppBar(title: const Text('QR Ticket Check-In')),
      body: Column(
        children: [
          Expanded(
            child: isWeb
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Live camera scanning runs best on Android/iOS.\nUse the manual ticket check-in box below on Web/Desktop.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : MobileScanner(
                    onDetect: (capture) {
                      final code = capture.barcodes.firstOrNull?.rawValue;
                      if (code != null) _handleCode(code);
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _manualCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ticket ID (e.g., TKT-DEMO-101)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => _handleCode(_manualCtrl.text),
                  child: const Text('Verify'),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Text(
              _status,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

class StatsTab extends StatelessWidget {
  final LocalStore store;
  const StatsTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Organizer Summary')),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: store.events.length,
        itemBuilder: (context, idx) {
          final ev = store.events[idx];
          final evTickets = store.tickets
              .where((t) => t.eventId == ev.eventId)
              .toList();
          final checkedIn = evTickets.where((t) => t.checkedIn).length;
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              title: Text(ev.title),
              subtitle: Text(
                'Registered: ${ev.registeredCount}/${ev.capacity} • Checked In: $checkedIn',
              ),
            ),
          );
        },
      ),
    );
  }
}

class ProfileTab extends StatelessWidget {
  final LocalStore store;
  const ProfileTab({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final user = store.currentUser!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(radius: 36, child: Text(user.name[0].toUpperCase())),
            const SizedBox(height: 12),
            Text(user.name, style: Theme.of(context).textTheme.headlineSmall),
            Text(user.email),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'organizer', label: Text('Organizer')),
                ButtonSegment(value: 'attendee', label: Text('Attendee')),
              ],
              selected: {user.role},
              onSelectionChanged: (s) => store.switchRole(s.first),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: store.signOut,
              icon: const Icon(Icons.logout),
              label: const Text('Switch Account'),
            ),
          ],
        ),
      ),
    );
  }
}
