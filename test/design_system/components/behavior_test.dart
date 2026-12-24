import 'package:beauty/app/app.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/components/status_pills.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.light(),
  locale: const Locale('ar'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: appLocalizationDelegates,
  home: Scaffold(body: child),
);

Env _env(String flavor) => Env(
  flavor: flavor,
  supabaseUrl: 'https://example.invalid',
  supabasePublishableKey: 'placeholder',
  functionsUrl: 'https://example.invalid/functions/v1',
  linkDomain: 'example.invalid',
);

void main() {
  testWidgets('canonical and unknown statuses use Arabic locale text', (
    tester,
  ) async {
    final booked = PillStatus.fromCode(BookingStatus.values, 'CONFIRMED');
    final unknown = PillStatus.fromCode(BookingStatus.values, 'UNRECOGNIZED');
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            BookingStatusPill(status: booked),
            BookingStatusPill(status: unknown),
            const CastingStatusPill(
              status: CastingStatus.published,
              filled: true,
            ),
          ],
        ),
      ),
    );
    expect(find.text('حجز مؤكد'), findsOneWidget);
    expect(find.text('الحالة غير معروفة'), findsOneWidget);
    expect(find.text('اكتمل العدد'), findsOneWidget);
  });

  testWidgets('OTP accepts pasted Arabic digits and keeps its visible label', (
    tester,
  ) async {
    String? code;
    await tester.pumpWidget(
      _app(OtpField(label: 'رمز التأكيد', onChanged: (value) => code = value)),
    );
    await tester.enterText(find.byType(TextField), '١٢ ٣٤٥٦ ٧');
    await tester.pump();
    expect(code, '123456');
    expect(find.text('رمز التأكيد'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).textDirection,
      TextDirection.ltr,
    );
  });

  testWidgets(
    'AsyncStateView presents an explicit state without reading stale data',
    (tester) async {
      final built = <String>[];
      var retries = 0;
      for (final status in AsyncViewStatus.values) {
        await tester.pumpWidget(
          _app(
            AsyncStateView<String>(
              status: status,
              data: 'visible only when data',
              onRetry: () => retries++,
              lowEnd: true,
              dataBuilder: (_, value) {
                built.add(value);
                return Text(value);
              },
            ),
          ),
        );
        expect(
          find.text('visible only when data'),
          status == AsyncViewStatus.data ? findsOneWidget : findsNothing,
        );
        if (status == AsyncViewStatus.error) {
          await tester.tap(find.text('حاولي مرة أخرى'));
          await tester.pump();
        }
      }
      expect(built, ['visible only when data']);
      expect(retries, 1);
    },
  );

  testWidgets('confirm dialog requires a reason and back dismisses the sheet', (
    tester,
  ) async {
    String? reason;
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => Column(
            children: [
              AppButton(
                label: 'تأكيد العملية',
                onPressed: () async {
                  reason = await ConfirmDialog.show(
                    context,
                    title: 'التأكيد',
                    message: 'هل تريدين المتابعة؟',
                    confirmLabel: 'حفظ',
                    cancelLabel: 'إلغاء',
                    reasonLabel: 'السبب',
                  );
                },
              ),
              AppButton(
                label: 'عرض النافذة',
                onPressed: () {
                  AppBottomSheet.show<void>(
                    context,
                    title: 'تفاصيل',
                    child: const Text('محتوى'),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('تأكيد العملية'));
    await tester.pumpAndSettle();
    final save = find.widgetWithText(AppButton, 'حفظ');
    expect(tester.widget<AppButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextField), '  سبب الاختبار  ');
    await tester.pump();
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(reason, 'سبب الاختبار');
    await tester.tap(find.text('عرض النافذة'));
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(AppBottomSheet), findsNothing);
  });

  testWidgets('AppToast sends an RTL accessibility announcement', (
    tester,
  ) async {
    final events = <Object?>[];
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      (message) async {
        events.add(message);
        return null;
      },
    );
    addTearDown(
      () => messenger.setMockDecodedMessageHandler<Object?>(
        SystemChannels.accessibility,
        null,
      ),
    );
    await tester.pumpWidget(
      _app(
        Builder(
          builder: (context) => AppButton(
            label: 'إظهار التنبيه',
            onPressed: () =>
                AppToast.show(context, 'تم الحفظ', tone: AppToastTone.success),
          ),
        ),
      ),
    );
    await tester.tap(find.text('إظهار التنبيه'));
    await tester.pump();
    expect(find.text('تم الحفظ'), findsOneWidget);
    expect(
      events.whereType<Map<Object?, Object?>>(),
      contains(containsPair('type', 'announce')),
    );
  });

  testWidgets('only the dev flavor has a catalog entry or a named route', (
    tester,
  ) async {
    final routes = <String, WidgetBuilder>{
      '/design-system': (_) => const Scaffold(body: Text('Catalog body')),
    };
    for (final flavor in ['dev', 'staging', 'prod']) {
      await tester.pumpWidget(
        App(key: ValueKey(flavor), env: _env(flavor), devRoutes: routes),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('حسابي'));
      await tester.pumpAndSettle();
      final link = find.text('كتالوج المكوّنات');
      if (flavor == 'dev') {
        await tester.scrollUntilVisible(
          link,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(link);
        await tester.pumpAndSettle();
        expect(find.text('Catalog body'), findsOneWidget);
      } else {
        expect(link, findsNothing);
        expect(
          () =>
              Navigator.of(tester.element(find.byType(Scaffold).first))
                  .pushNamed('/design-system'),
          throwsFlutterError,
        );
      }
    }
  });
}
