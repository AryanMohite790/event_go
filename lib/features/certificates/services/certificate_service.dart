import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/row_mapper.dart';
import '../../../core/services/supabase_service.dart';
import '../models/certificate_model.dart';

class CertificateService {
  CertificateService._();

  static final CertificateService instance = CertificateService._();

  static const String _table = 'issued_certificates';

  SupabaseClient get _db => SupabaseService.client;

  /// Fetch certificates belonging to a participant.
  Future<List<CertificateModel>> getMyCertificates(String userId) async {
    if (userId.trim().isEmpty) return [];

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select()
          .eq('user_id', userId)
          .order('issued_at', ascending: false),
    );

    return rows
        .map((row) => CertificateModel.fromMap(RowMapper.fromRow(row)))
        .toList();
  }

  /// Fetch certificates issued for an event.
  /// RLS allows only authorized users to view these records.
  Future<List<CertificateModel>> getCertificatesByEvent(String eventId) async {
    if (eventId.trim().isEmpty) return [];

    final rows = await SupabaseService.guard(
      () => _db
          .from(_table)
          .select()
          .eq('event_id', eventId)
          .order('issued_at', ascending: false),
    );

    return rows
        .map((row) => CertificateModel.fromMap(RowMapper.fromRow(row)))
        .toList();
  }

  /// Issue a participation certificate.
  ///
  /// Custom templates use the three-parameter RPC.
  /// Built-in templates use the existing two-parameter RPC.
  Future<CertificateModel> issueParticipationCertificate({
    required String registrationId,
    required String templateKey,
    String? customTemplateId,
  }) async {
    if (registrationId.trim().isEmpty) {
      throw ArgumentError('Registration ID is required.');
    }

    final normalizedTemplateId = customTemplateId?.trim();

    final hasCustomTemplate =
        normalizedTemplateId != null && normalizedTemplateId.isNotEmpty;

    const allowedTemplates = {'classic', 'modern', 'elegant'};

    if (!hasCustomTemplate && !allowedTemplates.contains(templateKey)) {
      throw ArgumentError('Invalid certificate template.');
    }

    if (hasCustomTemplate && templateKey != 'custom') {
      throw ArgumentError('Custom templates must use the custom template key.');
    }

    final result = await SupabaseService.guard<dynamic>(() {
      if (hasCustomTemplate) {
        return _db.rpc(
          'issue_participation_certificate',
          params: {
            'p_registration_id': registrationId.trim(),
            'p_template_key': 'custom',
            'p_custom_template_id': normalizedTemplateId,
          },
        );
      }

      return _db.rpc(
        'issue_participation_certificate',
        params: {
          'p_registration_id': registrationId.trim(),
          'p_template_key': templateKey,
        },
      );
    });

    final row = _extractRow(result);

    if (row == null) {
      throw Exception('Certificate could not be issued.');
    }

    return CertificateModel.fromMap(RowMapper.fromRow(row));
  }

  /// Revoke a certificate belonging to the current organizer's event.
  ///
  /// The database RPC checks organizer ownership.
  /// Already revoked certificates remain revoked.
  Future<CertificateModel> revokeCertificate({
    required String certificateNumber,
    String? reason,
  }) async {
    final normalizedNumber = certificateNumber.trim();

    if (normalizedNumber.isEmpty) {
      throw ArgumentError('Certificate number is required.');
    }

    final normalizedReason = reason?.trim();

    final result = await SupabaseService.guard<dynamic>(
      () => _db.rpc(
        'revoke_eventgo_certificate',
        params: {
          'p_certificate_number': normalizedNumber,
          'p_reason': normalizedReason == null || normalizedReason.isEmpty
              ? null
              : normalizedReason,
        },
      ),
    );

    final row = _extractRow(result);

    if (row == null) {
      throw Exception('Certificate could not be revoked.');
    }

    return CertificateModel.fromMap(RowMapper.fromRow(row));
  }

  /// Extract a database row from an RPC response.
  Map<String, dynamic>? _extractRow(dynamic result) {
    if (result is List && result.isNotEmpty) {
      final first = result.first;

      if (first is Map) {
        return Map<String, dynamic>.from(first);
      }
    }

    if (result is Map) {
      return Map<String, dynamic>.from(result);
    }

    return null;
  }
}
