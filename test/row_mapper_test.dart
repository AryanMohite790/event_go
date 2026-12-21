import 'package:flutter_test/flutter_test.dart';

import 'package:eventgo_2/core/services/row_mapper.dart';
import 'package:eventgo_2/features/events/models/community_model.dart';
import 'package:eventgo_2/features/events/models/event_model.dart';
import 'package:eventgo_2/features/notifications/models/notification_model.dart';
import 'package:eventgo_2/features/registration/models/registration_model.dart';
import 'package:eventgo_2/features/registration/models/ticket_model.dart';
import 'package:eventgo_2/features/roles/models/staff_invitation.dart';
import 'package:eventgo_2/features/roles/models/staff_permissions.dart';

/// Simulates the database: model -> row -> (what Postgres hands back) -> model.
/// Postgres returns timestamptz as an ISO string with an explicit offset.
Map<String, dynamic> _viaDatabase(Map<String, dynamic> modelMap) {
  final row = RowMapper.toRow(modelMap);
  return RowMapper.fromRow(row);
}

void main() {
  group('RowMapper key conversion', () {
    test('camelCase -> snake_case', () {
      expect(RowMapper.toSnake('eventId'), 'event_id');
      expect(RowMapper.toSnake('qrCodeData'), 'qr_code_data');
      expect(RowMapper.toSnake('isUsed'), 'is_used');
      expect(RowMapper.toSnake('title'), 'title');
    });

    test('snake_case -> camelCase', () {
      expect(RowMapper.toCamel('event_id'), 'eventId');
      expect(RowMapper.toCamel('qr_code_data'), 'qrCodeData');
      expect(RowMapper.toCamel('manage_other_staff'), 'manageOtherStaff');
      expect(RowMapper.toCamel('title'), 'title');
    });

    test('round trip for every column name the schema uses', () {
      const columns = [
        'event_id',
        'community_id',
        'host_user_id',
        'start_date',
        'end_date',
        'created_at',
        'registration_id',
        'attendee_name',
        'attendee_email',
        'registered_at',
        'ticket_id',
        'qr_code_data',
        'issued_at',
        'is_used',
        'notification_id',
        'actor_user_id',
        'is_read',
        'invitation_id',
        'invited_user_id',
        'creator_user_id',
        'image_path',
        'manage_registrations',
        'scan_tickets',
        'send_notifications',
        'edit_event_details',
        'view_analytics',
        'manage_other_staff',
      ];
      for (final c in columns) {
        expect(RowMapper.toSnake(RowMapper.toCamel(c)), c);
      }
    });
  });

  group('timestamps', () {
    test('are sent to the database as UTC', () {
      final local = DateTime(2026, 12, 10, 18, 30);
      final row = RowMapper.toRow({'startDate': local.toIso8601String()});
      final sent = DateTime.parse(row['start_date'] as String);
      expect(sent.isUtc, isTrue);
      expect(sent.isAtSameMomentAs(local), isTrue);
    });

    test('come back as the same moment in local time', () {
      final row = {'start_date': '2026-12-10T13:00:00+00:00'};
      final map = RowMapper.fromRow(row);
      final parsed = DateTime.parse(map['startDate'] as String);
      expect(parsed.isAtSameMomentAs(DateTime.utc(2026, 12, 10, 13)), isTrue);
      expect(parsed.isUtc, isFalse);
    });

    test('null and non-timestamp values are left alone', () {
      final row = RowMapper.toRow({'eventId': null, 'title': 'x'});
      expect(row, {'event_id': null, 'title': 'x'});
    });
  });

  group('models survive a trip through the database mapper', () {
    test('EventModel', () {
      final event = EventModel(
        eventId: 'EVT-1',
        communityId: 'COM-1',
        hostUserId: 'EVG-HOST',
        title: 'Hack Night',
        description: 'Build things',
        category: 'Tech',
        venue: 'Lab 3',
        startDate: DateTime(2026, 12, 20, 18, 0),
        endDate: DateTime(2026, 12, 20, 21, 30),
        capacity: 40,
        status: EventStatus.published,
        createdAt: DateTime(2026, 12, 10, 9, 15),
      );
      final back = EventModel.fromMap(_viaDatabase(event.toMap()));
      expect(back.eventId, event.eventId);
      expect(back.title, event.title);
      expect(back.capacity, 40);
      expect(back.status, EventStatus.published);
      expect(back.startDate.isAtSameMomentAs(event.startDate), isTrue);
      expect(back.endDate.isAtSameMomentAs(event.endDate), isTrue);
      expect(back.createdAt.isAtSameMomentAs(event.createdAt), isTrue);
    });

    test('RegistrationModel', () {
      final reg = RegistrationModel(
        registrationId: 'REG-1',
        eventId: 'EVT-1',
        userId: 'EVG-BOB',
        attendeeName: 'Bob',
        attendeeEmail: 'bob@example.com',
        registeredAt: DateTime(2026, 12, 11, 8, 0),
        status: RegistrationStatus.checkedIn,
      );
      final back = RegistrationModel.fromMap(_viaDatabase(reg.toMap()));
      expect(back.status, RegistrationStatus.checkedIn);
      expect(back.attendeeEmail, 'bob@example.com');
      expect(back.registeredAt.isAtSameMomentAs(reg.registeredAt), isTrue);
    });

    test('TicketModel', () {
      final ticket = TicketModel(
        ticketId: 'TKT-REG-1',
        registrationId: 'REG-1',
        eventId: 'EVT-1',
        userId: 'EVG-BOB',
        attendeeName: 'Bob',
        qrCodeData: 'TKT-REG-1',
        issuedAt: DateTime(2026, 12, 11, 8, 5),
        isUsed: true,
      );
      final back = TicketModel.fromMap(_viaDatabase(ticket.toMap()));
      expect(back.qrCodeData, 'TKT-REG-1');
      expect(back.isUsed, isTrue);
      expect(back.issuedAt.isAtSameMomentAs(ticket.issuedAt), isTrue);
    });

    test('NotificationModel with and without optional fields', () {
      final full = NotificationModel(
        notificationId: 'NOT-1',
        userId: 'EVG-BOB',
        title: 'Hi',
        message: 'There',
        type: AppNotificationType.ticketCheckedIn,
        createdAt: DateTime(2026, 12, 11, 9, 0),
        isRead: true,
        eventId: 'EVT-1',
        actorUserId: 'EVG-HOST',
      );
      final back = NotificationModel.fromMap(_viaDatabase(full.toMap()));
      expect(back.type, AppNotificationType.ticketCheckedIn);
      expect(back.isRead, isTrue);
      expect(back.eventId, 'EVT-1');

      final bare = NotificationModel(
        notificationId: 'NOT-2',
        userId: 'EVG-BOB',
        title: 'Hi',
        message: '',
        type: AppNotificationType.general,
        createdAt: DateTime(2026, 12, 11, 9, 0),
      );
      final bareBack = NotificationModel.fromMap(_viaDatabase(bare.toMap()));
      expect(bareBack.eventId, isNull);
      expect(bareBack.actorUserId, isNull);
    });

    test('StaffInvitation', () {
      final inv = StaffInvitation(
        invitationId: 'INV-1',
        eventId: 'EVT-1',
        hostUserId: 'EVG-HOST',
        invitedUserId: 'EVG-SAM',
        status: InvitationStatus.accepted,
        createdAt: DateTime(2026, 12, 11, 10, 0),
      );
      final back = StaffInvitation.fromMap(_viaDatabase(inv.toMap()));
      expect(back.status, InvitationStatus.accepted);
      expect(back.invitedUserId, 'EVG-SAM');
    });

    test('StaffPermissions maps to the snake_case columns and back', () {
      const perms = StaffPermissions(scanTickets: true, viewAnalytics: true);
      final row = RowMapper.toRow(perms.toMap());
      expect(row['scan_tickets'], isTrue);
      expect(row['manage_other_staff'], isFalse);
      final back = StaffPermissions.fromMap(RowMapper.fromRow(row));
      expect(back.scanTickets, isTrue);
      expect(back.viewAnalytics, isTrue);
      expect(back.manageRegistrations, isFalse);
    });

    test('CommunityModel (member ids come from the join, not the table)', () {
      final community = CommunityModel(
        communityId: 'COM-1',
        creatorUserId: 'EVG-HOST',
        name: 'Tech Club',
        description: 'd',
        category: 'Tech',
        createdAt: DateTime(2026, 12, 1),
        memberIds: const ['EVG-HOST', 'EVG-BOB'],
      );
      final row = RowMapper.toRow(community.toMap())..remove('member_ids');
      expect(row.containsKey('member_ids'), isFalse);
      final map = RowMapper.fromRow(row)..['memberIds'] = ['EVG-HOST'];
      final back = CommunityModel.fromMap(map);
      expect(back.name, 'Tech Club');
      expect(back.memberIds, ['EVG-HOST']);
    });
  });
}
