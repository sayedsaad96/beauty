import 'dart:typed_data';

import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/model/profile/data/model_profile_repository.dart';
import 'package:beauty/features/model/profile/presentation/model_portfolio_screen.dart';
import 'package:beauty/features/model/profile/presentation/model_profile_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeModelProfileRepo implements ModelProfileRepository {
  @override
  Future<ModelProfileData> fetchProfile() async => const ModelProfileData(
    userId: 'm-1',
    displayName: 'نور',
    version: 1,
    eligibilityState: 'ELIGIBLE',
    verificationStatus: 'PASSED',
    phoneVerified: true,
    directoryVisible: true,
  );

  @override
  Future<Result<int, CommandError>> updateProfile({
    required ModelProfileData current,
    required String displayName,
    String? bio,
    required List<String> workTypes,
    String? compensationPreference,
    required bool directoryVisible,
    required String intentId,
  }) async => const Result.success(2);

  @override
  Future<Result<String, CommandError>> createShareLink({
    required String userId,
    required String intentId,
  }) async => const Result.success('/m/token123');

  @override
  Future<List<ModelPortfolioItemData>> fetchPortfolio() async => const [
    ModelPortfolioItemData(
      id: 'p-1',
      mediaAssetId: 'med-1',
      version: 1,
      caption: 'لقطة تعاون',
      source: 'COLLABORATION',
    ),
  ];

  @override
  Future<Result<String, CommandError>> uploadAndAddPortfolioItem({
    required Uint8List sourceBytes,
    required int width,
    required int height,
    String? caption,
    required String intentId,
  }) async => const Result.success('p-2');

  @override
  Future<Result<int, CommandError>> togglePortfolioHidden({
    required ModelPortfolioItemData item,
    required bool hidden,
    required String intentId,
  }) async => const Result.success(2);

  @override
  Future<ModelOpenCallData> fetchOpenCall() async =>
      const ModelOpenCallData(isActive: true);

  @override
  Future<Result<String, CommandError>> saveOpenCall({
    required ModelOpenCallData data,
    required String intentId,
  }) async => const Result.success('SAVED');
}

void main() {
  testWidgets(
    'AT-24 private portfolio has no public toggle and shows rights note',
    (tester) async {
      final repo = _FakeModelProfileRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [modelProfileRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ModelPortfolioScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'مرئي لكِ وللمحترفين المصرَّح لهم فقط — لا يمكن تحويل المعرض إلى عام.',
        ),
        findsOneWidget,
      );
      expect(
        find.text('صورة ناتجة عن تعاون — تخضع للحقوق الموقّعة في الاتفاق.'),
        findsOneWidget,
      );
      expect(find.text('عام'), findsNothing);
      expect(find.textContaining('حجاب'), findsNothing);
    },
  );

  testWidgets(
    'AT-07 model profile shows badges without hijab/sensitive fields',
    (tester) async {
      final repo = _FakeModelProfileRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [modelProfileRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ModelProfileScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تم توثيق الصورة فقط'), findsOneWidget);
      expect(find.textContaining('حجاب'), findsNothing);
      expect(find.textContaining('الهوية موثقة'), findsNothing);
    },
  );
}
