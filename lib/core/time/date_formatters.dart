import 'package:beauty/core/time/cairo_time.dart';
import 'package:intl/intl.dart';

/// Formats a UTC instant in the branch's time zone using Egyptian Arabic.
String formatBranchDateTime(
  DateTime utc, {
  String timeZone = 'Africa/Cairo',
  String? pattern,
}) {
  final formatter = pattern == null
      ? DateFormat.yMd('ar_EG').add_jm()
      : DateFormat(pattern, 'ar_EG');
  return formatter.format(toBranchTime(utc, timeZone: timeZone));
}
