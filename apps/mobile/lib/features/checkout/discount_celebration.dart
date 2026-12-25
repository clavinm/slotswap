import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../discovery/marketplace.dart';

class DiscountCelebration extends StatefulWidget {
  const DiscountCelebration({
    super.key,
    required this.amount,
    required this.reviewing,
    required this.child,
  });

  final int amount;
  final bool reviewing;
  final Widget child;

  @override
  State<DiscountCelebration> createState() => _DiscountCelebrationState();
}

const _launchAtMs = 310;
const _cardFadeAtMs = 1500;
const _cardFadeTimeMs = 180;
const _endMs = _cardFadeAtMs + _cardFadeTimeMs + 3000;
const _duration = Duration(milliseconds: _endMs);
const _flightSeconds = (_endMs - _launchAtMs) / 1000;

class _DiscountCelebrationState extends State<DiscountCelebration>
    with SingleTickerProviderStateMixin {
  double get elapsedMs => timeline.value * _duration.inMilliseconds;
  late final timeline = AnimationController(vsync: this, duration: _duration);
  int? celebrated;
  double? dismissedAt;
  bool running = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    sync();
  }

  @override
  void didUpdateWidget(DiscountCelebration old) {
    super.didUpdateWidget(old);
    sync();
  }

  void sync() {
    final reduce =
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    if (!widget.reviewing || widget.amount <= 0 || reduce) {
      if (reduce && widget.reviewing && widget.amount > 0) {
        celebrated = widget.amount;
      }
      timeline.stop();
      running = false;
      return;
    }
    if (celebrated == widget.amount) return;
    celebrated = widget.amount;
    dismissedAt = null;
    running = true;
    timeline.forward(from: 0);
  }

  void dismiss() {
    if (dismissedAt == null && elapsedMs < _cardFadeAtMs) {
      setState(() => dismissedAt = elapsedMs);
    }
  }

  @override
  void dispose() {
    timeline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: timeline,
    child: widget.child,
    builder: (context, child) {
      // Keep the checkout in the same element slot throughout the effect.
      final elapsed = elapsedMs;
      final fadeOut = dismissedAt ?? _cardFadeAtMs.toDouble();
      final active = running && elapsed < _endMs;
      final opacity = math.min(
        ((elapsed - 230) / _cardFadeTimeMs).clamp(0.0, 1.0),
        (1 - (elapsed - fadeOut) / _cardFadeTimeMs).clamp(0.0, 1.0),
      );
      final showCard = active && opacity > 0;
      return Stack(
        fit: StackFit.expand,
        children: [
          ExcludeFocus(
            excluding: showCard,
            child: ExcludeSemantics(excluding: showCard, child: child!),
          ),
          if (showCard)
            ModalBarrier(
              color: Colors.black.withValues(alpha: .54 * opacity),
              dismissible: false,
            ),
          if (active && elapsed >= _launchAtMs)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: const ValueKey('discount-confetti'),
                      painter: _CelebrationPainter(
                        (elapsed - _launchAtMs) / 1000,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (showCard) ...[
            SafeArea(
              child: Center(
                child: Opacity(
                  opacity: opacity,
                  child: _SavingsCard(widget.amount, dismiss),
                ),
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _SavingsCard extends StatelessWidget {
  const _SavingsCard(this.amount, this.dismiss);
  final int amount;
  final VoidCallback dismiss;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: SizedBox(
        width: math.min(360, MediaQuery.sizeOf(context).width * .80),
        child: Material(
          color: c.surface,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Semantics(
            liveRegion: true,
            container: true,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 82,
                    height: 82,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: c.primary.withValues(alpha: .35),
                        width: 1.3,
                      ),
                    ),
                    child: Icon(
                      Icons.local_offer_outlined,
                      size: 35,
                      color: c.primary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Discount applied!',
                    textAlign: TextAlign.center,
                    style: type(20, weight: 800, color: c.onSurface),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'You saved ${marketMoney(amount)} on this booking.',
                    textAlign: TextAlign.center,
                    style: type(14, weight: 550, color: c.onSurface),
                  ),
                  const SizedBox(height: 6),
                  TextButton(onPressed: dismiss, child: const Text('Got it')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Each particle follows a ballistic arc from a side of the checkout. The
// longer streamers curl along their path while the smaller pieces tumble.
class _Paper {
  _Paper(math.Random random, this.index, double order)
    : delay = .75 * order + random.nextDouble() * .18,
      landsAt = _flightSeconds - 1.35 * (1 - order),
      reach = .08 + random.nextDouble() * .64,
      rise = 1.65 + random.nextDouble() * 1.3,
      phase = random.nextDouble() * 2 * math.pi,
      size = 5.25 + random.nextDouble() * 6;
  final int index;
  final double delay, landsAt, reach, rise, phase, size;
}

class _CelebrationPainter extends CustomPainter {
  const _CelebrationPainter(this.elapsed);
  final double elapsed;
  static final pieces = (() {
    final random = math.Random(397);
    const count = 110;
    return List.generate(count, (i) => _Paper(random, i, i / (count - 1)));
  })();
  static const colors = [
    Color(0xffedaa42),
    Color(0xff8ac85f),
    Color(0xffae88d2),
    Color(0xff66c2ae),
    Color(0xfff08ba6),
    Color(0xff7b9de1),
    Color(0xffffd477),
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..strokeCap = StrokeCap.round;
    for (final piece in pieces) {
      final age = elapsed - piece.delay;
      if (age <= 0 || elapsed >= piece.landsAt) continue;
      final ascent = .78 + .23 * (piece.rise - 1.65);
      final peakY = size.height * (1 - piece.rise * .31);
      final double y;
      if (age < ascent) {
        final remaining = 1 - age / ascent;
        y = peakY + (size.height * .98 - peakY) * remaining * remaining;
      } else {
        final fall = (age - ascent) / (piece.landsAt - piece.delay - ascent);
        // Even a rotated corner of the largest piece is below the clip at landing.
        final exitY = size.height + 2 * piece.size + 3;
        y = peakY + (exitY - peakY) * fall * fall;
      }
      final left = piece.index.isEven;
      final x =
          piece.reach * (1 - math.exp(-1.7 * age)) +
          .017 * math.sin(5 * age + piece.phase) * math.min(age, 1.0);
      canvas.save();
      canvas.translate((left ? x : 1 - x) * size.width, y);
      paint
        ..color = colors[piece.index % colors.length]
        ..style = PaintingStyle.fill;
      if (piece.index % 13 == 0) {
        final path = Path();
        for (var j = 1; j <= 20; j++) {
          final dy = j * 3.8;
          path.lineTo(
            7 * math.sin(j * .44 + age * 8 + piece.phase) -
                7 * math.sin(age * 8 + piece.phase),
            dy,
          );
        }
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5;
        canvas.drawPath(path, paint);
      } else {
        final r = piece.size;
        canvas.rotate(piece.phase + age * (left ? 6 : -6));
        canvas.scale(.25 + .75 * math.cos(age * 8 + piece.phase).abs(), 1);
        switch (piece.index % 4) {
          case 0:
            canvas.drawCircle(Offset.zero, r * .7, paint);
          case 1:
            final star = Path();
            for (var j = 0; j < 10; j++) {
              final a = j * math.pi / 5, radius = j.isEven ? r : r * .46;
              if (j == 0) {
                star.moveTo(radius, 0);
              } else {
                star.lineTo(math.cos(a) * radius, math.sin(a) * radius);
              }
            }
            canvas.drawPath(star..close(), paint);
          default:
            canvas.drawRect(
              Rect.fromCenter(
                center: Offset.zero,
                width: r * 1.3,
                height: r * 1.7,
              ),
              paint,
            );
        }
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_CelebrationPainter old) => old.elapsed != elapsed;
}

// Coupon selection uses the same particle flight as the checkout celebration.
// Keeping it on the cart lets the paper finish falling after the dialog closes.
class CouponConfetti extends StatefulWidget {
  const CouponConfetti({super.key});
  @override
  State<CouponConfetti> createState() => _CouponConfettiState();
}

class _CouponConfettiState extends State<CouponConfetti>
    with SingleTickerProviderStateMixin {
  late final timeline = AnimationController(vsync: this, duration: _duration)
    ..forward();
  @override
  void dispose() {
    timeline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: timeline,
        builder: (context, _) {
          final elapsed = timeline.value * _endMs;
          if (elapsed < _launchAtMs || elapsed >= _endMs) {
            return const SizedBox.shrink();
          }
          return RepaintBoundary(
            child: CustomPaint(
              key: const ValueKey('coupon-confetti'),
              painter: _CelebrationPainter((elapsed - _launchAtMs) / 1000),
            ),
          );
        },
      ),
    ),
  );
}
