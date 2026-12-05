import 'package:beauty/core/format/money.dart';
import 'package:beauty/core/format/phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formats integer piastres as exact Arabic-Indic EGP', () {
    expect(formatEgp(150000), '١٬٥٠٠٫٠٠ ج.م');
    expect(formatEgp(101), '١٫٠١ ج.م');
    expect(formatEgp(-1), '-٠٫٠١ ج.م');
    expect(formatEgp(0), '٠٫٠٠ ج.م');
    expect(formatEgp(9007199254740991), '٩٠٬٠٧١٬٩٩٢٬٥٤٧٬٤٠٩٫٩١ ج.م');
  });

  test('normalizes Egyptian mobile numbers in both digit sets', () {
    for (final input in [
      '01012345678',
      '٠١٠١٢٣٤٥٦٧٨',
      '+201012345678',
      '+٢٠١٠١٢٣٤٥٦٧٨',
    ]) {
      expect(normalizeEgyptianMobile(input), '+201012345678');
    }
  });

  test('rejects malformed, non-mobile and non-Egyptian numbers', () {
    for (final input in [
      '',
      '123',
      '010123456789',
      '+20151234567',
      '+1201012345678',
      '001012345678',
      '0101234567a',
      '02012345678',
    ]) {
      expect(
        () => normalizeEgyptianMobile(input),
        throwsFormatException,
        reason: input,
      );
    }
  });
}
