import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ARB key of an enum label: `booking_status` + `REQUESTED` becomes
/// `bookingStatus_REQUESTED`.
String _labelKey(String enumName, String value) {
  final words = enumName.split('_');
  final camel = [
    words.first,
    ...words
        .skip(1)
        .map((word) => '${word[0].toUpperCase()}${word.substring(1)}'),
  ];
  return '${camel.join()}_$value';
}

void main() {
  group('ARB enum labels', () {
    final enums = jsonDecode(
      File('contracts/schemas/enums.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final arb = jsonDecode(
      File('lib/l10n/app_ar.arb').readAsStringSync(),
    ) as Map<String, dynamic>;
    final generated = File('lib/l10n/app_localizations_ar.dart')
        .readAsStringSync();

    final defs = enums['\$defs'] as Map<String, dynamic>;

    /// Every `(enum name, value)` pair of the data dictionary.
    final values = [
      for (final entry in defs.entries)
        for (final value
            in ((entry.value as Map<String, dynamic>)['enum'] as List<dynamic>)
                .cast<String>())
          (entry.key, value),
    ];

    test('every enum value has an ARB label key', () {
      expect(values, isNotEmpty);
      final missing = <String>[];
      final empty = <String>[];
      for (final (enumName, value) in values) {
        final key = _labelKey(enumName, value);
        if (!arb.containsKey(key)) {
          missing.add(key);
        } else if ((arb[key] as String).trim().isEmpty) {
          empty.add(key);
        }
      }
      expect(missing, isEmpty, reason: 'Keys missing from app_ar.arb');
      expect(empty, isEmpty, reason: 'Keys with an empty Arabic label');
    });

    test('every label key names a canonical enum value', () {
      final known = {for (final item in values) _labelKey(item.$1, item.$2)};
      final enumLabelPattern = RegExp(r'^[a-z][a-zA-Z0-9]*_[A-Z0-9_]+$');
      final stale = arb.keys
          .where((key) => enumLabelPattern.hasMatch(key))
          .where((key) => !known.contains(key));
      expect(stale, isEmpty, reason: 'Keys that match no enum value');
    });

    test('every label is Arabic text', () {
      final arabic = RegExp(r'[\u0600-\u06FF]');
      for (final (enumName, value) in values) {
        final label = arb[_labelKey(enumName, value)] as String;
        expect(arabic.hasMatch(label), isTrue, reason: '$enumName.$value');
      }
    });

    test('the generated localization class exposes every label', () {
      for (final (enumName, value) in values) {
        expect(
          generated,
          contains('String get ${_labelKey(enumName, value)} '),
          reason: 'Run `flutter gen-l10n` after editing app_ar.arb',
        );
      }
    });
  });
}
