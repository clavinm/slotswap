import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'brand.g.dart';
import 'festival_style.dart';

/// The same vector mark is drawn in the reveal, in flight, and in the masthead.
class BoltMark extends StatelessWidget {
  const BoltMark({super.key, required this.size, this.sheen = 0});
  final double size, sheen;

  @override
  Widget build(BuildContext context) {
    final event = Festival.of(context);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _BoltPainter(sheen, event),
        child: event == null
            ? null
            : Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    right: -size * .09,
                    bottom: -size * .045,
                    width: size * .48,
                    height: size * .48,
                    child: Image.asset(event.image, excludeFromSemantics: true),
                  ),
                ],
              ),
      ),
    );
  }
}

class _BoltPainter extends CustomPainter {
  const _BoltPainter(this.sheen, this.event);
  final Festival? event;
  final double sheen;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 64, size.height / 64);
    const tile = Rect.fromLTWH(1, 1, 62, 62);
    final shape = Brand.ticket
        ? _ticketShape()
        : (Path()..addRRect(
            RRect.fromRectAndRadius(tile, const Radius.circular(17)),
          ));
    if (Brand.ticket) {
      canvas.translate(32, 32);
      canvas.rotate(-8 * math.pi / 180);
      canvas.translate(-32, -32);
    }
    final fill = Paint()..color = event?.primary ?? Brand.seed;
    if (!Brand.ticket) {
      fill.shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: event == null
            ? const [Brand.gradientStart, Brand.seed, Brand.gradientEnd]
            : [event!.light, event!.glow, event!.sky],
      ).createShader(tile);
    }
    canvas.drawPath(shape, fill);
    if (event != null) {
      canvas.drawPath(
        shape,
        Paint()
          ..color = event!.gold
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.7,
      );
    }
    if (sheen > 0 && sheen < 1) {
      final band = Rect.fromLTWH(-36 + 136 * sheen, 0, 32, 64);
      canvas.drawPath(
        shape,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment(-1, -.3),
            end: Alignment(1, .3),
            colors: [Color(0x00ffffff), Color(0x9cffffff), Color(0x00ffffff)],
          ).createShader(band),
      );
    }
    final bolt = Brand.ticket
        ? (Path()
            ..moveTo(35, 12)
            ..lineTo(19, 34)
            ..lineTo(29, 34)
            ..lineTo(25, 52)
            ..lineTo(45, 27)
            ..lineTo(33, 27)
            ..close())
        : (Path()
            ..moveTo(36, 11)
            ..quadraticBezierTo(41, 9, 40, 15)
            ..lineTo(37, 27)
            ..lineTo(45, 27)
            ..quadraticBezierTo(50, 27, 46, 32)
            ..lineTo(29, 53)
            ..quadraticBezierTo(24, 56, 25, 49)
            ..lineTo(28, 36)
            ..lineTo(19, 36)
            ..quadraticBezierTo(15, 36, 18, 31)
            ..close());
    canvas.drawPath(bolt, Paint()..color = Colors.white);
  }

  Path _ticketShape() {
    const body = Rect.fromLTWH(3, 12, 58, 40);
    final shape = Path()
      ..addRRect(RRect.fromRectAndRadius(body, const Radius.circular(7)));
    final notches = Path()
      ..addOval(Rect.fromCircle(center: body.centerLeft, radius: 4.4))
      ..addOval(Rect.fromCircle(center: body.centerRight, radius: 4.4));
    return Path.combine(PathOperation.difference, shape, notches);
  }

  @override
  bool shouldRepaint(_BoltPainter oldDelegate) =>
      oldDelegate.sheen != sheen || oldDelegate.event != event;
}

/// A soft pulse and a single diagonal highlight per loading cycle.
class BoltPulse extends StatelessWidget {
  const BoltPulse({super.key, required this.size, required this.phase});
  final double size, phase;

  @override
  Widget build(BuildContext context) {
    final angle = phase * 2 * math.pi;
    return Transform.rotate(
      angle: .09 * math.sin(angle),
      child: Transform.scale(
        scale: .96 + .04 * math.cos(angle),
        child: BoltMark(size: size, sheen: (phase / .78).clamp(0, 1)),
      ),
    );
  }
}

class BoltLoader extends StatefulWidget {
  const BoltLoader({super.key, required this.size});
  final double size;
  @override
  State<BoltLoader> createState() => _BoltLoaderState();
}

class _BoltLoaderState extends State<BoltLoader>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1250),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _clock.stop();
      _clock.value = 0;
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _clock,
    builder: (_, _) => BoltPulse(size: widget.size, phase: _clock.value),
  );
}
