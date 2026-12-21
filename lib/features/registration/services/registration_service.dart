import 'dart:math';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/row_mapper.dart';
import '../../../core/services/supabase_service.dart';
import '../models/registration_model.dart';

/// Registrations (`registrations` table).
///
/// Registration and cancellation writes use database functions.
/// Check-in is handled by TicketService.
class RegistrationService {
  RegistrationService._();

  static final instance = RegistrationService._();

  static const _table = 'registrations';

  SupabaseClient get _db => SupabaseService.client;

  String _generateRegistrationId() =>
      'REG-${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(9000) + 1000}';

  /// Registers the signed-in user through the database function.
  Future<RegistrationModel?> registerForEvent({
    required String eventId,
    required String userId,
    required String attendeeName,
    required String attendeeEmail,
  }) async {
    if (eventId.trim().isEmpty ||
        userId.trim().isEmpty ||
        attendeeName.trim().isEmpty ||
        attendeeEmail.trim().isEmpty) {
      return null;
    }

    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc(
        'register_for_event',
        params: {
          'p_registration_id': _generateRegistrationId(),
          'p_event_id': eventId,
          'p_attendee_name': attendeeName.trim(),
          'p_attendee_email': attendeeEmail.trim(),
        },
      ),
    );

    final row = _firstRow(result);

    return row == null ? null : _fromRow(row);
  }

  /// Returns active registrations for an event.
  /// Cancelled registrations are excluded.
  Future<List<RegistrationModel>> getRegistrationsByEvent(
    String eventId,
  ) async {
    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select()
          .eq('event_id', eventId)
          .neq('status', RegistrationStatus.cancelled.name)
          .order('registered_at', ascending: true),
    );

    return rows.map(_fromRow).toList();
  }

  /// Returns active registrations belonging to a user.
  /// Cancelled registrations are excluded.
  Future<List<RegistrationModel>> getRegistrationsByUser(String userId) async {
    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select()
          .eq('user_id', userId)
          .neq('status', RegistrationStatus.cancelled.name)
          .order('registered_at', ascending: false),
    );

    return rows.map(_fromRow).toList();
  }

  /// Returns ALL registrations belonging to a user,
  /// including cancelled registrations.
  Future<List<RegistrationModel>> getRegistrationHistory(String userId) async {
    if (userId.trim().isEmpty) {
      return [];
    }

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select()
          .eq('user_id', userId)
          .order('registered_at', ascending: false),
    );

    return rows.map(_fromRow).toList();
  }

  Future<RegistrationModel?> getRegistrationById(String id) async {
    final row = await SupabaseService.guard(
      () => _db.from(_table).select().eq('registration_id', id).maybeSingle(),
    );

    return row == null ? null : _fromRow(row);
  }

  /// Active registrations, including checked-in registrations.
  Future<int> getRegistrationCount(String eventId) async {
    return (await _counts(eventId)).registered;
  }

  Future<int> getCheckedInCount(String eventId) async {
    return (await _counts(eventId)).checkedIn;
  }

  Future<bool> cancelRegistration({
    required String registrationId,
    required String userId,
  }) async {
    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc(
        'cancel_registration',
        params: {'p_registration_id': registrationId},
      ),
    );

    return result == true;
  }

  Future<({int registered, int checkedIn})> _counts(String eventId) async {
    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc('event_attendance_counts', params: {'p_event_id': eventId}),
    );

    final row = _firstRow(result);

    return (
      registered: (row?['registered'] as num?)?.toInt() ?? 0,
      checkedIn: (row?['checked_in'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic>? _firstRow(dynamic result) {
    if (result is List) {
      return result.isEmpty ? null : Map<String, dynamic>.from(result.first);
    }

    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }

    return null;
  }

  RegistrationModel _fromRow(Map<String, dynamic> row) {
    return RegistrationModel.fromMap(RowMapper.fromRow(row));
  }
}
