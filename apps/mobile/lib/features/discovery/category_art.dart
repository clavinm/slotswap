import 'package:material_ui/material_ui.dart';

/// Locally drawn sports, beauty and gaming illustrations. Other catalogue
/// categories use their existing licensed photograph.
class CategoryArt extends StatelessWidget {
  const CategoryArt(this.name, {super.key, required this.fallback});
  final String name;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final title = name.toLowerCase();
    final kind = title.contains('court') || title.contains('sport')
        ? 0
        : title.contains('salon') || title.contains('beauty')
        ? 1
        : title.contains('gaming')
        ? 2
        : null;
    if (kind == null) return fallback;
    return CustomPaint(
      painter: _CategoryIllustration(
        kind,
        Theme.of(context).brightness == Brightness.dark,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _CategoryIllustration extends CustomPainter {
  const _CategoryIllustration(this.kind, this.dark);
  final int kind;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final field = (dark
        ? const [0xff29382a, 0xff412c32, 0xff302e46]
        : const [0xffe0eed6, 0xfff5dfe2, 0xffe7e3fa])[kind];
    canvas.drawColor(Color(field), BlendMode.srcOver);
    final scale = size.height / 76;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.rotate(-.18);
    final p = Paint()..strokeCap = StrokeCap.round;
    void line(
      double x,
      double y,
      double xx,
      double yy,
      Color color,
      double width,
    ) {
      canvas.drawLine(
        Offset(x, y),
        Offset(xx, yy),
        p
          ..color = color
          ..strokeWidth = width,
      );
    }

    const ivory = Color(0xfffff1d8),
        coal = Color(0xff322c34),
        blush = Color(0xfff89289);
    if (kind == 0) {
      line(0, 7, 0, 27, coal, 6);
      final head = Rect.fromCenter(
        center: const Offset(0, -7),
        width: 29,
        height: 36,
      );
      canvas.drawOval(head, p..color = coal);
      canvas.drawOval(head.deflate(3), p..color = ivory);
      canvas.save();
      canvas.clipPath(Path()..addOval(head.deflate(3)));
      for (var i = -20; i <= 18; i += 5) {
        line(i.toDouble(), -28, i.toDouble(), 12, coal, 1);
        line(-17, i.toDouble(), 17, i.toDouble(), coal, 1);
      }
      canvas.restore();
      canvas.drawCircle(
        const Offset(23, 12),
        7,
        p..color = const Color(0xffc1e253),
      );
      canvas.drawArc(
        const Rect.fromLTWH(15, 4, 12, 16),
        -.9,
        1.95,
        false,
        p
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    } else if (kind == 1) {
      for (final sign in [-1, 1]) {
        canvas.drawPath(
          Path()
            ..moveTo(0, 4)
            ..lineTo(sign * 14, -24)
            ..quadraticBezierTo(sign * 18, -16, sign * 3, 7)
            ..close(),
          p..color = ivory,
        );
        line(0, 2, sign * 9, 15, coal, 3);
        canvas.drawCircle(
          Offset(sign * 11, 19),
          7,
          p
            ..color = blush
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4,
        );
        p.style = PaintingStyle.fill;
      }
      canvas.drawCircle(const Offset(0, 3), 2, p..color = coal);
    } else {
      final body = Path()
        ..moveTo(-14, -13)
        ..quadraticBezierTo(-23, -15, -26, 4)
        ..quadraticBezierTo(-33, 29, -16, 16)
        ..lineTo(-9, 9)
        ..lineTo(9, 9)
        ..lineTo(16, 16)
        ..quadraticBezierTo(33, 29, 26, 4)
        ..quadraticBezierTo(23, -15, 14, -13)
        ..close();
      canvas.drawPath(body, p..color = const Color(0xffa89ae7));
      line(-18, -2, -8, -2, coal, 3);
      line(-13, -7, -13, 3, coal, 3);
      canvas.drawCircle(const Offset(13, -4), 3, p..color = ivory);
      canvas.drawCircle(const Offset(19, 1), 3, p..color = blush);
    }
  }

  @override
  bool shouldRepaint(_CategoryIllustration old) =>
      old.kind != kind || old.dark != dark;
}
