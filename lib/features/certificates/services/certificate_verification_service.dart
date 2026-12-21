import 'package:supabase_flutter/supabase_flutter.dart';

class CertificateVerificationService {
  CertificateVerificationService._();

  static final CertificateVerificationService instance =
      CertificateVerificationService._();

  final SupabaseClient _supabase = Supabase.instance.client;

  Future<Map<String, dynamic>?> verifyCertificate(
    String certificateNumber,
  ) async {
    final number = certificateNumber.trim();

    if (number.isEmpty) {
      throw Exception('Please enter a certificate number.');
    }

    try {
      final response = await _supabase.rpc(
        'verify_eventgo_certificate',
        params: {'p_certificate_number': number},
      );

      if (response == null || response is! List || response.isEmpty) {
        return null;
      }

      final result = response.first;

      if (result is! Map) {
        throw Exception('Invalid verification response.');
      }

      return Map<String, dynamic>.from(result);
    } on PostgrestException catch (error) {
      throw Exception(
        error.message.isNotEmpty
            ? error.message
            : 'Certificate verification failed.',
      );
    } catch (error) {
      throw Exception('Could not verify certificate: $error');
    }
  }
}
