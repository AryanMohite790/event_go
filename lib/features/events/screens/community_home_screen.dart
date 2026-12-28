import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/community_model.dart';
import '../models/event_model.dart';
import '../services/community_service.dart';
import '../services/event_service.dart';
import 'community_join_requests_screen.dart';
import 'community_members_screen.dart';
import 'event_details_screen.dart';

class CommunityHomeScreen extends StatefulWidget {
  final CommunityModel community;
  final String currentUserId;

  const CommunityHomeScreen({
    super.key,
    required this.community,
    required this.currentUserId,
  });

  @override
  State<CommunityHomeScreen> createState() => _CommunityHomeScreenState();
}

class _CommunityHomeScreenState extends State<CommunityHomeScreen> {
  List<EventModel> _events = [];
  List<Map<String, dynamic>> _members = [];
  String? _myRole;
  bool _isLoading = true;
  String? _errorMessage;
  RealtimeChannel? _channel;
  Timer? _refreshDebounce;
  int _loadGeneration = 0;

  bool get _isMember =>
      widget.community.creatorUserId == widget.currentUserId ||
      widget.community.memberIds.contains(widget.currentUserId);
  bool get _isCreator =>
      widget.community.creatorUserId == widget.currentUserId;
  bool get _canManageMembers =>
      ['owner', 'admin', 'sub_admin'].contains(_myRole) || _isCreator;

  @override
  void initState() {
    super.initState();
    _loadCommunityData();
    _subscribeToChanges();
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

  void _subscribeToChanges() {
    _channel = Supabase.instance.client
        .channel('community-home-${widget.community.communityId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'events',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'community_id',
            value: widget.community.communityId,
          ),
          callback: (_) => _queueRefresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'community_members',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'community_id',
            value: widget.community.communityId,
          ),
          callback: (_) => _queueRefresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'community_member_roles',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'community_id',
            value: widget.community.communityId,
          ),
          callback: (_) => _queueRefresh(),
        )
        .subscribe();
  }

  void _queueRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _loadCommunityData();
    });
  }

  Future<void> _loadCommunityData() async {
    final generation = ++_loadGeneration;
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (!_isMember && !widget.community.isPublic) {
        if (!mounted || generation != _loadGeneration) return;
        setState(() => _isLoading = false);
        return;
      }

      final results = await Future.wait<dynamic>([
        EventService.instance.getEventsByCommunity(widget.community.communityId),
        CommunityService.instance.getCommunityMembers(widget.community.communityId),
        CommunityService.instance.getMyCommunityRole(widget.community.communityId),
      ]);
      final events = (results[0] as List<EventModel>)
        ..sort((a, b) => a.startDate.compareTo(b.startDate));

      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _events = events;
        _members = results[1] as List<Map<String, dynamic>>;
        _myRole = results[2] as String?;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'We could not load this community. Please try again.';
      });
    }
  }

  Future<void> _openMembers() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityMembersScreen(
          communityId: widget.community.communityId,
          communityName: widget.community.name,
        ),
      ),
    );
    if (mounted) _loadCommunityData();
  }

  Future<void> _openJoinRequests() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityJoinRequestsScreen(
          communityId: widget.community.communityId,
          communityName: widget.community.name,
        ),
      ),
    );
    if (mounted) _loadCommunityData();
  }

  Future<void> _openEvent(EventModel event) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EventDetailsScreen(
          eventId: event.eventId,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'owner': return 'Owner';
      case 'admin': return 'Admin';
      case 'sub_admin': return 'Sub-admin';
      case 'moderator': return 'Moderator';
      default: return 'Member';
    }
  }

  Widget _buildCover() {
    final url = widget.community.coverImageUrl.trim();
    if (url.isNotEmpty) {
      return Image.network(
        url,
        width: double.infinity,
        height: 190,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _coverFallback(),
      );
    }
    return _coverFallback();
  }

  Widget _coverFallback() {
    return Container(
      height: 190,
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.tertiary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Icon(Icons.groups_rounded, size: 64, color: Colors.white),
    );
  }

  Widget _sectionTitle(String title, String trailing) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          ),
          Text(trailing, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _buildEventCard(EventModel event) {
    final date = event.startDate.toLocal();
    final dateLabel = '${date.day}/${date.month}/${date.year}';
    final isPublished = event.status == EventStatus.published;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 52,
          height: 56,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text('${date.day}', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onPrimaryContainer)),
              Text(_month(date.month), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onPrimaryContainer)),
            ],
          ),
        ),
        title: Text(event.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${event.venue.isEmpty ? 'Venue to be announced' : event.venue} · $dateLabel',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(isPublished ? Icons.arrow_forward_ios_rounded : Icons.lock_outline, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
        onTap: isPublished ? () => _openEvent(event) : null,
      ),
    );
  }

  String _month(int month) {
    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    return months[month - 1];
  }

  Widget _buildMemberPreview(Map<String, dynamic> member) {
    final profile = member['profile'] as Map<String, dynamic>? ?? {};
    final name = profile['name'] as String? ?? 'Event.Go member';
    final imagePath = profile['image_path'] as String? ?? '';
    final role = member['role'] as String? ?? 'member';
    final hasImage = imagePath.startsWith('http');
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundImage: hasImage ? NetworkImage(imagePath) : null,
        child: hasImage ? null : Text(name.isEmpty ? '?' : name[0].toUpperCase()),
      ),
      title: Text(name),
      subtitle: Text(_roleLabel(role)),
    );
  }

  Widget _buildPrivateNotice() {
    return const Padding(
      padding: EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(Icons.lock_outline_rounded, size: 56),
          SizedBox(height: 12),
          Text('This is a private community', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text('Request to join to see community events, members and updates.', textAlign: TextAlign.center),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final community = widget.community;
    return Scaffold(
      appBar: AppBar(
        title: Text(community.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(onPressed: _loadCommunityData, icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh community'),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadCommunityData,
        child: _isLoading
            ? const ListView(children: [SizedBox(height: 260), Center(child: CircularProgressIndicator())])
            : _errorMessage != null
            ? ListView(children: [
                const SizedBox(height: 140),
                Center(child: Text(_errorMessage!)),
                Center(child: TextButton(onPressed: _loadCommunityData, child: const Text('Try again'))),
              ])
            : ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  _buildCover(),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(community.name, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
                            if (_isMember) Chip(
                              label: Text(_roleLabel(_myRole ?? (_isCreator ? 'owner' : 'member'))),
                              avatar: const Icon(Icons.verified_user_outlined, size: 16),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${community.category} · ${community.isPublic ? 'Public community' : 'Private community'}', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                        const SizedBox(height: 12),
                        Text(community.description.isEmpty ? 'This community has not added a description yet.' : community.description, style: const TextStyle(height: 1.5)),
                        const SizedBox(height: 16),
                        Row(children: [
                          const Icon(Icons.people_alt_outlined, size: 18),
                          const SizedBox(width: 7),
                          Text('${_isMember ? _members.length : community.memberIds.length} members'),
                          const SizedBox(width: 18),
                          Icon(community.isPublic ? Icons.public : Icons.lock_outline, size: 17),
                          const SizedBox(width: 6),
                          Text(community.isPublic ? 'Open to join' : 'Invite / approval'),
                        ]),
                        if (!_isMember && !community.isPublic) ...[
                          const SizedBox(height: 24),
                          _buildPrivateNotice(),
                        ] else ...[
                          if (_isMember) ...[
                            const SizedBox(height: 18),
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              children: [
                                OutlinedButton.icon(onPressed: _openMembers, icon: const Icon(Icons.groups_outlined), label: Text(_canManageMembers ? 'Members & roles' : 'View all members')),
                                if (_isCreator && !community.isPublic)
                                  OutlinedButton.icon(onPressed: _openJoinRequests, icon: const Icon(Icons.person_add_alt_1), label: const Text('Join requests')),
                              ],
                            ),
                          ],
                          _sectionTitle('Community events', '${_events.length}'),
                          if (_events.where((e) => e.status == EventStatus.published).isEmpty)
                            const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('No published events yet. Check back soon for updates.', textAlign: TextAlign.center)))
                          else
                            ..._events.where((e) => e.status == EventStatus.published).map(_buildEventCard),
                          _sectionTitle('Community members', '${_members.length}'),
                          if (_members.isEmpty)
                            const Text('No members to show yet.')
                          else
                            ..._members.take(6).map(_buildMemberPreview),
                          if (_members.length > 6)
                            TextButton.icon(onPressed: _openMembers, icon: const Icon(Icons.arrow_forward_rounded), label: const Text('View all members')),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
