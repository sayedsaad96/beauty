import 'package:beauty/core/format/money.dart';
import 'package:beauty/core/time/date_formatters.dart';
import 'package:material_ui/material_ui.dart';

class MoneyText extends StatelessWidget {
  const MoneyText(this.minorUnits, {this.style, super.key});
  final int minorUnits;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) =>
      Text(formatEgp(minorUnits), style: style);
}

class DateTimeText extends StatelessWidget {
  const DateTimeText(
    this.instant, {
    this.timeZone = 'Africa/Cairo',
    this.style,
    super.key,
  });
  final DateTime instant;
  final String timeZone;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) =>
      Text(formatBranchDateTime(instant, timeZone: timeZone), style: style);
}

class PhoneText extends StatelessWidget {
  const PhoneText(this.number, {this.masked = false, this.style, super.key});
  final String number;
  final bool masked;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final digits = number.replaceAll(RegExp('[^0-9٠-٩]'), '');
    final visible = masked
        ? digits.length <= 4
              ? '••••'
              : '•••• ${digits.substring(digits.length - 4)}'
        : number;
    return Text(visible, textDirection: TextDirection.ltr, style: style);
  }
}
