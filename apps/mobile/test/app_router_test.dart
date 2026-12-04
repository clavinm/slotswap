import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/app/preview_app.dart';

void main() {
  testWidgets('Explore keeps its search state after switching tabs', (
    tester,
  ) async {
    await tester.pumpWidget(const SlotSwapPreview());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Clayline');
    await tester.pumpAndSettle();
    expect(find.text('1 opening'), findsOneWidget);

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Clayline'), findsOneWidget);
    expect(find.text('1 opening'), findsOneWidget);
  });

  testWidgets('system Back restores Home from a secondary tab', (tester) async {
    await tester.pumpWidget(const SlotSwapPreview());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Good things come\nlast minute.'), findsOneWidget);
  });

  testWidgets(
    'valid venue links open and incomplete checkout links recover safely',
    (tester) async {
      await tester.pumpWidget(const SlotSwapPreview());
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.text('Explore')));
      router.go('/explore/venue/clayline-tennis/times?day=1');
      await tester.pumpAndSettle();
      expect(find.text('Choose a time'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Choose a time'), findsOneWidget);
      expect(
        find.text('Featured opening · Sat, 5 Dec, 6:00 PM'),
        findsOneWidget,
      );

      router.go('/checkout');
      await tester.pumpAndSettle();
      expect(find.text('Page unavailable'), findsOneWidget);
      await tester.tap(find.text('Back to home'));
      await tester.pumpAndSettle();
      expect(find.text('Good things come\nlast minute.'), findsOneWidget);
    },
  );
}
