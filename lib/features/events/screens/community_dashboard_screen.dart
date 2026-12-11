import 'package:material_ui/material_ui.dart';

import '../models/community_model.dart';
import '../services/community_service.dart';
import 'create_community_screen.dart';

class CommunityDashboardScreen extends StatefulWidget {
  final String currentUserId;

  const CommunityDashboardScreen({
    super.key,
    required this.currentUserId,
  });

  @override
  State<CommunityDashboardScreen> createState() =>
      _CommunityDashboardScreenState();
}

class _CommunityDashboardScreenState extends State<CommunityDashboardScreen> {
  List<CommunityModel> _communities = [];

  bool _isLoading = true;
  bool _isJoining = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCommunities();
  }

  Future<void> _loadCommunities() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final communities = await CommunityService.instance.getAllCommunities();

      if (!mounted) return;

      setState(() {
        _communities = communities;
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

  Future<void> _openCreateCommunity() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateCommunityScreen(
          currentUserId: widget.currentUserId,
        ),
      ),
    );

    if (mounted) {
      await _loadCommunities();
    }
  }

  Future<void> _joinCommunity(CommunityModel community) async {
    if (_isJoining) return;

    setState(() {
      _isJoining = true;
    });

    try {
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
                : 'You are already a member of this community.',
          ),
          backgroundColor: joined ? Colors.green : Colors.orange,
        ),
      );

      await _loadCommunities();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to join community. Please try again.'),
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
                ? ListView(
                    children: [
                      const SizedBox(height: 150),
                      const Icon(
                        Icons.error_outline,
                        size: 55,
                        color: Colors.red,
                      ),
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
                  )
                : _communities.isEmpty
                    ? ListView(
                        children: [
                          const SizedBox(height: 110),
                          Icon(
                            Icons.groups_rounded,
                            size: 75,
                            color: Colors.indigo.shade200,
                          ),
                          const SizedBox(height: 18),
                          const Center(
                            child: Text(
                              'No communities yet',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Center(
                            child: Text(
                              'Create a community and bring people together.',
                              textAlign: TextAlign.center,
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
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _communities.length,
                        itemBuilder: (context, index) {
                          final community = _communities[index];

                          final isMember = community.memberIds
                              .contains(widget.currentUserId);

                          return Card(
                            margin: const EdgeInsets.only(bottom: 14),
                            elevation: 1,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        height: 48,
                                        width: 48,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE0E7FF),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                        child: const Icon(
                                          Icons.groups_rounded,
                                          color: Color(0xFF4F46E5),
                                          size: 27,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              community.name,
                                              style: const TextStyle(
                                                fontSize: 17,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              community.category,
                                              style: TextStyle(
                                                color: Colors.grey.shade600,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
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
                                        '${community.memberIds.length} members',
                                        style: TextStyle(
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (isMember)
                                        const Chip(
                                          label: Text('Joined'),
                                          avatar: Icon(
                                            Icons.check_circle,
                                            size: 17,
                                            color: Colors.green,
                                          ),
                                        )
                                      else
                                        FilledButton(
                                          onPressed: _isJoining
                                              ? null
                                              : () => _joinCommunity(community),
                                          child: const Text('Join'),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
