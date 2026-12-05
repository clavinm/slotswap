import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/app/launch_screen.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:slotswap_mobile/core/storage/setup_preferences.dart';
import 'package:slotswap_mobile/app/preview_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('capture the SlotSwap preview journey', (tester) async {
    await SharedPreferencesAsync().setString(
      'slotswap.appearance.v1',
      'system',
    );
    await SharedPreferencesAsync().setBool(
      'slotswap.onboarding.completed.v1',
      true,
    );
    await SharedPreferencesAsync().remove('slotswap.neighbourhoods.v1');
    // Hold the real preferences read in the capture harness so the simulator
    // can rasterize the launch artwork before routing completes.
    final release = Completer<void>();
    runApp(
      ProviderScope(
        overrides: [
          setupPreferencesProvider.overrideWith((ref) async {
            final setup = await ref.watch(setupStoreProvider).read();
            await release.future;
            return setup;
          }),
        ],
        child: const SlotSwapPreview(),
      ),
    );
    await tester.pump();
    expect(find.byType(LaunchScreen), findsOneWidget);
    if (Platform.isAndroid) await binding.convertFlutterSurfaceToImage();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 55));
    }
    await binding.takeScreenshot('00-launch');
    release.complete();
    await tester.pumpAndSettle();

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      await binding.takeScreenshot(name);
      expect(tester.takeException(), isNull);
      if (const bool.fromEnvironment('SLOTSWAP_QA_BOTH_THEMES') &&
          !name.endsWith('-dark') &&
          (name == '02-category' || name.compareTo('02-explore') >= 0)) {
        final previous = tester.platformDispatcher.platformBrightness;
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        await binding.takeScreenshot('$name-dark');
        expect(tester.takeException(), isNull);
        tester.platformDispatcher.platformBrightnessTestValue = previous;
        await tester.pumpAndSettle();
      }
      if (const bool.fromEnvironment('SLOTSWAP_RECORD_JOURNEY') &&
          name.compareTo('06-confirmation') <= 0) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 2)),
        );
      }
    }

    await capture('01-home');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await capture('01-home-dark');
    await tester.tap(find.bySemanticsLabel('Search courts, salons and more'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Clay');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await capture('02-search');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    await capture('02-search-dark');
    await tester.tap(find.widgetWithText(ListTile, 'Clayline Tennis Club'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    await capture('02-explore');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Sports courts'));
    await capture('02-category');

    await tester.tap(find.text('Clayline Tennis Club').first);
    await capture('03-venue');

    await tester.tap(find.text('Choose a time'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('6:00 PM'));
    await tester.tap(find.text('6:00 PM'));
    await capture('04-slots');

    await tester.tap(find.text('Continue'));
    await capture('05-checkout');

    await tester.tap(find.text('Proceed to payment'));
    await capture('05-methods');
    await tester.tap(find.text('Pay in demo'));
    await capture('06-confirmation');
    expect(find.text('QR preview only'), findsOneWidget);

    await tester.ensureVisible(find.text('View sample booking'));
    await tester.tap(find.text('View sample booking'));
    await tester.pumpAndSettle();
    await capture('10-bookings');
    await tester.tap(find.text('View sample ticket'));
    await capture('14-reopened-ticket');
    await tester.tap(find.byTooltip('Close confirmation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await capture('11-account');
    await tester.tap(find.text('Preview onboarding'));
    await capture('07-onboarding');
    await tester.tap(find.text('Continue'));
    await capture('08-onboarding');
    await tester.tap(find.text('Continue'));
    await capture('09-onboarding');
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.text('Preview onboarding'), findsOneWidget);

    await tester.tap(find.text('Mangaluru'));
    await capture('12-neighbourhoods');
    await tester.tap(find.text('Kadri').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Filters'));
    await capture('13-filters');
    await tester.ensureVisible(find.text('Sat, 5 Dec'));
    await tester.tap(find.text('Sat, 5 Dec'));
    await tester.ensureVisible(find.text('40%'));
    await tester.tap(find.text('40%'));
    await tester.tap(find.text('Show openings'));
    await tester.pumpAndSettle();
    expect(find.text('1 opening in Kadri'), findsOneWidget);
    expect(find.text('Sat, 5 Dec · 6:00 PM'), findsOneWidget);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await capture('15-explore-dark');

    if (const bool.fromEnvironment('SLOTSWAP_VERIFY_CONNECTION')) {
      tester.platformDispatcher.clearPlatformBrightnessTestValue();
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Connection diagnostics'));
      await tester.pumpAndSettle();
      expect(find.text('Database connected'), findsOneWidget);
      expect(find.text('Redis connected'), findsOneWidget);
      await capture('16-connection');

      await tester.runAsync(() async {
        const storage = FlutterSecureStorage();
        const key = 'slotswap.m2-verification.fixture';
        try {
          await storage.write(key: key, value: 'simulator-fixture');
          expect(await storage.read(key: key), 'simulator-fixture');
        } finally {
          await storage.delete(key: key);
        }
      });
    }
  });
}
