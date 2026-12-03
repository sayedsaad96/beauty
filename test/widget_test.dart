import 'package:beauty/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Beauty app displays its greeting', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());

    expect(find.text('Hello, Beauty!'), findsOneWidget);
  });
}
