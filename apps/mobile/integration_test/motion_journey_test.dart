import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/main.dart' as app;

const _capture = bool.fromEnvironment('SLOTSWAP_CAPTURE_MOTION');

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('record frames for the SlotSwap preview booking path', (
    tester,
  ) async {
    final prefs = SharedPreferencesAsync();
    await prefs.setBool('slotswap.onboarding.completed.v1', true);
    await prefs.setStringList('slotswap.neighbourhoods.v1', ['Mangaluru']);
    await prefs.setString('slotswap.appearance.v1', 'light');
    app.main();
    await tester.pumpAndSettle();
    if (_capture && Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      expect(finder, findsWidgets);
      final target = finder.first;
      if (target.hitTestable().evaluate().isEmpty) {
        await Scrollable.ensureVisible(tester.element(target), alignment: .48);
        await tester.pumpAndSettle();
      }
      await tester.tap(target.hitTestable());
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      expect(tester.takeException(), isNull);
      if (_capture) await binding.takeScreenshot(name);
    }

    Future<void> book(String prefix) async {
      await tap(find.text('Explore'));
      final scroll = find.byType(CustomScrollView).first;
      await tester.drag(scroll, const Offset(0, -220));
      await tester.pumpAndSettle();
      await tester.drag(scroll, const Offset(0, 220));
      await tester.pumpAndSettle();
      await tap(find.text('Clayline Tennis Club'));
      await tap(find.text('Choose a time'));
      await tap(find.text('6:00 PM'));
      await capture('$prefix-slots');
      await tap(find.text('Continue'));
      await capture('$prefix-checkout');
      await tap(find.text('Proceed to payment'));
      await tap(find.text('Pay in demo'));
      await capture('$prefix-confirmation');
      expect(find.text('QR preview only'), findsOneWidget);
      await tap(find.text('Back to home'));
    }

    if (_capture) {
      await book('01-default');
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await tester.pumpAndSettle();
      expect(
        MediaQuery.disableAnimationsOf(tester.element(find.text('Explore'))),
        isTrue,
      );
      await book('02-reduced');
    } else {
      final timings = <FrameTiming>[];
      void record(List<FrameTiming> frames) => timings.addAll(frames);
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      binding.addTimingsCallback(record);
      try {
        for (var run = 0; run < 3; run++) {
          await book('benchmark');
        }
        await Future<void>.delayed(const Duration(milliseconds: 1300));
      } finally {
        binding.removeTimingsCallback(record);
      }
      expect(timings.length, greaterThan(10));
      binding.reportData = {
        'mode': kProfileMode ? 'profile' : 'debug',
        'frames': [
          for (final frame in timings)
            {
              'build_us': frame.buildDuration.inMicroseconds,
              'raster_us': frame.rasterDuration.inMicroseconds,
              'total_us': frame.totalSpan.inMicroseconds,
            },
        ],
        'image_cache_bytes':
            PaintingBinding.instance.imageCache.currentSizeBytes,
        'image_cache_entries': PaintingBinding.instance.imageCache.currentSize,
      };
    }
  });
}
