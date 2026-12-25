import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../shared/design.dart';
import '../shared/motion.dart';
import 'navigation_icon.dart';
import 'tab_transition.dart';

class GlassNavigationBar extends StatelessWidget {
  const GlassNavigationBar({
    super.key,
    required this.selected,
    required this.blurBackground,
    required this.onSelected,
  });

  final int selected;
  final bool blurBackground;
  final ValueChanged<int> onSelected;

  static final _blur = ImageFilter.blur(sigmaX: 9, sigmaY: 9);
  static const _labels = ['Home', 'Explore', 'Bookings', 'Account'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final event = Festival.of(context);
    final dark = theme.brightness == Brightness.dark;
    final duration = motionDuration(context, tabTravelDuration);
    final radius = BorderRadius.circular(32);
    final line = dark
        ? (event?.sky ?? Brand.darkSurface).withValues(alpha: .45)
        : (event?.soft ?? Brand.soft);
    final active = dark
        ? (event?.light ?? Brand.light)
        : (event?.primary ?? Brand.strong);
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 5, 12, 7),
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(
                  color: dark
                      ? const Color(0x55000000)
                      : (event?.deep ?? Brand.deep).withValues(alpha: .14),
                  offset: const Offset(0, 5),
                  blurRadius: 17,
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                enabled: blurBackground,
                filter: _blur,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: line),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: dark
                          ? [
                              (event?.sky ?? Brand.darkSurface).withValues(
                                alpha: .79,
                              ),
                              (event?.deep ?? Brand.darkTint).withValues(
                                alpha: .69,
                              ),
                            ]
                          : [
                              Color(0xdfffffff),
                              (event?.soft ?? Brand.pale).withValues(
                                alpha: .74,
                              ),
                            ],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: LayoutBuilder(
                            builder: (context, bounds) {
                              final cellWidth =
                                  bounds.maxWidth / _labels.length;
                              final direction =
                                  Directionality.of(context) ==
                                      TextDirection.rtl
                                  ? -1
                                  : 1;
                              final lensWidth = cellWidth - 2;
                              return Stack(
                                children: [
                                  PositionedDirectional(
                                    start: 1,
                                    width: lensWidth,
                                    top: 0,
                                    bottom: 0,
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween(end: selected.toDouble()),
                                      duration: duration,
                                      curve: tabTravelCurve,
                                      builder: (_, position, lens) {
                                        // Stretch in paint so the label row and lens
                                        // keep their layout throughout the motion.
                                        final fraction =
                                            position - position.floor();
                                        final extraWidth =
                                            cellWidth *
                                            .12 *
                                            4 *
                                            fraction *
                                            (1 - fraction);
                                        return Transform.translate(
                                          offset: Offset(
                                            direction * cellWidth * position,
                                            0,
                                          ),
                                          child: Transform.scale(
                                            scaleX: lensWidth > 0
                                                ? 1 + extraWidth / lensWidth
                                                : 1,
                                            scaleY: 1,
                                            child: lens,
                                          ),
                                        );
                                      },
                                      child: DecoratedBox(
                                        key: const Key('glass-tab-lens'),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            27,
                                          ),
                                          border: Border.all(
                                            color: dark
                                                ? (event?.light ?? Brand.light)
                                                      .withValues(alpha: .56)
                                                : const Color(0xc5ffffff),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: dark
                                                  ? const Color(0x36000000)
                                                  : (event?.deep ?? Brand.deep)
                                                        .withValues(alpha: .13),
                                              blurRadius: 5,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: dark
                                                ? [
                                                    (event?.primary ??
                                                            Brand.gradientEnd)
                                                        .withValues(alpha: .60),
                                                    (event?.sky ??
                                                            Brand.darkSurface)
                                                        .withValues(alpha: .78),
                                                    (event?.deep ?? Brand.deep)
                                                        .withValues(alpha: .67),
                                                  ]
                                                : [
                                                    Color(0xf5ffffff),
                                                    (event?.light ??
                                                            Brand.light)
                                                        .withValues(alpha: .77),
                                                    (event?.soft ?? Brand.soft)
                                                        .withValues(alpha: .72),
                                                  ],
                                          ),
                                        ),
                                        child: event == null || lensWidth < 68
                                            ? null
                                            : Align(
                                                alignment: const Alignment(
                                                  .70,
                                                  -.46,
                                                ),
                                                child: Image.asset(
                                                  event.image,
                                                  width: 14,
                                                  height: 14,
                                                  excludeFromSemantics: true,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        Material(
                          type: MaterialType.transparency,
                          child: Row(
                            children: [
                              for (final (index, label) in _labels.indexed)
                                Expanded(
                                  child: Semantics(
                                    button: true,
                                    selected: index == selected,
                                    inMutuallyExclusiveGroup: true,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(26),
                                      onTap: () => onSelected(index),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 51,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 2,
                                            vertical: 5,
                                          ),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              TweenAnimationBuilder<double>(
                                                tween: Tween(
                                                  end: index == selected
                                                      ? 1.0
                                                      : 0.0,
                                                ),
                                                duration: duration,
                                                curve: Curves.easeOutCubic,
                                                builder: (_, t, _) =>
                                                    Transform.translate(
                                                      offset: Offset(0, -2 * t),
                                                      child: Transform.scale(
                                                        scale: 1 + .10 * t,
                                                        child: SlotNavIcon(
                                                          SlotTab.values[index],
                                                          selected:
                                                              index == selected,
                                                          color: Color.lerp(
                                                            theme
                                                                .colorScheme
                                                                .onSurfaceVariant,
                                                            active,
                                                            t,
                                                          )!,
                                                        ),
                                                      ),
                                                    ),
                                              ),
                                              const SizedBox(height: 2),
                                              AnimatedDefaultTextStyle(
                                                duration: duration,
                                                style: type(
                                                  11,
                                                  weight: index == selected
                                                      ? 850
                                                      : 650,
                                                  color: index == selected
                                                      ? active
                                                      : theme
                                                            .colorScheme
                                                            .onSurface,
                                                ),
                                                child: Text(
                                                  label,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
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
      ),
    );
  }
}
