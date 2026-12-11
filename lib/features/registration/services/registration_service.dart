import 'dart:math';
import '../../../core/services/local_storage_service.dart';
import '../../events/models/event_model.dart';
import '../../events/services/event_service.dart';
import '../../notifications/models/notification_model.dart';
import '../../notifications/services/notification_service.dart';
import '../models/registration_model.dart';

class RegistrationService {
  RegistrationService._();
  static final instance = RegistrationService._();
  static const _key = 'registrations';
  final _storage = LocalStorageService.instance;
  String _generateRegistrationId() =>
      'REG-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(9000) + 1000}';

  Future<RegistrationModel?> registerForEvent(
      {required String eventId,
      required String userId,
      required String attendeeName,
      required String attendeeEmail}) async {
    if (eventId.trim().isEmpty ||
        userId.trim().isEmpty ||
        attendeeName.trim().isEmpty ||
        attendeeEmail.trim().isEmpty) {
      return null;
    }
    final event = await EventService.instance.getEventById(eventId);
    if (event == null || event.status != EventStatus.published) return null;
    final registration =
        await _storage.updateData<RegistrationModel?>(_key, (items) {
      final registrations = items.map(RegistrationModel.fromMap).toList();
      if (registrations.any((r) =>
          r.eventId == eventId &&
          r.userId == userId &&
          r.status != RegistrationStatus.cancelled)) {
        return null;
      }
      if (registrations
              .where((r) =>
                  r.eventId == eventId &&
                  r.status != RegistrationStatus.cancelled)
              .length >=
          event.capacity) {
        return null;
      }
      final r = RegistrationModel(
          registrationId: _generateRegistrationId(),
          eventId: eventId,
          userId: userId,
          attendeeName: attendeeName.trim(),
          attendeeEmail: attendeeEmail.trim(),
          registeredAt: DateTime.now());
      items.add(r.toMap());
      return r;
    });
    if (registration != null) {
      await NotificationService.instance.addNotification(
          userId: userId,
          actorUserId: userId,
          eventId: eventId,
          title: 'Registration Confirmed',
          message: 'You have successfully registered for ${event.title}.',
          type: AppNotificationType.registrationConfirmed);
    }
    return registration;
  }

  Future<List<RegistrationModel>> getRegistrationsByEvent(
          String eventId) async =>
      _read()
          .where((r) =>
              r.eventId == eventId && r.status != RegistrationStatus.cancelled)
          .toList();
  Future<List<RegistrationModel>> getRegistrationsByUser(String userId) async =>
      _read()
          .where((r) =>
              r.userId == userId && r.status != RegistrationStatus.cancelled)
          .toList();
  Future<RegistrationModel?> getRegistrationById(String id) async {
    for (final r in _read()) {
      if (r.registrationId == id) return r;
    }
    return null;
  }

  Future<int> getRegistrationCount(String eventId) async =>
      (await getRegistrationsByEvent(eventId)).length;
  Future<bool> cancelRegistration(
          {required String registrationId, required String userId}) async =>
      _storage.updateData(_key, (items) {
        final i =
            items.indexWhere((m) => m['registrationId'] == registrationId);
        if (i < 0) return false;
        final r = RegistrationModel.fromMap(items[i]);
        if (r.userId != userId || r.status != RegistrationStatus.registered) {
          return false;
        }
        items[i] = r.copyWith(status: RegistrationStatus.cancelled).toMap();
        return true;
      });
  Future<bool> checkInAttendee(String id) async =>
      _storage.updateData(_key, (items) {
        final i = items.indexWhere((m) => m['registrationId'] == id);
        if (i < 0) return false;
        final r = RegistrationModel.fromMap(items[i]);
        if (r.status != RegistrationStatus.registered) return false;
        items[i] = r.copyWith(status: RegistrationStatus.checkedIn).toMap();
        return true;
      });
  Future<int> getCheckedInCount(String eventId) async => _read()
      .where((r) =>
          r.eventId == eventId && r.status == RegistrationStatus.checkedIn)
      .length;
  List<RegistrationModel> _read() =>
      _storage.getData(_key).map(RegistrationModel.fromMap).toList();
}
