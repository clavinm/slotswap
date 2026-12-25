import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../discovery/marketplace.dart';

class TicketCoupon extends StatefulWidget {
  const TicketCoupon({
    super.key,
    required this.coupon,
    required this.bookingReference,
    required this.index,
    required this.dark,
  });

  final ({String code, int amount}) coupon;
  final String bookingReference;
  final int index;
  final bool dark;

  @override
  State<TicketCoupon> createState() => _TicketCouponState();
}

class _TicketCouponState extends State<TicketCoupon>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1260),
    value: 1,
  );
  late final _tabPosition = TweenSequence<Offset>([
    TweenSequenceItem(
      tween: Tween(
        begin: const Offset(.32, 0),
        end: const Offset(-.05, 0),
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 55,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: const Offset(-.05, 0),
        end: Offset.zero,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 45,
    ),
  ]).animate(_motion);
  bool _introduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _motion.value = 1;
    } else if (!_introduced) {
      _motion.forward(from: 0);
    }
    _introduced = true;
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  void _replay() {
    if (!_motion.isAnimating) _motion.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final design = _CouponDesign.forBooking(
      widget.bookingReference,
      widget.index,
    );
    final dark = widget.dark;
    final ink = dark ? design.pale : design.ink;
    final surface = dark ? design.night : design.pale;
    final bold =
        design == _CouponDesign.stub || design == _CouponDesign.percent;
    final amount = marketMoney(widget.coupon.amount);
    final canAnimate = !MediaQuery.disableAnimationsOf(context);
    final outline = _CouponOutline(design);
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        final t = _motion.value;
        final appear = const Interval(
          0,
          .48,
          curve: Curves.easeOutBack,
        ).transform(t);
        final wipe = const Interval(
          .43,
          .90,
          curve: Curves.easeInOutCubic,
        ).transform(t);
        final textInk = bold
            ? Color.lerp(
                ink,
                Colors.white,
                const Interval(.60, .73).transform(wipe),
              )!
            : ink;
        final chipFill = bold
            ? Color.lerp(
                design.accent,
                design.pale,
                const Interval(0, .28).transform(wipe),
              )!
            : design.accent;
        final chipInk = bold
            ? Color.lerp(
                Colors.white,
                design.ink,
                const Interval(0, .28).transform(wipe),
              )!
            : Colors.white;
        return Transform.translate(
          offset: Offset(0, (1 - appear) * 10),
          child: Transform.scale(
            scale: .78 + .22 * appear,
            child: Material(
              key: ValueKey('coupon-${design.name}'),
              type: MaterialType.transparency,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: canAnimate ? _replay : null,
                child: CustomPaint(
                  painter: _CouponPaper(design, surface, dark, wipe, t),
                  child: ClipPath(
                    clipper: outline,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        design == _CouponDesign.stub ? 20 : 13,
                        10,
                        14,
                        10,
                      ),
                      child: Row(
                        children: [
                          if (design != _CouponDesign.stub) ...[
                            CustomPaint(
                              size: const Size(35, 38),
                              painter: _CouponMark(design, dark, t),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  amount,
                                  style: type(
                                    24,
                                    weight: 800,
                                    color: textInk,
                                    height: 1.06,
                                  ),
                                ),
                                Text(
                                  'saved on this booking',
                                  style: type(11, weight: 650, color: textInk),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            flex: 2,
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: SlideTransition(
                                key: const ValueKey('coupon-tab-slide'),
                                position: _tabPosition,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: chipFill,
                                    borderRadius: BorderRadius.circular(9),
                                    boxShadow: [
                                      BoxShadow(
                                        color: design.ink.withValues(
                                          alpha: .24,
                                        ),
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    child: Text(
                                      widget.coupon.code,
                                      textAlign: TextAlign.center,
                                      style: type(
                                        12,
                                        weight: 800,
                                        color: chipInk,
                                      ),
                                    ),
                                  ),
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
            ),
          ),
        );
      },
    );
  }
}

enum _CouponDesign {
  stub(
    Color(0xfff1eaff),
    Color(0xff5836ba),
    Color(0xff33206b),
    Color(0xff36284f),
  ),
  coin(
    Color(0xffdbf6df),
    Color(0xff167445),
    Color(0xff11542c),
    Color(0xff173d2c),
  ),
  ribbon(
    Color(0xffffe5f1),
    Color(0xffb32b71),
    Color(0xff822152),
    Color(0xff452336),
  ),
  snip(
    Color(0xfffff1c9),
    Color(0xffa65b05),
    Color(0xff754008),
    Color(0xff46351c),
  ),
  percent(
    Color(0xffdfedff),
    Color(0xff235fc2),
    Color(0xff163e87),
    Color(0xff223553),
  );

  const _CouponDesign(this.pale, this.accent, this.ink, this.night);
  final Color pale, accent, ink, night;

  static _CouponDesign forBooking(String reference, int index) {
    var seed = 0;
    for (final unit in reference.codeUnits) {
      seed = (seed * 31 + unit) & 0x7fffffff;
    }
    return values[(seed + index) % values.length];
  }
}

class _CouponOutline extends CustomClipper<Path> {
  const _CouponOutline(this.design);
  final _CouponDesign design;
  @override
  Path getClip(Size size) {
    final w = size.width, h = size.height;
    if (design != _CouponDesign.stub) {
      return Path()..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(design == _CouponDesign.coin ? h / 2 : 17),
        ),
      );
    }
    final steps = math.max(2, (h / 10).round()), step = (h - 16) / steps;
    final path = Path()
      ..moveTo(8, 1)
      ..lineTo(w - 8, 1)
      ..lineTo(w - 2, 8);
    for (var i = 0; i < steps; i++) {
      path
        ..lineTo(w - 5, 8 + (i + .5) * step)
        ..lineTo(w - 2, 8 + (i + 1) * step);
    }
    path
      ..lineTo(w - 8, h - 1)
      ..lineTo(8, h - 1)
      ..lineTo(2, h - 8);
    for (var i = 0; i < steps; i++) {
      path
        ..lineTo(5, h - 8 - (i + .5) * step)
        ..lineTo(2, h - 8 - (i + 1) * step);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_CouponOutline old) => old.design != design;
}

class _CouponPaper extends CustomPainter {
  const _CouponPaper(this.design, this.base, this.dark, this.wipe, this.t);
  final _CouponDesign design;
  final Color base;
  final bool dark;
  final double wipe, t;
  @override
  void paint(Canvas canvas, Size size) {
    final path = _CouponOutline(design).getClip(size);
    final rect = Offset.zero & size;
    canvas.save();
    canvas.translate(0, 2);
    canvas.drawPath(
      path,
      Paint()..color = design.accent.withValues(alpha: .24),
    );
    canvas.restore();
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPaint(
      Paint()
        ..shader = LinearGradient(
          colors: [
            Color.lerp(base, dark ? Colors.black : Colors.white, .42)!,
            base,
          ],
        ).createShader(rect),
    );
    final bold =
        design == _CouponDesign.stub || design == _CouponDesign.percent;
    final x = size.width + size.height - (size.width + 2 * size.height) * wipe;
    if (bold) {
      canvas.drawPath(
        Path()
          ..moveTo(x, 0)
          ..lineTo(size.width + size.height, 0)
          ..lineTo(size.width + size.height, size.height)
          ..lineTo(x - size.height * .4, size.height)
          ..close(),
        Paint()
          ..shader = LinearGradient(
            colors: [design.accent, Color.lerp(design.accent, design.ink, .3)!],
          ).createShader(rect),
      );
    }
    if (t > .30 && t < .91) {
      final shineX =
          size.width * 1.25 * (1 - const Interval(.30, .91).transform(t));
      final shine = Rect.fromLTWH(
        shineX - size.height,
        0,
        size.height,
        size.height,
      );
      canvas.save();
      canvas.skew(-.32, 0);
      canvas.drawRect(
        shine,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: dark ? .16 : .52),
              Colors.white.withValues(alpha: 0),
            ],
          ).createShader(shine),
      );
      canvas.restore();
    }
    final line = Paint()
      ..color = design.accent.withValues(alpha: .48)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    if (design == _CouponDesign.snip) {
      for (final edge in path.computeMetrics()) {
        for (var i = 0.0; i < edge.length; i += 11) {
          canvas.drawPath(
            edge.extractPath(i, math.min(i + 7, edge.length)),
            line,
          );
        }
      }
    } else {
      canvas.drawPath(path, line);
    }
    canvas.restore();
    final spark = math.sin(math.pi * const Interval(.38, .80).transform(t));
    if (spark > .01) {
      final sparkPen = Paint()
        ..color = (dark ? design.pale : design.accent).withValues(
          alpha: spark * .8,
        )
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;
      final origin = Offset(size.width * .76, 3);
      for (final angle in [-2.4, -1.6, -.8]) {
        final ray = Offset(math.cos(angle), math.sin(angle));
        canvas.drawLine(
          origin + ray * 3,
          origin + ray * (3 + 6 * spark),
          sparkPen,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CouponPaper old) =>
      old.design != design ||
      old.base != base ||
      old.t != t ||
      old.dark != dark;
}

class _CouponMark extends CustomPainter {
  const _CouponMark(this.design, this.dark, this.t);
  final _CouponDesign design;
  final bool dark;
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final ink = dark ? design.pale : design.ink;
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final spring = const Interval(
      .05,
      .58,
      curve: Curves.easeOutBack,
    ).transform(t);
    canvas.save();
    canvas.translate(17, 19);
    canvas.scale(.72 + .28 * spring);
    canvas.rotate((1 - spring) * -.38);
    canvas.translate(-17, -19);
    switch (design) {
      case _CouponDesign.coin:
        for (final (i, centre) in const [
          Offset(10, 25),
          Offset(23, 24),
          Offset(18, 17),
        ].indexed) {
          final drop =
              1 -
              Interval(
                i * .12,
                .52 + i * .12,
                curve: Curves.easeOutBack,
              ).transform(t);
          final face = Rect.fromCenter(
            center: centre.translate(0, -drop * 9),
            width: 18,
            height: 10,
          );
          canvas.drawOval(
            face.shift(const Offset(0, 3)),
            Paint()..color = const Color(0xffaf6c12),
          );
          canvas.drawOval(
            face,
            Paint()
              ..shader = const LinearGradient(
                colors: [Color(0xffffe881), Color(0xffefac21)],
              ).createShader(face),
          );
          canvas.drawOval(
            face,
            line
              ..color = const Color(0xffb47a13)
              ..strokeWidth = 1,
          );
        }
      case _CouponDesign.ribbon:
        final box = RRect.fromRectAndRadius(
          const Rect.fromLTWH(5, 17, 24, 15),
          const Radius.circular(2),
        );
        canvas.drawRRect(box, Paint()..color = const Color(0xffdf559b));
        canvas.drawLine(
          const Offset(17, 17),
          const Offset(17, 32),
          Paint()
            ..color = const Color(0xffffcadf)
            ..strokeWidth = 4,
        );
        canvas.translate(
          0,
          -5 * math.sin(math.pi * const Interval(.20, .80).transform(t)),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(3, 13, 28, 6),
            const Radius.circular(2),
          ),
          Paint()..color = design.accent,
        );
        canvas.drawPath(
          Path()
            ..moveTo(17, 13)
            ..cubicTo(2, 12, 5, -1, 17, 13)
            ..cubicTo(28, -2, 32, 11, 17, 13),
          line,
        );
      case _CouponDesign.snip:
        final spread =
            math.sin(2 * math.pi * const Interval(.14, .78).transform(t)) * .23;
        for (final side in [-1, 1]) {
          canvas.save();
          canvas.translate(16, 19);
          canvas.rotate(side * spread);
          canvas.drawCircle(Offset(-8, side * 7.0), 3.8, line);
          canvas.drawLine(
            Offset(-5, side * 4.0),
            Offset(13, -side * 9.0),
            line,
          );
          canvas.restore();
        }
      case _CouponDesign.percent:
        canvas.translate(17, 19);
        canvas.rotate(-.2);
        final badge = Path();
        for (var i = 0; i < 20; i++) {
          final a = math.pi * i / 10, r = i.isEven ? 16.0 : 13.3;
          if (i == 0) {
            badge.moveTo(r, 0);
          } else {
            badge.lineTo(r * math.cos(a), r * math.sin(a));
          }
        }
        canvas.drawPath(
          badge..close(),
          Paint()..color = const Color(0xff4387e6),
        );
        line
          ..color = Colors.white
          ..strokeWidth = 2;
        canvas.drawLine(const Offset(-4, 6), const Offset(4, -6), line);
        canvas.drawCircle(const Offset(-4, -4), 2, line);
        canvas.drawCircle(const Offset(4, 4), 2, line);
      case _CouponDesign.stub:
        break;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CouponMark old) =>
      old.design != design || old.dark != dark || old.t != t;
}
