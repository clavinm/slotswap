import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/main.dart' as app;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('live Home, search, filters and paged marketplace', (
    tester,
  ) async {
    expect(const String.fromEnvironment('SLOTSWAP_API_ORIGIN'), isNotEmpty);
    final prefs = SharedPreferencesAsync();
    await prefs.setBool('slotswap.onboarding.completed.v1', true);
    await prefs.setStringList('slotswap.neighbourhoods.v1', ['Mangaluru']);
    app.main();
    await tester.pumpAndSettle();
    if (Platform.isAndroid) {
      await binding.convertFlutterSurfaceToImage();
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await binding.takeScreenshot(name);
    }

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> searchFor(String value) async {
      final field = find.byType(TextField);
      await tester.showKeyboard(field);
      tester.testTextInput.enterText(value);
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, value);
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }

    final count = find.textContaining(RegExp(r'^\d+ openings?$'));
    expect(find.text('Find your thing'), findsOneWidget);
    expect(find.text('Sports courts'), findsOneWidget);
    await capture('01-home');
    await tap(find.text('Explore'));
    expect(count, findsOneWidget);
    final scroll = tester
        .widget<CustomScrollView>(find.byType(CustomScrollView))
        .controller!;
    final pane = find
        .descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        )
        .first;

    final loadMore = find.text('Load more openings');
    await tester.scrollUntilVisible(loadMore, 400, scrollable: pane);
    final firstExtent = scroll.position.maxScrollExtent;
    await tap(loadMore);
    expect(scroll.position.maxScrollExtent, greaterThan(firstExtent));
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    await capture('02-explore');

    await searchFor('Cobalt');
    await tap(find.widgetWithText(ChoiceChip, 'Sports courts'));
    await tap(find.text('Filters'));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Lowest price'));
    await capture('03-filters');
    await tap(find.text('Show openings'));
    expect(find.text('Lowest price'), findsOneWidget);
    await tap(find.byTooltip('Grid view'));
    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    final cobalt = find.text('Cobalt Sports courts');
    expect(cobalt, findsWidgets);
    await capture('04-grid');
    await tap(cobalt.first);
    expect(find.text('View on SlotSwap web'), findsOneWidget);
    await capture('05-opening');
    Navigator.pop(tester.element(find.text('View on SlotSwap web')));
    await tester.pumpAndSettle();

    await tap(find.byTooltip('Clear search'));
    // The native keyboard connection can be recreated when a sheet closes.
    // Submit this fixture through the field independently of that connection.
    final field = tester.widget<TextField>(find.byType(TextField));
    const unmatched = 'no openings for this integration fixture';
    field.controller!.text = unmatched;
    field.onSubmitted!(unmatched);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('0 openings'), findsOneWidget);
    expect(find.text('No matching openings'), findsOneWidget);
    await capture('06-empty');
    await tap(find.text('Clear all filters'));
    expect(find.text('No matching openings'), findsNothing);
    expect(count, findsOneWidget);
  });
}
