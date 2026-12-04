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
      final field = find.byKey(ValueKey(key));
      await tester.ensureVisible(field);
      final editable = tester.widget<EditableText>(
        find.descendant(of: field, matching: find.byType(EditableText)),
      );
      // Exercise the form and live API independently of the device keyboard.
      editable.controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      await tester.pumpAndSettle();
    }

    Future<void> submit(String text) async {
      final action = find.widgetWithText(FilledButton, text);
      await tester.ensureVisible(action);
      await tester.tap(action);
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
    expect(find.text('Choose a neighbourhood'), findsOneWidget);
    await capture('02-neighbourhoods');
    await tapText('Kadri');
    expect(find.text('Kadri'), findsOneWidget);
    expect(await prefs.getBool('slotswap.onboarding.completed.v1'), isTrue);
    await tapText('Explore');
    expect(find.text('Kadri'), findsOneWidget);
    expect(find.textContaining(RegExp(r'^\d+ openings?$')), findsOneWidget);

    await tapText('Account');
    await tapText('Create an account');
    await capture('03-register');
    final email =
        'mobile-m3-${DateTime.now().microsecondsSinceEpoch}@example.test';
    const password = 'MobileM3TestPassword42';
    await fill('auth-name', 'Mobile Test Customer');
    await fill('auth-email', email);
    await fill('auth-password', password);
    await submit('Create an account');
    expect(find.text('Mobile Test Customer'), findsOneWidget);
    await capture('04-signed-in');

    await restart();
    expect(find.text('Kadri'), findsOneWidget);
    await tapText('Account');
    expect(find.text('Mobile Test Customer'), findsOneWidget);
    await tapText('Sign out');
    expect(find.text('Sign in'), findsOneWidget);

    await tapText('Sign in');
    await capture('05-sign-in');
    await fill('auth-email', email);
    await fill('auth-password', 'WrongFixturePassword42');
    await submit('Sign in');
    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    await fill('auth-password', password);
    final retryField = find.descendant(
      of: find.byKey(const ValueKey('auth-password')),
      matching: find.byType(EditableText),
    );
    expect(
      tester.widget<EditableText>(retryField).controller.text == password,
      isTrue,
      reason: 'The password field should contain the updated fixture input.',
    );
    await submit('Sign in');
    if (find.text('Mobile Test Customer').evaluate().isEmpty) {
      await capture('06-sign-in-retry');
      final feedback = [
        'Email or password is incorrect.',
        'SlotSwap could not open a session. Try signing in again.',
        'Too many requests. Try again shortly.',
        'The app and server origins do not match.',
      ].where((message) => find.text(message).evaluate().isNotEmpty).join(' ');
      fail('The retry did not open the signed-in account. $feedback');
    }

    await tapText('Sign out');
    await restart();
    await tapText('Account');
    expect(find.text('Sign in'), findsOneWidget);
    if (const bool.fromEnvironment('SLOTSWAP_VERIFY_GEO')) {
      await tapText('Home');
      await tapText('Kadri');
      await tapText('Bejai');
      await tapText('Bejai');
      await tapText('Use my location');
      final picker = find.text('Choose a neighbourhood');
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
      expect(find.text('Kadri'), findsOneWidget);
    }
  });
}
