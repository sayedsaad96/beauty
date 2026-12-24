import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Matches commerce entity words across camelCase, snake_case, kebab-case,
// and slash-delimited route paths.
final RegExp _commerceEntity = RegExp(
  r'(?:^|[^a-z0-9])(?:shops?|carts?|checkouts?|sellers?|products?|orders?)(?:$|[^a-z0-9])',
  caseSensitive: false,
);

String _splitCamelCase(String value) => value.replaceAllMapped(
  RegExp(r'([a-z0-9])([A-Z])'),
  (m) => '${m[1]} ${m[2]}',
);

bool _hasCommerceEntity(String value) =>
    _commerceEntity.hasMatch(_splitCamelCase(value));

void main() {
  test('AT-63 router defines no commerce routes', () {
    final routerSource = File('lib/app/router/routes.dart').readAsStringSync();
    final routeMatches = RegExp(
      r'''(?:static const \w+\s*=\s*|path:\s*)['"]([^'"]+)['"]''',
    ).allMatches(routerSource);

    final offending = <String>[];
    for (final match in routeMatches) {
      final path = match.group(1)!;
      if (_hasCommerceEntity(path)) {
        offending.add(path);
      }
    }

    expect(
      offending,
      isEmpty,
      reason: 'Found forbidden commerce routes (FR-SC01): $offending',
    );
    expect(routeMatches.length, greaterThan(10));
  });

  test('AT-63 app_ar.arb defines no commerce localization keys', () {
    final raw = File('lib/l10n/app_ar.arb').readAsStringSync();
    final arb = jsonDecode(raw) as Map<String, dynamic>;

    final offending = <String>[];
    for (final key in arb.keys) {
      final normalized = key.startsWith('@') ? key.substring(1) : key;
      if (_hasCommerceEntity(normalized)) {
        offending.add(key);
      }
    }

    expect(
      offending,
      isEmpty,
      reason: 'Found forbidden commerce ARB keys (FR-SC01): $offending',
    );
  });

  test('AT-63 lib contains no commerce feature filenames', () {
    final offending = <String>[];
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File) continue;
      final segments = entity.path.replaceAll('\\', '/').split('/').skip(1);
      if (segments.any(_hasCommerceEntity)) {
        offending.add(entity.path);
      }
    }

    expect(
      offending,
      isEmpty,
      reason: 'Found forbidden commerce filenames (FR-SC01): $offending',
    );
  });
}
