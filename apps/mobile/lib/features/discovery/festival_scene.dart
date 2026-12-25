import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/festival_weather.dart';

/// The type and touch target stay still while the scenery moves in depth.
class FestivalScene extends StatelessWidget {
  const FestivalScene({
    super.key,
    required this.festival,
    required this.onPressed,
    required this.count,
    required this.active,
    this.index = 0,
    this.promotion,
  });

  final Festival festival;
  final VoidCallback onPressed;
  final int count, index;
  final ({String headline, String? detail, String? photo, String label})?
  promotion;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final still =
        !active ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context);
    return RepaintBoundary(
      child: ClipRect(
        child: ColoredBox(
          color: festival.sky,
          child: LayoutBuilder(
            builder: (context, box) {
              final w = box.maxWidth, h = box.maxHeight;
              final unit = math.min(w / 800, h / 450);
              final promo = promotion;
              final photo = promo?.photo;
              final title = festival.headline.trim().split(RegExp(r'\s+'));
              final lines = promo != null
                  ? _splitHeadline(promo.headline)
                  : title.length == 1
                  ? title
                  : [title.first, title.skip(1).join(' ')];
              return TweenAnimationBuilder<double>(
                key: ValueKey(still),
                tween: Tween(begin: still ? 1 : 0, end: 1),
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 4900),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned(
                      top: h * (photo != null ? .125 : .085),
                      left: photo == null ? null : w * .055,
                      width: w * (photo == null ? .533 : .44),
                      height: h * (promo?.detail == null ? .397 : .335),
                      child: Semantics(
                        header: true,
                        label: promo?.headline ?? festival.headline,
                        excludeSemantics: true,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (final text in lines)
                                Text(
                                  text,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontFamily: 'Caprasimo',
                                    fontSize: 84,
                                    height: 1.04,
                                    letterSpacing: -2,
                                    color: Color(0xffffedc6),
                                    shadows: [
                                      Shadow(
                                        color: Color(0x77230932),
                                        offset: Offset(0, 5),
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (promo?.detail case final detail?)
                      Positioned(
                        top: h * .43,
                        width: w * .64,
                        height: h * .10,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            detail,
                            style: type(13, weight: 800, color: Colors.white),
                          ),
                        ),
                      ),
                    Positioned(
                      left: photo == null ? null : w * .026,
                      top: h * .555,
                      width: w * (photo == null ? .524 : .50),
                      height: math.max(48.0, h * .176),
                      child: Center(
                        child: FilledButton(
                          onPressed: onPressed,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xffffad62),
                            foregroundColor: const Color(0xff251333),
                            elevation: 4,
                            shadowColor: const Color(0x99200036),
                            minimumSize: Size(
                              w * .355,
                              math.max(40.0, h * .156),
                            ),
                            tapTargetSize: MaterialTapTargetSize.padded,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(horizontal: 19),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              promo?.label ?? festival.button,
                              maxLines: 1,
                              style: type(15, weight: 800),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 10,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0x700f102b),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 4,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (int i = 0; i < count; i++)
                                Container(
                                  width: i == index ? 14 : 4,
                                  height: 4,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(5),
                                    color: i == index
                                        ? const Color(0xffffd494)
                                        : Colors.white54,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                builder: (context, value, copy) {
                  final t = value * 4.9;
                  final rise =
                      1 -
                      Curves.easeOutCubic.transform((t / 1.1).clamp(0.0, 1.0));
                  final drift = math.sin(t * .91);
                  Widget layer(
                    String plane, {
                    double dx = 0,
                    double dy = 0,
                    double bleed = 0,
                  }) {
                    final name = plane == 'clouds'
                        ? plane
                        : '${festival.id}-$plane';
                    return Positioned(
                      left: dx - bleed,
                      top: dy,
                      width: w + 2 * bleed,
                      height: h,
                      child: Image.asset(
                        'assets/festivals/$name.webp',
                        fit: BoxFit.fill,
                        excludeFromSemantics: true,
                      ),
                    );
                  }

                  Widget lantern(bool right) {
                    final wind =
                        math.sin(t * 2.45 + (right ? 1.7 : 0)) * .075 +
                        math.sin(t * 1.1) * .02;
                    return Positioned(
                      top: -unit * 5,
                      left: w * (right ? .875 : .125) - 80 * unit,
                      width: 160 * unit,
                      height: 240 * unit,
                      child: Transform.rotate(
                        angle: still ? 0 : wind,
                        alignment: Alignment.topCenter,
                        child: Image.asset(
                          'assets/festivals/${festival.id}-pendant.webp',
                          fit: BoxFit.contain,
                          excludeFromSemantics: true,
                        ),
                      ),
                    );
                  }

                  final streetY = rise * 22 * unit;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      layer('sky'),
                      layer(
                        'clouds',
                        dx: (value - .5) * w * .063,
                        bleed: w * .035,
                      ),

                      layer(
                        'town',
                        dy: rise * 10 * unit,
                        dx: drift * unit * 2,
                        bleed: 3 * unit,
                      ),
                      if (photo != null) ...[
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Color(0x8c001024), Colors.transparent],
                            ),
                          ),
                        ),
                        Positioned(
                          right: w * .053,
                          top: h * .055 + rise * h * .1,
                          width: w * .402,
                          height: h * .802,
                          child: _FestivalWindow(event: festival, photo: photo),
                        ),
                      ],
                      layer(
                        'street',
                        dy: streetY,
                        dx: drift * unit * 5,
                        bleed: 6 * unit,
                      ),
                      Positioned(
                        left: drift * unit * 5 - 6 * unit,
                        top: streetY,
                        width: w + 12 * unit,
                        height: h,
                        child: CustomPaint(painter: _WindowLight(t)),
                      ),
                      CustomPaint(painter: FestivalWeather(festival, t)),
                      if (photo == null) ...[
                        lantern(false),
                        lantern(true),
                      ] else
                        Positioned(
                          right: w * .003,
                          top: -3,
                          width: unit * 93,
                          height: unit * 140,
                          child: Transform.rotate(
                            angle: still ? 0 : math.sin(t * 2.45) * .08,
                            alignment: Alignment.topCenter,
                            child: Image.asset(
                              'assets/festivals/${festival.id}-pendant.webp',
                              excludeFromSemantics: true,
                            ),
                          ),
                        ),

                      ?copy,
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

// Coordinates are in the same 800 x 450 space as the front row of houses.
class _WindowLight extends CustomPainter {
  const _WindowLight(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 800, size.height / 450);
    const panes = [
      (151.4, 367.0, 1.14),
      (770.2, 343.4, 1.37),
      (685.0, 384.0, 1.14),
    ];
    for (final (i, (x, y, z)) in panes.indexed) {
      final on = Curves.easeInOut.transform(
        ((t - .45 - i * .48) / .75).clamp(0.0, 1.0),
      );
      final brightness = on * (.92 + .07 * math.sin(t * 3 + i));
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(z);
      final glass = Path()
        ..moveTo(-7.4, 14)
        ..lineTo(-7.4, -7.5)
        ..arcToPoint(
          const Offset(7.4, -7.5),
          radius: const Radius.circular(7.4),
        )
        ..lineTo(7.4, 14)
        ..close();
      final area = Rect.fromCircle(center: Offset.zero, radius: 36);
      canvas.drawCircle(
        Offset.zero,
        36,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xffffb342).withValues(alpha: brightness * .81),
              const Color(0x00ff8b1d),
            ],
          ).createShader(area),
      );
      canvas.drawPath(
        glass,
        Paint()..color = const Color(0xffffe187).withValues(alpha: brightness),
      );
      final frame = Paint()
        ..color = const Color(0xff873349)
        ..strokeWidth = 1.6;
      canvas.drawLine(const Offset(0, -15), const Offset(0, 14), frame);
      canvas.drawLine(const Offset(-8, -6), const Offset(8, -6), frame);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_WindowLight old) => old.t != t;
}

// Prefer two similarly sized lines for the small paper signs.
List<String> _splitHeadline(String text) {
  if (text.contains('\n')) return text.split('\n');
  final words = text.trim().split(' ');
  if (words.length < 2) return [text];
  int best = 1;
  for (int i = 2; i < words.length; i++) {
    if ((words.take(i).join(' ').length - text.length / 2).abs() <
        (words.take(best).join(' ').length - text.length / 2).abs()) {
      best = i;
    }
  }
  return [words.take(best).join(' '), words.skip(best).join(' ')];
}

/// A gilded shop window sits behind the foreground paper houses.
class _FestivalWindow extends StatelessWidget {
  const _FestivalWindow({required this.event, required this.photo});
  final Festival event;
  final String photo;
  @override
  Widget build(BuildContext context) {
    const arch = BorderRadius.vertical(
      top: Radius.circular(160),
      bottom: Radius.circular(18),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: event.gold,
        borderRadius: arch,
        boxShadow: [
          BoxShadow(
            color: event.deep.withValues(alpha: .6),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: ClipRRect(borderRadius: arch, child: Photo(photo)),
      ),
    );
  }
}
