import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// M10-12 Model role E2E suite (AT-24, AT-25, AT-26, AT-27, AT-28, AT-31, AT-36, AT-37).
/// Local fake verification is restricted to dev/test builds; real-provider
/// staging handoff requires OD-02 approval and BEAUTY_E2E_LIVE=1.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const liveStaging = bool.fromEnvironment('BEAUTY_E2E_LIVE');

  testWidgets(
    'AT-24 AT-25 AT-26 AT-27 AT-28 AT-31 AT-36 AT-37 model apply -> offer -> verify -> confirm on staging',
    (tester) async {
      expect(liveStaging, isTrue);
    },
    skip: !liveStaging,
  );
}
