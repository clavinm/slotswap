import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';

/// The three passes use the same venue photography as Explore.
class SignInBackdrop extends StatelessWidget {
  const SignInBackdrop({
    super.key,
    required this.height,
    required this.compact,
    required this.onBack,
    required this.verifying,
  });

  final double height;
  final bool compact, verifying;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, entranceMotion);
    return AnimatedContainer(
      height: height,
      duration: duration,
      curve: motionCurve,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(.18, .42),
          radius: 1.2,
          colors: [
            (Festival.of(context)?.glow ?? Brand.gradientStart),
            (Festival.of(context)?.primary ?? Brand.primary),
            (Festival.of(context)?.sky ?? Brand.deep),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ExcludeSemantics(child: CustomPaint(painter: _CourtLines())),
          Positioned.fill(
            top: 66,
            bottom: 13,
            child: ExcludeSemantics(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 382,
                  height: 235,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      for (final pass in const [
                        (
                          asset: 'gaming-desk',
                          title: 'Gaming',
                          tint: Color(0xffdad8ff),
                          icon: Icons.sports_esports_outlined,
                          side: -1,
                        ),
                        (
                          asset: 'salon-cut',
                          title: 'Salon',
                          tint: Color(0xfff4ddeb),
                          icon: Icons.content_cut,
                          side: 1,
                        ),
                        (
                          asset: 'clay-court',
                          title: 'Sports',
                          tint: Color(0xffe7f2ff),
                          icon: Icons.sports_tennis,
                          side: 0,
                        ),
                      ])
                        AnimatedSlide(
                          offset: Offset(
                            pass.side * (compact ? .53 : .72),
                            pass.side == 0 ? -.06 : .11,
                          ),
                          duration: duration,
                          curve: motionCurve,
                          child: AnimatedRotation(
                            turns: pass.side * (compact ? .027 : .052) - .012,
                            duration: duration,
                            curve: motionCurve,
                            child: _VenuePass(
                              pass.asset,
                              pass.title,
                              pass.tint,
                              pass.icon,
                              alignRight: pass.side > 0,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 6,
            left: 12,
            right: 20,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Back',
                  onPressed: onBack,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white.withValues(alpha: .13),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const Spacer(),
                const Wordmark(light: true, compact: true),
                const Spacer(),
                Semantics(
                  label: verifying ? 'Step 2 of 2' : 'Step 1 of 2',
                  child: Row(
                    children: [
                      for (var i = 0; i < 2; i++)
                        AnimatedContainer(
                          duration: duration,
                          curve: motionCurve,
                          height: 5,
                          width: i == (verifying ? 1 : 0) ? 22 : 9,
                          margin: const EdgeInsets.only(left: 3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(5),
                            color: i == (verifying ? 1 : 0)
                                ? Colors.white
                                : Colors.white38,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VenuePass extends StatelessWidget {
  const _VenuePass(
    this.asset,
    this.title,
    this.tint,
    this.icon, {
    required this.alignRight,
  });
  final bool alignRight;
  final String asset, title;
  final Color tint;
  final IconData icon;

  @override
  Widget build(BuildContext context) => PhysicalShape(
    clipper: const _PassEdge(),
    clipBehavior: Clip.antiAlias,
    elevation: 7,
    shadowColor: (Festival.of(context)?.sky ?? Brand.deep),
    color: tint,
    child: SizedBox(
      width: 133,
      height: 174,
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox.expand(child: Photo(asset)),
              ),
            ),
          ),
          SizedBox(
            height: 42,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  if (alignRight) Icon(icon, size: 16, color: ink),
                  Expanded(
                    child: Align(
                      alignment: alignRight
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          title,
                          textScaler: TextScaler.noScaling,
                          style: type(17, weight: 850, color: ink),
                        ),
                      ),
                    ),
                  ),
                  if (!alignRight) Icon(icon, size: 16, color: ink),
                ],
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PassEdge extends CustomClipper<Path> {
  const _PassEdge();
  @override
  Path getClip(Size size) {
    final card = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      );
    final cuts = Path();
    for (final x in [0.0, size.width]) {
      cuts.addOval(
        Rect.fromCircle(center: Offset(x, size.height - 42), radius: 5),
      );
    }
    return Path.combine(PathOperation.difference, card, cuts);
  }

  @override
  bool shouldReclip(_PassEdge oldClipper) => false;
}

class _CourtLines extends CustomPainter {
  const _CourtLines();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x22e1eaff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.translate(size.width * .52, size.height * .55);
    canvas.rotate(-.26);
    final w = size.width * .75, h = size.height * .65;
    canvas.drawRect(Rect.fromLTRB(-w, -h, w, h), line);
    canvas.drawRect(Rect.fromLTRB(-w, -h * .72, w, h * .72), line);
    canvas.drawRect(Rect.fromLTRB(-w * .65, -h * .72, w * .65, h * .72), line);
    canvas.drawLine(Offset(-w * .65, 0), Offset(w * .65, 0), line);
    canvas.drawLine(Offset(0, -h), Offset(0, h), line);
  }

  @override
  bool shouldRepaint(_CourtLines oldDelegate) => false;
}
