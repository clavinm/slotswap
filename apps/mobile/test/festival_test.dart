import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/app/launch_scenery.dart';
import 'package:slotswap_mobile/shared/design.dart';
import 'package:slotswap_mobile/shared/launch_brand.dart';
import 'package:slotswap_mobile/shared/festival_weather.dart';
import 'package:slotswap_mobile/features/discovery/festival.dart';
import 'package:slotswap_mobile/features/discovery/festival_scene.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List catalogue;
  setUpAll(() async {
    catalogue = jsonDecode(
      await rootBundle.loadString('assets/festivals/catalogue.json'),
    ) as List;
  });
  test(
    'India midnight starts and ends the campaign, including the final day',
    () {
      final event = {
        ...catalogue.first as Map,
        'start': '2026-12-24',
        'end': '2026-12-25',
        'destination': 'Restaurants',
        'headline': 'Winter specials',
        'icon': false,
      };
      Festival? at(String timestamp) =>
          currentFestival([event], catalogue, DateTime.parse(timestamp));
      expect(at('2026-12-23T18:29:59Z'), isNull);
      final first = at('2026-12-23T18:30:00Z')!;
      expect(first.headline, 'Winter specials');
      expect(first.destination, 'Restaurants');
      expect(first.icon, isFalse);
      expect(at('2026-12-25T18:29:59Z'), isNotNull);
      expect(at('2026-12-25T18:30:00Z'), isNull);
    },
  );
  test(
    'disabled, empty and unknown campaigns leave the standard home intact',
    () {
      final day = DateTime.parse(catalogue.first['start']);
      for (final row in [
        {'id': 'unknown'},
        {'enabled': false},
      ]) {
        expect(
          currentFestival(
            [
              {...catalogue.first as Map, ...row},
            ],
            catalogue,
            day,
          ),
          isNull,
        );
      }
      expect(currentFestival([], catalogue, day), isNull);
      expect(currentFestival(catalogue, catalogue, day)!.destination, isNull);
    },
  );
  testWidgets(
    'every theme renders at phone width and the button remains usable with reduced motion',
    (tester) async {
      int taps = 0;
      for (final row in catalogue) {
        final event = currentFestival(
          [row],
          catalogue,
          DateTime.parse(row['start']),
        )!;
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                disableAnimations: true,
                textScaler: TextScaler.linear(1.8),
              ),
              child: Scaffold(
                body: SizedBox(
                  width: 300,
                  height: 218,
                  child: FestivalScene(
                    key: ValueKey(event.id),
                    festival: event,
                    active: true,
                    count: 10,
                    onPressed: () => taps++,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.bySemanticsLabel(event.headline), findsOneWidget);
        await tester.tap(find.text(event.button));
        expect(tester.takeException(), isNull);
      }
      expect(taps, catalogue.length);
    },
  );
  testWidgets(
    'the lantern moves while the headline and booking button stay fixed',
    (tester) async {
      final event = currentFestival(
        catalogue,
        catalogue,
        DateTime.parse(catalogue.first['start']),
      )!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 375,
              height: 220,
              child: FestivalScene(
                festival: event,
                active: true,
                count: 10,
                onPressed: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 700));
      final first = find.text(event.headline.split(' ').first);
      final before = tester.getCenter(first);
      final action = tester.getCenter(find.text(event.button));
      final pendant = find
          .byWidgetPredicate(
            (widget) =>
                widget is Image &&
                (widget.image as AssetImage).assetName.endsWith(
                  '-pendant.webp',
                ),
          )
          .first;
      final origin = tester.getCenter(pendant);
      expect(find.byType(Image), findsNWidgets(6));
      await tester.pump(const Duration(milliseconds: 1000));
      expect(tester.getCenter(first), before);
      expect(tester.getCenter(find.text(event.button)), action);
      expect((tester.getCenter(pendant) - origin).distance, greaterThan(1));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  test('every festival has legible light and dark controls, then resets', () {
    for (final row in catalogue) {
      final event = currentFestival(
        [row],
        catalogue,
        DateTime.parse(row['start']),
      )!;
      for (final brightness in Brightness.values) {
        final theme = slotTheme(brightness, festival: event);
        final normal = slotTheme(brightness);
        final colors = theme.colorScheme;
        expect(colors.primary, isNot(normal.colorScheme.primary));
        expect(
          theme.scaffoldBackgroundColor,
          isNot(normal.scaffoldBackgroundColor),
        );
        final lum = [
          colors.primary.computeLuminance(),
          colors.onPrimary.computeLuminance(),
        ]..sort();
        expect(
          (lum.last + .05) / (lum.first + .05),
          greaterThanOrEqualTo(4.5),
          reason: event.name,
        );
      }
    }
    expect(slotTheme(Brightness.light).colorScheme.primary, Brand.primary);
  });

  testWidgets(
    'seasonal launch, deals and category windows share the schedule and keep their own actions',
    (tester) async {
      var taps = 0;
      for (final row in catalogue) {
        final event = currentFestival(
          [row],
          catalogue,
          DateTime.parse(row['start']),
        )!;
        Widget frame(Widget child) => FestivalScope(
          festival: event,
          child: MaterialApp(
            theme: slotTheme(Brightness.light, festival: event),
            home: Scaffold(
              body: Center(
                child: SizedBox(width: 320, height: 260, child: child),
              ),
            ),
          ),
        );
        await tester.pumpWidget(
          frame(
            Stack(
              fit: StackFit.expand,
              children: [
                LaunchScenery(event: event, progress: .82),
                const Center(child: BrandReveal(progress: .82)),
              ],
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(LaunchScenery), findsOneWidget);
        expect(find.text('slotswap.'), findsOneWidget);
        expect(tester.takeException(), isNull);
        for (final photo in <String?>[null, 'badminton']) {
          final title = photo == null
              ? 'Big plans.\nSmall prices.'
              : 'Hit the court';
          final action = photo == null ? 'Explore deals' : 'Find courts';
          await tester.pumpWidget(
            frame(
              FestivalScene(
                festival: event,
                active: true,
                count: 10,
                index: photo == null ? 1 : 2,
                promotion: (
                  headline: title,
                  detail: photo == null
                      ? 'Good things come last minute.'
                      : null,
                  photo: photo,
                  label: action,
                ),
                onPressed: () => taps++,
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 650));
          expect(find.bySemanticsLabel(title), findsOneWidget);
          expect(
            find.byType(Photo),
            photo == null ? findsNothing : findsOneWidget,
          );
          expect(
            find.byWidgetPredicate(
              (w) =>
                  w is CustomPaint &&
                  w.painter is FestivalWeather &&
                  (w.painter as FestivalWeather).event == event,
            ),
            findsOneWidget,
          );
          await tester.tap(find.text(action));
          expect(tester.takeException(), isNull);
        }
      }
      expect(taps, catalogue.length * 2);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: BrandReveal(progress: 1))),
      );
      expect(find.byType(Image), findsNothing);
    },
  );
}
