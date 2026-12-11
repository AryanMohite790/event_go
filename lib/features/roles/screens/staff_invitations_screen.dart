import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../models/staff_invitation.dart';
import '../services/role_management_service.dart';

class StaffInvitationsScreen extends StatefulWidget {
  const StaffInvitationsScreen({super.key});

  @override
  State<StaffInvitationsScreen> createState() => _StaffInvitationsScreenState();
}

class _StaffInvitationsScreenState extends State<StaffInvitationsScreen> {
  final RoleManagementService _service = RoleManagementService.instance;

  // Temporary test account ID
  final String _currentUserId = 'EVG-123456';

  List<StaffInvitation> _invitations = [];

  bool _isLoading = true;
  String? _respondingInvitationId;

  List<StaffInvitation> get _pendingInvitations {
    return _invitations
        .where((i) => i.status == InvitationStatus.pending)
        .toList();
  }

  List<StaffInvitation> get _otherInvitations {
    return _invitations
        .where((i) => i.status != InvitationStatus.pending)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadInvitations();
  }

  Future<void> _loadInvitations() async {
    try {
      final invitations = await _service.getUserInvitations(_currentUserId);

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

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _respondToInvitation(
    StaffInvitation invitation,
    bool accepted,
  ) async {
    if (_respondingInvitationId != null) return;

    setState(() {
      _respondingInvitationId = invitation.invitationId;
    });

    try {
      await _service.respondToInvitation(
        invitationId: invitation.invitationId,
        respondingUserId: _currentUserId,
        accepted: accepted,
      );

      if (!mounted) return;

      await _loadInvitations();

      if (!mounted) return;

      _showMessage(
        accepted ? 'You are now a staff member!' : 'Invitation rejected.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) {
        setState(() {
          _respondingInvitationId = null;
        });
      }
    }
  }

  Widget _statusBadge(InvitationStatus status) {
    late Color color;
    late String label;
    late IconData icon;

    switch (status) {
      case InvitationStatus.pending:
        color = AppColors.warning;
        label = 'PENDING';
        icon = Icons.schedule_rounded;
        break;
      case InvitationStatus.accepted:
        color = AppColors.success;
        label = 'ACCEPTED';
        icon = Icons.check_circle_outline;
        break;
      case InvitationStatus.rejected:
        color = AppColors.error;
        label = 'REJECTED';
        icon = Icons.cancel_outlined;
        break;
      case InvitationStatus.cancelled:
        color = Colors.grey;
        label = 'CANCELLED';
        icon = Icons.block_outlined;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 7,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _invitationCard(StaffInvitation invitation) {
    final isPending = invitation.status == InvitationStatus.pending;

    final isAccepted = invitation.status == InvitationStatus.accepted;

    final isResponding = _respondingInvitationId == invitation.invitationId;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: const Icon(
                    Icons.event_available_rounded,
                    color: AppColors.primary,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Event Staff Invitation',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'You have been invited to join a team',
                        style: TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                _statusBadge(invitation.status),
              ],
            ),
            const SizedBox(height: 18),
            Divider(
              color: Theme.of(context).dividerColor,
              height: 1,
            ),
            const SizedBox(height: 16),
            _detailRow(
              Icons.confirmation_number_outlined,
              'Event ID',
              invitation.eventId,
            ),
            const SizedBox(height: 12),
            _detailRow(
              Icons.person_outline_rounded,
              'Host ID',
              invitation.hostUserId,
            ),
            const SizedBox(height: 12),
            _detailRow(
              Icons.calendar_today_outlined,
              'Invited on',
              '${invitation.createdAt.day.toString().padLeft(2, '0')}/'
                  '${invitation.createdAt.month.toString().padLeft(2, '0')}/'
                  '${invitation.createdAt.year}',
            ),
            if (isPending) ...[
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: isResponding || _respondingInvitationId != null
                          ? null
                          : () => _respondToInvitation(
                                invitation,
                                false,
                              ),
                      icon: const Icon(Icons.close, size: 17),
                      label: const Text('Reject'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isResponding || _respondingInvitationId != null
                          ? null
                          : () => _respondToInvitation(
                                invitation,
                                true,
                              ),
                      icon: isResponding
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.check_rounded,
                              size: 17,
                            ),
                      label: Text(
                        isResponding ? 'Please wait...' : 'Accept',
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (isAccepted
                          ? AppColors.success
                          : invitation.status == InvitationStatus.cancelled
                              ? Colors.grey
                              : AppColors.error)
                      .withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      isAccepted
                          ? Icons.verified_rounded
                          : invitation.status == InvitationStatus.cancelled
                              ? Icons.block_outlined
                              : Icons.info_outline_rounded,
                      color: isAccepted
                          ? AppColors.success
                          : invitation.status == InvitationStatus.cancelled
                              ? Colors.grey
                              : AppColors.error,
                      size: 19,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        isAccepted
                            ? 'You are a staff member for this event.'
                            : invitation.status == InvitationStatus.cancelled
                                ? 'This invitation has been cancelled.'
                                : 'You declined this invitation.',
                        style: TextStyle(
                          color: isAccepted
                              ? AppColors.success
                              : invitation.status == InvitationStatus.cancelled
                                  ? Colors.grey
                                  : AppColors.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detailRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: Theme.of(context).textTheme.bodySmall?.color,
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 75,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).textTheme.bodySmall?.color,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 30,
          vertical: 55,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 105,
              width: 105,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.09),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_unread_outlined,
                size: 48,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 22),
            const Text(
              'All caught up!',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 9),
            Text(
              'You have no staff invitations right now. '
              'New invitations will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).textTheme.bodySmall?.color,
                height: 1.5,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, int count) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13, top: 22),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 9),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 9,
              vertical: 4,
            ),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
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

  @override
  Widget build(BuildContext context) {
    final pending = _pendingInvitations;
    final history = _otherInvitations;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Staff Invitations'),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : RefreshIndicator(
              onRefresh: _loadInvitations,
              child: _invitations.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [_emptyState()],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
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
                                Icons.mark_email_unread_rounded,
                                color: Colors.white,
                                size: 30,
                              ),
                              const SizedBox(height: 13),
                              const Text(
                                'Your invitations',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Manage invitations and join event teams.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  _headerStat(
                                    'Pending',
                                    '${pending.length}',
                                  ),
                                  const SizedBox(width: 28),
                                  _headerStat(
                                    'Total',
                                    '${_invitations.length}',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // PENDING
                        _sectionHeader(
                          'Pending Invitations',
                          pending.length,
                        ),
                        if (pending.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: 15,
                            ),
                            child: Text(
                              'No pending invitations.',
                              style: TextStyle(fontSize: 13),
                            ),
                          )
                        else
                          ...pending.map(_invitationCard),

                        // HISTORY
                        if (history.isNotEmpty) ...[
                          _sectionHeader(
                            'Invitation History',
                            history.length,
                          ),
                          ...history.map(_invitationCard),
                        ],
                        const SizedBox(height: 25),
                      ],
                    ),
            ),
    );
  }
}
