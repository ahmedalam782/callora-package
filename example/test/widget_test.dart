import 'package:callora_example/api.dart';
import 'package:callora_example/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the server URL loses its trailing slashes', () {
    expect(normalizeServer(' https://x.test// '), 'https://x.test');
  });

  testWidgets('signed out, the app asks for server, user and password',
      (tester) async {
    await tester.pumpWidget(const ExampleApp());
    expect(find.text('Server URL'), findsOneWidget);
    expect(find.text('Test password'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
