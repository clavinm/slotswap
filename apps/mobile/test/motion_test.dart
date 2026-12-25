import 'package:slotswap_mobile/shared/bolt_mark.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/shared/design.dart';
import 'package:slotswap_mobile/features/customer/appearance_transition.dart';
import 'package:slotswap_mobile/shared/motion.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'appearance waits for Save and respects reduced motion ($reduced)',
      (tester) async {
        final saved = <ThemeMode>[];
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => presentAppearance(context, ThemeMode.light, (
                    choice,
                  ) async {
                    saved.add(choice);
                  }),
                  child: const Text('Appearance'),
                ),
              ),
            ),
          ),
        );
        Future<void> selectDark() async {
          await tester.tap(find.text('Appearance'));
          await tester.pumpAndSettle();
          await tester.tap(find.text('Dark theme'));
          await tester.pump();
        }

        await selectDark();
        await tester.tap(find.byTooltip('Close'));
        await tester.pumpAndSettle();
        expect(saved, isEmpty);
        await selectDark();
        expect(saved, isEmpty);
        await tester.tap(find.text('Save preference'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();
        expect(
          find.text('Switching to dark mode'),
          reduced ? findsNothing : findsOneWidget,
        );
        await tester.pumpAndSettle();
        expect(saved, [ThemeMode.dark]);
        expect(find.text('Switching to dark mode'), findsNothing);
      },
    );
  }
  testWidgets('iOS edge swipe works with reduced-motion routes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: slotTheme(Brightness.light)
            .copyWith(platform: TargetPlatform.iOS),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('Venue details')),
                ),
              ),
              child: const Text('Open venue'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open venue'));
    await tester.pumpAndSettle();
    expect(find.text('Venue details'), findsOneWidget);
    final venuePosition = tester.getTopLeft(find.text('Venue details'));
    final swipe = await tester.startGesture(const Offset(2, 260));
    await swipe.moveBy(const Offset(40, 0));
    await tester.pump();
    await swipe.moveBy(const Offset(600, 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Venue details')), venuePosition);
    await swipe.up();
    await tester.pumpAndSettle();
    expect(find.text('Open venue'), findsOneWidget);
    expect(find.text('Venue details'), findsNothing);
  });

  test('bundled hero and gallery images share a handset-sized cache entry', () {
    expect(
      photoDecodeWidth(
        const BoxConstraints.tightFor(width: 350, height: 170),
        3,
        bundled: true,
      ),
      848,
    );
    expect(
      photoDecodeWidth(
        const BoxConstraints.tightFor(width: 420, height: 240),
        3,
        bundled: true,
      ),
      848,
    );
  });

  test(
    'nearby sizes share image cache tiers and larger decodes are bounded',
    () {
      expect(
        photoDecodeWidth(
          const BoxConstraints.tightFor(width: 64, height: 70),
          3,
        ),
        512,
      );
      expect(
        photoDecodeWidth(
          const BoxConstraints.tightFor(width: 120, height: 68),
          3,
        ),
        512,
      );
      expect(
        photoDecodeWidth(
          const BoxConstraints.tightFor(width: 390, height: 238),
          3,
        ),
        1536,
      );
      expect(
        photoDecodeWidth(
          const BoxConstraints.tightFor(width: 1024, height: 600),
          3,
        ),
        1536,
      );
    },
  );

  for (final reduced in [false, true]) {
    testWidgets(
      'motion and haptics follow the accessibility setting ($reduced)',
      (tester) async {
        final feedback = <String>[];
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'HapticFeedback.vibrate') {
              feedback.add(call.method);
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        var value = '₹399';
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: child!,
            ),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => Column(
                  children: [
                    MotionEntrance(
                      child: MotionValue(
                        child: Text(value, key: ValueKey(value)),
                      ),
                    ),
                    const MotionProgress('Processing', compact: true),
                    TextButton(
                      onPressed: () {
                        selectionFeedback(context);
                        setState(() => value = '₹349');
                      },
                      child: const Text('Select'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        expect(
          tester.widget<Opacity>(find.byType(Opacity)).opacity,
          reduced ? 1 : .68,
        );
        await tester.pump(const Duration(milliseconds: 130));
        expect(
          tester.widget<BoltMark>(find.byType(BoltMark)).sheen,
          reduced ? equals(0) : greaterThan(0),
        );
        await tester.tap(find.text('Select'));
        await tester.pump();
        expect(find.text('₹349'), findsOneWidget);
        expect(find.text('₹399'), reduced ? findsNothing : findsOneWidget);
        expect(feedback.length, reduced ? 0 : 1);
        // Remove the busy indicator before settling, as a genuine payment result would.
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
}
