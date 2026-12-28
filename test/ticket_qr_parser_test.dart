import 'package:flutter_test/flutter_test.dart';
import 'package:eventgo_2/features/registration/utils/ticket_qr_parser.dart';

void main() {
  group('parseEventGoTicketId', () {
    test('accepts the current raw ticket ID format', () {
      expect(parseEventGoTicketId('TKT-REG-12345'), 'TKT-REG-12345');
    });

    test('accepts the legacy Event.Go pipe format', () {
      expect(parseEventGoTicketId('EVENTGO|TKT-REG-12345'), 'TKT-REG-12345');
    });

    test('accepts JSON ticket payloads', () {
      expect(
        parseEventGoTicketId('{"ticket_id":"TKT-REG-12345"}'),
        'TKT-REG-12345',
      );
    });

    test('accepts a ticket ID in a URL path or query', () {
      expect(
        parseEventGoTicketId('https://eventgo.app/ticket/TKT-REG-12345'),
        'TKT-REG-12345',
      );
      expect(
        parseEventGoTicketId('https://eventgo.app/checkin?ticket=TKT-REG-12345'),
        'TKT-REG-12345',
      );
    });

    test('rejects unrelated and empty QR values', () {
      expect(parseEventGoTicketId('hello world'), isNull);
      expect(parseEventGoTicketId(''), isNull);
    });
  });
}
