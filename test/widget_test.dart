import 'package:flutter_test/flutter_test.dart';
import 'package:miniappforge/app.dart';
import 'package:miniappforge/services/library_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('home screen renders library + templates', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final store = LibraryStore(prefs);
    await store.load();

    await tester.pumpWidget(MiniAppForgeApp(store: store));
    await tester.pumpAndSettle();

    expect(find.text('MiniAppForge'), findsWidgets);
    expect(find.text('MY MINI-APPS'), findsOneWidget);
    expect(find.text('TEMPLATES'), findsOneWidget);
    expect(find.text('Bio Link Hub'), findsOneWidget);
    expect(find.text('Cozy Menu'), findsOneWidget);
    expect(find.text('Daily Tracker'), findsOneWidget);
  });
}
