import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/core/networking/api_client.dart';
import 'package:slotswap_mobile/core/networking/api_failure.dart';
import 'package:slotswap_mobile/features/checkout/cart_review.dart';
import 'package:slotswap_mobile/shared/design.dart';

CartJson cart({bool applied = false, int total = 75000}) => {
  'id': 'cart',
  'version': applied ? 2 : 1,
  'slotId': 'slot',
  'quoteId': 'quote',
  'expiresAt': '2027-01-01T12:00:00Z',
  'venue': 'Court House',
  'resource': 'Court 1',
  'best': 'COURT50',
  'bill': {
    'original': 80000,
    'sale': 75000,
    'total': total,
    'dealSaving': 5000,
    'fee': 0,
    'tax': 0,
    'adjustments': [
      if (applied) {'amount': 5000, 'code': 'COURT50', 'title': 'Court saving'},
    ],
  },
  'offers': [
    {
      'code': 'COURT50',
      'title': 'Court saving',
      'description': '',
      'terms': '',
      'minimum': 0,
      'saving': 5000,
      'expiresAt': '2027-01-01T12:00:00Z',
      'reason': null,
      'message': null,
    },
  ],
};

class CartApi extends Fake implements ApiClient {
  int writes = 0;
  final pending = Completer<CartJson>();
  ApiFailure? error;
  @override
  Future<T> post<T>(
    String path,
    Map<String, Object?> body,
    T Function(Object?) decode, {
    String? idempotencyKey,
    bool authenticated = false,
    CancelToken? cancelToken,
  }) async {
    writes++;
    if (body['action'] == 'quote') return decode(cart(total: 74900));
    if (error != null) throw error!;
    return decode(body['action'] == 'remove' ? cart() : await pending.future);
  }
}

void main() {
  testWidgets('a pending reservation keeps the checkout footer in place', (
    tester,
  ) async {
    final api = CartApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: MaterialApp(
          theme: slotTheme(Brightness.light),
          home: CartReview(initial: cart(applied: true), expectedPrice: 75000),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final reserve = find.byType(FilledButton);
    final footer = tester.getRect(reserve);
    await tester.tap(reserve);
    await tester.pump(const Duration(seconds: 1));

    expect(tester.getRect(reserve), footer);
    expect(tester.widget<FilledButton>(reserve).onPressed, isNull);
    expect(find.text('Reserving…'), findsOneWidget);
    expect(find.text('Court House').hitTestable(), findsOneWidget);
    expect(find.text('Bill details').hitTestable(), findsOneWidget);

    const offline = ApiFailure(ApiFailureKind.offline);
    api.pending.completeError(offline);
    await tester.pumpAndSettle();
    expect(find.text(couponMessage(offline)), findsOneWidget);
    expect(
      find.widgetWithText(FilledButton, 'Reserve for ₹750'),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(reserve).onPressed, isNotNull);
  });

  for (final mode in Brightness.values) {
    testWidgets(
      'manual apply, duplicate suppression and removal in ${mode.name}',
      (tester) async {
        final api = CartApi();
        await tester.pumpWidget(
          ProviderScope(
            overrides: [apiClientProvider.overrideWithValue(api)],
            child: MaterialApp(
              theme: slotTheme(mode),
              home: CartReview(initial: cart(), expectedPrice: 75000),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Discount applied!'), findsOneWidget);
        await tester.tap(find.text('Got it'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('View all coupons ›'));
        await tester.pumpAndSettle();
        expect(find.text('Best coupon'), findsOneWidget);
        await tester.tap(find.text('+ MORE'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Valid until'), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'COURT50');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('submit-coupon')));
        await tester.tap(find.byKey(const ValueKey('submit-coupon')));
        await tester.pump();
        expect(api.writes, 1);
        expect(find.text('Applying coupon'), findsOneWidget);
        expect(find.text('COURT50 applied'), findsNothing);
        api.pending.complete(cart(applied: true, total: 70000));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('₹50 savings with this coupon.'), findsOneWidget);
        await tester.tap(find.text('Yay!'));
        await tester.pump(const Duration(milliseconds: 260));
        expect(find.byKey(const ValueKey('coupon-confetti')), findsOneWidget);
        await tester.pumpAndSettle();
        expect(find.text('COURT50 applied'), findsOneWidget);
        expect(find.textContaining('Reserve for ₹700'), findsOneWidget);
        await tester.tap(find.text('Remove'));
        await tester.pumpAndSettle();
        expect(find.text('View all coupons ›'), findsOneWidget);
        expect(find.textContaining('Reserve for ₹750'), findsOneWidget);
      },
    );
  }
  testWidgets('eligible tickets apply; locked tickets expose terms only', (
    tester,
  ) async {
    final api = CartApi();
    final initial = cart();
    final offers = initial['offers'] as List;
    offers.add({
      ...offers.first as CartJson,
      'code': 'MINIMUM',
      'reason': 'MINIMUM_VALUE_NOT_MET',
      'message': 'Requires a higher booking value.',
      'value': 20000,
      'percent': false,
      'saving': 0,
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [apiClientProvider.overrideWithValue(api)],
        child: MaterialApp(
          home: CartReview(initial: initial, expectedPrice: 75000),
        ),
      ),
    );
    await tester.tap(find.text('View all coupons ›'));
    await tester.pumpAndSettle();
    final locked = find.descendant(
      of: find.byKey(const ValueKey('MINIMUM')),
      matching: find.widgetWithText(TextButton, 'APPLY'),
    );
    expect(tester.widget<TextButton>(locked).onPressed, isNull);
    expect(find.text('₹200 OFF'), findsOneWidget);
    final eligible = find.descendant(
      of: find.byKey(const ValueKey('COURT50')),
      matching: find.widgetWithText(TextButton, 'APPLY'),
    );
    await tester.tap(eligible);
    api.pending.complete(cart(applied: true, total: 70000));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(api.writes, 1);
    expect(find.textContaining('Reserve for ₹700'), findsOneWidget);
  });

  testWidgets(
    'invalid, minimum and network errors never show success; expired quote needs a second confirmation',
    (tester) async {
      final api = CartApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [apiClientProvider.overrideWithValue(api)],
          child: MaterialApp(
            home: CartReview(initial: cart(), expectedPrice: 75000),
          ),
        ),
      );
      await tester.tap(find.text('View all coupons ›'));
      await tester.pumpAndSettle();
      for (final issue in [
        const ApiFailure(ApiFailureKind.conflict, code: 'COUPON_NOT_FOUND'),
        const ApiFailure(
          ApiFailureKind.conflict,
          code: 'MINIMUM_VALUE_NOT_MET',
        ),
        const ApiFailure(ApiFailureKind.offline),
      ]) {
        api.error = issue;
        await tester.enterText(find.byType(TextField), 'INVALID');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('submit-coupon')));
        await tester.pumpAndSettle();
        expect(find.text(couponMessage(issue)), findsOneWidget);
        expect(find.textContaining(' applied'), findsNothing);
      }
      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();
      api.error = const ApiFailure(
        ApiFailureKind.conflict,
        code: 'QUOTE_EXPIRED',
      );
      await tester.tap(find.textContaining('Reserve for'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Reserve for ₹749'), findsOneWidget);
      expect(api.writes, 5);
    },
  );
}
