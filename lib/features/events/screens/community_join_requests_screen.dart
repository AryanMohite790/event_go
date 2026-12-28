import 'package:flutter/material.dart';

import '../services/community_service.dart';

class CommunityJoinRequestsScreen extends StatefulWidget {
  final String communityId;
  final String communityName;

  const CommunityJoinRequestsScreen({
    super.key,
    required this.communityId,
    required this.communityName,
  });

  @override
  State<CommunityJoinRequestsScreen> createState() =>
      _CommunityJoinRequestsScreenState();
}

class _CommunityJoinRequestsScreenState
    extends State<CommunityJoinRequestsScreen> {
  List<Map<String, dynamic>> _requests = [];

  bool _isLoading = true;
  int? _processingRequestId;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      final requests = await CommunityService.instance.getJoinRequests(
        widget.communityId,
      );

      if (!mounted) return;

      setState(() {
        _requests = requests;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load requests: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _respondToRequest({
    required int requestId,
    required String status,
  }) async {
    if (_processingRequestId != null) return;

    setState(() => _processingRequestId = requestId);

    try {
      await CommunityService.instance.respondToJoinRequest(
        requestId: requestId,
        status: status,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'accepted'
                ? 'Join request approved!'
                : 'Join request rejected.',
          ),
          backgroundColor: status == 'accepted' ? Colors.green : Colors.orange,
        ),
      );

      await _loadRequests();
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to process request: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _processingRequestId = null);
      }
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';

    try {
      final date = DateTime.parse(value.toString()).toLocal();

      return '${date.day}/${date.month}/${date.year}';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Join Requests',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(widget.communityName, style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadRequests,
        child: _isLoading
            ? ListView(
                children: const [
                  SizedBox(height: 250),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _requests.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Icon(
                    Icons.inbox_outlined,
                    size: 75,
                    color: Theme.of(context).colorScheme.primaryContainer,
                  ),
                  const SizedBox(height: 18),
                  const Center(
                    child: Text(
                      'No pending requests',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Center(child: Text('New requests will appear here.')),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _requests.length,
                itemBuilder: (context, index) {
                  final request = _requests[index];

                  final requestId = int.tryParse('${request['id']}');

                  final userId =
                      request['user_id']?.toString() ?? 'Unknown user';

                  final requestDate = _formatDate(request['created_at']);

                  final isProcessing =
                      requestId != null && _processingRequestId == requestId;

                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                                child: Icon(
                                  Icons.person_outline,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Join request',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      userId,
                                      style: TextStyle(
                                        color: Colors.grey.shade600,
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (requestDate.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        'Requested: $requestDate',
                                        style: TextStyle(
                                          color: Colors.grey.shade500,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const Chip(label: Text('Pending')),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed:
                                      requestId == null ||
                                          _processingRequestId != null
                                      ? null
                                      : () => _respondToRequest(
                                          requestId: requestId,
                                          status: 'rejected',
                                        ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red,
                                  ),
                                  child: const Text('Reject'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed:
                                      requestId == null ||
                                          _processingRequestId != null
                                      ? null
                                      : () => _respondToRequest(
                                          requestId: requestId,
                                          status: 'accepted',
                                        ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(context).colorScheme.primary,
                                    foregroundColor: Colors.white,
                                  ),
                                  child: isProcessing
                                      ? const SizedBox(
                                          height: 18,
                                          width: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Text('Approve'),
                                ),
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
