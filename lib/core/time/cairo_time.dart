import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

bool _tzInitialized = false;

/// Loads IANA zones and Arabic Egyptian date symbols before rendering dates.
Future<void> initializeTimeFormatting() async {
  if (!_tzInitialized) {
    tz_data.initializeTimeZones();
    _tzInitialized = true;
  }
  await initializeDateFormatting('ar_EG');
}

/// Converts a UTC instant to the branch's IANA time zone.
tz.TZDateTime toBranchTime(DateTime utc, {String timeZone = 'Africa/Cairo'}) {
  if (!utc.isUtc) {
    throw ArgumentError.value(utc, 'utc', 'Must be a UTC instant');
  }
  if (!_tzInitialized) {
    tz_data.initializeTimeZones();
    _tzInitialized = true;
  }
  return tz.TZDateTime.from(utc, tz.getLocation(timeZone));
}

/// Converts a wall-clock date/time in the branch's IANA time zone to UTC.
DateTime branchLocalToUtc({
  required int year,
  required int month,
  required int day,
  required int hour,
  required int minute,
  String timeZone = 'Africa/Cairo',
}) {
  if (!_tzInitialized) {
    tz_data.initializeTimeZones();
    _tzInitialized = true;
  }
  return tz.TZDateTime(
    tz.getLocation(timeZone),
    year,
    month,
    day,
    hour,
    minute,
  ).toUtc();
}

/// Formats a UTC instant as `YYYY-MM-DD` in the branch's local time zone.
String formatBranchIsoDate(DateTime utc, {String timeZone = 'Africa/Cairo'}) {
  final local = toBranchTime(utc, timeZone: timeZone);
  return '${local.year.toString().padLeft(4, '0')}-'
      '${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')}';
}
