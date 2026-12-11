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

    for (final event in events) {
      totalRegistrations +=
          await RegistrationService.instance.getRegistrationCount(
        event.eventId,
      );

      totalCheckedIn += await RegistrationService.instance.getCheckedInCount(
        event.eventId,
      );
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
