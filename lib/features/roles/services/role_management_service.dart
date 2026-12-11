import '../../../core/services/local_storage_service.dart';
import '../../notifications/models/notification_model.dart';
import '../../notifications/services/notification_service.dart';
import '../models/event_role.dart';
import '../models/event_user_role.dart';
import '../models/staff_invitation.dart';
import '../models/staff_permissions.dart';

class RoleManagementService {
  RoleManagementService._internal();
  static final instance = RoleManagementService._internal();
  final _storage = LocalStorageService.instance;
  static const _invitations = 'staff_invitations',
      _roles = 'event_user_roles',
      _permissions = 'staff_permissions';
  List<Map<String, dynamic>> _read(String key) => _storage.getData(key);

  Future<void> sendInvitation(
      {required String invitationId,
      required String eventId,
      required String hostUserId,
      required String invitedUserId}) async {
    if (hostUserId == invitedUserId) {
      throw Exception('You cannot invite yourself.');
    }
    await _storage.updateData(_invitations, (items) {
      if (items.any((m) =>
          m['eventId'] == eventId &&
          m['invitedUserId'] == invitedUserId &&
          m['status'] == InvitationStatus.pending.name)) {
        throw Exception('Invitation already exists.');
      }
      if (items.any((m) => m['invitationId'] == invitationId)) {
        throw Exception('Invitation ID already exists.');
      }
      items.add(StaffInvitation(
              invitationId: invitationId,
              eventId: eventId,
              hostUserId: hostUserId,
              invitedUserId: invitedUserId,
              status: InvitationStatus.pending,
              createdAt: DateTime.now())
          .toMap());
    });
    await NotificationService.instance.addNotification(
        userId: invitedUserId,
        actorUserId: hostUserId,
        eventId: eventId,
        title: 'New Staff Invitation',
        message: 'You have received a staff invitation for event $eventId.',
        type: AppNotificationType.staffInvitation);
  }

  Future<List<StaffInvitation>> getInvitationsByEvent(String eventId) async =>
      _sorted(_read(_invitations)
          .map(StaffInvitation.fromMap)
          .where((i) => i.eventId == eventId)
          .toList());
  Future<List<StaffInvitation>> getUserInvitations(String userId) async =>
      _sorted(_read(_invitations)
          .map(StaffInvitation.fromMap)
          .where((i) => i.invitedUserId == userId)
          .toList());
  Future<List<StaffInvitation>> getPendingInvitations(String userId) async =>
      (await getUserInvitations(userId))
          .where((i) => i.status == InvitationStatus.pending)
          .toList();
  Future<void> respondToInvitation(
      {required String invitationId,
      required String respondingUserId,
      required bool accepted}) async {
    StaffInvitation? response;
    await _storage.updateData(_invitations, (items) {
      final i = items.indexWhere((m) => m['invitationId'] == invitationId);
      if (i < 0) throw Exception('Invitation not found.');
      final invitation = StaffInvitation.fromMap(items[i]);
      if (invitation.invitedUserId != respondingUserId) {
        throw Exception('You cannot respond to this invitation.');
      }
      if (invitation.status != InvitationStatus.pending) {
        throw Exception('Invitation is no longer pending.');
      }
      response = invitation;
      items[i] = StaffInvitation(
              invitationId: invitation.invitationId,
              eventId: invitation.eventId,
              hostUserId: invitation.hostUserId,
              invitedUserId: invitation.invitedUserId,
              status: accepted
                  ? InvitationStatus.accepted
                  : InvitationStatus.rejected,
              createdAt: invitation.createdAt)
          .toMap();
    });
    if (accepted &&
        !await hasRole(
            eventId: response!.eventId,
            userId: respondingUserId,
            role: EventRole.staff)) {
      await _storage.updateData(
          _roles,
          (items) => items.add(EventUserRole(
                  userId: respondingUserId,
                  eventId: response!.eventId,
                  role: EventRole.staff)
              .toMap()));
    }
  }

  Future<void> assignPermissions(
      {required String eventId,
      required String userId,
      required StaffPermissions permissions}) async {
    if (!await hasRole(eventId: eventId, userId: userId, role: EventRole.staff)) {
      throw Exception('User is not staff for this event.');
    }
    await _storage.updateData(_permissions, (items) {
      final i = items
          .indexWhere((m) => m['eventId'] == eventId && m['userId'] == userId);
      final row = {
        'eventId': eventId,
        'userId': userId,
        ...permissions.toMap()
      };
      if (i < 0) {
        items.add(row);
      } else {
        items[i] = row;
      }
    });
  }

  Future<StaffPermissions?> getPermissions(
      {required String eventId, required String userId}) async {
    final rows = _read(_permissions)
        .where((m) => m['eventId'] == eventId && m['userId'] == userId);
    return rows.isEmpty ? null : StaffPermissions.fromMap(rows.first);
  }

  Future<void> removeStaff(
      {required String eventId, required String userId}) async {
    if (!await hasRole(eventId: eventId, userId: userId, role: EventRole.staff)) {
      throw Exception('This user is not staff for this event.');
    }
    await _storage.updateData(
        _roles,
        (items) => items.removeWhere(
            (m) => m['eventId'] == eventId && m['userId'] == userId));
    await _storage.updateData(
        _permissions,
        (items) => items.removeWhere(
            (m) => m['eventId'] == eventId && m['userId'] == userId));
    await _storage.updateData(_invitations, (items) {
      for (var i = 0; i < items.length; i++) {
        if (items[i]['eventId'] == eventId &&
            items[i]['invitedUserId'] == userId &&
            items[i]['status'] == InvitationStatus.accepted.name) {
          final old = StaffInvitation.fromMap(items[i]);
          items[i] = StaffInvitation(
                  invitationId: old.invitationId,
                  eventId: eventId,
                  hostUserId: old.hostUserId,
                  invitedUserId: userId,
                  status: InvitationStatus.cancelled,
                  createdAt: old.createdAt)
              .toMap();
        }
      }
    });
  }

  Future<bool> hasRole(
      {required String eventId,
      required String userId,
      required EventRole role}) async {
    final rows = _read(_roles)
        .where((m) => m['eventId'] == eventId && m['userId'] == userId);
    return rows.isNotEmpty && EventUserRole.fromMap(rows.first).role == role;
  }

  List<StaffInvitation> _sorted(List<StaffInvitation> rows) =>
      rows..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}
