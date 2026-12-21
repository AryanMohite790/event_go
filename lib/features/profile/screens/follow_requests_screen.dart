import 'package:flutter/material.dart';

import '../services/user_profile_service.dart';

class FollowRequestsScreen extends StatefulWidget {
  const FollowRequestsScreen({super.key});

  @override
  State<FollowRequestsScreen> createState() => _FollowRequestsScreenState();
}

class _FollowRequestsScreenState extends State<FollowRequestsScreen> {
  final UserProfileService _service = UserProfileService.instance;

  late Future<List<Map<String, dynamic>>> _requestsFuture;

  final Set<String> _processingRequests = {};

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  void _loadRequests() {
    _requestsFuture = _service.getPendingFollowRequests();
  }

  Future<void> _refresh() async {
    setState(_loadRequests);
    await _requestsFuture;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _respond(String followerEvgId, bool accept) async {
    if (_processingRequests.contains(followerEvgId)) return;

    setState(() {
      _processingRequests.add(followerEvgId);
    });

    try {
      await _service.respondToFollowRequest(
        followerEvgId: followerEvgId,
        accept: accept,
      );

      if (!mounted) return;

      setState(_loadRequests);

      _showMessage(
        accept ? 'Follow request accepted.' : 'Follow request rejected.',
      );
    } catch (e) {
      _showMessage('Could not update request: $e');
    } finally {
      if (mounted) {
        setState(() {
          _processingRequests.remove(followerEvgId);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Follow Requests'), centerTitle: true),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _requestsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 150),
                  const Icon(Icons.error_outline, size: 55, color: Colors.red),
                  const SizedBox(height: 16),
                  const Center(child: Text('Could not load follow requests.')),
                  const SizedBox(height: 12),
                  Center(
                    child: ElevatedButton(
                      onPressed: () {
                        setState(_loadRequests);
                      },
                      child: const Text('Try Again'),
                    ),
                  ),
                ],
              );
            }

            final requests = snapshot.data ?? [];

            if (requests.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 150),
                  Icon(
                    Icons.people_outline,
                    size: 75,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 18),
                  const Center(
                    child: Text(
                      'No follow requests yet',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      'New requests will appear here.',
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              );
            }

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              itemCount: requests.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final request = requests[index];

                final followerEvgId = request['follower_id']?.toString() ?? '';

                return _FollowRequestCard(
                  followerEvgId: followerEvgId,
                  service: _service,
                  processing: _processingRequests.contains(followerEvgId),
                  onAccept: () => _respond(followerEvgId, true),
                  onReject: () => _respond(followerEvgId, false),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _FollowRequestCard extends StatefulWidget {
  final String followerEvgId;
  final UserProfileService service;
  final bool processing;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const _FollowRequestCard({
    required this.followerEvgId,
    required this.service,
    required this.processing,
    required this.onAccept,
    required this.onReject,
  });

  @override
  State<_FollowRequestCard> createState() => _FollowRequestCardState();
}

class _FollowRequestCardState extends State<_FollowRequestCard> {
  late Future<UserProfileInfo?> _profileFuture;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void didUpdateWidget(covariant _FollowRequestCard oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.followerEvgId != widget.followerEvgId) {
      _loadProfile();
    }
  }

  void _loadProfile() {
    _profileFuture = widget.service.getProfileByEvgId(widget.followerEvgId);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: FutureBuilder<UserProfileInfo?>(
          future: _profileFuture,
          builder: (context, snapshot) {
            final profile = snapshot.data;
            final name = profile?.name.isNotEmpty == true
                ? profile!.name
                : 'Event.Go User';

            return Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 27,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : '?',
                        style: TextStyle(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                          fontSize: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.followerEvgId,
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Wants to follow you',
                            style: TextStyle(
                              color: theme.colorScheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (widget.processing)
                  const LinearProgressIndicator()
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: widget.onReject,
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: widget.onAccept,
                          child: const Text('Accept'),
                        ),
                      ),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
