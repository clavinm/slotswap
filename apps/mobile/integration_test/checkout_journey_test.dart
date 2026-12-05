import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/features/auth/auth_session.dart';
import 'package:slotswap_mobile/main.dart' as app;
import 'package:uuid/uuid.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const pending = bool.fromEnvironment('SLOTSWAP_CAPTURE_PENDING');
  const decline = bool.fromEnvironment('SLOTSWAP_CAPTURE_DECLINE');
  testWidgets('live reservation and simulated payment (decline: $decline)', (
    tester,
  ) async {
    final previousErrorHandler = FlutterError.onError;
    final frameworkErrors = <String>[];
    FlutterError.onError = (details) {
      frameworkErrors.add(details.exceptionAsString());
      previousErrorHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = previousErrorHandler);
    expect(const String.fromEnvironment('SLOTSWAP_API_ORIGIN'), isNotEmpty);
    final prefs = SharedPreferencesAsync();
    await prefs.setString(
      'slotswap.appearance.v1',
      const bool.fromEnvironment('SLOTSWAP_CAPTURE_DARK') ? 'dark' : 'light',
    );
    await prefs.setBool('slotswap.onboarding.completed.v1', true);
    await prefs.setStringList('slotswap.neighbourhoods.v1', ['Mangaluru']);
    if (const bool.fromEnvironment('SLOTSWAP_REDUCED_MOTION')) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
    }
    app.main();
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    if (await scope.read(authSessionProvider.future) != null) {
      await scope.read(authSessionProvider.notifier).logout();
    }

    Future<void> tap(Finder finder) async {
      if (finder.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(finder);
      }
      expect(finder.hitTestable(), findsOneWidget);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> waitFor(Finder finder) async {
      for (var i = 0; i < 220 && finder.evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      if (finder.evaluate().isEmpty) {
        await binding.takeScreenshot('unexpected-checkout-state');
      }
      expect(finder, findsOneWidget);
    }

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: frameworkErrors.join('\n'),
      );
      await binding.takeScreenshot(name);
    }

    Future<void> fill(String key, String value) async {
      final field = find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(EditableText),
      );
      tester.widget<EditableText>(field).controller.text = value;
      await tester.pump();
    }

    if (const bool.fromEnvironment('SLOTSWAP_CAPTURE_DARK')) {
      await capture('00-home-dark');
    }
    await tap(find.text('Explore'));
    final search = tester.widget<TextField>(find.byType(TextField));
    search.controller!.text = 'Terrace Sports';
    search.onSubmitted!('Terrace Sports');
    await tester.pumpAndSettle();
    await tap(find.text('Terrace Sports Club').first);
    await waitFor(find.text('Choose a time'));
    if (const bool.fromEnvironment('SLOTSWAP_CAPTURE_DARK')) {
      await capture('00-live-venue');
    }
    await tap(find.text('Choose a time'));
    await waitFor(find.text('Day at a glance'));
    if (Platform.isAndroid) {
      await tap(find.text('1:00 PM'));
    }
    if (const bool.fromEnvironment('SLOTSWAP_CAPTURE_DARK')) {
      await capture('00-live-slots');
    }
    await tap(find.text('Reserve and pay'));
    if (find.text('Create an account').evaluate().isNotEmpty) {
      await tap(find.text('Create an account').last);
      await fill('auth-name', 'Mobile Test Customer');
      await fill('auth-email', '${const Uuid().v4()}@example.test');
      await fill('auth-password', const Uuid().v4());
      await tap(find.widgetWithText(FilledButton, 'Create an account'));
    }
    await waitFor(find.text('Review your booking'));
    await capture('00-booking-review');
    await tap(find.text('Proceed to payment'));
    await waitFor(find.text('Payment options'));
    expect(find.text('Test mode'), findsOneWidget);
    expect(find.textContaining('No money is charged'), findsOneWidget);
    final payLabel = Platform.isAndroid ? 'Pay ₹1,500' : 'Pay ₹780';
    final pay = find.widgetWithText(FilledButton, payLabel);
    expect(tester.widget<FilledButton>(pay).onPressed, isNull);
    await capture('01-payment-upi');
    if (find.text('Cards').hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text('Cards'),
        110,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tap(find.text('Cards'));
    expect(find.text('Demo debit card •••• 4242'), findsOneWidget);
    await capture('02-payment-card');
    await tap(find.text('I accept the test checkout terms'));
    await tester.scrollUntilVisible(
      find.text('Bill details'),
      90,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await capture('03-bill');
    if (decline || pending) {
      await tester.scrollUntilVisible(
        find.text('Test outcome'),
        110,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(find.text('Test outcome'));
      await tap(find.text(decline ? 'Failure' : 'Pending'));
      await tester.tap(pay);
      await tester.pump();
      if (find.text('Processing test payment').evaluate().isNotEmpty) {
        await binding.takeScreenshot('processing');
      }
      if (decline) {
        await waitFor(find.text('Payment unsuccessful'));
        await capture('payment-failure');
        return;
      }
      await waitFor(find.text('Payment pending'));
      await capture('payment-pending');
      await tap(find.text('Complete simulated payment'));
    }

    if (!pending) await tap(pay);
    await waitFor(find.text('Booking confirmed'));
    await capture('04-confirmation');
    await tap(find.text('Show check-in QR'));
    expect(find.byType(QrImageView), findsOneWidget);
    await tap(find.text('View booking'));
    await waitFor(find.text('Booking confirmed'));
    await tap(find.text('Back to bookings'));
    await waitFor(find.text('View ticket'));
    await tap(find.text('View ticket'));
    await waitFor(find.text('Show check-in QR'));
  });
}
