import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/community_model.dart';
import '../services/community_service.dart';
import 'create_community_screen.dart';
import 'community_join_requests_screen.dart';
import 'edit_community_screen.dart';
import 'community_home_screen.dart';

class CommunityDashboardScreen extends StatefulWidget {
  final String currentUserId;

  const CommunityDashboardScreen({super.key, required this.currentUserId});

  @override
  State<CommunityDashboardScreen> createState() =>
      _CommunityDashboardScreenState();
}

class _CommunityDashboardScreenState extends State<CommunityDashboardScreen> {
  List<CommunityModel> _communities = [];

  final Map<String, String?> _requestStatuses = {};
  final TextEditingController _searchController = TextEditingController();
  RealtimeChannel? _communityChannel;
  Timer? _refreshDebounce;
  int _loadGeneration = 0;
  String _selectedFilter = 'All';

  bool _isLoading = true;
  bool _isJoining = false;
  bool _isDeleting = false;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCommunities();
    _subscribeToCommunityChanges();
  }

  @override
  void dispose() {
    _refreshDebounce?.cancel();
    _searchController.dispose();
    final channel = _communityChannel;
    if (channel != null) {
      unawaited(
        Supabase.instance.client.removeChannel(channel).then<void>((_) {}),
      );
    }
    super.dispose();
  }

  void _subscribeToCommunityChanges() {
    final client = Supabase.instance.client;
    _communityChannel = client
        .channel('community-dashboard-${widget.currentUserId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'communities',
          callback: (_) => _queueCommunityRefresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'community_members',
          callback: (_) => _queueCommunityRefresh(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'community_member_roles',
          callback: (_) => _queueCommunityRefresh(),
        )
        .subscribe();
  }

  void _queueCommunityRefresh() {
    _refreshDebounce?.cancel();
    _refreshDebounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) _loadCommunities();
    });
  }

  List<CommunityModel> get _visibleCommunities {
    final query = _searchController.text.trim().toLowerCase();
    return _communities.where((community) {
      final isMember = _isMember(community);
      final matchesFilter = switch (_selectedFilter) {
        'Joined' => isMember,
        'Created' => community.creatorUserId == widget.currentUserId,
        'Discover' => !isMember,
        _ => true,
      };
      final matchesSearch = query.isEmpty ||
          community.name.toLowerCase().contains(query) ||
          community.category.toLowerCase().contains(query) ||
          community.description.toLowerCase().contains(query);
      return matchesFilter && matchesSearch;
    }).toList();
  }

  bool _isMember(CommunityModel community) {
    return community.creatorUserId == widget.currentUserId ||
        community.memberIds.contains(widget.currentUserId);
  }

  int _memberCount(CommunityModel community) {
    final members = community.memberIds.toSet();
    members.add(community.creatorUserId);
    return members.length;
  }

  // LOAD COMMUNITIES
  Future<void> _loadCommunities() async {
    final generation = ++_loadGeneration;
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final communities = await CommunityService.instance.getAllCommunities();
      final privateCommunityIds = communities
          .where((community) => !community.isPublic && !_isMember(community))
          .map((community) => community.communityId)
          .toList();
      final statuses = await CommunityService.instance.getMyJoinRequestStatuses(
        communityIds: privateCommunityIds,
        userId: widget.currentUserId,
      );

      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _communities = communities;
        _requestStatuses
          ..clear()
          ..addAll(statuses);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || generation != _loadGeneration) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load communities. Please try again.';
      });
    }
  }

  // CREATE COMMUNITY
  Future<void> _openCreateCommunity() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            CreateCommunityScreen(currentUserId: widget.currentUserId),
      ),
    );

    if (mounted) {
      await _loadCommunities();
    }
  }

  // EDIT COMMUNITY
  Future<void> _openEditCommunity(CommunityModel community) async {
    final updatedCommunity = await Navigator.push<CommunityModel>(
      context,
      MaterialPageRoute(
        builder: (_) => EditCommunityScreen(
          community: community,
          currentUserId: widget.currentUserId,
        ),
      ),
    );

    if (!mounted) return;

    if (updatedCommunity != null) {
      await _loadCommunities();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Community updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // DELETE COMMUNITY
  Future<void> _deleteCommunity(CommunityModel community) async {
    // Only the creator can delete their community.
    if (community.creatorUserId != widget.currentUserId) {
      return;
    }

    if (_isDeleting) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete Community?'),
          content: Text(
            'Are you sure you want to permanently delete '
            '"${community.name}"?\n\n'
            'This action cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      final deleted = await CommunityService.instance.deleteCommunity(
        communityId: community.communityId,
        creatorUserId: widget.currentUserId,
      );

      if (!mounted) return;

      if (!deleted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to delete community. Please try again.'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }

      await _loadCommunities();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Community deleted successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to delete community: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  // OPEN JOIN REQUESTS
  Future<void> _openJoinRequests(CommunityModel community) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityJoinRequestsScreen(
          communityId: community.communityId,
          communityName: community.name,
        ),
      ),
    );

    if (mounted) {
      await _loadCommunities();
    }
  }

  Future<void> _openCommunity(CommunityModel community) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityHomeScreen(
          community: community,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
    if (mounted) await _loadCommunities();
  }

  // OPEN COMMUNITY MEMBERS AND ROLE MANAGEMENT
  // JOIN OR REQUEST TO JOIN
  Future<void> _handleCommunityAction(CommunityModel community) async {
    if (_isJoining || _isMember(community)) return;

    setState(() {
      _isJoining = true;
    });

    try {
      if (community.isPublic) {
        final joined = await CommunityService.instance.joinCommunity(
          communityId: community.communityId,
          userId: widget.currentUserId,
        );

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              joined
                  ? 'You joined the community!'
                  : 'You are already a member or could not join.',
            ),
            backgroundColor: joined ? Colors.green : Colors.orange,
          ),
        );
      } else {
        final requested = await CommunityService.instance
            .requestToJoinCommunity(
              communityId: community.communityId,
              userId: widget.currentUserId,
            );

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              requested
                  ? 'Join request sent successfully!'
                  : 'Your join request could not be sent.',
            ),
            backgroundColor: requested ? Colors.green : Colors.orange,
          ),
        );
      }

      await _loadCommunities();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to complete action: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isJoining = false;
        });
      }
    }
  }

  // COMMUNITY COVER IMAGE
  Widget _buildCoverImage(CommunityModel community) {
    if (community.coverImageUrl.isEmpty) {
      return Container(
        height: 165,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primaryContainer,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Icon(
          Icons.groups_rounded,
          size: 55,
          color: Theme.of(context).colorScheme.primary,
        ),
      );
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: Image.network(
        community.coverImageUrl,
        height: 165,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 165,
            width: double.infinity,
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(
              Icons.broken_image_outlined,
              size: 45,
              color: Theme.of(context).colorScheme.primary,
            ),
          );
        },
      ),
    );
  }

  // JOIN BUTTON
  Widget _buildActionButton(CommunityModel community) {
    if (_isMember(community)) {
      return const Chip(
        label: Text('Joined'),
        avatar: Icon(Icons.check_circle, size: 17, color: Colors.green),
      );
    }

    if (community.isPublic) {
      return FilledButton(
        onPressed: _isJoining ? null : () => _handleCommunityAction(community),
        child: const Text('Join'),
      );
    }

    final status = _requestStatuses[community.communityId];

    if (status == 'pending') {
      return const Chip(
        label: Text('Request Pending'),
        avatar: Icon(Icons.hourglass_top, size: 17, color: Colors.orange),
      );
    }

    if (status == 'rejected') {
      return OutlinedButton(
        onPressed: _isJoining ? null : () => _handleCommunityAction(community),
        child: const Text('Request Again'),
      );
    }

    return FilledButton(
      onPressed: _isJoining ? null : () => _handleCommunityAction(community),
      child: const Text('Request to Join'),
    );
  }

  Widget _buildCommunityFilters() {
    const filters = ['All', 'Joined', 'Created', 'Discover'];
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: filters.map((filter) {
        return ChoiceChip(
          label: Text(filter),
          selected: _selectedFilter == filter,
          onSelected: (_) => setState(() => _selectedFilter = filter),
          selectedColor: Theme.of(context).colorScheme.primaryContainer,
          labelStyle: TextStyle(
            color: _selectedFilter == filter
                ? Theme.of(context).colorScheme.onPrimaryContainer
                : Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        );
      }).toList(),
    );
  }

  Widget _buildNoResults() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Icon(Icons.search_off_rounded, size: 48,
              color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(height: 12),
          const Text('No communities match your search',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          TextButton(
            onPressed: () {
              _searchController.clear();
              setState(() => _selectedFilter = 'All');
            },
            child: const Text('Clear filters'),
          ),
        ],
      ),
    );
  }

  // EMPTY STATE
  Widget _buildEmptyState() {
    return ListView(
      children: [
        const SizedBox(height: 110),
        Icon(Icons.groups_rounded, size: 75, color: Theme.of(context).colorScheme.primaryContainer),
        const SizedBox(height: 18),
        const Center(
          child: Text(
            'No communities yet',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
        const SizedBox(height: 8),
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Create a community and bring people together.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 25),
        Center(
          child: ElevatedButton.icon(
            onPressed: _openCreateCommunity,
            icon: const Icon(Icons.add),
            label: const Text('Create Community'),
          ),
        ),
      ],
    );
  }

  // ERROR STATE
  Widget _buildErrorState() {
    return ListView(
      children: [
        const SizedBox(height: 150),
        const Icon(Icons.error_outline, size: 55, color: Colors.red),
        const SizedBox(height: 12),
        Center(child: Text(_errorMessage!)),
        const SizedBox(height: 15),
        Center(
          child: ElevatedButton(
            onPressed: _loadCommunities,
            child: const Text('Retry'),
          ),
        ),
      ],
    );
  }

  // COMMUNITY CARD
  Widget _buildCommunityCard(CommunityModel community) {
    final isCreator = community.creatorUserId == widget.currentUserId;

    final isMember = _isMember(community);

    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCoverImage(community),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        community.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (isCreator) ...[
                      IconButton(
                        tooltip: 'Edit Community',
                        onPressed: () => _openEditCommunity(community),
                        icon: Icon(
                          Icons.edit_outlined,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Delete Community',
                        onPressed: _isDeleting
                            ? null
                            : () => _deleteCommunity(community),
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        community.category,
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(30),
                      ),
                      child: Text(
                        community.isPublic ? 'Open to everyone' : 'Approval required',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      community.isPublic ? Icons.public : Icons.lock_outline,
                      size: 16,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      community.isPublic ? 'Public' : 'Private',
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  community.description.isEmpty
                      ? 'No description added.'
                      : community.description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 19,
                      color: Colors.grey.shade600,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${_memberCount(community)} members',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                    const Spacer(),
                    _buildActionButton(community),
                  ],
                ),

                if (isMember) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _openCommunity(community),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: const Text('Open Community'),
                    ),
                  ),
                ],

                // PRIVATE COMMUNITY JOIN REQUESTS
                if (isCreator && !community.isPublic) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _openJoinRequests(community),
                      icon: const Icon(Icons.person_add_alt_1),
                      label: const Text('Manage Join Requests'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Communities',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreateCommunity,
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Create'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadCommunities,
        child: _isLoading && _communities.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 250),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _errorMessage != null && _communities.isEmpty
            ? _buildErrorState()
            : _communities.isEmpty
            ? _buildEmptyState()
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
                children: [
                  Text(
                    'Find your people',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Discover communities, stay updated and manage the ones you belong to.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Search by name, category or topic',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                      filled: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  _buildCommunityFilters(),
                  const SizedBox(height: 18),
                  if (_isLoading) const LinearProgressIndicator(),
                  Row(
                    children: [
                      Text(
                        _selectedFilter == 'All'
                            ? 'Communities'
                            : '$_selectedFilter communities',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        '${_visibleCommunities.length} found',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_visibleCommunities.isEmpty)
                    _buildNoResults()
                  else
                    ..._visibleCommunities.map(_buildCommunityCard),
                ],
              ),
      ),
    );
  }
}
