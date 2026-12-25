import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';

/// Locally drawn sports, beauty and gaming illustrations. Other catalogue
/// categories use their existing licensed photograph.
class CategoryArt extends StatelessWidget {
  const CategoryArt(this.name, {super.key, required this.fallback});
  final String name;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final title = name.toLowerCase();
    final kind = switch (title) {
      final title when title.contains('football') || title.contains('turf') =>
        3,
      final title when title.contains('badminton') => 4,
      final title when title.contains('cricket') => 5,
      final title when title.contains('pickleball') => 6,
      final title when title.contains('fitness') || title.contains('gym') => 7,
      final title when title.contains('studio') => 8,
      final title when title.contains('salon') || title.contains('beauty') => 1,
      final title when title.contains('gaming') => 2,
      final title when title.contains('court') || title.contains('sport') => 0,
      _ => null,
    };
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
        ? const [
            0xff29382a,
            0xff412c32,
            0xff302e46,
            0xff263d32,
            0xff2c3449,
            0xff49392c,
            0xff393c29,
            0xff453328,
            0xff333947,
          ]
        : const [
            0xffe0eed6,
            0xfff5dfe2,
            0xffe7e3fa,
            0xffd6eddf,
            0xffdbe7fb,
            0xfff8ebce,
            0xffe8edce,
            0xfff6e2d1,
            0xffe3e9f6,
          ])[kind];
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
    } else if (kind == 2) {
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
    } else if (kind == 3) {
      canvas.drawCircle(Offset.zero, 22, p..color = ivory);
      final seams = Path()
        ..moveTo(0, -11)
        ..lineTo(11, -3)
        ..lineTo(7, 10)
        ..lineTo(-7, 10)
        ..lineTo(-11, -3)
        ..close();
      canvas.drawPath(seams, p..color = coal);
      for (final pair in const [
        (0.0, -9.0, 0.0, -22.0),
        (9.0, -3.0, 21.0, -8.0),
        (5.0, 8.0, 13.0, 17.0),
        (-5.0, 8.0, -13.0, 17.0),
        (-9.0, -3.0, -21.0, -8.0),
      ]) {
        line(pair.$1, pair.$2, pair.$3, pair.$4, coal, 2);
      }
    } else if (kind == 4) {
      canvas.drawPath(
        Path()
          ..moveTo(-22, -18)
          ..quadraticBezierTo(0, -25, 22, -18)
          ..lineTo(8, 11)
          ..lineTo(-8, 11)
          ..close(),
        p..color = ivory,
      );
      for (final x in [-13, -5, 5, 13]) {
        line(x.toDouble(), -17, x / 3, 10, coal, 1.6);
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-9, 11, 18, 12),
          const Radius.circular(5),
        ),
        p..color = blush,
      );
    } else if (kind == 5 || kind == 6) {
      line(0, -4, 0, 23, coal, 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          kind == 5
              ? const Rect.fromLTWH(-8, -25, 16, 32)
              : const Rect.fromLTWH(-14, -24, 28, 29),
          Radius.circular(kind == 5 ? 3 : 9),
        ),
        p..color = kind == 5 ? const Color(0xffe4b571) : ivory,
      );
      canvas.drawCircle(
        const Offset(21, 12),
        7,
        p..color = kind == 5 ? blush : const Color(0xffc1e253),
      );
      line(18, 8, 24, 15, coal, 1.3);
    } else if (kind == 7) {
      line(-23, 0, 23, 0, coal, 5);
      for (final x in [-17, 17]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x.toDouble(), 0),
              width: 9,
              height: 27,
            ),
            const Radius.circular(3),
          ),
          p..color = blush,
        );
      }
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-24, -13, 48, 31),
          const Radius.circular(6),
        ),
        p..color = coal,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-15, -19, 17, 10),
          const Radius.circular(3),
        ),
        p..color = coal,
      );
      canvas.drawCircle(const Offset(3, 2), 10, p..color = ivory);
      canvas.drawCircle(
        const Offset(3, 2),
        6,
        p..color = const Color(0xff849acb),
      );
      canvas.drawCircle(const Offset(19, -7), 2, p..color = blush);
    }
  }

  @override
  bool shouldRepaint(_CategoryIllustration old) =>
      old.kind != kind || old.dark != dark;
}

class CategoryButton extends StatefulWidget {
  const CategoryButton(
    this.label, {
    super.key,
    required this.art,
    required this.onTap,
  });
  final String label;
  final Widget art;
  final VoidCallback onTap;
  @override
  State<CategoryButton> createState() => _CategoryButtonState();
}

class _CategoryButtonState extends State<CategoryButton> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
      onTap: () {
        selectionFeedback(context);
        widget.onTap();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AnimatedScale(
              scale: _pressed ? 1.075 : 1,
              curve: Curves.easeOutCubic,
              duration: motionDuration(
                context,
                const Duration(milliseconds: 180),
              ),
              child: widget.art,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            widget.label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: type(12, weight: 800),
          ),
        ],
      ),
    ),
  );
}
