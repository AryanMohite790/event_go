import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/row_mapper.dart';
import '../../../core/services/supabase_service.dart';
import '../models/registration_model.dart';
import '../models/ticket_model.dart';

/// Tickets (`tickets` table). Issuing and scanning are database functions:
/// they are atomic, and scanning is only allowed for the event host or staff
/// with the "scan tickets" permission. The host is notified of each check-in.
class TicketService {
  TicketService._();
  static final instance = TicketService._();

  static const _table = 'tickets';

  SupabaseClient get _db => SupabaseService.client;

  /// Idempotent: returns the existing ticket if one was already issued.
  Future<TicketModel> createTicketForRegistration(
      RegistrationModel registration) async {
    final result = await SupabaseService.guard<dynamic>(() => _db.rpc(
        'issue_ticket',
        params: {'p_registration_id': registration.registrationId}));
    if (result is List && result.isNotEmpty) {
      return _fromRow(Map<String, dynamic>.from(result.first));
    }
    if (result is Map) return _fromRow(Map<String, dynamic>.from(result));
    throw Exception('Registration not found.');
  }

  Future<TicketModel?> getTicketByRegistrationId(String id) async {
    final row = await SupabaseService.guard(() =>
        _db.from(_table).select().eq('registration_id', id).maybeSingle());
    return row == null ? null : _fromRow(row);
  }

  Future<TicketModel?> getTicketById(String id) async {
    final row = await SupabaseService.guard(
        () => _db.from(_table).select().eq('ticket_id', id).maybeSingle());
    return row == null ? null : _fromRow(row);
  }

  Future<List<TicketModel>> getTicketsByUser(String id) async {
    final rows = await SupabaseService.guard(() => _db
        .from(_table)
        .select()
        .eq('user_id', id)
        .order('issued_at', ascending: false));
    return rows.map(_fromRow).toList();
  }

  Future<List<TicketModel>> getTicketsByEvent(String id) async {
    final rows = await SupabaseService.guard(() => _db
        .from(_table)
        .select()
        .eq('event_id', id)
        .order('issued_at', ascending: false));
    return rows.map(_fromRow).toList();
  }

  /// Returns true when the ticket was valid and is now checked in. Returns
  /// false for an unknown ticket, wrong event, already-used ticket or a
  /// cancelled registration. Throws if the scanner is not allowed to scan.
  /// The scanner is taken from the signed-in user, not from the argument.
  Future<bool> checkInTicket(String ticketId, String eventId,
      {required String scannedByUserId}) async {
    if (scannedByUserId.trim().isEmpty) {
      throw ArgumentError('Scanner user ID is required.');
    }
    final result = await SupabaseService.guard<dynamic>(() => _db.rpc(
        'check_in_ticket',
        params: {'p_ticket_id': ticketId, 'p_event_id': eventId}));
    return result == true;
  }

  Future<bool> markTicketUsed(String ticketId,
      {required String scannedByUserId}) async {
    final ticket = await getTicketById(ticketId);
    if (ticket == null) return false;
    return checkInTicket(ticketId, ticket.eventId,
        scannedByUserId: scannedByUserId);
  }

  TicketModel _fromRow(Map<String, dynamic> row) =>
      TicketModel.fromMap(RowMapper.fromRow(row));
}
