import 'package:flutter_test/flutter_test.dart';
import 'package:igris/main.dart';

void main() {
  testWidgets('Igris shell renders its core navigation', (tester) async {
    await tester.pumpWidget(const IgrisApp());

    expect(find.text('Today'), findsWidgets);
    expect(find.text('Queue'), findsOneWidget);
    expect(find.text('Assistant'), findsOneWidget);
  });
}
