import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/market_widgets.dart';
import '../discovery/marketplace.dart';
import 'live_checkout_data.dart';
import 'checkout_components.dart';

enum DemoMethod {
  upi('UPI', 'Pay using a demo UPI app', Icons.bolt_rounded, 'Test UPI', ''),
  card(
    'Cards',
    'Credit, debit and RuPay',
    Icons.credit_card_outlined,
    'Test card',
    'Demo debit card •••• 4242',
  ),
  wallet(
    'Wallets',
    'Pay with a wallet balance',
    Icons.account_balance_wallet_outlined,
    'Test wallet',
    'SlotSwap demo wallet',
  ),
  bank(
    'Net banking',
    'Pay from a bank account',
    Icons.account_balance_outlined,
    'Test net banking',
    'Demo savings account •••• 1001',
  ),
  online(
    'Online payment',
    'Pay through the test gateway',
    Icons.layers_outlined,
    'Test online payment',
    'SlotSwap online payment simulator',
  );

  const DemoMethod(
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
  DemoMethod _method = DemoMethod.upi;
  String _app = 'Google Pay';
  TestOutcome _outcome = TestOutcome.success;
  bool _terms = false;
  bool _showMethods = false;
  static const _apps = [
    ('G', 'Google Pay', Color(0xff185abc)),
    ('पे', 'PhonePe', Color(0xff6324a8)),
    ('paytm', 'Paytm', Color(0xff005081)),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final booking = widget.booking;
    final dark = theme.brightness == Brightness.dark;
    final canvas = theme.scaffoldBackgroundColor;
    final line = colors.outlineVariant;
    final accent = colors.primary;
    if (!_showMethods) return _review();
    final paymentable = widget.canPay && !widget.busy && _terms;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !widget.busy) setState(() => _showMethods = false);
      },
      child: Scaffold(
        backgroundColor: canvas,
        appBar: AppBar(
          backgroundColor: canvas,
          leading: BackButton(
            onPressed: widget.busy
                ? null
                : () => setState(() => _showMethods = false),
          ),
          title: Text('Payment options', style: type(20, weight: 800)),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Chip(
                label: const Text('Test mode'),
                labelStyle: type(11, weight: 800, color: accent),
                backgroundColor: accent.withValues(alpha: .10),
                side: BorderSide.none,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 1, 16, 20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Amount payable',
                        style: type(13, color: colors.onSurfaceVariant),
                      ),
                      Text(
                        marketMoney(booking.total),
                        style: type(30, weight: 850),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: CheckoutHoldLabel(
                    widget.holdSeconds,
                    style: type(12, weight: 800, color: accent),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            MotionEntrance(
              duration: responseMotion,
              travel: 3,
              child: CheckoutOrder(booking),
            ),
            if (widget.error case final error?)
              Semantics(
                liveRegion: true,
                child: Text(error, style: type(13, color: colors.error)),
              ),
            if (widget.onCheck != null)
              TextButton(
                onPressed: widget.onCheck,
                child: const Text('Check payment status'),
              ),
            if (booking.savings > 0) ...[
              const SizedBox(height: 10),
              CheckoutSavings(booking.savings),
            ],
            const SizedBox(height: 16),
            Text('Simulated payment methods', style: type(18, weight: 800)),
            const SizedBox(height: 7),
            for (final method in DemoMethod.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Material(
                  color: _method == method
                      ? accent.withValues(alpha: .035)
                      : colors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(11),
                    side: BorderSide(color: _method == method ? accent : line),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: MotionResize(
                    child: Column(
                      children: [
                        Semantics(
                          selected: _method == method,
                          button: true,
                          child: ListTile(
                            dense: true,
                            minTileHeight: 49,
                            horizontalTitleGap: 9,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                            ),
                            leading: Icon(method.icon, color: accent, size: 23),
                            title: Text(
                              method.label,
                              style: type(14, weight: 800),
                            ),
                            subtitle: Text(
                              method.detail,
                              style: type(11, color: colors.onSurfaceVariant),
                            ),
                            trailing: PaymentChoice(
                              selected: _method == method,
                            ),
                            onTap: widget.busy
                                ? null
                                : () {
                                    if (_method == method) return;
                                    selectionFeedback(context);
                                    setState(() => _method = method);
                                  },
                          ),
                        ),
                        if (_method == method && method == DemoMethod.upi)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                            child: Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: 5,
                                  children: [
                                    for (final (logo, name, color) in _apps)
                                      Expanded(
                                        child: _UpiApp(
                                          logo: logo,
                                          name: name,
                                          color: color,
                                          selected: _app == name,
                                          accent: accent,
                                          onTap: widget.busy
                                              ? null
                                              : () =>
                                                    setState(() => _app = name),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Expanded(child: Divider()),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Text('or', style: type(11)),
                                    ),
                                    const Expanded(child: Divider()),
                                  ],
                                ),
                                Semantics(
                                  selected: _app == 'Demo UPI ID',
                                  button: true,
                                  child: ListTile(
                                    dense: true,
                                    minTileHeight: 46,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      side: BorderSide(
                                        color: _app == 'Demo UPI ID'
                                            ? accent
                                            : line,
                                      ),
                                    ),
                                    tileColor: colors.surface,
                                    leading: Icon(
                                      Icons.bolt_rounded,
                                      color: accent,
                                      size: 18,
                                    ),
                                    horizontalTitleGap: 6,
                                    title: Text(
                                      'Use demo ID · slotswap@demo',
                                      style: type(11),
                                    ),
                                    trailing: Icon(
                                      _app == 'Demo UPI ID'
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_off,
                                      color: accent,
                                      size: 17,
                                    ),
                                    onTap: widget.busy
                                        ? null
                                        : () => setState(
                                            () => _app = 'Demo UPI ID',
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (_method == method && method != DemoMethod.upi)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 17,
                                  color: accent,
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    method.instrument,
                                    style: type(12),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            CheckoutBill(
              original: booking.original,
              savings: booking.savings,
              fees: booking.fees,
              total: booking.total,
            ),
            const SizedBox(height: 8),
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
            const SizedBox(height: 8),
            Text(
              'Customer · ${booking.customerName}',
              style: type(12, weight: 800),
            ),
            Text(booking.customerEmail, style: type(11)),
            TextButton(
              onPressed: widget.onCancel,
              child: const Text('Cancel reservation'),
            ),
          ],
        ),
        bottomNavigationBar: Material(
          color: canvas,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: line)),
            ),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(16, 3, 16, 9),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _terms,
                    title: Text(
                      'I accept the test checkout terms',
                      style: type(12),
                    ),
                    onChanged: widget.busy
                        ? null
                        : (value) => setState(() => _terms = value ?? false),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 15,
                        color: dark
                            ? const Color(0xffa5e0ae)
                            : const Color(0xff166229),
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          'SlotSwap test payment · No money is charged',
                          textAlign: TextAlign.center,
                          style: type(10, color: colors.onSurfaceVariant),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  SizedBox(
                    width: double.infinity,
                    child: ValueListenableBuilder<int>(
                      valueListenable: widget.holdSeconds,
                      builder: (_, seconds, child) => FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: dark
                              ? SlotColors.darkOrange
                              : SlotColors.strong,
                          foregroundColor: ink,
                          disabledBackgroundColor: dark
                              ? const Color(0xff593520)
                              : const Color(0xffffdcc5),
                          disabledForegroundColor: dark
                              ? const Color(0xffffd2ae)
                              : const Color(0xff77340d),
                          minimumSize: const Size(0, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        onPressed: paymentable && seconds > 0
                            ? () => widget.onPay(
                                _method == DemoMethod.upi
                                    ? 'Test UPI · $_app'
                                    : _method.value,
                                _outcome,
                              )
                            : null,
                        child: child,
                      ),
                      child: MotionValue(
                        alignment: Alignment.center,
                        child: Row(
                          key: ValueKey(widget.busy),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                widget.busy
                                    ? 'Processing…'
                                    : 'Pay ${marketMoney(booking.total)}',
                                textAlign: TextAlign.center,
                                style: type(17, weight: 800),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (widget.busy)
                              const MotionProgress(
                                'Processing test payment',
                                compact: true,
                              )
                            else
                              const Icon(Icons.arrow_forward_rounded, size: 19),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
              message: 'Secure test checkout',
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
              const SizedBox(width: 8),
              Text(
                'Test mode',
                style: type(12, color: colors.onSurfaceVariant),
              ),
            ],
          ),
          if (booking.savings > 0) ...[
            const SizedBox(height: 12),
            CheckoutSavings(booking.savings),
          ],
          const SizedBox(height: 16),
          CheckoutBill(
            original: booking.original,
            savings: booking.savings,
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

class _UpiApp extends StatelessWidget {
  const _UpiApp({
    required this.logo,
    required this.name,
    required this.color,
    required this.selected,
    required this.accent,
    this.onTap,
  });
  final String logo, name;
  final Color color, accent;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    child: Material(
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected
              ? accent
              : Theme.of(context).colorScheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
          child: Column(
            children: [
              Text(logo, style: type(14, weight: 800, color: color)),
              const SizedBox(height: 3),
              Text(
                name,
                textAlign: TextAlign.center,
                style: type(10, weight: 800),
              ),
            ],
          ),
        ),
      ),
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
