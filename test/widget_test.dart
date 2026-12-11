import 'package:event_go/core/services/local_storage_service.dart';
import 'package:event_go/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  testWidgets('app shows the Event.Go splash screen', (tester) async {
    await tester.pumpWidget(const EventGoApp());

    expect(find.text('Event.Go'), findsOneWidget);
    expect(find.text('Discover. Connect. Experience.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('local storage persists structured app data', () async {
    final storage = LocalStorageService.instance;
    await storage.initialize();
    await storage.saveData('test_records', [
      {'id': 'record-1', 'name': 'Community'},
    ]);

    expect(storage.getData('test_records'), [
      {'id': 'record-1', 'name': 'Community'},
    ]);

    await storage.removeData('test_records');
    expect(storage.getData('test_records'), isEmpty);
  });
}
