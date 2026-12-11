enum EventRole {
  host,
  staff,
  attendee,
}

extension EventRoleExtension on EventRole {
  String get displayName {
    switch (this) {
      case EventRole.host:
        return 'Host';
      case EventRole.staff:
        return 'Staff';
      case EventRole.attendee:
        return 'Attendee';
    }
  }
}
