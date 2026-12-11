import 'dart:io';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../profile/services/user_profile_service.dart';
import '../models/staff_invitation.dart';
import '../services/role_management_service.dart';
import 'staff_permissions_screen.dart';

class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({super.key});

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  final RoleManagementService _service = RoleManagementService.instance;

  final TextEditingController _userIdController = TextEditingController();

  final String _hostUserId = 'EVG-000001';
  final String _eventId = 'EVT-10001';

  List<StaffInvitation> _invitations = [];

  bool _isLoading = true;
  bool _isInviting = false;

  List<StaffInvitation> get _eventInvitations => _invitations;

  List<StaffInvitation> get _acceptedStaff {
    final seen = <String>{};

    return _eventInvitations.where((i) {
      return i.status == InvitationStatus.accepted && seen.add(i.invitedUserId);
    }).toList();
  }

  List<StaffInvitation> get _rejectedInvitations {
    return _eventInvitations
        .where((i) => i.status == InvitationStatus.rejected)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadInvitations(showLoader: true);
  }

  Future<void> _loadInvitations({
    bool showLoader = false,
  }) async {
    if (showLoader && mounted) {
      setState(() => _isLoading = true);
    }

    try {
      final invitations = await _service.getInvitationsByEvent(_eventId);

      if (!mounted) return;

      setState(() {
        _invitations = invitations;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  String _memberName(String userId) {
    return UserProfileService.instance.getProfile(userId)?.name ??
        'Name unavailable';
  }

  Future<void> _inviteStaff() async {
    if (_isInviting) return;

    final userId = _userIdController.text.trim().toUpperCase();

    if (!userId.startsWith('EVG-') || userId.length <= 4) {
      _showMessage('Please enter a valid EVG ID');
      return;
    }

    setState(() => _isInviting = true);

    try {
      await _service.sendInvitation(
        invitationId: 'INV-${DateTime.now().microsecondsSinceEpoch}',
        eventId: _eventId,
        hostUserId: _hostUserId,
        invitedUserId: userId,
      );

      if (!mounted) return;

      _userIdController.clear();

      await _loadInvitations();

      if (!mounted) return;

      _showMessage('Staff invitation sent successfully!');
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() => _isInviting = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _openPermissions(String userId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StaffPermissionsScreen(
          eventId: _eventId,
          staffUserId: userId,
        ),
      ),
    );

    if (mounted) {
      await _loadInvitations();
    }
  }

  Future<void> _removeStaff(String userId) async {
    final name = _memberName(userId);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove staff member?'),
        content: Text(
          'Remove $name ($userId) from this event? '
          'Their event permissions will also be revoked.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      await _service.removeStaff(
        eventId: _eventId,
        userId: userId,
      );

      if (!mounted) return;

      await _loadInvitations();

      if (!mounted) return;

      _showMessage('Staff member removed successfully');
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Widget _sectionTitle(
    String title,
    int count, {
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14, top: 26),
      child: Row(
        children: [
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: 9),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: (color ?? AppColors.primary).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                color: color ?? AppColors.primary,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _memberAvatar(String userId) {
    final profile = UserProfileService.instance.getProfile(userId);

    final imagePath = profile?.imagePath ?? '';
    final hasImage = imagePath.isNotEmpty && File(imagePath).existsSync();

    return CircleAvatar(
      radius: 24,
      backgroundColor: AppColors.primary.withValues(alpha: 0.12),
      backgroundImage: hasImage ? FileImage(File(imagePath)) : null,
      child: !hasImage
          ? Text(
              (profile?.name.isNotEmpty == true ? profile!.name[0] : '?')
                  .toUpperCase(),
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            )
          : null,
    );
  }

  Widget _staffCard(StaffInvitation invitation) {
    final userId = invitation.invitedUserId;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            _memberAvatar(userId),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _memberName(userId),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    userId,
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodySmall?.color,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Staff Member',
                    style: TextStyle(
                      color: AppColors.success,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              onSelected: (value) {
                if (value == 'permissions') {
                  _openPermissions(userId);
                } else if (value == 'remove') {
                  _removeStaff(userId);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'permissions',
                  child: Row(
                    children: [
                      Icon(Icons.tune, size: 19),
                      SizedBox(width: 10),
                      Text('Manage permissions'),
                    ],
                  ),
                ),
                PopupMenuItem(
                  value: 'remove',
                  child: Row(
                    children: [
                      Icon(
                        Icons.person_remove_outlined,
                        color: AppColors.error,
                        size: 19,
                      ),
                      SizedBox(width: 10),
                      Text('Remove staff'),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _rejectedCard(StaffInvitation invitation) {
    final userId = invitation.invitedUserId;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 15,
          vertical: 5,
        ),
        leading: _memberAvatar(userId),
        title: Text(
          _memberName(userId),
          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          userId,
          style: const TextStyle(fontSize: 12),
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 10,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: AppColors.error.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'REJECTED',
            style: TextStyle(
              color: AppColors.error,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _userIdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final staff = _acceptedStaff;
    final rejected = _rejectedInvitations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Staff Management'),
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(),
              )
            : RefreshIndicator(
                onRefresh: _loadInvitations,
                child: ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    // HEADER
                    Container(
                      padding: const EdgeInsets.all(21),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF4F46E5),
                            Color(0xFF7C3AED),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.groups_rounded,
                            color: Colors.white,
                            size: 32,
                          ),
                          const SizedBox(height: 14),
                          const Text(
                            'Build your event team',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Invite people and manage their event permissions.',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              _headerStat(
                                'Staff Members',
                                '${staff.length}',
                              ),
                              const SizedBox(width: 25),
                              _headerStat(
                                'Rejected',
                                '${rejected.length}',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // INVITE SECTION
                    _sectionTitle('Invite Staff', 1),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(17),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Enter member EVG ID',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _userIdController,
                              textCapitalization: TextCapitalization.characters,
                              enabled: !_isInviting,
                              decoration: const InputDecoration(
                                hintText: 'EVG-123456',
                                prefixIcon: Icon(Icons.badge_outlined),
                              ),
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed: _isInviting ? null : _inviteStaff,
                                icon: _isInviting
                                    ? const SizedBox(
                                        height: 18,
                                        width: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.person_add_alt_1,
                                      ),
                                label: Text(
                                  _isInviting
                                      ? 'Sending...'
                                      : 'Send Invitation',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    // STAFF MEMBERS
                    _sectionTitle('Staff Members', staff.length),
                    if (staff.isEmpty)
                      _emptyState(
                        Icons.groups_outlined,
                        'No staff members yet',
                        'Accepted staff invitations will appear here.',
                      )
                    else
                      ...staff.map(_staffCard),

                    // REJECTED INVITATIONS
                    _sectionTitle(
                      'Rejected Invitations',
                      rejected.length,
                      color: AppColors.error,
                    ),
                    if (rejected.isEmpty)
                      _emptyState(
                        Icons.inbox_outlined,
                        'No rejected invitations',
                        'Rejected invitations will appear here.',
                      )
                    else
                      ...rejected.map(_rejectedCard),

                    const SizedBox(height: 25),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _headerStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.8),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _emptyState(
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        vertical: 25,
        horizontal: 15,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Theme.of(context).dividerColor,
        ),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 35,
            color: Theme.of(context).textTheme.bodySmall?.color,
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ],
      ),
    );
  }
}
