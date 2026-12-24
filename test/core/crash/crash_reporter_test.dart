import 'package:beauty/core/crash/crash_reporter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'crash reporter does nothing when flag is disabled (OD-16 default OFF)',
    () async {
      var called = false;
      final reporter = ScrubbedCrashReporter(
        enabled: false,
        sink: (msg, stack, ctx) async {
          called = true;
        },
      );

      await reporter.recordError(
        Exception('failure for +201001234567'),
        StackTrace.current,
      );
      expect(called, isFalse);
    },
  );

  test(
    'scrubs phone numbers, emails, and bearer tokens before sending',
    () async {
      String? capturedMessage;
      String? capturedContext;
      final reporter = ScrubbedCrashReporter(
        enabled: true,
        sink: (msg, stack, ctx) async {
          capturedMessage = msg;
          capturedContext = ctx;
        },
      );

      await reporter.recordError(
        Exception(
          'Failed user@example.com phone +201001234567 Bearer abc.def.ghi',
        ),
        StackTrace.empty,
        context: 'call to +201112223334',
      );

      expect(capturedMessage, isNotNull);
      expect(capturedMessage, isNot(contains('user@example.com')));
      expect(capturedMessage, isNot(contains('1234567')));
      expect(capturedMessage, isNot(contains('abc.def.ghi')));
      expect(capturedMessage, contains('[EMAIL]'));
      expect(capturedMessage, contains('[PHONE]'));
      expect(capturedMessage, contains('Bearer [REDACTED]'));
      expect(capturedContext, isNot(contains('1112223334')));
    },
  );
}
