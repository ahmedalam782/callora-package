import 'package:callora/callora.dart';
import 'package:callora/src/services/call_app_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final originalDevice = CallAppInfo.deviceLanguage;
  tearDown(() => CallAppInfo.deviceLanguage = originalDevice);

  test('with no language, labels or role the words follow the phone', () {
    final info = CallAppInfo()..configure(followDevice: true);
    CallAppInfo.deviceLanguage = () => 'ar';
    expect(info.language(null), 'ar');
    expect(CallLabels.forLanguage(info.language(null)).accept,
        CallLabels.arabic.accept);

    CallAppInfo.deviceLanguage = () => 'en';
    expect(info.language(null), 'en');
    expect(CallLabels.forLanguage(info.language(null)).accept, 'Accept');
  });

  test('an app that gives its own language keeps control', () {
    final info = CallAppInfo()..configure(languageCode: 'en');
    CallAppInfo.deviceLanguage = () => 'ar';
    expect(info.language(null), 'en');
  });

  testWidgets('the given language wins over the app\'s Localizations',
      (tester) async {
    final key = GlobalKey<NavigatorState>();
    // No Arabic set up in the app: its Localizations say English.
    await tester
        .pumpWidget(MaterialApp(navigatorKey: key, home: const SizedBox()));
    final info = CallAppInfo()..configure(languageCode: 'ar');
    expect(info.language(key), 'ar');
  });

  test('a phone language the package has no words for gives English', () {
    expect(CallLabels.forLanguage('fr').accept, 'Accept');
  });
}
