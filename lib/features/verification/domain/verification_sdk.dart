import 'package:beauty/core/env/env.dart';

bool isFakeVerificationAllowed(Env env) =>
    env.flavor != 'prod' && env.flavor != 'production';

abstract interface class VerificationSdk {
  Future<bool> captureLivenessSession({required String sessionToken});
}

/// Synthetic-only SDK used exclusively in dev/staging/test environments.
/// Never instantiated or permitted in production builds (OD-02).
final class FakeVerificationSdk implements VerificationSdk {
  FakeVerificationSdk({required Env env})
    : assert(
        isFakeVerificationAllowed(env),
        'FakeVerificationSdk is forbidden in production builds.',
      ) {
    if (!isFakeVerificationAllowed(env)) {
      throw StateError('FakeVerificationSdk cannot be used in production.');
    }
  }

  @override
  Future<bool> captureLivenessSession({required String sessionToken}) async =>
      sessionToken.isNotEmpty;
}
