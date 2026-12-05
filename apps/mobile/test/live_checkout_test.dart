import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/features/checkout/live_checkout_data.dart';
import 'package:slotswap_mobile/features/checkout/payment_screen.dart';
import 'package:slotswap_mobile/shared/design.dart';

const _id = '86f54d13-1c27-41eb-b6d3-d65ba25d6d9d';

class _Preferences extends Fake implements SharedPreferencesAsync {
  final _values = <String, Object>{};

  @override
  Future<String?> getString(String key) async => _values[key] as String?;

  @override
  Future<List<String>?> getStringList(String key) async =>
      _values[key] as List<String>?;

  @override
  Future<void> setString(String key, String value) async =>
      _values[key] = value;

  @override
  Future<void> setStringList(String key, List<String> value) async =>
      _values[key] = value;

  @override
  Future<void> remove(String key) async => _values.remove(key);
}

class _PendingReservation extends Fake implements CheckoutRepository {
  final receipt = Completer<String>();
  int calls = 0;

  @override
  Future<String> reserve(ReservationQuote quote, String key) {
    calls++;
    return receipt.future;
  }
}

Map<String, Object?> _checkout() => {
  'id': _id,
  'status': 'RESERVED',
  'expiresAt': '2026-12-06T03:15:00Z',
  'observedAt': '2026-12-06T03:10:00Z',
  'startsAt': '2026-12-06T03:30:00Z',
  'endsAt': '2026-12-06T04:30:00Z',
  'service': 'Court session',
  'resource': 'Centre Court',
  'category': 'Sports courts',
  'customer': {'name': 'Test customer', 'email': 'mobile@example.test'},
  'branch': {
    'id': _id,
    'name': 'Terrace Courts',
    'locality': 'Kadri',
    'timezone': 'Asia/Kolkata',
    'latitude': 12.87,
    'longitude': 74.84,
    'business': {'id': _id, 'name': 'Terrace Sports Club'},
  },
  'originalPaise': 120000,
  'pricePaise': 78000,
  'feesPaise': 0,
  'canCancel': true,
  'venueAvailable': true,
  'refundedPaise': 0,
  'simulation': true,
  'cancellation': {'leadMinutes': 60, 'refundBps': 7500},
  'payment': null,
  'image': null,
  'ticket': null,
  'redeemedAt': null,
};

void main() {
  test('coalesced reservations settle and clear the pending key', () async {
    final preferences = _Preferences();
    final store = CheckoutStore(preferences, Uri.https('slotswap.example'));
    final repository = _PendingReservation();
    const quote = (slotId: _id, dealId: null, price: 78000);
    final first = store.reserve('customer', quote, repository);
    final second = store.reserve('customer', quote, repository);
    expect(identical(first, second), isTrue);
    repository.receipt.complete(_id);
    expect(await first.timeout(const Duration(seconds: 1)), _id);
    expect(await second, _id);
    expect(repository.calls, 1);
    expect(preferences._values, isEmpty);
  });

  test('checkout keeps the frozen amount and rejects a ticket on an unpaid reservation', () {
    final result = LiveCheckout.decode(_checkout());
    expect(result.total, 78000);
    expect(result.savings, 42000);
    expect(
      result.expiresAt!.difference(result.observedAt),
      const Duration(minutes: 5),
    );
    expect(
      () => LiveCheckout.decode({..._checkout(), 'ticket': 'x' * 43}),
      throwsFormatException,
    );
    expect(
      () => LiveCheckout.decode({..._checkout(), 'expiresAt': null}),
      throwsFormatException,
    );
  });

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets(
      'web-style payment picker fits $size and submits the selected test method',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        (String, TestOutcome)? submitted;
        final hold = ValueNotifier(299);
        addTearDown(hold.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: slotTheme(Brightness.light),
            home: NativePaymentScreen(
              booking: LiveCheckout.decode(_checkout()),
              holdSeconds: hold,
              busy: false,
              canPay: true,
              onCancel: () {},
              onPay: (method, outcome) => submitted = (method, outcome),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Review your booking'), findsOneWidget);
        expect(find.text('Saving ₹420 on this booking'), findsOneWidget);
        await tester.tap(find.text('Proceed to payment'));
        await tester.pumpAndSettle();
        expect(find.text('Payment options'), findsOneWidget);
        expect(find.textContaining('No money is charged'), findsOneWidget);
        final pay = find.widgetWithText(FilledButton, 'Pay ₹780');
        expect(tester.widget<FilledButton>(pay).onPressed, isNull);
        final phonePe = find.text('PhonePe');
        if (phonePe.hitTestable().evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            phonePe,
            70,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
        }
        await tester.tap(phonePe.hitTestable());
        await tester.pumpAndSettle();
        await tester.tap(find.text('I accept the test checkout terms'));
        await tester.pumpAndSettle();
        await tester.tap(pay);
        expect(submitted, ('Test UPI · PhonePe', TestOutcome.success));
        hold.value = 0;
        await tester.pump();
        expect(tester.widget<FilledButton>(pay).onPressed, isNull);
        await tester.drag(find.byType(ListView), const Offset(0, 450));
        await tester.pumpAndSettle();
        expect(find.text('Hold 0:00'), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        await tester.tap(find.byType(BackButton));
        await tester.pumpAndSettle();
        expect(find.text('Review your booking'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Proceed to payment'),
              )
              .onPressed,
          isNull,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('switching payment methods settles with reduced motion', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(402, 874);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final hold = ValueNotifier(299);
    addTearDown(hold.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: slotTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: NativePaymentScreen(
          booking: LiveCheckout.decode(_checkout()),
          holdSeconds: hold,
          busy: false,
          canPay: true,
          onCancel: () {},
          onPay: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to payment'));
    await tester.pumpAndSettle();
    final cards = find.text('Cards');
    if (cards.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(cards, 110);
    }
    await tester.tap(cards.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Demo debit card •••• 4242'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
