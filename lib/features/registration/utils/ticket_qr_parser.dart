import 'dart:convert';

/// Extracts an Event.Go ticket ID from supported QR payload formats.
///
/// Current tickets encode the ID directly (TKT-...). The parser also accepts
/// legacy EVENTGO|... payloads, JSON payloads and URLs containing a ticket ID.
String? parseEventGoTicketId(String rawValue) {
  final value = rawValue.trim();
  if (value.isEmpty) return null;

  final ticketPattern = RegExp(r'^TKT-[A-Za-z0-9_-]+$');
  if (ticketPattern.hasMatch(value)) return value;

  if (value.startsWith('{')) {
    try {
      final decoded = jsonDecode(value);
      if (decoded is Map) {
        for (final key in const [
          'ticketId',
          'ticket_id',
          'ticket',
          'qrCodeData',
          'qr_code_data',
          'data',
        ]) {
          final candidate = decoded[key];
          if (candidate is String) {
            final parsed = parseEventGoTicketId(candidate);
            if (parsed != null) return parsed;
          }
        }
      }
    } catch (_) {
      // Continue with the plain-text formats below.
    }
  }

  final match = RegExp(
    r'(?:^|[|:/?&=])(TKT-[A-Za-z0-9_-]+)(?:$|[|/?&#])',
  ).firstMatch(value);
  return match?.group(1);
}
