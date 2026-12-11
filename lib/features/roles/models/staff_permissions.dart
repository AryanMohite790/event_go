class StaffPermissions {
  final bool manageRegistrations;
  final bool scanTickets;
  final bool sendNotifications;
  final bool editEventDetails;
  final bool viewAnalytics;
  final bool manageOtherStaff;

  const StaffPermissions({
    this.manageRegistrations = false,
    this.scanTickets = false,
    this.sendNotifications = false,
    this.editEventDetails = false,
    this.viewAnalytics = false,
    this.manageOtherStaff = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'manageRegistrations': manageRegistrations,
      'scanTickets': scanTickets,
      'sendNotifications': sendNotifications,
      'editEventDetails': editEventDetails,
      'viewAnalytics': viewAnalytics,
      'manageOtherStaff': manageOtherStaff,
    };
  }

  factory StaffPermissions.fromMap(Map<String, dynamic> map) {
    return StaffPermissions(
      manageRegistrations: map['manageRegistrations'] as bool? ?? false,
      scanTickets: map['scanTickets'] as bool? ?? false,
      sendNotifications: map['sendNotifications'] as bool? ?? false,
      editEventDetails: map['editEventDetails'] as bool? ?? false,
      viewAnalytics: map['viewAnalytics'] as bool? ?? false,
      manageOtherStaff: map['manageOtherStaff'] as bool? ?? false,
    );
  }
}
