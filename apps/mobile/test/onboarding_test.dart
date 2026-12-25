import 'package:latlong2/latlong.dart';
import 'package:slotswap_mobile/core/storage/setup_preferences.dart';
import 'package:slotswap_mobile/features/discovery/marketplace.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/features/location/location_picker.dart';

import 'support/app.dart';

void main() {
  testWidgets(
    'first-run guest setup saves the area and subsequent launch goes Home',
    (tester) async {
      final setup = MemorySetupStore(completed: false);
      await tester.pumpWidget(readyApp(setup: setup));
      await tester.pumpAndSettle();
      expect(find.text('Skip'), findsOneWidget);
      await tester.tap(find.text('Skip'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'bej');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.pumpAndSettle();
      expect(find.text('Kadri'), findsNothing);
      await tester.tap(find.text('Bejai'));
      await tester.pumpAndSettle();
      expect(setup.completed, isTrue);
      expect(setup.recent, [testBejai]);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(readyApp(setup: setup));
      await tester.pumpAndSettle();
      expect(find.text('Skip'), findsNothing);
      expect(find.text('Bejai'), findsOneWidget);
      await tester.tap(find.text('Bejai'));
      await tester.pumpAndSettle();
      expect(find.text('RECENT LOCATIONS'), findsOneWidget);
    },
  );

  testWidgets('a denied permission keeps manual selection usable', (
    tester,
  ) async {
    var calls = 0;
    final setup = MemorySetupStore();
    await tester.pumpWidget(
      readyApp(
        setup: setup,
        locate: () async {
          calls++;
          throw const LocationIssue(
            'Location permission is off. Choose an area below.',
          );
        },
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mangaluru'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Use current location'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(
      find.text('Location permission is off. Choose an area below.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Kadri');
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Kadri'));
    await tester.tap(find.widgetWithText(ListTile, 'Kadri'));
    await tester.pumpAndSettle();
    expect(setup.recent.first, testArea);
    expect(find.text('Kadri'), findsOneWidget);
  });

  testWidgets(
    'GPS outside the original service area is kept as the search origin',
    (tester) async {
      final store = MemorySetupStore();
      final gps = place('Current location', const LatLng(13.2153, 74.9682));
      await tester.pumpWidget(readyApp(setup: store, locate: () async => gps));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mangaluru'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use current location'));
      await tester.pumpAndSettle();
      final params = MarketRepository.parameters((
        location: store.recent.first,
        keyword: '',
        omitted: '',
        category: null,
        collection: null,
        filters: defaultMarketFilters,
      ), 1);
      expect(params['lat'], gps.point.latitude);
      expect(params['lng'], gps.point.longitude);
      expect(find.text('Current location'), findsOneWidget);
    },
  );

  testWidgets('guest profile opens phone sign-in directly', (tester) async {
    await tester.pumpWidget(readyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.text('Create an account'), findsNothing);
    expect(find.text('Log out'), findsNothing);
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('auth-phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('auth-email')), findsNothing);
  });
}
