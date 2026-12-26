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

/// Formats a UTC instant as branch-local time in Egyptian Arabic.
String formatBranchTime(DateTime utc, {String timeZone = 'Africa/Cairo'}) {
  return DateFormat.jm('ar_EG').format(toBranchTime(utc, timeZone: timeZone));
}

/// Formats a UTC start/end range in the branch's time zone in Egyptian Arabic.
String formatBranchSlotRange({
  required DateTime startUtc,
  required DateTime endUtc,
  String timeZone = 'Africa/Cairo',
}) {
  final localStart = toBranchTime(startUtc, timeZone: timeZone);
  final localEnd = toBranchTime(endUtc, timeZone: timeZone);
  final sameLocalDay =
      localStart.year == localEnd.year &&
      localStart.month == localEnd.month &&
      localStart.day == localEnd.day;
  if (sameLocalDay) {
    final day = DateFormat.yMMMEd('ar_EG').format(localStart);
    final start = DateFormat.jm('ar_EG').format(localStart);
    final end = DateFormat.jm('ar_EG').format(localEnd);
    return '$day · $start – $end';
  }
  final full = DateFormat.yMMMEd('ar_EG').add_jm();
  return '${full.format(localStart)} – ${full.format(localEnd)}';
}
