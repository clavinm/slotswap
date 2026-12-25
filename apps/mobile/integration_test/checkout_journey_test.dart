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

    await scope
        .read(authSessionProvider.notifier)
        .authenticate(
          '${const Uuid().v4()}@example.test',
          const Uuid().v4(),
          name: 'Mobile Test Customer',
        );
    if (const bool.fromEnvironment('SLOTSWAP_CAPTURE_DARK')) {
      await capture('00-home-dark');
    }
    await waitFor(find.text('Explore'));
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
    await tap(find.text('Review booking'));
    await waitFor(find.text('Booking offers'));
    await capture('00-booking-offers');
    await tap(find.text('View all coupons ›'));
    await capture('00-coupon-picker');
    final ticket = find.byKey(const ValueKey('SLOT20'));
    await tap(find.descendant(of: ticket, matching: find.text('APPLY')));
    await waitFor(find.text('Yay!'));
    await capture('00-coupon-confirmation');
    await tap(find.text('Yay!'));
    await waitFor(find.text('SLOT20 applied'));
    await capture('00-coupon-applied');
    await tap(find.textContaining('Reserve for'));
    await waitFor(find.text('Review your booking'));
    await capture('00-booking-review');
    await tap(find.text('Proceed to payment'));
    await waitFor(find.text('Payment options'));
    expect(find.text('Test mode'), findsOneWidget);
    expect(find.textContaining('No money is charged'), findsOneWidget);
    final confirm = find.byKey(const Key('payment-tap-confirm'));
    final thumb = find.byKey(const Key('swipe-to-pay-thumb'));
    expect(tester.widget<TextButton>(confirm).onPressed, isNull);
    expect(find.bySemanticsLabel('Pay using Google Pay'), findsOneWidget);
    await tap(find.text('I accept the test checkout terms'));
    await capture('01-payment-upi');
    await tester.drag(thumb, const Offset(85, 0));
    await tester.pumpAndSettle();
    expect(find.text('Payment options'), findsOneWidget);
    await tap(find.text('PhonePe'));
    expect(find.bySemanticsLabel('Pay using PhonePe'), findsOneWidget);
    await capture('02-payment-phonepe');

    Future<void> openSection(String title) async {
      final section = find.text(title);
      if (section.hitTestable().evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          section,
          85,
          scrollable: find.byType(Scrollable).first,
        );
        await Scrollable.ensureVisible(tester.element(section), alignment: .55);
        await tester.pumpAndSettle();
      }
      await tap(section);
    }

    await openSection('Bill details');
    await capture('03-bill');
    if (decline || pending) {
      await tap(confirm);
      await tap(find.text('Go back'));
      await openSection('Test outcome');
      await tap(find.text(decline ? 'Failure' : 'Pending'));
      await tap(confirm);
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      if (const bool.fromEnvironment('SLOTSWAP_CAPTURE_PROCESSING')) {
        await tester.pump(const Duration(milliseconds: 330));
        expect(find.text('Processing test payment'), findsOneWidget);
      }
      if (find.text('Processing test payment').evaluate().isNotEmpty) {
        await binding.takeScreenshot('processing');
      }
      if (decline) {
        await waitFor(find.text('Payment unsuccessful'));
        expect(find.text('Book again'), findsOneWidget);
        expect(find.text('Booking confirmed'), findsNothing);
        await capture('payment-failure');
        return;
      }
      await waitFor(find.text('Payment pending'));
      await capture('payment-pending');
      await tap(find.text('Complete simulated payment'));
    }

    if (!pending) {
      final start = tester.getCenter(thumb);
      final screenWidth = tester.getSize(find.byType(Scaffold).last).width;
      final gesture = await tester.startGesture(start);
      await gesture.moveBy(Offset(screenWidth * .4, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await binding.takeScreenshot('04-swipe-in-progress');
      await gesture.moveBy(Offset(screenWidth * .47, 0));
      await tester.pump();
      if (find.text('Processing test payment').evaluate().isNotEmpty) {
        await tester.pump(const Duration(milliseconds: 120));
        if (find.text('Processing test payment').evaluate().isNotEmpty) {
          await binding.takeScreenshot('05-processing');
        }
      }
      await gesture.up();
    }
    await waitFor(find.text('Booking confirmed'));
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('SLOT20'), findsOneWidget);
    expect(find.text('₹150'), findsOneWidget);
    await tap(find.text('View booking'));
    await waitFor(find.text('Booking confirmed'));
    await capture('04-confirmation');
    if (!const bool.fromEnvironment('SLOTSWAP_REDUCED_MOTION')) {
      await tester.tap(find.text('SLOT20').hitTestable());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 360));
      await binding.takeScreenshot('04-coupon-tab-in-motion');
      await tester.pumpAndSettle();
    }
    await tap(find.text('Back to bookings'));
    await waitFor(find.text('View ticket'));
    await tap(find.text('View ticket'));
    await waitFor(find.byType(QrImageView));
  });
}
