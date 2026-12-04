import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/app_models.dart';
import '../../core/services/firestore_refs.dart';
import '../insights/insight_screens.dart';

class EventFeedScreen extends StatefulWidget {
  final UserModel currentUser;
  const EventFeedScreen({super.key, required this.currentUser});

  @override
  State<EventFeedScreen> createState() => _EventFeedScreenState();
}

class _EventFeedScreenState extends State<EventFeedScreen> {
  String? _selectedCommunityId;

  Future<void> _showCreateCommunityDialog() async {
    final nameCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Community Bubble'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(hintText: 'e.g., Sanjivani Tech Club'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final doc = FirestoreRefs.communities.doc();
              final community = CommunityModel(
                communityId: doc.id,
                name: nameCtrl.text.trim(),
                createdBy: widget.currentUser.uid,
              );
              await doc.set(community.toMap());
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Query> query =
        FirestoreRefs.events.orderBy('dateTime', descending: false);
    if (_selectedCommunityId != null) {
      query = FirestoreRefs.events.where('communityId', isEqualTo: _selectedCommunityId);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Event.Go — Feed'),
        actions: [
          if (widget.currentUser.isOrganizer) ...[
            IconButton(
              icon: const Icon(Icons.group_add),
              tooltip: 'Create Community',
              onPressed: _showCreateCommunityDialog,
            ),
            IconButton(
              icon: const Icon(Icons.add_box_outlined),
              tooltip: 'Create Event',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => CreateEventScreen(currentUser: widget.currentUser),
                  ),
                );
              },
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          // Community Bubble Filter Bar
          SizedBox(
            height: 52,
            child: StreamBuilder(
              stream: FirestoreRefs.communities.snapshots(),
              builder: (context, snapshot) {
                final docs = snapshot.data?.docs ?? [];
                final bubbles = docs
                    .map((d) => CommunityModel.fromMap(d.data(), d.id))
                    .toList();
                return ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All Bubbles'),
                        selected: _selectedCommunityId == null,
                        onSelected: (_) => setState(() => _selectedCommunityId = null),
                      ),
                    ),
                    ...bubbles.map(
                      (b) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(b.name),
                          selected: _selectedCommunityId == b.communityId,
                          onSelected: (_) => setState(
                            () => _selectedCommunityId =
                                _selectedCommunityId == b.communityId ? null : b.communityId,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          const Divider(height: 1),
          // Events Feed
          Expanded(
            child: StreamBuilder(
              stream: query.snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Center(child: Text('No events yet.'));
                }
                final events =
                    docs.map((d) => EventModel.fromMap(d.data(), d.id)).toList();

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: events.length,
                  itemBuilder: (context, index) {
                    final ev = events[index];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ListTile(
                        title: Text(ev.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(
                          '${ev.communityName} • ${ev.venue}\n'
                          '${DateFormat('dd MMM, hh:mm a').format(ev.dateTime)} • '
                          '${ev.registeredCount}/${ev.capacity} registered',
                        ),
                        isThreeLine: true,
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => EventDetailScreen(
                                event: ev,
                                currentUser: widget.currentUser,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class CreateEventScreen extends StatefulWidget {
  final UserModel currentUser;
  const CreateEventScreen({super.key, required this.currentUser});

  @override
  State<CreateEventScreen> createState() => _CreateEventScreenState();
}

class _CreateEventScreenState extends State<CreateEventScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _venueCtrl = TextEditingController();
  final _capCtrl = TextEditingController(text: '50');
  CommunityModel? _selectedCommunity;
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  bool _saving = false;

  Future<void> _saveEvent() async {
    if (_titleCtrl.text.trim().isEmpty || _venueCtrl.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      final doc = FirestoreRefs.events.doc();
      final event = EventModel(
        eventId: doc.id,
        communityId: _selectedCommunity?.communityId ?? 'general',
        communityName: _selectedCommunity?.name ?? 'General',
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim(),
        dateTime: _selectedDate,
        venue: _venueCtrl.text.trim(),
        capacity: int.tryParse(_capCtrl.text.trim()) ?? 50,
        registeredCount: 0,
        createdBy: widget.currentUser.uid,
      );
      await doc.set(event.toMap());
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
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
            StreamBuilder(
              stream: FirestoreRefs.communities.snapshots(),
              builder: (context, snapshot) {
                final bubbles = (snapshot.data?.docs ?? [])
                    .map((d) => CommunityModel.fromMap(d.data(), d.id))
                    .toList();
                return DropdownButtonFormField<CommunityModel>(
                  value: _selectedCommunity,
                  decoration: const InputDecoration(
                    labelText: 'Community Bubble',
                    border: OutlineInputBorder(),
                  ),
                  items: bubbles
                      .map((b) => DropdownMenuItem(value: b, child: Text(b.name)))
                      .toList(),
                  onChanged: (val) => setState(() => _selectedCommunity = val),
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(labelText: 'Event Title', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _venueCtrl,
              decoration: const InputDecoration(labelText: 'Venue', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _capCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Capacity', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            ListTile(
              title: Text('Date: ${DateFormat('dd MMM yyyy, hh:mm a').format(_selectedDate)}'),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _selectedDate,
                  firstDate: DateTime.now(),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) {
                  setState(() => _selectedDate = DateTime(picked.year, picked.month, picked.day, 10, 0));
                }
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _saveEvent,
                child: Text(_saving ? 'Publishing...' : 'Publish Event'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}