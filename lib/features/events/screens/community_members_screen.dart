import 'package:flutter/material.dart';

import '../services/community_service.dart';

class CommunityMembersScreen extends StatefulWidget {
  final String communityId;
  final String communityName;

  const CommunityMembersScreen({
    super.key,
    required this.communityId,
    required this.communityName,
  });

  @override
  State<CommunityMembersScreen> createState() => _CommunityMembersScreenState();
}

class _CommunityMembersScreenState extends State<CommunityMembersScreen> {
  final _service = CommunityService.instance;
  final _evgIdController = TextEditingController();

  List<Map<String, dynamic>> _members = [];

  Map<String, dynamic>? _searchedUser;

  String? _myRole;
  String _selectedRole = 'member';

  bool _loading = true;
  bool _searching = false;
  bool _sending = false;

  String? _searchMessage;
  String? _error;

  bool get _canInvite => ['owner', 'admin', 'sub_admin'].contains(_myRole);

  List<String> get _assignableRoles {
    switch (_myRole) {
      case 'owner':
        return ['admin', 'sub_admin', 'moderator', 'member'];
      case 'admin':
        return ['sub_admin', 'moderator', 'member'];
      case 'sub_admin':
        return ['moderator', 'member'];
      default:
        return [];
    }
  }

  String _roleLabel(String? role) {
    switch (role) {
      case 'owner':
        return 'Owner';
      case 'admin':
        return 'Admin';
      case 'sub_admin':
        return 'Sub-admin';
      case 'moderator':
        return 'Moderator';
      default:
        return 'Member';
    }
  }

  String _roleDescription(String role) {
    switch (role) {
      case 'admin':
        return 'Can manage community roles, view event analytics, manage registrations and scan tickets.';
      case 'sub_admin':
        return 'Can view event analytics, manage registrations and scan tickets.';
      case 'moderator':
        return 'Can scan attendee tickets and help with event check-in.';
      default:
        return 'Can view community events and register for events.';
    }
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _evgIdController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final results = await Future.wait([
        _service.getMyCommunityRole(widget.communityId),
        _service.getCommunityMembers(widget.communityId),
      ]);

      if (!mounted) return;

      setState(() {
        _myRole = results[0] as String?;
        _members = results[1] as List<Map<String, dynamic>>;
        _loading = false;

        if (_assignableRoles.contains(_selectedRole) == false &&
            _assignableRoles.isNotEmpty) {
          _selectedRole = _assignableRoles.first;
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  bool _canManageTarget(Map<String, dynamic> member) {
    final targetRole = member['role'] as String? ?? 'member';

    if (targetRole == 'owner') return false;

    switch (_myRole) {
      case 'owner':
        return true;
      case 'admin':
        return !['owner', 'admin'].contains(targetRole);
      case 'sub_admin':
        return ['moderator', 'member'].contains(targetRole);
      default:
        return false;
    }
  }

  Future<void> _searchUser() async {
    final id = _evgIdController.text.trim();

    if (id.isEmpty) {
      setState(() {
        _searchMessage = 'Enter an Event.Go ID.';
        _searchedUser = null;
      });
      return;
    }

    setState(() {
      _searching = true;
      _searchedUser = null;
      _searchMessage = null;
    });

    try {
      final user = await _service.searchUserByEvgId(id);

      if (!mounted) return;

      if (user == null) {
        setState(() {
          _searchMessage = 'No user found with this Event.Go ID.';
        });
      } else if (_members.any(
        (member) => member['user_id'] == user['user_id'],
      )) {
        setState(() {
          _searchMessage = 'This user is already a member.';
        });
      } else {
        setState(() {
          _searchedUser = user;
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _searchMessage = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _searching = false;
        });
      }
    }
  }

  Future<void> _sendInvitation() async {
    final user = _searchedUser;

    if (user == null || !_canInvite || _sending) return;

    setState(() {
      _sending = true;
    });

    try {
      await _service.sendCommunityInvitation(
        communityId: widget.communityId,
        invitedUserId: user['user_id'] as String,
        assignedRole: _selectedRole,
      );

      if (!mounted) return;

      setState(() {
        _searchedUser = null;
        _searchMessage = null;
        _evgIdController.clear();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Community invitation sent successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to send invitation: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _sending = false;
        });
      }
    }
  }

  Future<void> _changeRole(Map<String, dynamic> member, String newRole) async {
    final userId = member['user_id'] as String;

    try {
      final success = await _service.assignCommunityMemberRole(
        communityId: widget.communityId,
        targetUserId: userId,
        newRole: newRole,
      );

      if (!mounted) return;

      if (success) {
        await _loadData();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Member role updated successfully.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to update role: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _removeMember(Map<String, dynamic> member) async {
    final profile = member['profile'] as Map<String, dynamic>?;

    final name = profile?['name'] as String? ?? 'this member';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove member?'),
        content: Text(
          'Are you sure you want to remove $name '
          'from this community?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final success = await _service.removeCommunityMember(
        communityId: widget.communityId,
        targetUserId: member['user_id'] as String,
      );

      if (!mounted) return;

      if (success) {
        await _loadData();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Member removed successfully.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to remove member: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildAvatar(Map<String, dynamic>? profile) {
    final name = profile?['name'] as String? ?? 'User';
    final imagePath = profile?['image_path'] as String? ?? '';

    return CircleAvatar(
      radius: 23,
      backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      backgroundImage: imagePath.startsWith('http')
          ? NetworkImage(imagePath)
          : null,
      child: imagePath.startsWith('http')
          ? null
          : Text(
              name.isNotEmpty ? name[0].toUpperCase() : '?',
              style: const TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            ),
    );
  }

  Widget _buildInviteSection() {
    if (!_canInvite) return const SizedBox.shrink();

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Invite Members',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Search using the person’s Event.Go ID.',
              style: TextStyle(color: Colors.grey.shade600),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _evgIdController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                hintText: 'EVG-XXXXXXXX-XXXX-XXXX-XXXX-XXXXXXXXXXXX',
                labelText: 'Event.Go ID',
                prefixIcon: const Icon(Icons.person_search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _searching ? null : _searchUser,
                icon: _searching
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.search),
                label: Text(_searching ? 'Searching...' : 'Search User'),
              ),
            ),
            if (_searchMessage != null) ...[
              const SizedBox(height: 10),
              Text(_searchMessage!, style: const TextStyle(color: Colors.red)),
            ],
            if (_searchedUser != null) ...[
              const Divider(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: _buildAvatar(_searchedUser),
                title: Text(_searchedUser!['name'] as String? ?? 'User'),
                subtitle: Text(_searchedUser!['user_id'] as String),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _selectedRole,
                decoration: const InputDecoration(
                  labelText: 'Assign role',
                  border: OutlineInputBorder(),
                ),
                items: _assignableRoles.map((role) {
                  return DropdownMenuItem(
                    value: role,
                    child: Text(_roleLabel(role)),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _selectedRole = value;
                    });
                  }
                },
              ),
              const SizedBox(height: 8),
              Text(
                _roleDescription(_selectedRole),
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _sending ? null : _sendInvitation,
                  icon: const Icon(Icons.send),
                  label: Text(_sending ? 'Sending...' : 'Send Invitation'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMemberCard(Map<String, dynamic> member) {
    final profile = member['profile'] as Map<String, dynamic>?;

    final name = profile?['name'] as String? ?? 'Event.Go User';
    final username = profile?['username'] as String? ?? '';
    final role = member['role'] as String? ?? 'member';

    final canManage = _canInvite && _canManageTarget(member);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: ListTile(
        leading: _buildAvatar(profile),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          username.isEmpty
              ? _roleLabel(role)
              : '@$username • ${_roleLabel(role)}',
        ),
        trailing: canManage
            ? PopupMenuButton<String>(
                tooltip: 'Manage member',
                icon: const Icon(Icons.more_vert),
                onSelected: (value) {
                  if (value == 'remove') {
                    _removeMember(member);
                  } else {
                    _changeRole(member, value);
                  }
                },
                itemBuilder: (context) {
                  final items = <PopupMenuEntry<String>>[];

                  for (final availableRole in _assignableRoles) {
                    if (availableRole == role) continue;

                    items.add(
                      PopupMenuItem(
                        value: availableRole,
                        child: Text('Make ${_roleLabel(availableRole)}'),
                      ),
                    );
                  }

                  items.add(const PopupMenuDivider());

                  items.add(
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text(
                        'Remove member',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  );

                  return items;
                },
              )
            : Chip(
                label: Text(_roleLabel(role)),
                visualDensity: VisualDensity.compact,
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.communityName)),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 45,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 12),
                    Text(_error!),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _loadData,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  _buildInviteSection(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Community Members',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Text(
                          '${_members.length} members',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  ),
                  if (_members.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(30),
                      child: Center(child: Text('No members found.')),
                    )
                  else
                    ..._members.map(_buildMemberCard),
                ],
              ),
            ),
    );
  }
}
