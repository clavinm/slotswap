import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../preview/fixtures.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';
import 'checkout_components.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen(this.booking, {super.key, required this.onPaid});
  final PreviewBooking booking;
  final ValueChanged<PreviewReceipt> onPaid;

  @override
  State<CheckoutScreen> createState() => _CheckoutState();
}

class _CheckoutState extends State<CheckoutScreen> {
  int method = 0;
  bool submitted = false;
  bool showMethods = false;
  static const methods = [
    ('Test UPI', 'Simulated instant payment', Icons.qr_code_rounded),
    ('Test card', 'Simulated credit or debit card', Icons.credit_card_rounded),
    (
      'Test wallet',
      'Simulated digital wallet',
      Icons.account_balance_wallet_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final colors = Theme.of(context).colorScheme;
    final savings = b.venue.original - b.slot.price;
    return PopScope(
      canPop: !showMethods,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && showMethods) setState(() => showMethods = false);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: showMethods
              ? BackButton(onPressed: () => setState(() => showMethods = false))
              : null,
          title: Text(
            showMethods ? 'Payment options' : 'Checkout',
            style: type(23, weight: 800),
          ),
          actions: const [
            Padding(padding: EdgeInsets.only(right: 16), child: PreviewTag()),
          ],
        ),
        bottomNavigationBar: showMethods
            ? BookingDock(
                caption: 'Demo total',
                amount: money(b.slot.price),
                action: PrimaryAction(
                  'Pay in demo',
                  icon: Icons.lock_outline_rounded,
                  onPressed: submitted
                      ? null
                      : () {
                          setState(() => submitted = true);
                          widget.onPaid(PreviewReceipt(b, methods[method].$1));
                        },
                ),
              )
            : ReviewDock(
                total: b.slot.price * 100,
                onProceed: () => setState(() => showMethods = true),
              ),
        body: ListView(
          key: ValueKey(showMethods),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
          children: [
            if (!showMethods) ...[
              Text('Review your booking', style: type(25, weight: 850)),
              const SizedBox(height: 12),
            ],
            CheckoutSurface(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(11),
                      child: SizedBox(
                        width: 68,
                        height: 76,
                        child: Photo(b.venue.photos.first),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(b.venue.name, style: type(17, weight: 800)),
                          const SizedBox(height: 5),
                          Text(
                            '${DateFormat('EEE, d MMM').format(b.date)} · ${b.slot.label}',
                            style: type(13),
                          ),
                          Text(
                            '${b.resource} · ${b.venue.area}',
                            style: type(12, color: colors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (savings > 0) ...[
              CheckoutSavings(savings * 100),
              const SizedBox(height: 12),
            ],
            if (showMethods) ...[
              Text('Simulated payment methods', style: type(19, weight: 800)),
              const SizedBox(height: 8),
              for (final (index, option) in methods.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    selected: method == index,
                    button: true,
                    child: Material(
                      color: method == index
                          ? colors.primaryContainer
                          : colors.surface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                        side: BorderSide(
                          color: method == index
                              ? colors.primary
                              : colors.outlineVariant,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        onTap: () {
                          selectionFeedback(context);
                          setState(() => method = index);
                        },
                        leading: Icon(option.$3, color: colors.primary),
                        title: Text(option.$1, style: type(15, weight: 800)),
                        subtitle: Text(
                          option.$2,
                          style: type(12, color: colors.onSurfaceVariant),
                        ),
                        trailing: PaymentChoice(selected: method == index),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 5),
            ],
            CheckoutBill(
              original: b.venue.original * 100,
              savings: savings * 100,
              fees: 0,
              total: b.slot.price * 100,
            ),
            const SizedBox(height: 12),
            Text(
              'Sample checkout. No charge or reservation is made.',
              style: type(13, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class ConfirmationScreen extends StatelessWidget {
  const ConfirmationScreen(
    this.receipt, {
    super.key,
    required this.onDone,
    this.fromBookings = false,
  });

  final PreviewReceipt receipt;
  final ValueChanged<bool> onDone;
  final bool fromBookings;

  @override
  Widget build(BuildContext context) {
    final b = receipt.booking;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: court,
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(20, 8, 20, 8),
          child: Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PrimaryAction(
                    fromBookings ? 'Back to bookings' : 'View sample booking',
                    icon: Icons.confirmation_number_outlined,
                    onPressed: () => onDone(true),
                  ),
                  if (!fromBookings)
                    TextButton(
                      onPressed: () => onDone(false),
                      style: TextButton.styleFrom(foregroundColor: cream),
                      child: const Text('Back to home'),
                    ),
                ],
              ),
            ),
          ),
        ),
        body: SafeArea(
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 5, 20, 14),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(child: Wordmark(light: true)),
                      const PreviewTag(light: true),
                      IconButton(
                        tooltip: 'Close confirmation',
                        onPressed: () => onDone(false),
                        icon: const Icon(Icons.close, color: cream),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Align(
                    child: ConfirmationMark(
                      background: orange,
                      foreground: ink,
                    ),
                  ),
                  const SizedBox(height: 11),
                  Text(
                    fromBookings ? 'Sample ticket' : 'You’re all set.',
                    textAlign: TextAlign.center,
                    style: type(34, weight: 800, color: cream),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    fromBookings
                        ? 'Demo booking · SS-DEMO'
                        : 'Sample booking confirmation',
                    textAlign: TextAlign.center,
                    style: type(13, color: const Color(0xffc6d6ca)),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    decoration: BoxDecoration(
                      color: cream,
                      borderRadius: BorderRadius.circular(17),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: SizedBox(
                                  width: 57,
                                  height: 59,
                                  child: Photo(b.venue.photos.first),
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      b.venue.name,
                                      style: type(17, weight: 800, color: ink),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${b.venue.area}, Mangaluru',
                                      style: type(
                                        12,
                                        color: const Color(0xff526158),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(15, 0, 15, 14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: _TicketFact(
                                      'Date',
                                      DateFormat('EEE, d MMM').format(b.date),
                                    ),
                                  ),
                                  Expanded(
                                    child: _TicketFact('Time', b.slot.label),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 11),
                              Row(
                                children: [
                                  Expanded(
                                    child: _TicketFact('Resource', b.resource),
                                  ),
                                  Expanded(
                                    child: _TicketFact(
                                      'Demo amount',
                                      money(b.slot.price),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                          child: _TicketFact(
                            'Demo payment method',
                            receipt.method,
                          ),
                        ),
                        const _Perforation(),
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Icon(
                                Icons.qr_code_2_rounded,
                                color: ink,
                                size: 58,
                              ),
                              SizedBox(height: 4),
                              Text(
                                'QR preview only',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12,
                                  color: ink,
                                ),
                              ),
                              Text(
                                'Sample reference · SS-DEMO',
                                style: TextStyle(
                                  fontFamily: 'Manrope',
                                  fontSize: 11,
                                  color: Color(0xff526158),
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

class _TicketFact extends StatelessWidget {
  const _TicketFact(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: type(11, color: const Color(0xff526158))),
      const SizedBox(height: 3),
      Text(value, style: type(14, weight: 800, color: ink)),
    ],
  );
}

class _Perforation extends StatelessWidget {
  const _Perforation();
  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 18, child: CustomPaint(painter: _TicketEdge()));
}

class _TicketEdge extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final punch = Paint()..color = court;
    final dash = Paint()
      ..color = const Color(0xff9ba89d)
      ..strokeWidth = 1;
    canvas.drawCircle(Offset(0, size.height / 2), 9, punch);
    canvas.drawCircle(Offset(size.width, size.height / 2), 9, punch);
    for (double x = 14; x < size.width - 14; x += 8) {
      canvas.drawLine(
        Offset(x, size.height / 2),
        Offset(x + 4, size.height / 2),
        dash,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TicketEdge oldDelegate) => false;
}
