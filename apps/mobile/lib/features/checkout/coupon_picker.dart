import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../discovery/marketplace.dart';

Color couponAccent(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
    ? const Color(0xffffad78)
    : const Color(0xffaa4107);

class CouponPicker extends StatefulWidget {
  const CouponPicker({
    super.key,
    required this.total,
    required this.offers,
    required this.best,
    required this.selected,
    required this.timezone,
    required this.error,
    required this.busy,
    required this.onBack,
    required this.onApply,
  });
  final int total;
  final List<Map<String, dynamic>> offers;
  final String? best, selected, error;
  final String timezone;
  final bool busy;
  final VoidCallback onBack;
  final ValueChanged<String> onApply;
  @override
  State<CouponPicker> createState() => _CouponPickerState();
}

class _CouponPickerState extends State<CouponPicker> {
  final code = TextEditingController();
  final moreAnchor = GlobalKey();
  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final sections = {
      'Best coupon': widget.offers.where(
        (o) => o['code'] == widget.best && o['reason'] == null,
      ),
      'Offers to unlock': widget.offers.where((o) => o['reason'] != null),
      'More offers': widget.offers.where(
        (o) => o['code'] != widget.best && o['reason'] == null,
      ),
    };
    final showJump =
        sections['More offers']!.isNotEmpty &&
        (sections['Best coupon']!.isNotEmpty ||
            sections['Offers to unlock']!.isNotEmpty);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: c.surface,
        centerTitle: false,
        leading: BackButton(onPressed: widget.busy ? null : widget.onBack),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'APPLY COUPON',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            Text(
              'Your cart: ${marketMoney(widget.total)}',
              style: TextStyle(fontSize: 12, color: c.onSurfaceVariant),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: c.surface,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 15),
                  child: TextField(
                    key: const ValueKey('coupon-code'),
                    controller: code,
                    enabled: !widget.busy,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 32,
                    textInputAction: TextInputAction.done,
                    autocorrect: false,
                    onSubmitted: (value) {
                      if (value.trim().isNotEmpty) {
                        widget.onApply(value.trim());
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'Enter Coupon Code',
                      counterText: '',
                      suffixIcon: ValueListenableBuilder(
                        valueListenable: code,
                        builder: (_, value, _) => TextButton(
                          key: const ValueKey('submit-coupon'),
                          onPressed: widget.busy || value.text.trim().isEmpty
                              ? null
                              : () => widget.onApply(value.text.trim()),
                          child: const Text('APPLY'),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (widget.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      widget.error!,
                      style: TextStyle(color: c.error),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.offers.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 28),
                        child: Text(
                          'No listed coupons for this booking. If you have a code, enter it above.',
                        ),
                      ),
                    for (final section in sections.entries)
                      if (section.value.isNotEmpty) ...[
                        Padding(
                          key: section.key == 'More offers' ? moreAnchor : null,
                          padding: const EdgeInsets.fromLTRB(2, 22, 0, 12),
                          child: Text(
                            section.key,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        for (final o in section.value)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _CouponTicket(
                              key: ValueKey(o['code'] as String),
                              offer: o,
                              timezone: widget.timezone,
                              selected: o['code'] == widget.selected,
                              busy: widget.busy,
                              onApply: widget.onApply,
                            ),
                          ),
                      ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton:
          showJump && MediaQuery.viewInsetsOf(context).bottom == 0
          ? FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: c.onSurface,
                foregroundColor: c.surface,
              ),
              onPressed: () => Scrollable.ensureVisible(
                moreAnchor.currentContext!,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 330),
                curve: Curves.easeOutCubic,
              ),
              icon: const Icon(Icons.arrow_downward, size: 16),
              label: const Text('View more offers'),
            )
          : null,
    );
  }
}

class _CouponTicket extends StatefulWidget {
  const _CouponTicket({
    super.key,
    required this.offer,
    required this.selected,
    required this.busy,
    required this.timezone,
    required this.onApply,
  });
  final Map<String, dynamic> offer;
  final bool selected, busy;
  final String timezone;
  final ValueChanged<String> onApply;
  @override
  State<_CouponTicket> createState() => _CouponTicketState();
}

class _CouponTicketState extends State<_CouponTicket> {
  bool expanded = false;
  @override
  Widget build(BuildContext context) {
    final o = widget.offer, c = Theme.of(context).colorScheme;
    final eligible = o['reason'] == null;
    final amount = o['saving'] as int, code = o['code'] as String;
    final value = o['value'] as int?;
    final ribbon = value == null
        ? (amount > 0 ? '${marketMoney(amount)} OFF' : 'OFFER')
        : o['percent'] == true
        ? '${NumberFormat('0.##').format(value / 100)}% OFF'
        : '${marketMoney(value)} OFF';
    final minimum = o['minimum'] as int;
    final cap = o['cap'] as int?;
    final description = (o['description'] as String).trim();
    final termsSummary = [
      description.isNotEmpty ? description : o['title'] as String,
      if (minimum > 0) 'Minimum booking ${marketMoney(minimum)}',
      if (cap != null) 'Maximum discount ${marketMoney(cap)}',
    ].join(' · ');
    return ClipPath(
      clipper: const _TicketEdge(),
      child: Material(
        color: c.surface,
        child: Stack(
          children: [
            Positioned(
              top: 0,
              bottom: 0,
              left: 0,
              width: 46,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: eligible
                        ? const [Color(0xfffa7929), Color(0xffd04a07)]
                        : const [Color(0xff9798a0), Color(0xff747680)],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          ribbon,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(60, 12, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          code,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: !eligible || widget.selected || widget.busy
                            ? null
                            : () => widget.onApply(code),
                        style: TextButton.styleFrom(
                          foregroundColor: couponAccent(context),
                        ),
                        child: Text(widget.selected ? 'APPLIED' : 'APPLY'),
                      ),
                    ],
                  ),
                  Text(
                    eligible
                        ? 'Save ${marketMoney(amount)} on this booking!'
                        : o['message'] as String? ??
                              'Unavailable for this booking.',
                    style: TextStyle(
                      color: eligible ? c.secondary : c.onSurfaceVariant,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Divider(height: 24),
                  Text(
                    termsSummary,
                    style: TextStyle(color: c.onSurfaceVariant, fontSize: 13),
                  ),
                  AnimatedSize(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 200),
                    alignment: Alignment.topLeft,
                    child: expanded
                        ? Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if ((o['terms'] as String).isNotEmpty)
                                  Text(o['terms'] as String),
                                Text(
                                  "Valid until ${DateFormat.yMMMd().format(marketLocalTime(DateTime.parse(o['expiresAt'] as String), widget.timezone))}",
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      alignment: Alignment.centerLeft,
                      foregroundColor: c.onSurface,
                    ),
                    onPressed: () => setState(() => expanded = !expanded),
                    child: Text(expanded ? '− LESS' : '+ MORE'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketEdge extends CustomClipper<Path> {
  const _TicketEdge();
  @override
  Path getClip(Size size) {
    final outline = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)),
      );
    final cuts = Path();
    for (var i = -2; i <= 2; i++) {
      cuts.addOval(
        Rect.fromCircle(center: Offset(0, size.height / 2 + i * 15), radius: 4),
      );
    }
    return Path.combine(PathOperation.difference, outline, cuts);
  }

  @override
  bool shouldReclip(_TicketEdge oldClipper) => false;
}

class CouponApplying extends StatelessWidget {
  const CouponApplying({super.key});
  @override
  Widget build(BuildContext context) => Stack(
    children: [
      const ModalBarrier(dismissible: false, color: Color(0x660e152a)),
      Align(
        alignment: Alignment.bottomCenter,
        child: TweenAnimationBuilder<double>(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 180),
          tween: Tween(begin: 1, end: 0),
          curve: Curves.easeOutCubic,
          builder: (context, y, child) =>
              FractionalTranslation(translation: Offset(0, y), child: child),
          child: Material(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: const Text(
                        'Applying coupon',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(height: 14),
                    LinearProgressIndicator(color: couponAccent(context)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

Future<void> showCouponConfirmation(
  BuildContext context,
  String code,
  int amount,
) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: const Color(0x660e152a),
  transitionDuration: MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 210),
  transitionBuilder: (_, a, _, child) => FadeTransition(
    opacity: a,
    child: ScaleTransition(
      scale: Tween(
        begin: .94,
        end: 1.0,
      ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
      child: child,
    ),
  ),
  pageBuilder: (context, _, _) {
    final c = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.verified_rounded, color: c.secondary, size: 42),
                const SizedBox(height: 12),
                Text(
                  '“$code” applied',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Text(
                  '${marketMoney(amount)} savings with this coupon.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      minimumSize: const Size.fromHeight(46),
                      backgroundColor:
                          Theme.of(context).brightness == Brightness.dark
                          ? couponAccent(context)
                          : const Color(0xffbf4500),
                      foregroundColor:
                          Theme.of(context).brightness == Brightness.dark
                          ? Colors.black
                          : Colors.white,
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Yay!'),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.cancel, size: 22),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  },
);
