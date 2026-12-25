import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/main.dart' as app;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('first launch and real Better Auth account journey', (
    tester,
  ) async {
    const configured = String.fromEnvironment('SLOTSWAP_API_ORIGIN');
    expect(
      configured.isNotEmpty,
      isTrue,
      reason: 'Use the isolated SlotSwap test server.',
    );
    final prefs = SharedPreferencesAsync();
    await prefs.remove('slotswap.onboarding.completed.v1');
    await prefs.remove('slotswap.neighbourhoods.v1');
    await prefs.remove('slotswap.locations.v2');
    app.main();
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      await binding.takeScreenshot(name);
      expect(tester.takeException(), isNull);
    }

    Future<void> tapText(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    Future<void> fill(String key, String text) async {
      await tester.enterText(find.byKey(ValueKey(key)), text);
      await tester.pumpAndSettle();
    }

    Future<void> restart() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      app.main();
      await tester.pumpAndSettle();
    }

    await capture('01-onboarding');
    await tapText('Skip');
    expect(find.text('Select a location'), findsOneWidget);
    await capture('02-neighbourhoods');
    await tapText('Kadri');
    expect(find.text('Kadri'), findsOneWidget);
    expect(await prefs.getBool('slotswap.onboarding.completed.v1'), isTrue);
    await tapText('Explore');
    expect(find.text('Kadri'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+ openings?$')), findsOneWidget);

    await tapText('Account');
    await tapText('Sign in');
    await capture('03-phone-sign-in');
    const phone = String.fromEnvironment('SLOTSWAP_TEST_PHONE');
    const code = String.fromEnvironment('SLOTSWAP_TEST_OTP');
    expect(
      phone,
      isNotEmpty,
      reason: 'Configure a fictional Firebase test number.',
    );
    expect(code.length, 6);
    await fill('auth-phone', phone);
    await tapText('Continue');
    await capture('04-otp');
    await fill('auth-sms-code', code);
    await restart();
    await tapText('Account');
    final logout = find.text('Log out');
    await tester.scrollUntilVisible(
      logout,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tapText('Log out');
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('Log out')),
    );
    await tester.pumpAndSettle();
    await restart();
    await tapText('Account');
    expect(find.text('Sign in'), findsOneWidget);
    if (const bool.fromEnvironment('SLOTSWAP_VERIFY_GEO')) {
      await tapText('Home');
      await tapText('Kadri');
      await tapText('Bejai');
      await tapText('Bejai');
      await tapText('Use current location');
      final picker = find.text('Select a location');
      for (
        var attempt = 0;
        attempt < 100 && picker.evaluate().isNotEmpty;
        attempt++
      ) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (picker.evaluate().isNotEmpty) {
        await capture('06-location-fallback');
        fail('The injected simulator position did not select a neighbourhood.');
      }
      expect(
        (await prefs.getStringList('slotswap.locations.v2'))?.isNotEmpty,
        isTrue,
      );
    }
  });
}
