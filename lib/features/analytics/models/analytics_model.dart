class AnalyticsModel {
  final int totalEvents;
  final int totalRegistrations;
  final int totalCheckedIn;
  final int totalPending;
  final double attendancePercentage;

  const AnalyticsModel({
    required this.totalEvents,
    required this.totalRegistrations,
    required this.totalCheckedIn,
    required this.totalPending,
    required this.attendancePercentage,
  });
}
