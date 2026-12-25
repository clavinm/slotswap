import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/features/checkout/ticket_coupon.dart';
import 'package:slotswap_mobile/shared/design.dart';

void main() {
  testWidgets(
    'coupon designs vary across tickets and survive reopening in dark mode',
    (tester) async {
      const designs = ['stub', 'coin', 'ribbon', 'snip', 'percent'];
      Future<String> open(
        String reference,
        Brightness mode, {
        int index = 0,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: slotTheme(mode),
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(
                  disableAnimations: true,
                  textScaler: TextScaler.linear(1.6),
                ),
                child: Center(
                  child: SizedBox(
                    width: 270,
                    child: TicketCoupon(
                      bookingReference: reference,
                      index: index,
                      dark: mode == Brightness.dark,
                      coupon: (code: 'WEEKENDCOURT20', amount: 15000),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('₹150'), findsOneWidget);
        expect(find.text('WEEKENDCOURT20'), findsOneWidget);
        expect(
          tester
              .widget<InkWell>(
                find.descendant(
                  of: find.byType(TicketCoupon),
                  matching: find.byType(InkWell),
                ),
              )
              .onTap,
          isNull,
        );
        return designs.singleWhere(
          (name) => find.byKey(ValueKey('coupon-$name')).evaluate().isNotEmpty,
        );
      }

      final seen = <String>{};
      for (var i = 0; i < designs.length; i++) {
        final reference = 'booking-$i';
        final design = await open(reference, Brightness.light);
        seen.add(design);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(await open(reference, Brightness.dark), design);
      }
      expect(seen, designs.toSet());
      expect(
        await open('booking-0', Brightness.light, index: 1),
        isNot(await open('booking-0', Brightness.light)),
      );
    },
  );
}
