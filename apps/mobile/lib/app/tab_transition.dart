import 'package:flutter/widgets.dart';

import '../shared/motion.dart';

const tabTravelDuration = Duration(milliseconds: 420);
const tabTravelCurve = Curves.easeInOutCubic;

/// Keep each navigator mounted while the incoming and outgoing tabs travel
/// together. A second tap continues from the positions currently on screen.
class TabTransition extends StatefulWidget {
  const TabTransition({super.key, required this.selected, required this.pages});

  final int selected;
  final List<Widget> pages;

  @override
  State<TabTransition> createState() => _TabTransitionState();
}

class _TabTransitionState extends State<TabTransition>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, value: 1);
  late List<double> _from = _positions;
  late List<double> _to = _positions;

  List<double> get _positions => List.generate(
    widget.pages.length,
    (index) => (index - widget.selected).sign.toDouble(),
  );

  double _position(int index) {
    final t = tabTravelCurve.transform(_clock.value);
    return _from[index] + (_to[index] - _from[index]) * t;
  }

  @override
  void didUpdateWidget(TabTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected == oldWidget.selected) return;
    final current = List.generate(widget.pages.length, _position);
    final next = _positions;
    for (var i = 0; i < current.length; i++) {
      // Jump an offscreen tab across silently when skipping over it.
      if (i != widget.selected && current[i].abs() >= 1) current[i] = next[i];
    }
    _from = current;
    _to = next;
    _clock.duration = motionDuration(context, tabTravelDuration);
    _clock.forward(from: 0);
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: Stack(
      fit: StackFit.expand,
      children: [
        for (final (index, page) in widget.pages.indexed)
          AnimatedBuilder(
            animation: _clock,
            child: TickerMode(
              enabled: widget.selected == index,
              child: ExcludeFocus(
                excluding: widget.selected != index,
                child: ExcludeSemantics(
                  excluding: widget.selected != index,
                  child: IgnorePointer(
                    ignoring: widget.selected != index,
                    child: RepaintBoundary(child: page),
                  ),
                ),
              ),
            ),
            builder: (context, child) {
              final x = _position(index);
              return Offstage(
                offstage: x.abs() >= 1 && index != widget.selected,
                child: FractionalTranslation(
                  translation: Offset(
                    Directionality.of(context) == TextDirection.rtl ? -x : x,
                    0,
                  ),
                  child: child,
                ),
              );
            },
          ),
      ],
    ),
  );
}
