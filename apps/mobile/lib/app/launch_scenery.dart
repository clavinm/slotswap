import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../shared/festival_style.dart';
import '../shared/festival_weather.dart';

/// The last frame is also the backdrop of the flight into the home masthead.
class LaunchScenery extends StatelessWidget {
  const LaunchScenery({super.key, required this.event, required this.progress});
  final Festival event;
  final double progress;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final t = progress * 4;
      final safeTop = MediaQuery.viewPaddingOf(context).top;
      final cord = math.min(safeTop + 4, h * .18);
      double anchor(int side) => w * (.5 + side * .245);
      final cityHeight = math.min(h * .45, w * .72);
      final settle =
          1 - Curves.easeOutCubic.transform((progress * 2.6).clamp(0, 1));
      final pendantWidth = math.min(w * .195, h * .15);
      Widget city(String layer, double offset) => Positioned(
        bottom: -offset * settle,
        height: cityHeight,
        left: -5,
        right: -5,
        child: Image.asset(
          'assets/festivals/${event.id}-$layer.webp',
          fit: BoxFit.fill,
          excludeFromSemantics: true,
        ),
      );
      return ExcludeSemantics(
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [event.deep, event.sky, event.glow, event.sky],
                  stops: const [0, .52, .85, 1],
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              height: cityHeight,
              left: -5,
              right: -5,
              child: ShaderMask(
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.white],
                  stops: [0, .48],
                ).createShader(rect),
                blendMode: BlendMode.dstIn,
                child: Image.asset(
                  'assets/festivals/${event.id}-sky.webp',
                  fit: BoxFit.fill,
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              height: cityHeight,
              left: -w * .06 + t * 3,
              right: -t * 3,
              child: Image.asset(
                'assets/festivals/clouds.webp',
                fit: BoxFit.fill,
              ),
            ),
            city('town', 26),
            city('street', 56),
            Positioned.fill(
              top: safeTop,
              child: CustomPaint(painter: FestivalWeather(event, t)),
            ),
            for (final side in [-1, 1]) ...[
              Positioned(
                left: anchor(side) - .5,
                top: 0,
                width: 1,
                height: cord + 1,
                child: ColoredBox(color: event.gold),
              ),
              Positioned(
                top: cord,
                left: anchor(side) - pendantWidth / 2,
                width: pendantWidth,
                height: pendantWidth * 1.5,
                child: Transform.rotate(
                  angle: math.sin(t * 2.45 + side) * (.07 + settle * .16),
                  alignment: Alignment.topCenter,
                  child: Image.asset(
                    'assets/festivals/${event.id}-pendant.webp',
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
