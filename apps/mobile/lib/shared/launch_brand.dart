import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'bolt_mark.dart';
import 'design.dart';

double _phase(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

/// Local coordinates make the final lockup identical across screen sizes.
class BrandReveal extends StatelessWidget {
  const BrandReveal({super.key, required this.progress, this.showMark = true});
  final bool showMark;
  final double progress;
  static const size = Size(272, 160);
  static const mark = Rect.fromLTWH(18, 46, 68, 68);

  @override
  Widget build(BuildContext context) {
    final settle = Curves.easeOutCubic.transform(_phase(progress, 0, .49));
    final slide = Curves.easeInOutCubic.transform(_phase(progress, .48, .74));
    final reveal = Curves.easeOut.transform(_phase(progress, .52, .74));
    final cx = 136 + (mark.center.dx - 136) * slide;
    final iconScale = .12 + settle * (1.33 - .45 * slide);
    final event = Festival.of(context);
    final ink = event?.gold ?? SlotColors.ink;
    final sheen = _phase(progress, .70, .98);
    return Semantics(
      label: 'SlotSwap',
      child: ExcludeSemantics(
        child: SizedBox.fromSize(
          size: size,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(
                child: CustomPaint(painter: _Orbit(progress, cx, event)),
              ),
              Positioned(
                left: 96,
                top: 0,
                bottom: 0,
                right: 0,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: reveal,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: CustomPaint(
                          foregroundPainter: _WordmarkGlint(
                            sheen,
                            event?.gold ?? Brand.light,
                          ),
                          child: ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: (bounds) {
                              final x = _WordmarkGlint.position(
                                bounds.width,
                                sheen,
                              );
                              return LinearGradient(
                                begin: Alignment(-1, -.18),
                                end: Alignment(1, .18),
                                colors: [
                                  ink,
                                  event?.light ?? Brand.gradientStart,
                                  Colors.white,
                                  event?.light ?? Brand.light,
                                  ink,
                                ],
                                stops: [0, .30, .50, .70, 1],
                              ).createShader(
                                Rect.fromCenter(
                                  center: Offset(x, bounds.center.dy),
                                  width: _WordmarkGlint.bandWidth,
                                  height: bounds.height,
                                ),
                              );
                            },
                            child: Text(
                              'slotswap.',
                              textScaler: TextScaler.noScaling,
                              style: type(37, weight: 800, color: ink).copyWith(
                                decoration: TextDecoration.none,
                                letterSpacing: -2.1,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (showMark)
                Positioned(
                  left: cx - mark.width / 2,
                  top: mark.top,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, .0015)
                      ..rotateY((1 - settle) * math.pi * 2)
                      ..rotateZ((1 - settle) * -.85)
                      ..scaleByDouble(iconScale, iconScale, 1, 1),
                    child: const BoltMark(size: 68),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The glint rides the bright center of the moving band across the letters.
class _WordmarkGlint extends CustomPainter {
  const _WordmarkGlint(this.progress, this.light);
  final Color light;
  final double progress;
  static const bandWidth = 48.0;
  static double position(double width, double progress) =>
      -bandWidth / 2 + (width + bandWidth) * progress;

  @override
  void paint(Canvas canvas, Size size) {
    final x = position(size.width, progress);
    if (x <= 0 || x >= size.width) return;
    final strength = math.sin(math.pi * x / size.width);
    final center = Offset(x, size.height * .47);
    final glow = Rect.fromCircle(center: center, radius: 13 * strength);
    canvas.drawOval(
      glow,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white,
            light.withValues(alpha: .8),
            light.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(strength);
    final spark = Path()
      ..moveTo(-9, 0)
      ..quadraticBezierTo(-1, -1, 0, -7)
      ..quadraticBezierTo(1, -1, 9, 0)
      ..quadraticBezierTo(1, 1, 0, 7)
      ..quadraticBezierTo(-1, 1, -9, 0)
      ..close();
    canvas.drawPath(spark, Paint()..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WordmarkGlint old) =>
      progress != old.progress || old.light != light;
}

class _Orbit extends CustomPainter {
  const _Orbit(this.t, this.x, this.event);
  final Festival? event;
  final double t, x;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(x, size.height / 2);
    final hot = event?.gold ?? Brand.gradientStart;
    final light = event?.light ?? Brand.light;
    final seed = event?.glow ?? Brand.seed;
    final flare = math.sin(math.pi * _phase(t, 0, .65));
    final trail = math.sin(math.pi * _phase(t, .44, .95));
    final paint = Paint();
    final halo = Rect.fromCircle(center: center, radius: 76);
    canvas.drawOval(
      halo,
      Paint()
        ..shader = RadialGradient(
          colors: [
            hot.withValues(alpha: .34 * flare),
            hot.withValues(alpha: 0),
          ],
        ).createShader(halo),
    );
    // A tilted arc travels around the tile before breaking into sparks.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-.42 + .22 * math.sin(t * 12));
    final orbitRadius = 10 + 49 * Curves.easeOut.transform(_phase(t, 0, .28));
    final orbit = Rect.fromCenter(
      center: Offset.zero,
      width: orbitRadius * 2,
      height: orbitRadius * 1.22,
    );
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [
          seed.withValues(alpha: 0),
          light.withValues(alpha: flare),
          hot.withValues(alpha: flare),
          seed.withValues(alpha: 0),
        ],
        transform: GradientRotation(t * 18),
      ).createShader(orbit);
    canvas.drawOval(
      orbit,
      ring
        ..strokeWidth = 5
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawOval(
      orbit,
      ring
        ..strokeWidth = 1.7
        ..maskFilter = null,
    );
    canvas.restore();
    for (var i = 0; i < 52; i++) {
      final angle = i * 2.39996 + t * (i.isEven ? 4 : -3);
      final radius = 12 + _phase(t, 0, .60) * (36 + i % 19);
      final point =
          center +
          Offset(math.cos(angle) * radius, math.sin(angle) * radius * .72);
      final tone = [hot, light, seed][i % 3];
      canvas.drawCircle(
        point,
        .65 + (i % 4) * .42,
        paint..color = tone.withValues(alpha: flare * .85),
      );
    }
    for (var strand = 0; strand < 3; strand++) {
      final path = Path();
      final length = 205 * _phase(t, .44, .90);
      for (var j = 0; j <= 50; j++) {
        final u = j / 50;
        final point =
            center +
            Offset(
              u * length,
              math.sin(u * 8 - t * 15 + strand * .8) *
                  12 *
                  math.sin(math.pi * u),
            );
        if (j == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = hot.withValues(alpha: trail * .68)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 - strand * .4,
      );
    }
  }

  @override
  bool shouldRepaint(_Orbit old) =>
      t != old.t || x != old.x || event != old.event;
}
