import 'package:material_ui/material_ui.dart';

import '../shared/bolt_mark.dart';
import '../shared/launch_brand.dart';
import '../shared/design.dart';
import 'launch_scenery.dart';

/// Lives above both navigators so the mark can land inside the nested Home tab.
class LaunchHandoff extends StatefulWidget {
  const LaunchHandoff({super.key, required this.child});
  final Widget child;
  static LaunchHandoffState? of(BuildContext context) =>
      context.findAncestorStateOfType<LaunchHandoffState>();
  @override
  State<LaunchHandoff> createState() => LaunchHandoffState();
}

class LaunchHandoffState extends State<LaunchHandoff>
    with SingleTickerProviderStateMixin {
  final headerKey = GlobalKey();
  final inFlight = ValueNotifier(false);
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 730),
  );
  Rect? _start, _end;
  Festival? _event;

  void depart(RenderBox stage, Festival? event) {
    final root = context.findRenderObject()! as RenderBox;
    final origin = root.globalToLocal(stage.localToGlobal(Offset.zero));
    setState(() {
      _start = BrandReveal.mark.shift(origin);
      _end = null;
      _event = event;
      inFlight.value = true;
    });
    _clock.value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _land(0));
  }

  void _land(int attempts) {
    if (!mounted || !inFlight.value) return;
    final target = headerKey.currentContext?.findRenderObject() as RenderBox?;
    if ((target == null || !target.hasSize) && attempts < 30) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _land(attempts + 1));
      WidgetsBinding.instance.scheduleFrame();
      return;
    }
    final root = context.findRenderObject()! as RenderBox;
    if (target != null && target.hasSize) {
      _end =
          root.globalToLocal(target.localToGlobal(Offset.zero)) & target.size;
    }
    _clock.forward().then((_) {
      if (!mounted) return;
      setState(() {
        inFlight.value = false;
        _start = null;
      });
    });
  }

  @override
  void dispose() {
    _clock.dispose();
    inFlight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      if (_start case final start?)
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _clock,
              child: _event == null
                  ? const ColoredBox(color: SlotColors.canvas)
                  : LaunchScenery(event: _event!, progress: 1),
              builder: (context, backdrop) {
                final t = Curves.easeInOutCubic.transform(_clock.value);
                final rect = Rect.lerp(start, _end ?? start, t)!;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: Opacity(opacity: 1 - t, child: backdrop),
                    ),
                    Positioned.fromRect(
                      rect: Rect.fromLTWH(
                        start.left - BrandReveal.mark.left,
                        start.top - BrandReveal.mark.top,
                        BrandReveal.size.width,
                        BrandReveal.size.height,
                      ),
                      child: Opacity(
                        opacity: (1 - _clock.value * 5).clamp(0, 1),
                        child: const BrandReveal(progress: 1, showMark: false),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: rect,
                      child: FittedBox(child: const BoltMark(size: 68)),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
    ],
  );
}
