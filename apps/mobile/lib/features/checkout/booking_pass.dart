import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../shared/design.dart';
import '../../shared/ticket_refresh_indicator.dart';
import '../../shared/motion.dart';
import 'ticket_coupon.dart';

/// The same piece of paper unfolds in place, keeping the header stationary.
class BookingPass extends StatefulWidget {
  const BookingPass({
    super.key,
    required this.venue,
    required this.locality,
    required this.service,
    required this.appointment,
    required this.resource,
    required this.photo,
    required this.status,
    required this.reference,
    required this.total,
    required this.note,
    required this.bill,
    required this.footer,
    required this.onClose,
    this.qr,
    this.coupons = const [],
    this.actions,
    required this.onHelp,
    this.onRefresh,
  });

  final String venue,
      locality,
      service,
      appointment,
      resource,
      status,
      reference,
      total,
      note;
  final Widget photo, bill, footer;
  final String? qr;
  final List<({String code, int amount})> coupons;
  final Widget? actions;
  final VoidCallback onClose, onHelp;
  final Future<void> Function()? onRefresh;

  @override
  State<BookingPass> createState() => _BookingPassState();
}

class _BookingPassState extends State<BookingPass> {
  bool expanded = false;
  void toggle() => setState(() => expanded = !expanded);

  Future<void> share(BuildContext anchor) async {
    final box = anchor.findRenderObject() as RenderBox;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: [
            widget.status,
            widget.venue,
            widget.service,
            widget.appointment,
            widget.resource,
            widget.locality,
          ].join('\n'),
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open sharing. Try again.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final ground = expanded
        ? const Color(0xff292a2b)
        : dark
        ? const Color(0xff222426)
        : const Color(0xffd8d8d8);
    final ink = expanded || dark ? Colors.white : const Color(0xff27282a);
    final paper = dark ? c.surfaceContainer : Colors.white;
    final band = dark ? c.surfaceContainerHigh : const Color(0xfff5f5f5);
    final duration = motionDuration(context, const Duration(milliseconds: 300));
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: SizedBox(width: 62, height: 92, child: widget.photo),
        ),
        const SizedBox(width: 15),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.venue, style: type(17, weight: 800, height: 1.2)),
              const SizedBox(height: 6),
              Text(widget.service, style: type(12, color: c.onSurfaceVariant)),
              const SizedBox(height: 6),
              Text(widget.appointment, style: type(12, weight: 650)),
              const SizedBox(height: 5),
              Text(widget.locality, style: type(12, color: c.onSurfaceVariant)),
            ],
          ),
        ),
        const SizedBox(width: 4),
        RotatedBox(
          quarterTurns: 3,
          child: Text(
            'M-Ticket',
            style: type(10, weight: 650, color: c.onSurfaceVariant),
          ),
        ),
      ],
    );

    Widget scroll = ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 18),
      children: [
        AnimatedContainer(
          duration: duration,
          padding: const EdgeInsets.only(bottom: 20),
          decoration: BoxDecoration(
            color: ground,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(18),
            ),
          ),
          child: Column(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Builder(
                    builder: (anchor) => TextButton.icon(
                      onPressed: () => share(anchor),
                      icon: const Icon(Icons.share_outlined, size: 16),
                      label: Text(
                        'SHARE YOUR TICKET',
                        style: type(12, weight: 650),
                      ),
                      style: TextButton.styleFrom(foregroundColor: ink),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: 'Close ticket',
                      onPressed: expanded ? toggle : widget.onClose,
                      icon: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: ink.withValues(alpha: .65)),
                        ),
                        child: Icon(Icons.close_rounded, size: 25, color: ink),
                      ),
                    ),
                  ),
                ],
              ),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 492),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 5, 24, 0),
                    child: Material(
                      elevation: 3,
                      shadowColor: Colors.black26,
                      color: paper,
                      borderRadius: BorderRadius.circular(16),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 17, 12, 6),
                            child: head,
                          ),
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 15,
                                ),
                                child: TextButton(
                                  style: TextButton.styleFrom(
                                    backgroundColor: band,
                                    foregroundColor: c.onSurface,
                                    minimumSize: const Size(
                                      double.infinity,
                                      38,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: toggle,
                                  child: Text(
                                    expanded
                                        ? 'Tap to hide details'
                                        : 'Tap for details & more actions',
                                    style: type(12, weight: 600),
                                  ),
                                ),
                              ),
                              for (final side in [
                                Alignment.centerLeft,
                                Alignment.centerRight,
                              ])
                                Align(
                                  alignment: side,
                                  child: FractionalTranslation(
                                    translation: Offset(side.x * .5, 0),
                                    child: AnimatedContainer(
                                      duration: duration,
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: ground,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 5, 14, 12),
                            child: _stub(context, duration),
                          ),
                          Container(
                            color: band,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            child: Text(
                              widget.note,
                              textAlign: TextAlign.center,
                              style: type(11, color: c.onSurfaceVariant),
                            ),
                          ),
                          if (expanded) ...[
                            TextButton.icon(
                              onPressed: widget.onHelp,
                              icon: const Icon(
                                Icons.support_agent_rounded,
                                size: 18,
                              ),
                              label: const Text('Help & support'),
                            ),
                            if (widget.actions != null) widget.actions!,
                          ],
                          const Divider(height: 1),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: TicketBillRow(
                              'Total amount',
                              widget.total,
                              strong: true,
                            ),
                          ),
                          AnimatedSize(
                            duration: duration,
                            alignment: Alignment.topCenter,
                            curve: Curves.easeOutCubic,
                            child: expanded
                                ? Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      14,
                                      0,
                                      14,
                                      14,
                                    ),
                                    child: widget.bill,
                                  )
                                : const SizedBox(width: double.infinity),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: TextButtonTheme(
            data: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: expanded ? Colors.white : c.onSurface,
              ),
            ),
            child: widget.footer,
          ),
        ),
        for (final (index, coupon) in widget.coupons.indexed)
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 492),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                child: TicketCoupon(
                  key: ValueKey(coupon.code),
                  coupon: coupon,
                  bookingReference: widget.reference,
                  index: index,
                  dark: dark || expanded,
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 30, 24, 12),
          child: Center(
            child: ExcludeSemantics(
              child: Opacity(
                opacity: .30,
                child: Wordmark(light: dark || expanded),
              ),
            ),
          ),
        ),
      ],
    );
    if (widget.onRefresh != null) {
      scroll = TicketRefreshIndicator(
        onRefresh: widget.onRefresh!,
        child: scroll,
      );
    }
    return PopScope(
      canPop: !expanded,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && expanded) toggle();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: expanded || dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: AnimatedContainer(
            color: expanded ? ground : theme.scaffoldBackgroundColor,
            duration: duration,
            child: SafeArea(child: scroll),
          ),
        ),
      ),
    );
  }

  Widget _stub(BuildContext context, Duration duration) {
    final c = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, bounds) {
        final inline =
            bounds.maxWidth >= 220 &&
            MediaQuery.textScalerOf(context).scale(16) < 24;
        final stacked = expanded || !inline;
        final qrSize = math.min(
          bounds.maxWidth,
          widget.qr == null
              ? 50.0
              : expanded
              ? 166.0
              : 104.0,
        );
        final facts = Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.status,
              textAlign: TextAlign.center,
              style: type(12, color: c.onSurfaceVariant),
            ),
            const SizedBox(height: 5),
            Text(
              widget.resource,
              textAlign: TextAlign.center,
              style: type(18, weight: 750),
            ),
            if (!expanded) ...[const SizedBox(height: 5), _referenceLabel()],
          ],
        );
        return AnimatedSize(
          duration: duration,
          alignment: Alignment.topCenter,
          curve: Curves.easeInOutCubic,
          child: Column(
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: qrSize),
                    child: AnimatedPadding(
                      duration: duration,
                      curve: Curves.easeInOutCubic,
                      padding: EdgeInsets.only(
                        left: stacked ? 0 : (qrSize + 20),
                        bottom: stacked ? qrSize + 12 : 0,
                      ),
                      child: Center(
                        child: SizedBox(width: double.infinity, child: facts),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: AnimatedAlign(
                      duration: duration,
                      curve: Curves.easeInOutCubic,
                      alignment: stacked
                          ? Alignment.bottomCenter
                          : Alignment.centerLeft,
                      child: AnimatedContainer(
                        duration: duration,
                        width: qrSize,
                        height: qrSize,
                        curve: Curves.easeInOutCubic,
                        child: widget.qr != null
                            ? Semantics(
                                button: true,
                                label: expanded ? 'Minimise QR' : 'Expand QR',
                                child: InkWell(
                                  onTap: toggle,
                                  borderRadius: BorderRadius.circular(10),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: PassCode(data: widget.qr!),
                                  ),
                                ),
                              )
                            : Center(
                                child: Icon(
                                  Icons.confirmation_number_outlined,
                                  color: c.onSurfaceVariant,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              if (expanded) ...[const SizedBox(height: 4), _referenceLabel()],
            ],
          ),
        );
      },
    );
  }

  Widget _referenceLabel() => Text(
    'BOOKING ID: ${widget.reference}',
    textAlign: TextAlign.center,
    style: type(10, weight: 750),
  );
}

class PassCode extends StatelessWidget {
  const PassCode({super.key, required this.data});
  final String data;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) => QrImageView(
      data: data,
      backgroundColor: Colors.white,
      padding: EdgeInsets.all(bounds.maxWidth * .13),
      semanticsLabel: 'Booking QR',
    ),
  );
}

class TicketBillRow extends StatelessWidget {
  const TicketBillRow(this.label, this.value, {super.key, this.strong = false});
  final String label, value;
  final bool strong;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: type(13, weight: strong ? 750 : 500)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: type(13, weight: strong ? 750 : 550),
          ),
        ),
      ],
    ),
  );
}
