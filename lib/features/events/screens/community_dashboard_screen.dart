import 'package:flutter/material.dart';

import '../models/community_model.dart';
import '../services/community_service.dart';
import 'create_community_screen.dart';
import 'community_join_requests_screen.dart';
import 'community_members_screen.dart';
import 'edit_community_screen.dart';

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

  bool _isLoading = true;
  bool _isJoining = false;
  bool _isDeleting = false;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCommunities();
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
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final communities = await CommunityService.instance.getAllCommunities();

      final Map<String, String?> statuses = {};

      for (final community in communities) {
        final isMember = _isMember(community);

        if (!community.isPublic && !isMember) {
          try {
            statuses[community.communityId] = await CommunityService.instance
                .getMyJoinRequestStatus(
                  communityId: community.communityId,
                  userId: widget.currentUserId,
                );
          } catch (_) {
            statuses[community.communityId] = null;
          }
        }
      }

      if (!mounted) return;

      setState(() {
        _communities = communities;
        _requestStatuses
          ..clear()
          ..addAll(statuses);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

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

  // OPEN COMMUNITY MEMBERS AND ROLE MANAGEMENT
  Future<void> _openCommunityMembers(CommunityModel community) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CommunityMembersScreen(
          communityId: community.communityId,
          communityName: community.name,
        ),
      ),
    );

    if (mounted) {
      await _loadCommunities();
    }
  }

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
        height: 155,
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Color(0xFFE0E7FF),
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        child: const Icon(
          Icons.groups_rounded,
          size: 55,
          color: Color(0xFF4F46E5),
        ),
      );
    }

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
      child: Image.network(
        community.coverImageUrl,
        height: 155,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 155,
            width: double.infinity,
            color: const Color(0xFFE0E7FF),
            child: const Icon(
              Icons.broken_image_outlined,
              size: 45,
              color: Color(0xFF4F46E5),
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

  // EMPTY STATE
  Widget _buildEmptyState() {
    return ListView(
      children: [
        const SizedBox(height: 110),
        Icon(Icons.groups_rounded, size: 75, color: Colors.indigo.shade200),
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
      elevation: 1,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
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
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (isCreator) ...[
                      IconButton(
                        tooltip: 'Edit Community',
                        onPressed: () => _openEditCommunity(community),
                        icon: const Icon(
                          Icons.edit_outlined,
                          color: Color(0xFF4F46E5),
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
                const SizedBox(height: 4),
                Text(
                  community.category,
                  style: TextStyle(color: Colors.grey.shade600),
                ),
                const SizedBox(height: 12),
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

                // MEMBER MANAGEMENT
                if (isMember) ...[
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _openCommunityMembers(community),
                      icon: const Icon(Icons.groups_outlined),
                      label: const Text('View Members & Manage Roles'),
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
        backgroundColor: const Color(0xFF4F46E5),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Create'),
      ),
      body: RefreshIndicator(
        onRefresh: _loadCommunities,
        child: _isLoading
            ? ListView(
                children: const [
                  SizedBox(height: 250),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _errorMessage != null
            ? _buildErrorState()
            : _communities.isEmpty
            ? _buildEmptyState()
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _communities.length,
                itemBuilder: (context, index) {
                  return _buildCommunityCard(_communities[index]);
                },
              ),
      ),
    );
  }
}
