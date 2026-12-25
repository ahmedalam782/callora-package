import 'package:flutter_test/flutter_test.dart';
import 'package:callora/src/utils/close_own_route.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late GlobalKey<NavigatorState> navigator;
  final screens = <String, BuildContext>{};

  Future<void> open(WidgetTester tester, String name) async {
    navigator.currentState!.push(MaterialPageRoute(
      builder: (context) {
        screens[name] = context;
        return Scaffold(body: Text(name));
      },
    ));
    await tester.pumpAndSettle();
  }

  Future<void> start(WidgetTester tester) async {
    navigator = GlobalKey<NavigatorState>();
    screens.clear();
    await tester.pumpWidget(MaterialApp(
      navigatorKey: navigator,
      home: Builder(builder: (context) {
        screens['home'] = context;
        return const Scaffold(body: Text('home'));
      }),
    ));
  }

  testWidgets('a covered screen closes itself, not the one on top',
      (tester) async {
    await start(tester);
    await open(tester, 'old call');
    await open(tester, 'new call');

    closeOwnRoute(screens['old call']!);
    await tester.pumpAndSettle();

    expect(find.text('new call'), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the screen on top closes as before', (tester) async {
    await start(tester);
    await open(tester, 'call');

    closeOwnRoute(screens['call']!);
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('the first screen of the app stays', (tester) async {
    await start(tester);

    closeOwnRoute(screens['home']!);
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });
}
