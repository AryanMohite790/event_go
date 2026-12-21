import '../../events/services/event_service.dart';
import '../../registration/services/registration_service.dart';
import '../models/analytics_model.dart';

class AnalyticsService {
  AnalyticsService._();

  static final AnalyticsService instance = AnalyticsService._();

  Future<AnalyticsModel> getAnalyticsForHost(String hostUserId) async {
    final events = await EventService.instance.getEventsByHost(hostUserId);

    int totalRegistrations = 0;
    int totalCheckedIn = 0;

    // One round trip per event, all in parallel.
    final counts = await Future.wait(events.map((event) async {
      final results = await Future.wait([
        RegistrationService.instance.getRegistrationCount(event.eventId),
        RegistrationService.instance.getCheckedInCount(event.eventId),
      ]);
      return (registered: results[0], checkedIn: results[1]);
    }));

    for (final c in counts) {
      totalRegistrations += c.registered;
      totalCheckedIn += c.checkedIn;
    }

    final totalPending = totalRegistrations - totalCheckedIn;

    final attendancePercentage = totalRegistrations == 0
        ? 0.0
        : (totalCheckedIn / totalRegistrations) * 100;

    return AnalyticsModel(
      totalEvents: events.length,
      totalRegistrations: totalRegistrations,
      totalCheckedIn: totalCheckedIn,
      totalPending: totalPending,
      attendancePercentage: attendancePercentage,
    );
  }
}
