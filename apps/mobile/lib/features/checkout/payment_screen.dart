import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/market_widgets.dart';
import '../discovery/marketplace.dart';
import 'live_checkout_data.dart';
import 'checkout_components.dart';
import 'swipe_to_pay_button.dart';
import 'payment_result.dart';

enum TestPaymentMethod {
  upi('UPI', 'Pay using a test UPI app', Icons.bolt_rounded, 'Test UPI', ''),
  card(
    'Cards',
    'Credit, debit and RuPay',
    Icons.credit_card_outlined,
    'Test card',
    'Test debit card •••• 4242',
  ),
  wallet(
    'Wallets',
    'Pay with a wallet balance',
    Icons.account_balance_wallet_outlined,
    'Test wallet',
    'SlotSwap test wallet',
  ),
  bank(
    'Net banking',
    'Pay from a bank account',
    Icons.account_balance_outlined,
    'Test net banking',
    'Test savings account •••• 1001',
  ),
  online(
    'Online payment',
    'Pay through the test gateway',
    Icons.layers_outlined,
    'Test online payment',
    'SlotSwap online payment simulator',
  );

  const TestPaymentMethod(
    this.label,
    this.detail,
    this.icon,
    this.value,
    this.instrument,
  );
  final String label, detail, value, instrument;
  final IconData icon;
}

class NativePaymentScreen extends StatefulWidget {
  const NativePaymentScreen({
    super.key,
    required this.booking,
    required this.holdSeconds,
    required this.busy,
    required this.canPay,
    required this.onPay,
    required this.onCancel,
    this.error,
    this.onCheck,
  });
  final LiveCheckout booking;
  final ValueListenable<int> holdSeconds;
  final bool busy, canPay;
  final void Function(String, TestOutcome) onPay;
  final VoidCallback? onCancel, onCheck;
  final String? error;

  @override
  State<NativePaymentScreen> createState() => _NativePaymentState();
}

class _NativePaymentState extends State<NativePaymentScreen> {
  bool _showMethods = false;

  @override
  Widget build(BuildContext context) {
    if (!_showMethods) return _review();
    final booking = widget.booking;
    return PaymentScreen(
      hosted: booking.usesRazorpay,
      total: booking.total,
      original: booking.original,
      savings: booking.savings,
      fees: booking.fees,
      adjustments: booking.adjustments,
      tax: booking.tax,
      venue: booking.business,
      appointment: marketAppointment(booking.startsAt, booking.timezone),
      holdSeconds: widget.holdSeconds,
      busy: widget.busy,
      canPay: widget.canPay,
      error: widget.error,
      onCheck: widget.onCheck,
      onCancel: widget.onCancel,
      onPay: widget.onPay,
      onBack: () => setState(() => _showMethods = false),
    );
  }

  Widget _review() {
    final booking = widget.booking;
    final colors = Theme.of(context).colorScheme;
    final lead = booking.leadMinutes;
    final refund = (booking.refundBps / 100).toStringAsFixed(
      booking.refundBps % 100 == 0 ? 0 : 2,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text('Checkout', style: type(23, weight: 800)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Tooltip(
              message: booking.usesRazorpay
                  ? 'Secure checkout'
                  : 'Secure test checkout',
              child: Icon(
                Icons.verified_user_outlined,
                color: SlotColors.success(context),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        children: [
          Text('Review your booking', style: type(25, weight: 850)),
          const SizedBox(height: 12),
          CheckoutOrder(booking),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.timer_outlined,
                size: 18,
                color: SlotColors.warning(context),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: CheckoutHoldLabel(
                  widget.holdSeconds,
                  style: type(
                    13,
                    weight: 800,
                    color: SlotColors.warning(context),
                  ),
                ),
              ),
              if (!booking.usesRazorpay) ...[
                const SizedBox(width: 8),
                Text(
                  'Test mode',
                  style: type(12, color: colors.onSurfaceVariant),
                ),
              ],
            ],
          ),
          if (booking.savings > 0) ...[
            const SizedBox(height: 12),
            CheckoutSavings(booking.savings),
          ],
          const SizedBox(height: 16),
          ExpandableBillDetails(
            original: booking.original,
            savings: booking.slotSaving,
            adjustments: booking.adjustments,
            tax: booking.tax,
            fees: booking.fees,
            total: booking.total,
          ),
          const SizedBox(height: 12),
          CheckoutSurface(
            child: ListTile(
              leading: Icon(Icons.event_repeat_outlined, color: colors.primary),
              title: Text('Cancellation policy', style: type(15, weight: 800)),
              subtitle: Text(
                booking.refundBps == 0
                    ? 'This booking has no refundable amount after payment.'
                    : 'A cancellation at least $lead minutes before the appointment qualifies for a $refund% refund.',
                style: type(13, color: colors.onSurfaceVariant),
              ),
            ),
          ),
          if (widget.error case final error?)
            Text(error, style: type(13, color: colors.error)),
          if (widget.onCheck != null)
            TextButton(
              onPressed: widget.onCheck,
              child: const Text('Check reservation'),
            ),
          TextButton(
            onPressed: widget.onCancel,
            child: const Text('Cancel reservation'),
          ),
        ],
      ),
      bottomNavigationBar: ValueListenableBuilder<int>(
        valueListenable: widget.holdSeconds,
        builder: (context, seconds, _) => ReviewDock(
          total: booking.total,
          onProceed: widget.canPay && !widget.busy && seconds > 0
              ? () => setState(() => _showMethods = true)
              : null,
        ),
      ),
    );
  }
}

class CheckoutHoldLabel extends StatelessWidget {
  const CheckoutHoldLabel(
    this.seconds, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.end,
  });
  final ValueListenable<int> seconds;
  final TextStyle style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: seconds,
    builder: (_, value, _) => Text(
      'Hold ${value ~/ 60}:${(value % 60).toString().padLeft(2, '0')}',
      textAlign: textAlign,
      style: style.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
    ),
  );
}

class CheckoutOrder extends StatelessWidget {
  const CheckoutOrder(this.booking, {super.key});
  final LiveCheckout booking;
  @override
  Widget build(BuildContext context) => CheckoutSurface(
    child: Padding(
      padding: const EdgeInsets.all(9),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 71,
              height: 66,
              child: MarketImage(
                booking.category,
                uri: booking.image,
                identity: booking.businessId,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${booking.business} · ${booking.service}',
                  style: type(14, weight: 800),
                ),
                const SizedBox(height: 4),
                _OrderFact(
                  Icons.calendar_today_outlined,
                  marketAppointment(booking.startsAt, booking.timezone),
                ),
                _OrderFact(Icons.place_outlined, booking.locality),
                _OrderFact(Icons.event_seat_outlined, booking.resource),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Text(marketMoney(booking.total), style: type(16, weight: 800)),
        ],
      ),
    ),
  );
}

class _OrderFact extends StatelessWidget {
  const _OrderFact(this.icon, this.value);
  final IconData icon;
  final String value;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 13),
      const SizedBox(width: 4),
      Flexible(child: Text(value, style: type(11))),
    ],
  );
}

enum UpiApp {
  googlePay('Google Pay', 'Simulate a Google Pay payment', 'google-pay'),
  phonePe('PhonePe', 'Simulate a PhonePe payment', 'phonepe'),
  paytm('Paytm', 'Simulate a Paytm payment', 'paytm'),
  bhim('BHIM', 'Simulate a BHIM payment', 'bhim'),
  other('Other UPI apps', 'Simulate paying with another app', 'upi');

  const UpiApp(this.label, this.detail, this.assetName);
  final String label, detail, assetName;
}

typedef _PaymentSelection = ({TestPaymentMethod method, UpiApp app});

final _paymentSelectionProvider = NotifierProvider.autoDispose
    .family<_PaymentSelectionController, _PaymentSelection, Object>(
      (_) => _PaymentSelectionController(),
    );

class _PaymentSelectionController extends Notifier<_PaymentSelection> {
  @override
  _PaymentSelection build() =>
      (method: TestPaymentMethod.upi, app: UpiApp.googlePay);

  void selectApp(UpiApp app) =>
      state = (method: TestPaymentMethod.upi, app: app);
  void selectMethod(TestPaymentMethod method) =>
      state = (method: method, app: state.app);
}

class PaymentScreen extends ConsumerStatefulWidget {
  const PaymentScreen({
    super.key,
    required this.total,
    required this.original,
    required this.savings,
    required this.fees,
    required this.venue,
    required this.appointment,
    required this.onPay,
    required this.onBack,
    this.holdSeconds,
    this.hosted = false,
    this.adjustments = const [],
    this.tax = 0,
    this.busy = false,
    this.canPay = true,
    this.error,
    this.onCheck,
    this.onCancel,
  });

  final int total, original, savings, fees, tax;
  final List<({String label, int amount})> adjustments;
  final String venue, appointment;
  final ValueListenable<int>? holdSeconds;
  final bool busy, canPay, hosted;
  final String? error;
  final void Function(String, TestOutcome) onPay;
  final VoidCallback onBack;
  final VoidCallback? onCheck, onCancel;

  @override
  ConsumerState<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends ConsumerState<PaymentScreen> {
  final _selectionKey = Object();
  TestOutcome _outcome = TestOutcome.success;
  bool _terms = false;

  void _pay() {
    if (!widget.canPay ||
        widget.busy ||
        (widget.holdSeconds?.value ?? 1) <= 0 ||
        !_terms) {
      return;
    }
    final selection = ref.read(_paymentSelectionProvider(_selectionKey));
    final method = widget.hosted
        ? 'Razorpay'
        : selection.method == TestPaymentMethod.upi
        ? 'Test UPI · ${selection.app.label}'
        : selection.method.value;
    widget.onPay(method, _outcome);
  }

  Iterable<TestPaymentMethod> get _otherMethods =>
      TestPaymentMethod.values.skip(1);

  Future<void> _changeMethod(_PaymentSelection current) async {
    final choice = await showModalBottomSheet<_PaymentSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (context) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              Text('Change payment method', style: type(21, weight: 850)),
              const SizedBox(height: 8),
              for (final app in UpiApp.values)
                ListTile(
                  leading: _PaymentMark(app: app),
                  title: Text(app.label),
                  trailing: PaymentChoice(
                    selected:
                        current.method == TestPaymentMethod.upi &&
                        current.app == app,
                  ),
                  onTap: () => Navigator.pop(context, (
                    method: TestPaymentMethod.upi,
                    app: app,
                  )),
                ),
              const Divider(),
              for (final method in _otherMethods)
                ListTile(
                  leading: _PaymentMark(method: method),
                  title: Text(method.label),
                  trailing: PaymentChoice(selected: current.method == method),
                  onTap: () => Navigator.pop(context, (
                    method: method,
                    app: current.app,
                  )),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || choice == null || widget.busy) return;
    selectionFeedback(context);
    final controller = ref.read(
      _paymentSelectionProvider(_selectionKey).notifier,
    );
    if (choice.method == TestPaymentMethod.upi) {
      controller.selectApp(choice.app);
    } else {
      controller.selectMethod(choice.method);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _paymentSelectionProvider(_selectionKey);
    final selected = ref.watch(provider);
    final amount = marketMoney(widget.total);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final canvas = dark ? const Color(0xff101114) : const Color(0xfff5f6f8);
    final surface = dark ? const Color(0xff1b1c21) : Colors.white;
    final secondary = dark ? const Color(0xffa5a7b0) : const Color(0xff606370);
    final action = Theme.of(context).colorScheme.primary;
    final label = widget.hosted
        ? 'Razorpay'
        : selected.method == TestPaymentMethod.upi
        ? selected.app.label
        : selected.method.label;
    final allowsPayment = widget.canPay && !widget.busy && _terms;
    final swipe = SwipeToPayButton(
      hosted: widget.hosted,
      amount: amount,
      enabled: allowsPayment,
      onConfirmed: _pay,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !widget.busy) widget.onBack();
      },
      child: Scaffold(
        backgroundColor: canvas,
        appBar: AppBar(
          backgroundColor: canvas,
          leading: BackButton(onPressed: widget.busy ? null : widget.onBack),
          title: Text('Payment options', style: type(20, weight: 850)),
          actions: [
            if (!widget.hosted)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 16),
                child: Text(
                  'Test mode',
                  style: type(12, weight: 800, color: action),
                ),
              ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          children: [
            PaymentAmountSummary(
              amount: amount,
              venue: widget.venue,
              appointment: widget.appointment,
              holdSeconds: widget.holdSeconds,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
              child: Text(
                widget.hosted
                    ? 'Secure checkout by Razorpay'
                    : 'Simulated checkout. No money is charged.',
                style: type(11, color: secondary),
              ),
            ),
            if (widget.error case final error?) ...[
              const SizedBox(height: 8),
              PaymentFailureScreen(
                icon: Icons.info_outline_rounded,
                title: widget.onCheck != null
                    ? 'Payment status unverified'
                    : 'Couldn’t complete the request',
                detail: error,
              ),
            ],
            if (widget.onCheck != null)
              TextButton(
                onPressed: widget.onCheck,
                child: const Text('Check payment status'),
              ),
            if (widget.savings > 0) ...[
              const SizedBox(height: 10),
              CheckoutSavings(widget.savings),
            ],
            const SizedBox(height: 18),
            if (widget.hosted)
              const CheckoutSurface(
                child: ListTile(
                  leading: Icon(Icons.account_balance_wallet_outlined),
                  title: Text('Choose your payment method on Razorpay'),
                  subtitle: Text('UPI, cards, wallets and net banking'),
                ),
              )
            else ...[
              Text('Pay with UPI', style: type(19, weight: 850)),
              const SizedBox(height: 8),
              for (final app in UpiApp.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: UpiPaymentMethodTile(
                    app: app,
                    selected:
                        selected.method == TestPaymentMethod.upi &&
                        selected.app == app,
                    onTap: widget.busy
                        ? null
                        : () {
                            selectionFeedback(context);
                            ref.read(provider.notifier).selectApp(app);
                          },
                  ),
                ),
              const SizedBox(height: 5),
              CheckoutSurface(
                child: ExpansionTile(
                  expansionAnimationStyle: sheetMotion(context),
                  title: Text(
                    'Other test methods',
                    style: type(15, weight: 800),
                  ),
                  children: [
                    for (final method in _otherMethods)
                      ListTile(
                        leading: _PaymentMark(method: method),
                        title: Text(method.label, style: type(14, weight: 800)),
                        subtitle: Text(
                          method == selected.method
                              ? method.instrument
                              : method.detail,
                        ),
                        trailing: PaymentChoice(
                          selected: selected.method == method,
                        ),
                        onTap: widget.busy
                            ? null
                            : () {
                                selectionFeedback(context);
                                ref
                                    .read(provider.notifier)
                                    .selectMethod(method);
                              },
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            ExpandableBillDetails(
              original: widget.original,
              savings:
                  widget.savings -
                  widget.adjustments.fold<int>(0, (n, a) => n + a.amount),
              adjustments: widget.adjustments,
              tax: widget.tax,
              fees: widget.fees,
              total: widget.total,
              initiallyExpanded: false,
            ),
            const SizedBox(height: 8),
            if (!widget.hosted)
              CheckoutSurface(
                child: ExpansionTile(
                  expansionAnimationStyle: sheetMotion(context),
                  title: Text('Test outcome', style: type(14, weight: 800)),
                  subtitle: Text(_outcome.label, style: type(12)),
                  childrenPadding: const EdgeInsets.all(8),
                  children: [
                    Wrap(
                      spacing: 7,
                      children: [
                        for (final outcome in TestOutcome.values)
                          ChoiceChip(
                            label: Text(outcome.label),
                            selected: outcome == _outcome,
                            onSelected: widget.busy
                                ? null
                                : (_) => setState(() => _outcome = outcome),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            if (widget.onCancel != null)
              TextButton(
                onPressed: widget.onCancel,
                child: const Text('Cancel reservation'),
              ),
          ],
        ),
        bottomNavigationBar: Material(
          color: surface,
          elevation: 8,
          borderRadius: BorderRadius.circular(22),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _terms,
                    title: Text(
                      widget.hosted
                          ? 'I accept the booking and cancellation terms'
                          : 'I accept the test checkout terms',
                      style: type(12),
                    ),
                    onChanged: widget.busy
                        ? null
                        : (value) => setState(() => _terms = value ?? false),
                  ),
                  Row(
                    children: [
                      if (widget.hosted)
                        const Icon(Icons.lock_outline_rounded)
                      else
                        _PaymentMark(
                          method: selected.method,
                          app: selected.app,
                        ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Semantics(
                          label: 'Pay using $label',
                          excludeSemantics: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pay using',
                                style: type(13, color: secondary),
                              ),
                              Text(label, style: type(18, weight: 850)),
                            ],
                          ),
                        ),
                      ),
                      if (!widget.hosted)
                        TextButton(
                          onPressed: widget.busy
                              ? null
                              : () => _changeMethod(selected),
                          style: TextButton.styleFrom(
                            foregroundColor: action,
                            padding: const EdgeInsetsDirectional.only(
                              start: 10,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Change', style: type(15, weight: 800)),
                              const Icon(Icons.chevron_right_rounded, size: 20),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (widget.holdSeconds case final seconds?)
                    ValueListenableBuilder<int>(
                      valueListenable: seconds,
                      builder: (_, remaining, _) => SwipeToPayButton(
                        hosted: widget.hosted,
                        amount: amount,
                        enabled: allowsPayment && remaining > 0,
                        onConfirmed: _pay,
                      ),
                    )
                  else
                    swipe,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class PaymentAmountSummary extends StatelessWidget {
  const PaymentAmountSummary({
    super.key,
    required this.amount,
    required this.venue,
    required this.appointment,
    this.holdSeconds,
  });

  final String amount, venue, appointment;
  final ValueListenable<int>? holdSeconds;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final title = dark ? const Color(0xfff4f4f5) : const Color(0xff181b24);
    final detail = dark ? const Color(0xffc6ccdd) : const Color(0xff515c74);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: dark ? const Color(0xff393f51) : const Color(0xffdce1ee),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [
                  (Festival.of(context)?.deep ?? Brand.darkTint),
                  const Color(0xff1b1c21),
                ]
              : [(Festival.of(context)?.soft ?? Brand.pale), Colors.white],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Amount payable',
                  style: type(13, weight: 750, color: detail),
                ),
              ),
              if (holdSeconds case final seconds?)
                Flexible(
                  child: CheckoutHoldLabel(
                    seconds,
                    style: type(12, weight: 800, color: detail),
                  ),
                ),
            ],
          ),
          Text(
            amount,
            style: type(
              34,
              weight: 900,
              color: title,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          const SizedBox(height: 7),
          Text(venue, style: type(14, weight: 850, color: title)),
          Text(appointment, style: type(12, color: detail)),
        ],
      ),
    );
  }
}

class UpiPaymentMethodTile extends StatelessWidget {
  const UpiPaymentMethodTile({
    super.key,
    required this.app,
    required this.selected,
    required this.onTap,
  });

  final UpiApp app;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    final border = dark ? const Color(0xff34363d) : const Color(0xffdedfe5);
    final duration = motionDuration(context, const Duration(milliseconds: 180));
    final radius = BorderRadius.circular(13);
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedContainer(
        duration: duration,
        decoration: BoxDecoration(
          color: selected
              ? dark
                    ? (Festival.of(context)?.sky ?? Brand.darkSurface)
                    : (Festival.of(context)?.soft ?? Brand.pale)
              : dark
              ? const Color(0xff1b1c21)
              : Colors.white,
          border: Border.all(color: selected ? accent : border),
          borderRadius: radius,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: ListTile(
            shape: RoundedRectangleBorder(borderRadius: radius),
            contentPadding: const EdgeInsets.symmetric(horizontal: 11),
            minVerticalPadding: 6,
            leading: _PaymentMark(app: app),
            title: Text(app.label, style: type(14, weight: 850)),
            subtitle: Text(
              app.detail,
              style: type(
                11,
                color: dark ? const Color(0xffa5a7b0) : const Color(0xff606370),
              ),
            ),
            trailing: PaymentChoice(selected: selected, duration: duration),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}

class _PaymentMark extends StatelessWidget {
  const _PaymentMark({
    this.method = TestPaymentMethod.upi,
    this.app = UpiApp.googlePay,
  });
  final TestPaymentMethod method;
  final UpiApp app;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: const Color(0xffe8e8e8)),
      borderRadius: BorderRadius.circular(10),
    ),
    child: method == TestPaymentMethod.upi
        ? Image.asset(
            'assets/payments/${app.assetName}.png',
            width: 27,
            height: 27,
            excludeFromSemantics: true,
          )
        : Icon(method.icon, size: 22, color: const Color(0xff543f56)),
  );
}
