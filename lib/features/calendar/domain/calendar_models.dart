enum CalendarEventSource {
  marketplace,
  brandLink,
  manual,
  collaboration,
  blocked,
}

String calendarSourceLabelAr(CalendarEventSource source) => switch (source) {
  CalendarEventSource.marketplace => 'السوق',
  CalendarEventSource.brandLink => 'رابط البراند',
  CalendarEventSource.manual => 'خارجي',
  CalendarEventSource.collaboration => 'تعاون',
  CalendarEventSource.blocked => 'وقت محظور',
};

CalendarEventSource originToCalendarSource(String? origin) => switch (origin) {
  'MARKETPLACE_DISCOVERY' => CalendarEventSource.marketplace,
  'BRAND_SHARE_LINK' => CalendarEventSource.brandLink,
  'MANUAL_EXTERNAL' => CalendarEventSource.manual,
  _ => CalendarEventSource.marketplace,
};

class CalendarBranchOption {
  const CalendarBranchOption({
    required this.id,
    required this.name,
    this.timezone = 'Africa/Cairo',
  });

  final String id;
  final String name;
  final String timezone;
}

class CalendarResourceOption {
  const CalendarResourceOption({
    required this.id,
    required this.branchId,
    required this.name,
  });

  final String id;
  final String branchId;
  final String name;
}

class CalendarEventItem {
  const CalendarEventItem({
    required this.id,
    required this.branchId,
    required this.title,
    required this.source,
    required this.startAtUtc,
    required this.endAtUtc,
    this.status,
    this.resourceId,
    this.timezone = 'Africa/Cairo',
  });

  final String id;
  final String branchId;
  final String? resourceId;
  final String title;
  final String? status;
  final CalendarEventSource source;
  final DateTime startAtUtc;
  final DateTime endAtUtc;
  final String timezone;

  bool get isBooking =>
      source == CalendarEventSource.marketplace ||
      source == CalendarEventSource.brandLink ||
      source == CalendarEventSource.manual;
}

class BusinessCalendarData {
  const BusinessCalendarData({
    required this.brandId,
    required this.branches,
    required this.resources,
    required this.events,
  });

  final String brandId;
  final List<CalendarBranchOption> branches;
  final List<CalendarResourceOption> resources;
  final List<CalendarEventItem> events;
}
