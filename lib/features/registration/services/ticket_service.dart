import '../../../core/services/local_storage_service.dart';
import '../../events/services/event_service.dart';
import '../../notifications/models/notification_model.dart';
import '../../notifications/services/notification_service.dart';
import '../models/registration_model.dart';
import '../models/ticket_model.dart';
import 'registration_service.dart';

class TicketService {
  TicketService._();
  static final instance = TicketService._();
  static const _key = 'tickets';
  final _storage = LocalStorageService.instance;

  Future<TicketModel> createTicketForRegistration(
      RegistrationModel registration) async {
    final id = 'TKT-${registration.registrationId}';
    final existing = await getTicketById(id);
    if (existing != null) return existing;
    final saved = await RegistrationService.instance
        .getRegistrationById(registration.registrationId);
    if (saved == null) throw Exception('Registration not found.');
    if (saved.status == RegistrationStatus.cancelled) {
      throw Exception('This registration has been cancelled.');
    }
    final ticket = TicketModel(
        ticketId: id,
        registrationId: saved.registrationId,
        eventId: saved.eventId,
        userId: saved.userId,
        attendeeName: saved.attendeeName,
        qrCodeData: id,
        issuedAt: DateTime.now());
    await _storage.updateData(_key, (items) => items.add(ticket.toMap()));
    return ticket;
  }

  Future<TicketModel?> getTicketByRegistrationId(String id) async {
    for (final t in _read()) {
      if (t.registrationId == id) return t;
    }
    return null;
  }

  Future<TicketModel?> getTicketById(String id) async {
    for (final t in _read()) {
      if (t.ticketId == id) return t;
    }
    return null;
  }

  Future<List<TicketModel>> getTicketsByUser(String id) async =>
      _read().where((t) => t.userId == id).toList();
  Future<List<TicketModel>> getTicketsByEvent(String id) async =>
      _read().where((t) => t.eventId == id).toList();
  Future<bool> checkInTicket(String ticketId, String eventId,
      {required String scannedByUserId}) async {
    if (scannedByUserId.trim().isEmpty) {
      throw ArgumentError('Scanner user ID is required.');
    }
    final ticket = await getTicketById(ticketId);
    if (ticket == null || ticket.eventId != eventId || ticket.isUsed) {
      return false;
    }
    final checkedIn = await RegistrationService.instance
        .checkInAttendee(ticket.registrationId);
    if (!checkedIn) return false;
    await _storage.updateData(_key, (items) {
      final i = items.indexWhere((m) => m['ticketId'] == ticketId);
      if (i >= 0) items[i] = ticket.copyWith(isUsed: true).toMap();
    });
    final event = await EventService.instance.getEventById(eventId);
    if (event != null) {
      await NotificationService.instance.addNotification(
          userId: event.hostUserId,
          actorUserId: scannedByUserId,
          eventId: eventId,
          title: 'Ticket Checked In',
          message: 'An attendee has checked in for ${event.title}.',
          type: AppNotificationType.ticketCheckedIn);
    }
    return true;
  }

  Future<bool> markTicketUsed(String ticketId,
      {required String scannedByUserId}) async {
    final ticket = await getTicketById(ticketId);
    if (ticket == null) return false;
    return checkInTicket(ticketId, ticket.eventId,
        scannedByUserId: scannedByUserId);
  }

  List<TicketModel> _read() =>
      _storage.getData(_key).map(TicketModel.fromMap).toList();
}
