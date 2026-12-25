import 'package:material_ui/material_ui.dart';

import 'bolt_mark.dart';
import 'motion.dart';

class TicketRefreshIndicator extends StatefulWidget {
  const TicketRefreshIndicator({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<TicketRefreshIndicator> createState() => _TicketRefreshIndicatorState();
}

class _TicketRefreshIndicatorState extends State<TicketRefreshIndicator> {
  static const _ticketSize = 28.0;
  static const _ticketPadding = 8.0;
  static const _restingInset = 20.0;

  RefreshIndicatorStatus? _status;
  double _pullDistance = 0;
  double _pullProgress = 0;

  void _statusChanged(RefreshIndicatorStatus? status) {
    if (!mounted) return;
    setState(() {
      _status = status;
      if (status == RefreshIndicatorStatus.drag || status == null) {
        _pullDistance = 0;
        _pullProgress = 0;
      }
    });
  }

  bool _trackPull(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axisDirection != AxisDirection.down ||
        (_status != RefreshIndicatorStatus.drag &&
            _status != RefreshIndicatorStatus.armed)) {
      return false;
    }

    final metrics = notification.metrics;
    final distance = switch (notification) {
      // Clamping scroll views report overscroll as a delta. Bouncing scroll
      // views move past the leading edge and report their current position.
      OverscrollNotification(:final overscroll, dragDetails: _?) =>
        _pullDistance - overscroll,
      ScrollUpdateNotification(dragDetails: _?) =>
        metrics.minScrollExtent - metrics.pixels,
      _ => _pullDistance,
    };
    final revealDistance = (metrics.viewportDimension * .21).clamp(80.0, 160.0);
    final progress = ((distance - 12) / revealDistance).clamp(0.0, 1.0);
    _pullDistance = distance.clamp(0.0, double.infinity);
    if (progress != _pullProgress) {
      setState(() => _pullProgress = progress);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final atRest =
        _status == RefreshIndicatorStatus.snap ||
        _status == RefreshIndicatorStatus.refresh;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final target = switch (_status) {
      RefreshIndicatorStatus.snap || RefreshIndicatorStatus.refresh => 1.0,
      RefreshIndicatorStatus.drag || RefreshIndicatorStatus.armed =>
        reduced && _pullProgress > 0 ? 1.0 : _pullProgress,
      _ => 0.0,
    };
    const travel = _restingInset + _ticketSize + _ticketPadding * 2;

    return Stack(
      children: [
        NotificationListener<ScrollNotification>(
          onNotification: _trackPull,
          child: RefreshIndicator.noSpinner(
            onRefresh: () async {
              await Future.wait<void>([
                widget.onRefresh(),
                if (!reduced)
                  Future<void>.delayed(const Duration(milliseconds: 850)),
              ]);
            },
            semanticsLabel: 'Pull to refresh',
            onStatusChange: _statusChanged,
            child: widget.child,
          ),
        ),
        Positioned(
          top: MediaQuery.paddingOf(context).top,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: ClipRect(
              child: Padding(
                padding: const EdgeInsets.only(top: _restingInset, bottom: 8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: target),
                  duration: motionDuration(
                    context,
                    Duration(milliseconds: target > 0 ? 320 : 200),
                  ),
                  curve: motionCurve,
                  child: Center(
                    child: Material(
                      color: Theme.of(context).colorScheme.surface,
                      elevation: 3,
                      shape: const CircleBorder(),
                      child: SizedBox.square(
                        dimension: _ticketSize + 2 * _ticketPadding,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (atRest && !reduced)
                              Positioned.fill(
                                child: Padding(
                                  padding: const EdgeInsets.all(2),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    strokeCap: StrokeCap.round,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                ),
                              ),
                            if (atRest && !reduced)
                              const BoltLoader(size: _ticketSize)
                            else
                              const BoltMark(size: _ticketSize),
                          ],
                        ),
                      ),
                    ),
                  ),
                  builder: (context, progress, child) {
                    if (progress == 0) return const SizedBox.shrink();
                    return Transform.translate(
                      offset: Offset(0, (progress - 1) * travel),
                      child: Opacity(
                        opacity: (progress * 1.6).clamp(0.0, 1.0),
                        child: Semantics(
                          liveRegion: atRest,
                          label: atRest ? 'Refreshing' : 'Pull to refresh',
                          child: child,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
