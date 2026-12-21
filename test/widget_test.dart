import 'package:flutter_test/flutter_test.dart';
import 'package:eventgo_2/main.dart';

void main() {
  testWidgets('Event.Go app starts successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const EventGoApp());

    expect(find.text('Event.Go'), findsOneWidget);
  });
}
