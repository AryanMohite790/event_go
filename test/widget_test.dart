import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventgo_2/main.dart';

void main() {
  testWidgets('Event.Go brand background renders', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: EventGoBrandBackground(
          child: Center(child: Text('Event.Go test')),
        ),
      ),
    );

    expect(find.text('Event.Go test'), findsOneWidget);
  });

  testWidgets('Welcome screen shows login and account creation',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      const EventGoAppTestHost(),
    );

    expect(find.text('Event.Go'), findsOneWidget);
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);
  });
}

// A lightweight host that starts at the welcome screen so this widget test
// does not require a live Supabase instance or network credentials.
class EventGoAppTestHost extends StatelessWidget {
  const EventGoAppTestHost({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: WelcomeScreen());
  }
}
