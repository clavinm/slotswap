import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'festival_style.dart';

/// Deterministic positions so a resize, rebuild or pause never reshuffles the sky.
/// Time is in seconds and comes from the scene's own animation clock.
class FestivalWeather extends CustomPainter {
  const FestivalWeather(this.event, this.seconds);
  final Festival event;
  final double seconds;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()..strokeCap = StrokeCap.round;
    final t = seconds;
    final count = (size.width * size.height / 1700).round().clamp(16, 150);
    final festive = [
      event.gold,
      const Color(0xffff7989),
      const Color(0xff6de1de),
      const Color(0xfff399ff),
    ];
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (int i = 0; i < count; i++) {
      final x = (i * .618034 + .07) % 1 * size.width;
      final y = (i * .414214 + .04) % 1 * size.height;
      final depth = (i * 17 % 23) / 23;
      final drift = math.sin(i * 3.7 + t * .91) * (3 + depth * 9);
      final fall = (y + t * (9 + depth * 19)) % size.height;
      final pulse = .5 + .5 * math.sin(t * 2.1 + i);
      final r = .6 + depth * 1.3;
      paint.style = PaintingStyle.fill;
      switch (event.id) {
        case 'christmas':
          paint.color = Colors.white.withValues(alpha: .28 + .64 * depth);
          final center = Offset(x + drift, fall);
          if (i % 13 != 0) {
            canvas.drawCircle(center, r, paint);
          } else {
            paint.strokeWidth = 1;
            for (int j = 0; j < 3; j++) {
              final arm = Offset.fromDirection(
                t * .28 + i + j * math.pi / 3,
                r + 2.6,
              );
              canvas.drawLine(center - arm, center + arm, paint);
            }
          }
        case 'newyear':
          final age = (t * .4 + (i ~/ 12) * .58) % 1;
          final origin = Offset(
            i ~/ 12 % 2 == 0 ? size.width * .17 : size.width * .83,
            size.height * (.15 + (i ~/ 12 % 5) * .16),
          );
          final ray = Offset.fromDirection(i * math.pi / 6, 38 + 16 * depth);
          final p =
              origin +
              ray * (1 - math.pow(1 - age, 3).toDouble()) +
              Offset(0, age * age * 22);
          paint
            ..color = festive[i ~/ 12 % festive.length].withValues(
              alpha: (1 - age) * .85,
            )
            ..strokeWidth = r;
          canvas.drawLine(p, p - ray * (.18 * (1 - age)), paint);
        case 'sankranti':
          if (i % 6 != 0) continue;
          canvas.save();
          canvas.translate((x + t * 8) % size.width, y + drift);
          canvas.rotate(.35 + pulse * .45);
          paint.color = festive[(i ~/ 6) % 3].withValues(alpha: .76);
          final wing = r * 2.5;
          canvas.drawPath(
            Path()
              ..moveTo(0, -wing)
              ..lineTo(wing, 0)
              ..lineTo(0, wing * 1.45)
              ..lineTo(-wing, 0)
              ..close(),
            paint,
          );
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = .8;
          canvas.drawPath(
            Path()
              ..moveTo(0, wing)
              ..quadraticBezierTo(-wing, wing * 2, drift * .53, wing * 3.2),
            paint,
          );
          canvas.restore();
        case 'eid':
          final p = Offset(x, y);
          paint.color = event.gold.withValues(alpha: .22 + .72 * pulse);
          canvas.drawCircle(p, r * .7, paint);
          if (i % 4 == 0) {
            final a = r * (1 + 2.3 * pulse);
            paint.strokeWidth = 1;
            canvas.drawLine(
              p - Offset(a * .65, 0),
              p + Offset(a * .65, 0),
              paint,
            );
            canvas.drawLine(p - Offset(0, a), p + Offset(0, a), paint);
          }
        case 'holi':
        case 'onam':
          if (i.isOdd) continue;
          final petal = event.id == 'onam';
          paint.color =
              (petal
                      ? (i % 4 == 0 ? event.gold : const Color(0xffff9139))
                      : festive[(i ~/ 2) % 4])
                  .withValues(alpha: .82);
          canvas.save();
          canvas.translate(x + drift, fall);
          canvas.rotate(i + t * .75);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: r * (petal ? 1.8 : 2.8),
              height: r * (petal ? 4 : 2.8),
            ),
            paint,
          );
          canvas.restore();
        case 'diwali':
          final p = Offset(x + drift, (y - t * (9 + depth * 23)) % size.height);
          paint.color = event.gold.withValues(alpha: .3 + .7 * pulse);
          canvas.drawCircle(p, r, paint);
          paint.color = const Color(0x30ff9834);
          canvas.drawCircle(p, r * 3, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FestivalWeather old) =>
      old.event.id != event.id || old.seconds != seconds;
}
