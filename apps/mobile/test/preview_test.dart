import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:slotswap_mobile/shared/design.dart';

import 'support/preview.dart';

import 'package:slotswap_mobile/features/discovery/catalogue_search.dart';

void main() {
  test(
    'search suggests catalogue names for typos and prioritizes prefixes',
    () {
      expect(catalogueSuggestions('tenis', ['Clayline Tennis Club']), [
        'Clayline Tennis Club',
      ]);
      expect(
        catalogueSuggestions('tennis', [
          'Clayline Tennis Club',
          'Tennis court',
        ]),
        ['Tennis court', 'Clayline Tennis Club'],
      );
      expect(catalogueSuggestions('tn', ['Clayline Tennis Club']), isEmpty);
    },
  );
  testWidgets('search accepts venue and neighbourhood words in either order', (
    tester,
  ) async {
    await tester.pumpWidget(readyPreview());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search courts, salons and more'));
    await tester.pumpAndSettle();
    for (final query in ['kadri tennis', 'TENNIS   Kadri']) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      expect(find.text('1 opening'), findsOneWidget);
    }
  });
  testWidgets('dedicated search can clear recent submissions', (tester) async {
    await tester.pumpWidget(readyPreview());
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Search courts, salons and more'));
    await tester.pumpAndSettle();
    expect(find.text('Search'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'kadri tennis');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Search suggestions'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'kadri tennis'), findsOneWidget);
    await tester.tap(find.text('Clear history'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'kadri tennis'), findsNothing);
    expect(find.text('Suggested searches'), findsOneWidget);
  });
  test('formats whole rupees in Indian digit groups', () {
    expect(money(123456), '₹1,23,456');
    expect(money(-1500), '-₹1,500');
  });

  testWidgets('home search focuses Explore and can clear a search', (
    tester,
  ) async {
    await tester.pumpWidget(readyPreview());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search courts, salons and more'));
    await tester.pumpAndSettle();

    final search = find.byType(TextField);
    expect(tester.widget<TextField>(search).focusNode!.hasFocus, isTrue);
    await tester.enterText(search, 'unlisted venue');
    await tester.pumpAndSettle();
    expect(find.text('0 openings'), findsOneWidget);
    await tester.tap(find.text('Clear filters'));
    await tester.pumpAndSettle();
    expect(find.text('4 openings'), findsOneWidget);
  });

  testWidgets(
    'Explore carries neighbourhood and appointment filters into the venue',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(readyPreview());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mangaluru'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kadri'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(find.text('2 openings in Kadri'), findsOneWidget);

      await tester.tap(find.byTooltip('Filters'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sat, 5 Dec'));
      await tester.tap(find.text('Sat, 5 Dec'));
      await tester.ensureVisible(find.text('40%'));
      await tester.tap(find.text('40%'));
      await tester.tap(find.text('Show openings'));
      await tester.pumpAndSettle();
      expect(find.text('1 opening in Kadri'), findsOneWidget);
      expect(find.text('Sat, 5 Dec · 6:00 PM'), findsOneWidget);

      await tester.tap(find.text('Clayline Tennis Club'));
      await tester.pumpAndSettle();
      expect(
        find.text('Featured opening · Sat, 5 Dec, 6:00 PM'),
        findsOneWidget,
      );
      await tester.tap(find.text('Choose a time'));
      await tester.pumpAndSettle();
      final selectedDay = tester.widget<Semantics>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Saturday, 5 December',
        ),
      );
      expect(selectedDay.properties.selected, isTrue);
    },
  );

  for (final size in [
    const Size(320, 568),
    const Size(360, 800),
    const Size(390, 844),
    const Size(412, 915),
    const Size(430, 932),
    const Size(768, 1024),
  ]) {
    testWidgets('priority preview journey fits $size', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(readyPreview());
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(find.text('Big plans.\nSmall prices.'), findsOneWidget);
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(find.text('4 openings'), findsOneWidget);
      await tester.tap(find.text('Clayline Tennis Club').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Choose a time'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
            .onPressed,
        isNull,
      );
      final time = find.text('6:00 PM');
      await tester.scrollUntilVisible(
        time,
        85,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(time);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      expect(find.text('Checkout'), findsOneWidget);
      await tester.tap(find.text('Proceed to payment'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pay in demo'));
      await tester.pumpAndSettle();
      expect(find.text('QR preview only'), findsOneWidget);
      await tester.ensureVisible(find.text('View sample booking'));
      await tester.tap(find.text('View sample booking'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('View sample ticket'));
      await tester.pumpAndSettle();
      expect(find.text('Sample ticket'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
