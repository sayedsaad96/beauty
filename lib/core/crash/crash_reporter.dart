import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Scrubs phone numbers, email addresses, and bearer/JWT strings before any
/// crash diagnostic leaves the device (NFR-16, OD-16).
String scrubCrashMessage(String input) {
  var output = input;
  // Mask bearer / JWT-like segments without referencing secret prefixes.
  output = output.replaceAll(
    RegExp(r'Bearer\s+[A-Za-z0-9._-]+', caseSensitive: false),
    'Bearer [REDACTED]',
  );
  output = output.replaceAll(
    RegExp(r'[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}'),
    '[TOKEN]',
  );
  // Mask email addresses.
  output = output.replaceAll(
    RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'),
    '[EMAIL]',
  );
  // Mask Egyptian and international phone numbers.
  output = output.replaceAll(RegExp(r'\+?\d[\d\s\-()]{8,}\d'), '[PHONE]');
  return output;
}

abstract interface class CrashReporter {
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    String? context,
  });
}

class NoopCrashReporter implements CrashReporter {
  const NoopCrashReporter();

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    String? context,
  }) async {}
}

class ScrubbedCrashReporter implements CrashReporter {
  const ScrubbedCrashReporter({required this.enabled, required this.sink});

  /// Remains false until OD-16 vendor & DPA approval (`crash_reporting_enabled`).
  final bool enabled;
  final Future<void> Function(
    String message,
    String stackTrace,
    String? context,
  )
  sink;

  @override
  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    String? context,
  }) async {
    if (!enabled) return;
    await sink(
      scrubCrashMessage(error.toString()),
      scrubCrashMessage(stackTrace.toString()),
      context == null ? null : scrubCrashMessage(context),
    );
  }
}

/// Default OFF until `crash_reporting_enabled` flag and OD-16 DPA are approved.
final crashReporterProvider = Provider<CrashReporter>(
  (ref) => const NoopCrashReporter(),
);
