import 'dart:typed_data';

import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/model/onboarding/data/model_onboarding_repository.dart';
import 'package:beauty/features/model/onboarding/presentation/model_onboarding_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeModelOnboardingRepo implements ModelOnboardingRepository {
  var registered = false;

  @override
  Future<String?> fetchActiveCollabTermsDocumentId({
    String locale = 'ar',
  }) async => '00000000-0000-4000-8000-000000000099';

  @override
  Future<Result<String, CommandError>> uploadProfilePhoto({
    required Uint8List sourceBytes,
    required int width,
    required int height,
    required String intentId,
  }) async => const Result.success('media-1');

  @override
  Future<Result<ModelOnboardingResult, CommandError>> registerModel({
    required String displayName,
    required String dateOfBirthIso,
    required String termsDocumentId,
    required String profilePhotoMediaId,
    required String intentId,
  }) async {
    registered = true;
    return const Result.success(
      ModelOnboardingResult(
        entityId: 'model-1',
        eligibilityState: 'PENDING_REVIEW',
      ),
    );
  }
}

void main() {
  test('isModelAtLeast18 enforces exact 18th birthday boundary', () {
    final now = DateTime(2026, 12, 24);
    expect(isModelAtLeast18(DateTime(2008, 12, 24), now: now), isTrue);
    expect(isModelAtLeast18(DateTime(2008, 12, 25), now: now), isFalse);
  });

  testWidgets(
    'AT-31 model onboarding has <=6 inputs and zero hijab/ID/selfie fields',
    (tester) async {
      final repo = _FakeModelOnboardingRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            modelOnboardingRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ModelOnboardingScreen(initialPhotoMediaId: 'media-1'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('حجاب'), findsNothing);
      expect(find.textContaining('بطاقة'), findsNothing);
      expect(
        find.text('لا يُطلب سيلفي أو مستند هوية في هذه الخطوة.'),
        findsOneWidget,
      );
      // 2 TextFields + 2 CheckboxListTiles + DOB tile + photo button = 6 inputs.
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.byType(CheckboxListTile), findsNWidgets(2));
    },
  );
}
