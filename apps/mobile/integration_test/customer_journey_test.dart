import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slotswap_mobile/features/auth/auth_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/features/discovery/marketplace.dart';
import 'package:slotswap_mobile/main.dart' as app;
import 'package:uuid/uuid.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'native account, booking history, saved venues, Slot Alerts and inbox',
    (tester) async {
      expect(const String.fromEnvironment('SLOTSWAP_API_ORIGIN'), isNotEmpty);
      final prefs = SharedPreferencesAsync();
      await prefs.setBool('slotswap.onboarding.completed.v1', true);
      await prefs.setStringList('slotswap.neighbourhoods.v1', ['Mangaluru']);
      await prefs.setString('slotswap.appearance.v1', 'system');
      app.main();
      await tester.pumpAndSettle();
      if (Platform.isAndroid) {
        await binding.convertFlutterSurfaceToImage();
        await tester.pumpAndSettle();
      }

      Future<void> waitFor(Finder finder) async {
        for (var i = 0; i < 250 && finder.evaluate().isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(finder, findsWidgets);
      }

      Future<void> tap(Finder finder) async {
        await waitFor(finder);
        if (finder.hitTestable().evaluate().isEmpty) {
          await Scrollable.ensureVisible(
            tester.element(finder.first),
            alignment: .48,
          );
          await tester.pumpAndSettle();
        }
        expect(finder.hitTestable(), findsWidgets);
        await tester.tap(finder.hitTestable().first);
        await tester.pumpAndSettle();
      }

      Future<void> waitForFeedback() async {
        for (
          var i = 0;
          i < 90 && find.byType(SnackBar).evaluate().isNotEmpty;
          i++
        ) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      Future<void> capture(String name) async {
        await waitForFeedback();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await binding.takeScreenshot(name);
      }

      Future<void> fill(
        String key,
        String value, {
        bool interactive = false,
      }) async {
        final field = find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(EditableText),
        );
        if (interactive) {
          await tester.enterText(field, value);
        } else {
          tester.widget<EditableText>(field).controller.text = value;
        }
        await tester.pump();
      }

      Future<void> back() async {
        await tester.pageBack();
        await tester.pumpAndSettle();
      }

      Future<void> signOut() async {
        final action = find.text('Log out');
        if (action.hitTestable().evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            action,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tap(action);
        await waitFor(find.text('Sign in'));
      }

      await tap(find.text('Account'));
      await waitFor(
        find.byWidgetPredicate(
          (widget) =>
              (widget is Text && widget.data == 'Sign in') ||
              (widget is Tooltip &&
                  widget.message == 'Edit personal information'),
        ),
      );
      if (find.byTooltip('Edit personal information').evaluate().isNotEmpty) {
        await signOut();
      }
      final container = ProviderScope.containerOf(
        tester.element(find.byType(MaterialApp)),
      );
      await container
          .read(authSessionProvider.notifier)
          .authenticate(
            '${const Uuid().v4()}@example.test',
            const Uuid().v4(),
            name: 'Mobile Test Customer',
          );
      await waitFor(find.text('Mobile Test Customer'));

      await tap(find.text('Explore'));
      final search = tester.widget<TextField>(find.byType(TextField));
      search.controller!.text = 'Terrace Sports';
      search.onSubmitted!('Terrace Sports');
      await tester.pumpAndSettle();
      await tap(find.text('Terrace Sports Club').first);
      await waitFor(find.text('Choose a time'));
      await tap(find.byTooltip('Save venue'));
      await waitFor(find.byTooltip('Remove saved venue'));

      await tap(find.text('Choose a time'));
      await waitFor(find.text('Day at a glance'));
      final appointment = find.text(Platform.isAndroid ? '1:00 PM' : '5:00 PM');
      if (appointment.hitTestable().evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          appointment,
          150,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await tap(appointment);
      await tap(find.text('Review booking'));
      await waitFor(find.text('Booking offers'));
      await tap(find.textContaining('Reserve for'));
      await waitFor(find.text('Review your booking'));
      await tap(find.text('Proceed to payment'));
      await waitFor(find.text('Payment options'));
      await tap(find.text('I accept the test checkout terms'));
      await tap(find.byKey(const Key('payment-tap-confirm')));
      await tester.tap(find.text('Confirm'));
      await tester.pump();
      await waitFor(find.text('Booking confirmed'));
      await tap(find.text('Back to home'));

      await tap(find.text('Bookings'));
      await waitFor(find.text('View ticket'));
      await capture('01-bookings');
      await tap(find.text('View ticket'));
      await waitFor(find.byType(QrImageView));
      expect(find.byType(QrImageView), findsOneWidget);
      await tap(find.text('Tap for details & more actions'));
      await tap(find.text('Cancel booking'));
      await tap(find.widgetWithText(FilledButton, 'Cancel booking'));
      await waitFor(find.textContaining('Refunded'));
      await back();
      await tap(find.text('Cancelled'));
      await waitFor(find.text('Refunded'));
      await capture('02-cancelled');

      await tap(find.text('Account'));
      await tap(find.byTooltip('Edit personal information'));
      await fill('profile-name', 'Mobile Scout');
      await tap(find.text('Save changes'));
      await waitFor(find.text('Mobile Scout'));
      await tap(find.text('Appearance'));
      await tap(find.text('Dark theme'));
      await tap(find.text('Save preference'));
      expect(
        Theme.of(tester.element(find.text('Mobile Scout'))).brightness,
        Brightness.dark,
      );
      await capture('03-account');
      await tap(find.text('Appearance'));
      await tap(find.text('Light theme'));
      await tap(find.text('Save preference'));

      await tap(find.text('Saved venues'));
      await waitFor(find.text('Terrace Sports Club'));
      await capture('04-saved');
      await tap(find.byTooltip('Remove saved venue'));
      await waitFor(find.text('No saved venues'));
      await back();

      await tap(find.text('Slot Alerts'));
      await tap(find.text('Create alert'));
      await tap(find.text('Select category'));
      await tap(find.text('Sports courts'));
      await waitFor(find.byKey(const ValueKey('alert-locality')));
      await fill('alert-locality', 'Kadri', interactive: Platform.isAndroid);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tap(find.text('Preferred venue'));
      final venueSearch = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Search venues',
      );
      await waitFor(venueSearch);
      tester.widget<TextField>(venueSearch).onSubmitted!('Terrace Sports');
      await tester.pumpAndSettle();
      await tap(find.text('Terrace Sports Club'));
      await tap(find.text('Preferred date'));
      final today = marketToday();
      final day = DateTime(today.year, today.month, today.day + 2);
      final tomorrow = DateTime(today.year, today.month, today.day + 1);
      if (day.month != tomorrow.month) await tap(find.byTooltip('Next month'));
      await tap(find.text('${day.day}'));
      await tap(find.text('OK'));
      final budget = find.byKey(const ValueKey('alert-budget'));
      if (budget.hitTestable().evaluate().isEmpty) {
        await Scrollable.ensureVisible(tester.element(budget), alignment: .45);
        await tester.pumpAndSettle();
      }
      await fill('alert-budget', '900', interactive: Platform.isAndroid);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tap(find.text('Save alert'));
      await waitFor(find.text('Edit alert'));
      await capture('05-alerts');

      await tap(find.text('Matching deals'));
      await waitFor(find.text('Terrace Sports Club'));
      await capture('06-matches');
      await back();
      await tap(find.text('Notifications'));
      await waitFor(find.text('Waitlist match'));
      await capture('07-inbox');
      await tap(find.text('Waitlist match'));
      await waitFor(find.text('Choose a time'));
      await back();
      if (find.text('Mark all as read').evaluate().isNotEmpty) {
        await tap(find.text('Mark all as read'));
      }
      await waitFor(find.text('Activity'));
      await tap(find.byTooltip('Notification preferences'));
      await tap(find.text('Email (simulated)'));
      await tap(find.text('Save preferences'));
      await waitFor(find.text('Notification preferences saved.'));
      await back();
      await back();

      await tap(find.text('Slot Alerts'));
      await tap(find.text('Edit alert'));
      final editBudget = find.byKey(const ValueKey('alert-budget'));
      if (editBudget.hitTestable().evaluate().isEmpty) {
        await Scrollable.ensureVisible(
          tester.element(editBudget),
          alignment: .45,
        );
        await tester.pumpAndSettle();
      }
      await fill('alert-budget', '700', interactive: Platform.isAndroid);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tap(find.text('Save alert'));
      await waitFor(find.text('Up to ₹700'));
      await tap(find.text('Matching deals'));
      await waitFor(find.text('No matching deals right now'));
      await tap(find.text('Active alerts'));
      await tap(find.text('Delete alert'));
      await tap(find.widgetWithText(FilledButton, 'Delete alert'));
      await waitFor(find.text('No active alerts'));
      await back();
      await waitForFeedback();
      await signOut();
    },
  );
}
