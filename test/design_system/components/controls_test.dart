import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'small buttons keep a 48 dp target and loading blocks activation',
    (tester) async {
      var taps = 0;
      Future<void> render({bool loading = false}) => tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: Center(
              child: AppButton(
                label: 'حفظ',
                size: AppButtonSize.sm,
                onPressed: () => taps++,
                loading: loading,
              ),
            ),
          ),
        ),
      );
      await render();
      final semantics = tester.ensureSemantics();
      try {
        await tester.pump();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      } finally {
        semantics.dispose();
      }
      await tester.tap(find.text('حفظ'));
      expect(taps, 1);
      await render(loading: true);
      await tester.tap(find.byType(AppButton));
      expect(taps, 1);
    },
  );
}
