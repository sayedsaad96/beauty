import 'package:intl/date_symbol_data_local.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Loads IANA zones and Arabic Egyptian date symbols before rendering dates.
Future<void> initializeTimeFormatting() async {
  tz_data.initializeTimeZones();
  await initializeDateFormatting('ar_EG');
}

/// Converts a UTC instant to the branch's IANA time zone.
tz.TZDateTime toBranchTime(DateTime utc, {String timeZone = 'Africa/Cairo'}) {
  if (!utc.isUtc) {
    throw ArgumentError.value(utc, 'utc', 'Must be a UTC instant');
  }
  return tz.TZDateTime.from(utc, tz.getLocation(timeZone));
}
