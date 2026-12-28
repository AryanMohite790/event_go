import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/row_mapper.dart';
import '../../../core/services/supabase_service.dart';
import '../models/event_role.dart';
import '../models/staff_invitation.dart';
import '../models/staff_permissions.dart';

/// Staff invitations, roles and permissions.
///
/// All writes are database functions that check the caller is allowed to do
/// them (only the event host can invite, remove or set permissions; only the
/// invited user can answer an invitation). Errors surface as an [Exception]
/// whose message is readable, e.g. "You cannot invite yourself.".
class RoleManagementService {
  RoleManagementService._internal();
  static final instance = RoleManagementService._internal();

  SupabaseClient get _db => SupabaseService.client;

  /// The host is the signed-in user; [hostUserId] is kept for compatibility.
  Future<void> sendInvitation(
      {required String invitationId,
      required String eventId,
      required String hostUserId,
      required String invitedUserId}) async {
    if (hostUserId == invitedUserId) {
      throw Exception('You cannot invite yourself.');
    }
    await SupabaseService.guard<dynamic>(
        () => _db.rpc('send_staff_invitation', params: {
              'p_invitation_id': invitationId,
              'p_event_id': eventId,
              'p_invited_user_id': invitedUserId,
            }));
  }

  Future<List<StaffInvitation>> getInvitationsByEvent(String eventId) =>
      _invitations(
          _db.from('staff_invitations').select().eq('event_id', eventId));

  Future<List<StaffInvitation>> getUserInvitations(String userId) =>
      _invitations(
          _db.from('staff_invitations').select().eq('invited_user_id', userId));

  Future<List<StaffInvitation>> getPendingInvitations(String userId) async =>
      (await getUserInvitations(userId))
          .where((i) => i.status == InvitationStatus.pending)
          .toList();

  /// Accepting also makes the user staff for the event.
  Future<void> respondToInvitation(
      {required String invitationId,
      required String respondingUserId,
      required bool accepted}) async {
    await SupabaseService.guard<dynamic>(
        () => _db.rpc('respond_to_invitation', params: {
              'p_invitation_id': invitationId,
              'p_accepted': accepted,
            }));
  }

  Future<void> assignPermissions(
      {required String eventId,
      required String userId,
      required StaffPermissions permissions}) async {
    await SupabaseService.guard<dynamic>(
        () => _db.rpc('assign_staff_permissions', params: {
              'p_event_id': eventId,
              'p_user_id': userId,
              'p_permissions': permissions.toMap(),
            }));
  }

  Future<StaffPermissions?> getPermissions(
      {required String eventId, required String userId}) async {
    final row = await SupabaseService.guard(() => _db
        .from('staff_permissions')
        .select()
        .eq('event_id', eventId)
        .eq('user_id', userId)
        .maybeSingle());
    return row == null ? null : StaffPermissions.fromMap(RowMapper.fromRow(row));
  }

  /// Server-authoritative access checks. These include both event staff
  /// permissions and the mapped role of the event's parent community.
  Future<bool> canScanTickets({required String eventId}) async {
    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc('can_scan_tickets', params: {'p_event_id': eventId}),
    );
    return result == true;
  }

  Future<bool> canViewAnalytics({required String eventId}) async {
    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc(
        'can_view_event_analytics',
        params: {'p_event_id': eventId},
      ),
    );
    return result == true;
  }

  Future<void> removeStaff(
      {required String eventId, required String userId}) async {
    await SupabaseService.guard<dynamic>(() => _db.rpc('remove_staff',
        params: {'p_event_id': eventId, 'p_user_id': userId}));
  }

  Future<bool> hasRole(
      {required String eventId,
      required String userId,
      required EventRole role}) async {
    final row = await SupabaseService.guard(() => _db
        .from('event_user_roles')
        .select('role')
        .eq('event_id', eventId)
        .eq('user_id', userId)
        .maybeSingle());
    return row != null && row['role'] == role.name;
  }

  Future<List<StaffInvitation>> _invitations(
      Future<List<Map<String, dynamic>>> query) async {
    final rows = await SupabaseService.guard(() => query);
    final invitations = rows
        .map((row) => StaffInvitation.fromMap(RowMapper.fromRow(row)))
        .toList();
    invitations.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return invitations;
  }
}
