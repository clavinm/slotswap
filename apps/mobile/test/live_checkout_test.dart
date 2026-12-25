import 'package:qr_flutter/qr_flutter.dart';
import 'package:slotswap_mobile/features/checkout/booking_pass.dart';

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:slotswap_mobile/core/networking/api_failure.dart';
import 'package:slotswap_mobile/features/auth/auth_repository.dart';
import 'package:slotswap_mobile/features/auth/auth_session.dart';
import 'package:slotswap_mobile/features/checkout/live_checkout_data.dart';
import 'package:slotswap_mobile/features/checkout/live_checkout_screen.dart';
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

class _TestSession extends AuthSession {
  @override
  Future<SessionUser?> build() async => const SessionUser(
    id: _id,
    name: 'Test customer',
    email: 'mobile@example.test',
    role: 'CUSTOMER',
  );
}

class _ConfirmedCheckout extends Fake implements CheckoutRepository {
  bool redeemed = false;

  @override
  Future<LiveCheckout> read(String id, {CancelToken? cancel}) async =>
      LiveCheckout.decode({
        ..._checkout(),
        'status': 'CONFIRMED',
        'ticket': redeemed ? null : 'x' * 43,
        'redeemedAt': redeemed ? '2026-12-06T03:25:00Z' : null,
        'adjustments': [
          {'code': 'SLOT20', 'title': 'Court coupon', 'amount': 15000},
          {'code': null, 'title': 'Automatic offer', 'amount': 1000},
        ],
      });
}

class _CheckoutWithLostConnection extends Fake implements CheckoutRepository {
  final result = Completer<void>();
  int starts = 0;

  @override
  Future<LiveCheckout> read(String id, {CancelToken? cancel}) async =>
      LiveCheckout.decode(_checkout());

  @override
  Future<void> start(String id, String method, TestOutcome scenario) {
    starts++;
    return result.future;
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
  testWidgets(
    'live pass shows its QR and coupon, then clears the QR after redemption',
    (tester) async {
      final backend = _ConfirmedCheckout();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authSessionProvider.overrideWith(_TestSession.new),
            checkoutRepositoryProvider.overrideWithValue(backend),
          ],
          child: MaterialApp(
            theme: slotTheme(Brightness.dark),
            home: const LiveCheckoutScreen(_id),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<PassCode>(find.byType(PassCode)).data, 'x' * 43);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('SLOT20'), findsOneWidget);
      expect(find.text('₹150'), findsOneWidget);
      expect(find.text('₹10'), findsNothing);
      await tester.scrollUntilVisible(
        find.byType(Wordmark),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.byType(Wordmark), findsOneWidget);
      await tester.ensureVisible(find.text('SLOT20'));
      final couponMotion = find.byKey(const ValueKey('coupon-tab-slide'));
      final resting = tester
          .widget<SlideTransition>(couponMotion)
          .position
          .value;
      await tester.tap(find.text('SLOT20'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(
        tester.widget<SlideTransition>(couponMotion).position.value,
        isNot(resting),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<SlideTransition>(couponMotion).position.value,
        resting,
      );
      await tester.scrollUntilVisible(
        find.byType(PassCode),
        -100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byType(PassCode));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(PassCode)).width, 166);
      backend.redeemed = true;
      final refresh = tester.widget<RefreshIndicator>(
        find.byType(RefreshIndicator),
      );
      final update = refresh.onRefresh();
      await tester.pump(const Duration(seconds: 1));
      await update;
      await tester.pumpAndSettle();
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('Ticket checked in'), findsOneWidget);
    },
  );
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

  testWidgets(
    'Razorpay uses the existing checkout without simulation controls',
    (tester) async {
      final hold = ValueNotifier(299);
      addTearDown(hold.dispose);
      final methods = <String>[];
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: NativePaymentScreen(
              booking: LiveCheckout.decode({
                ..._checkout(),
                'simulation': false,
                'gateway': 'razorpay',
              }),
              holdSeconds: hold,
              busy: false,
              canPay: true,
              onCancel: () {},
              onPay: (method, _) => methods.add(method),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Test mode'), findsNothing);
      await tester.tap(find.text('Proceed to payment'));
      await tester.pumpAndSettle();
      expect(find.text('Payment options'), findsOneWidget);
      expect(find.text('Test outcome'), findsNothing);
      expect(find.textContaining('No money is charged'), findsNothing);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('payment-tap-confirm')));
      await tester.pumpAndSettle();
      expect(find.text('Continue to payment'), findsOneWidget);
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(methods, ['Razorpay']);
    },
  );

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    testWidgets(
      'swipe checkout fits $size and submits the selected test method',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        final submissions = <(String, TestOutcome)>[];
        final hold = ValueNotifier(299);
        addTearDown(hold.dispose);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: slotTheme(Brightness.light),
              home: NativePaymentScreen(
                booking: LiveCheckout.decode(_checkout()),
                holdSeconds: hold,
                busy: false,
                canPay: true,
                onCancel: () {},
                onPay: (method, outcome) => submissions.add((method, outcome)),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Discount applied!'), findsNothing);
        expect(find.byKey(const ValueKey('discount-confetti')), findsNothing);
        await tester.pumpAndSettle();
        expect(find.text('Review your booking'), findsOneWidget);
        expect(find.text('Saving ₹420 on this booking'), findsOneWidget);
        await tester.tap(find.text('Proceed to payment'));
        await tester.pumpAndSettle();
        expect(find.text('Payment options'), findsOneWidget);
        expect(find.textContaining('No money is charged'), findsOneWidget);
        final confirm = find.byKey(const Key('payment-tap-confirm'));
        final thumb = find.byKey(const Key('swipe-to-pay-thumb'));
        expect(tester.widget<TextButton>(confirm).onPressed, isNull);
        expect(find.bySemanticsLabel('Pay using Google Pay'), findsOneWidget);
        await tester.tap(find.text('Change'));
        await tester.pumpAndSettle();
        expect(find.text('Change payment method'), findsOneWidget);
        for (final app in UpiApp.values) {
          expect(
            find.image(AssetImage('assets/payments/${app.assetName}.png')),
            findsWidgets,
          );
        }
        await tester.tap(find.text('PhonePe').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('I accept the test checkout terms'));
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Pay using PhonePe'), findsOneWidget);
        final start = tester.getCenter(thumb);
        await tester.drag(thumb, Offset(size.width * .32, 0));
        await tester.pump(const Duration(milliseconds: 120));
        expect(submissions, isEmpty);
        await tester.pumpAndSettle();
        expect(tester.getCenter(thumb), start);

        if (size.width == 320) {
          await tester.tap(confirm);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Go back'));
          await tester.pumpAndSettle();
          expect(submissions, isEmpty);
          await tester.tap(confirm);
          await tester.pumpAndSettle();
          await tester.tap(find.text('Confirm'));
        } else {
          final gesture = await tester.startGesture(start);
          await gesture.moveBy(Offset(size.width - 80, 0));
          await gesture.moveBy(const Offset(8, 0));
          expect(submissions, [('Test UPI · PhonePe', TestOutcome.success)]);
          await gesture.up();
        }
        await tester.pumpAndSettle();
        await tester.drag(thumb, Offset(-size.width, 0));
        await tester.pumpAndSettle();
        expect(submissions, [('Test UPI · PhonePe', TestOutcome.success)]);
        expect(tester.widget<TextButton>(confirm).onPressed, isNull);
        hold.value = 0;
        await tester.pump();
        expect(tester.widget<TextButton>(confirm).onPressed, isNull);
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
      ProviderScope(
        child: MaterialApp(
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
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to payment'));
    await tester.pumpAndSettle();
    final others = find.text('Other test methods');
    await tester.scrollUntilVisible(others, 90);
    await Scrollable.ensureVisible(tester.element(others), alignment: .45);
    await tester.pumpAndSettle();
    await tester.tap(others.hitTestable());
    await tester.pumpAndSettle();
    final cards = find.text('Cards');
    if (cards.hitTestable().evaluate().isEmpty) {
      await tester.scrollUntilVisible(cards, 90);
      await Scrollable.ensureVisible(tester.element(cards), alignment: .45);
      await tester.pumpAndSettle();
    }
    await tester.tap(cards.hitTestable());
    await tester.pumpAndSettle();
    expect(find.text('Test debit card •••• 4242'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('hold expiry blocks an open confirmation dialog', (tester) async {
    final hold = ValueNotifier(1);
    addTearDown(hold.dispose);
    var submissions = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: slotTheme(Brightness.light),
          home: PaymentScreen(
            total: 78000,
            original: 120000,
            savings: 42000,
            fees: 0,
            venue: 'Terrace Sports Club',
            appointment: 'Sunday, 9:00 am',
            holdSeconds: hold,
            onPay: (_, _) => submissions++,
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('I accept the test checkout terms'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('payment-tap-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Confirm test payment'), findsOneWidget);

    hold.value = 0;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(submissions, 0);
    expect(find.text('Hold 0:00'), findsOneWidget);
  });

  testWidgets('unverified submission requires a fresh read before retry', (
    tester,
  ) async {
    final backend = _CheckoutWithLostConnection();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authSessionProvider.overrideWith(_TestSession.new),
          checkoutRepositoryProvider.overrideWithValue(backend),
        ],
        child: MaterialApp(
          theme: slotTheme(Brightness.dark),
          home: const LiveCheckoutScreen(_id),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proceed to payment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I accept the test checkout terms'));
    await tester.pumpAndSettle();

    final thumb = find.byKey(const Key('swipe-to-pay-thumb'));
    await tester.drag(thumb, const Offset(745, 0));
    await tester.pump();
    expect(backend.starts, 1);
    expect(find.text('Processing test payment'), findsOneWidget);
    expect(thumb, findsNothing);

    backend.result.completeError(const ApiFailure(ApiFailureKind.offline));
    await tester.pump(const Duration(milliseconds: 2999));
    expect(find.text('Processing test payment'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Payment status unverified'), findsOneWidget);
    expect(find.text('Booking confirmed'), findsNothing);
    final confirm = find.byKey(const Key('payment-tap-confirm'));
    expect(tester.widget<TextButton>(confirm).onPressed, isNull);
    await tester.tap(find.text('Check payment status'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextButton>(confirm).onPressed, isNotNull);
    expect(backend.starts, 1);
  });
}
