import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/features/checkout/discount_celebration.dart';

Widget review({
  int amount = 60100,
  bool reviewing = true,
  bool reduced = false,
}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: DiscountCelebration(
        amount: amount,
        reviewing: reviewing,
        child: const Scaffold(body: Text('Booking review')),
      ),
    ),
  ),
);

void main() {
  testWidgets(
    'discount notice shows the quoted saving once and can be dismissed early',
    (tester) async {
      await tester.pumpWidget(review(amount: 0));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Discount applied!'), findsNothing);
      await tester.pumpWidget(review());
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.text('You saved ₹601 on this booking.'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Got it'), findsNothing);
      // Early dismissal clears the card while the last particles finish falling.
      await tester.pump(const Duration(milliseconds: 3290));
      expect(find.byKey(const ValueKey('discount-confetti')), findsOneWidget);
      await tester.pumpWidget(review(reviewing: false));
      await tester.pumpWidget(review());
      await tester.pump(const Duration(milliseconds: 650));
      expect(find.text('Got it'), findsNothing);
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'card clears automatically and reduced motion skips the celebration',
    (tester) async {
      await tester.pumpWidget(review());
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Discount applied!'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1080));
      expect(find.text('Discount applied!'), findsNothing);
      final confetti = find.byKey(const ValueKey('discount-confetti'));
      await tester.pump(const Duration(milliseconds: 2950));
      expect(confetti, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 50));
      expect(confetti, findsNothing);
      await tester.pumpWidget(review(amount: 25000, reduced: true));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('You saved ₹250 on this booking.'), findsNothing);
      expect(find.text('Booking review'), findsOneWidget);
    },
  );
}
