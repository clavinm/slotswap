import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/shared/bolt_mark.dart';
import 'package:slotswap_mobile/shared/ticket_refresh_indicator.dart';

void main() {
  for (final reducedMotion in [false, true]) {
    testWidgets(
      'pull shows the ticket below the status bar until refresh ends (reduced motion: $reducedMotion)',
      (tester) async {
        final refresh = Completer<void>();
        var calls = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(
                  padding: const EdgeInsets.only(top: 28),
                  disableAnimations: reducedMotion,
                ),
                child: TicketRefreshIndicator(
                  onRefresh: () {
                    calls++;
                    return refresh.future;
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [Text('Content')],
                  ),
                ),
              ),
            ),
          ),
        );

        expect(find.byType(BoltMark), findsNothing);
        final gesture = await tester.startGesture(const Offset(400, 180));
        await gesture.moveBy(const Offset(0, 40));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 90));
        final ticket = find.byType(BoltMark);
        expect(ticket, findsOneWidget);
        if (reducedMotion) {
          expect(tester.getTopLeft(ticket).dy, 56);
        } else {
          final partialPosition = tester.getTopLeft(ticket).dy;
          expect(partialPosition, lessThan(56));
          await gesture.moveBy(const Offset(0, 70));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 90));
          expect(tester.getTopLeft(ticket).dy, greaterThan(partialPosition));
          expect(tester.getTopLeft(ticket).dy, lessThan(56));
        }
        expect(calls, 0);

        await gesture.moveBy(const Offset(0, 300));
        await gesture.up();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(calls, 1);
        expect(ticket, findsOneWidget);
        expect(
          find.byType(CircularProgressIndicator),
          reducedMotion ? findsNothing : findsOneWidget,
        );
        if (!reducedMotion) {
          final before = tester.getTopLeft(ticket);
          await tester.pump(const Duration(milliseconds: 160));
          expect(tester.getTopLeft(ticket), isNot(before));
        }

        refresh.complete();
        await tester.pumpAndSettle();
        expect(ticket, findsNothing);
      },
    );
  }
}
