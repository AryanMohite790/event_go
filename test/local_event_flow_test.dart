import 'package:event_go/core/services/local_storage_service.dart';
import 'package:event_go/features/events/services/community_service.dart';
import 'package:event_go/features/events/services/event_service.dart';
import 'package:event_go/features/notifications/services/notification_service.dart';
import 'package:event_go/features/registration/services/registration_service.dart';
import 'package:event_go/features/registration/services/ticket_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await LocalStorageService.instance.initialize();
    await LocalStorageService.instance.clearAll();
  });

  test('event lifecycle, registration, ticket and check-in use local data',
      () async {
    final community = await CommunityService.instance.createCommunity(
      creatorUserId: 'host-1',
      name: 'Local Makers',
      description: 'A local test community',
      category: 'Community',
    );
    final event = await EventService.instance.createEvent(
      communityId: community.communityId,
      hostUserId: 'host-1',
      title: 'Flutter Meetup',
      description: 'Build together',
      category: 'Technology',
      venue: 'City Hall',
      startDate: DateTime(2027, 1, 10, 10),
      endDate: DateTime(2027, 1, 10, 12),
      capacity: 2,
    );

    expect(
        await EventService.instance.publishEvent(
          eventId: event.eventId,
          hostUserId: 'host-1',
        ),
        isTrue);

    final registration = await RegistrationService.instance.registerForEvent(
      eventId: event.eventId,
      userId: 'attendee-1',
      attendeeName: 'Avery',
      attendeeEmail: 'avery@example.com',
    );
    expect(registration, isNotNull);

    final ticket =
        await TicketService.instance.createTicketForRegistration(registration!);
    expect(ticket.isUsed, isFalse);
    expect(
        await RegistrationService.instance.getRegistrationCount(event.eventId),
        1);

    expect(
        await TicketService.instance.checkInTicket(
          ticket.ticketId,
          event.eventId,
          scannedByUserId: 'staff-1',
        ),
        isTrue);
    expect(
        await RegistrationService.instance.getCheckedInCount(event.eventId), 1);
    expect(
        (await TicketService.instance.getTicketById(ticket.ticketId))!.isUsed,
        isTrue);
    expect(await NotificationService.instance.getUnreadCount('host-1'), 1);
  });
}
