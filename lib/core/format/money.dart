import 'package:intl/intl.dart';

/// Formats an integer number of piastres without floating-point rounding.
String formatEgp(int minorUnits) {
  final magnitude = BigInt.from(minorUnits).abs();
  final whole = (magnitude ~/ BigInt.from(100)).toString();
  final fraction = (magnitude % BigInt.from(100)).toInt();
  final groups = <String>[];
  for (var end = whole.length; end > 0; end -= 3) {
    final start = end > 3 ? end - 3 : 0;
    groups.add(whole.substring(start, end));
  }
  final first = NumberFormat(
    '0',
    'ar_EG',
  ).format(int.parse(groups.removeLast()));
  final padded = NumberFormat('000', 'ar_EG');
  final grouped = [
    first,
    ...groups.reversed.map((group) => padded.format(int.parse(group))),
  ].join('٬');
  final decimals = NumberFormat('00', 'ar_EG').format(fraction);
  return '${minorUnits < 0 ? '-' : ''}$grouped٫$decimals ج.م';
}
