import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalenderman/widgets/urgency_badge.dart';

void main() {
  testWidgets('Urgency badge does not show a done marker for completed items', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UrgencyBadge(
            date: DateTime.now(),
            isDone: true,
            isEvent: true,
          ),
        ),
      ),
    );

    expect(find.text('HEUTE'), findsOneWidget);
    expect(find.text('✓'), findsNothing);
  });
}
