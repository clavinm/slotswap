import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../preview/fixtures.dart';
import '../../shared/design.dart';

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
  static const methods = [
    ('Test UPI', 'Simulated instant payment', Icons.qr_code_rounded),
    ('Test card', 'Simulated card payment', Icons.credit_card_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('Checkout', style: type(20, weight: 800)),
        actions: const [
          Padding(padding: EdgeInsets.only(right: 16), child: PreviewTag()),
        ],
      ),
      bottomNavigationBar: BookingDock(
        caption: 'Demo total',
        amount: money(b.slot.price),
        action: PrimaryAction(
          'Pay in demo',
          icon: Icons.lock_outline_rounded,
          onPressed: submitted
              ? null
              : () {
                  setState(() => submitted = true);
                  final receipt = PreviewReceipt(b, methods[method].$1);
                  widget.onPaid(receipt);
                  Navigator.of(
                    context,
                  ).pushReplacementNamed('/confirmation', arguments: receipt);
                },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
        children: [
          _Panel(
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 67,
                    height: 72,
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
                      const SizedBox(height: 3),
                      Text(
                        '${b.resource} · ${b.venue.area}',
                        style: type(12, color: c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: court,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.science_outlined,
                  color: Color(0xffffa987),
                  size: 21,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Sample checkout. No charge or reservation is made.',
                    style: type(12, color: cream, height: 1.35),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 17),
          Text('Payment method', style: type(21, weight: 800)),
          const SizedBox(height: 8),
          for (final (index, option) in methods.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Semantics(
                selected: method == index,
                button: true,
                child: Material(
                  color: c.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: method == index ? c.primary : c.outlineVariant,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: () => setState(() => method = index),
                    leading: Icon(option.$3, color: c.primary, size: 23),
                    title: Text(option.$1, style: type(14, weight: 800)),
                    subtitle: Text(
                      option.$2,
                      style: type(11, color: c.onSurfaceVariant),
                    ),
                    trailing: Icon(
                      method == index
                          ? Icons.radio_button_checked_rounded
                          : Icons.radio_button_unchecked,
                      color: method == index ? c.primary : c.onSurfaceVariant,
                      size: 19,
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Text('Bill details', style: type(21, weight: 800)),
          const SizedBox(height: 8),
          _Panel(
            child: Column(
              children: [
                _BillLine('Appointment price', money(b.venue.original)),
                if (b.slot.price < b.venue.original)
                  _BillLine(
                    'Opening discount',
                    '−${money(b.venue.original - b.slot.price)}',
                    color: c.primary,
                  ),
                const _BillLine('Additional fees', '₹0'),
                const Divider(height: 14),
                _BillLine('Total payable', money(b.slot.price), strong: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.outlineVariant),
        borderRadius: BorderRadius.circular(13),
      ),
      child: child,
    );
  }
}

class _BillLine extends StatelessWidget {
  const _BillLine(this.label, this.value, {this.strong = false, this.color});
  final String label, value;
  final bool strong;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: type(strong ? 14 : 12, weight: strong ? 800 : 650),
          ),
        ),
        Text(value, style: type(strong ? 15 : 12, weight: 800, color: color)),
      ],
    ),
  );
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
    final staticMotion = MediaQuery.disableAnimationsOf(context);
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
                  Align(
                    child: TweenAnimationBuilder<double>(
                      duration: staticMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 300),
                      curve: Curves.easeOutBack,
                      tween: Tween(begin: .78, end: 1),
                      builder: (context, scale, child) =>
                          Transform.scale(scale: scale, child: child),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: const BoxDecoration(
                          color: orange,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 29,
                          color: ink,
                        ),
                      ),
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
