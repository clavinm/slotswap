import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'package:slotswap_mobile/app/glass_navigation_bar.dart';
import 'package:slotswap_mobile/features/discovery/home_masthead.dart';

import 'support/app.dart';

void main() {
  testWidgets(
    'glass lens and tab content travel through intermediate positions',
    (tester) async {
      await tester.pumpWidget(readyApp());
      await tester.pumpAndSettle();
      final lens = find.byKey(const Key('glass-tab-lens'));
      final start = tester.getCenter(lens).dx;
      final destination = tester.getCenter(find.text('Account')).dx;
      final home = find.byType(HomeMasthead);
      final homeLeft = tester.getTopLeft(home).dx;
      await tester.tap(find.text('Account'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      final middle = tester.getCenter(lens).dx;
      expect(middle, greaterThan(start));
      expect(middle, lessThan(destination));
      expect(tester.getTopLeft(home).dx, lessThan(homeLeft));
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(
        tester.getCenter(lens).dx,
        closeTo(
          tester
              .getCenter(
                find.descendant(
                  of: find.byType(GlassNavigationBar),
                  matching: find.text('Explore'),
                ),
              )
              .dx,
          1,
        ),
      );
      expect(find.byType(TextField), findsOneWidget);
      expect(home, findsNothing);
    },
  );

  testWidgets('Explore keeps its search state after switching tabs', (
    tester,
  ) async {
    await tester.pumpWidget(readyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Clayline');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Explore'));
    await tester.pumpAndSettle();
    expect(find.text('Clayline'), findsOneWidget);
  });

  testWidgets('system Back restores Home from a secondary tab', (tester) async {
    await tester.pumpWidget(readyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Mangaluru'), findsOneWidget);
  });

  testWidgets(
    'legacy sample pages are unavailable and bookings require authentication',
    (tester) async {
      await tester.pumpWidget(readyApp());
      await tester.pumpAndSettle();
      final router = GoRouter.of(tester.element(find.text('Mangaluru')));
      for (final path in ['/checkout', '/confirmation', '/bookings/ticket']) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(find.text('Page unavailable'), findsOneWidget);
      }
      router.go('/bookings');
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsWidgets);
      expect(find.text('View sample ticket'), findsNothing);
    },
  );
}
