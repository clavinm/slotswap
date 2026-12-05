import 'package:material_ui/material_ui.dart';

import '../shared/design.dart';

enum SlotTab { home, explore, bookings, account }

class SlotNavIcon extends StatelessWidget {
  const SlotNavIcon(
    this.tab, {
    super.key,
    required this.selected,
    required this.color,
  });
  final SlotTab tab;
  final bool selected;
  final Color color;
  @override
  Widget build(BuildContext context) => tab == SlotTab.home && selected
      ? const TicketMark(size: 24)
      : CustomPaint(
          size: const Size.square(24),
          painter: _IconDrawing(tab, color, selected),
        );
}

class _IconDrawing extends CustomPainter {
  const _IconDrawing(this.tab, this.color, this.selected);
  final SlotTab tab;
  final Color color;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = selected ? 2 : 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    void line(double x, double y, double xx, double yy) =>
        canvas.drawLine(Offset(x, y), Offset(xx, yy), pen);
    switch (tab) {
      case SlotTab.home:
        canvas.drawPath(
          Path()
            ..moveTo(3, 11)
            ..lineTo(12, 3.5)
            ..lineTo(21, 11)
            ..moveTo(6, 10)
            ..lineTo(6, 20)
            ..lineTo(10, 20)
            ..lineTo(10, 15)
            ..lineTo(14, 15)
            ..lineTo(14, 20)
            ..lineTo(18, 20)
            ..lineTo(18, 10),
          pen,
        );
      case SlotTab.explore:
        canvas.drawCircle(const Offset(11, 10), 6.2, pen);
        line(15.4, 14.4, 20.7, 20);
        line(11, 7.5, 11, 12.5);
        line(8.5, 10, 13.5, 10);
      case SlotTab.bookings:
        canvas.drawPath(
          Path()
            ..moveTo(4, 6)
            ..quadraticBezierTo(4, 4, 6, 4)
            ..lineTo(18, 4)
            ..quadraticBezierTo(20, 4, 20, 6)
            ..lineTo(20, 9)
            ..quadraticBezierTo(15.5, 12, 20, 15)
            ..lineTo(20, 18)
            ..quadraticBezierTo(20, 20, 18, 20)
            ..lineTo(6, 20)
            ..quadraticBezierTo(4, 20, 4, 18)
            ..lineTo(4, 15)
            ..quadraticBezierTo(8.5, 12, 4, 9)
            ..close(),
          pen,
        );
        line(12, 8, 12, 10);
        line(12, 14, 12, 16);
      case SlotTab.account:
        canvas.drawCircle(const Offset(12, 7.8), 3.4, pen);
        canvas.drawPath(
          Path()
            ..moveTo(5, 20)
            ..lineTo(5, 18)
            ..cubicTo(5, 12.9, 19, 12.9, 19, 18)
            ..lineTo(19, 20),
          pen,
        );
    }
  }

  @override
  bool shouldRepaint(_IconDrawing old) =>
      old.tab != tab || old.color != color || old.selected != selected;
}
