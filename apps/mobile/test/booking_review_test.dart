import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/core/config/api_config.dart';
import 'package:slotswap_mobile/features/customer/booking_review.dart';
import 'package:slotswap_mobile/features/customer/customer_data.dart';

void main() {
  testWidgets('booking card keeps all five rating buttons on one line', (
    tester,
  ) async {
    for (final width in [220.0, 288.0, 400.0]) {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiConfigProvider.overrideWithValue(
              ApiConfig.fromValue('https://example.test'),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Center(
                child: SizedBox(
                  width: width,
                  child: BookingReviewAction(
                    id: 'booking',
                    venue: 'Court House',
                    service: 'Court session',
                    appointment: 'Friday at 6 PM',
                    review: width == 400
                        ? (rating: 5, body: 'Lovely', aspects: <String, int>{})
                        : null,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final stars = [
        for (var i = 1; i <= 5; i++)
          tester.getRect(find.byTooltip('Rate $i out of 5')),
      ];
      for (var i = 1; i < stars.length; i++) {
        expect(stars[i].center.dy, stars.first.center.dy);
        expect(stars[i].left, greaterThanOrEqualTo(stars[i - 1].right - .01));
      }
      expect(tester.takeException(), isNull);
      expect(find.text('Edit review'), findsNothing);
      expect(find.text('Write a review'), findsNothing);
    }
    await tester.tap(find.byTooltip('Rate 2 out of 5'));
    await tester.pumpAndSettle();
    expect(find.text('What could have been better?'), findsOneWidget);
    expect(
      tester
          .widget<BookingReviewEditor>(find.byType(BookingReviewEditor))
          .initial,
      2,
    );
    expect(find.text('Lovely'), findsOneWidget);
  });

  testWidgets(
    'rating reaction changes the prompt and saves optional feedback',
    (tester) async {
      BookingReview? sent;
      await tester.pumpWidget(
        MaterialApp(
          home: BookingReviewEditor(
            venue: 'Court House',
            service: 'Court session',
            appointment: 'Friday at 6 PM',
            initial: 0,
            review: null,
            save: (review) async {
              sent = review;
            },
          ),
        ),
      );
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
      await tester.tap(find.text('Terrible'));
      await tester.pumpAndSettle();
      expect(find.text('What could have been better?'), findsOneWidget);
      await tester.tap(find.text('Great'));
      await tester.pumpAndSettle();
      expect(find.text('What did you love?'), findsOneWidget);
      await tester.tap(find.byTooltip('Facilities, 4 out of 5'));
      await tester.enterText(find.byType(TextField), '  Bright courts  ');
      await tester.tap(find.text('Submit review'));
      await tester.pumpAndSettle();
      expect(sent?.rating, 5);
      expect(sent?.body, 'Bright courts');
      expect(sent?.aspects, {'facilities': 4});
    },
  );
}
