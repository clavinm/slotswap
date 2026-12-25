import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';

class SwipeToPayButton extends StatefulWidget {
  const SwipeToPayButton({
    super.key,
    required this.amount,
    required this.enabled,
    required this.onConfirmed,
    this.hosted = false,
  });

  final String amount;
  final bool enabled, hosted;
  final VoidCallback onConfirmed;

  @override
  State<SwipeToPayButton> createState() => _SwipeToPayState();
}

class _SwipeToPayState extends State<SwipeToPayButton>
    with SingleTickerProviderStateMixin {
  late final _progress = AnimationController(vsync: this);
  bool _submitted = false;
  bool _confirming = false;

  @override
  void didUpdateWidget(SwipeToPayButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled || !oldWidget.enabled) {
      _submitted = false;
      _progress.value = 0;
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    super.dispose();
  }

  bool get _canConfirm => widget.enabled && !_submitted && !_confirming;

  void _submit() {
    if (!_canConfirm) return;
    setState(() => _submitted = true);
    _progress.value = 1;
    HapticFeedback.lightImpact();
    widget.onConfirmed();
  }

  void _reset() {
    if (_submitted) return;
    _progress.animateTo(
      0,
      duration: motionDuration(context, const Duration(milliseconds: 250)),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _confirmWithoutSwiping() async {
    if (!_canConfirm) return;
    setState(() => _confirming = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          widget.hosted ? 'Continue to payment' : 'Confirm test payment',
        ),
        content: Text(
          widget.hosted
              ? 'Continue to Razorpay to pay ${widget.amount}.'
              : 'Simulate paying ${widget.amount}. No money is charged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Go back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _confirming = false);
    if (confirmed == true) _submit();
  }

  @override
  Widget build(BuildContext context) {
    const size = 50.0;
    const inset = 4.0;
    final scheme = Theme.of(context).colorScheme;
    final action = widget.enabled
        ? const Color(0xff189e6b)
        : scheme.surfaceContainerHighest;
    final ink = widget.enabled ? Colors.white : scheme.onSurfaceVariant;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, bounds) {
        final travel = (bounds.maxWidth - size - inset * 2).clamp(
          0.0,
          double.infinity,
        );
        return AnimatedBuilder(
          animation: _progress,
          builder: (context, _) {
            final progress = _progress.value;
            return ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: ColoredBox(
                color: action,
                child: SizedBox(
                  height: size + inset * 2,
                  width: double.infinity,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (widget.enabled && progress > 0)
                        PositionedDirectional(
                          start: 0,
                          width: inset + size / 2 + progress * travel,
                          top: 0,
                          bottom: 0,
                          child: const ColoredBox(color: Color(0xff14865c)),
                        ),
                      Positioned.fill(
                        child: TextButton(
                          key: const Key('payment-tap-confirm'),
                          onPressed: _canConfirm
                              ? _confirmWithoutSwiping
                              : null,
                          style: TextButton.styleFrom(
                            foregroundColor: ink,
                            shape: const StadiumBorder(),
                            padding: const EdgeInsets.symmetric(
                              horizontal: size + inset,
                            ),
                          ),
                          child: Opacity(
                            opacity: (1 - progress * 2).clamp(0.0, 1.0),
                            child: Text(
                              'Slide to pay | ${widget.amount}',
                              semanticsLabel: widget.hosted
                                  ? 'Continue to Razorpay, ${widget.amount}'
                                  : 'Confirm test payment without swiping, ${widget.amount}',
                              maxLines: 2,
                              textAlign: TextAlign.center,
                              style: type(18, weight: 800, color: ink),
                            ),
                          ),
                        ),
                      ),
                      PositionedDirectional(
                        start: inset + travel * progress,
                        child: GestureDetector(
                          key: const Key('swipe-to-pay-thumb'),
                          behavior: HitTestBehavior.opaque,
                          onHorizontalDragStart: !_canConfirm
                              ? null
                              : (_) => _progress.stop(),
                          onHorizontalDragUpdate: !_canConfirm
                              ? null
                              : (event) {
                                  if (!_canConfirm || travel == 0) return;
                                  final amount =
                                      event.delta.dx * (rtl ? -1 : 1);
                                  _progress.value =
                                      (_progress.value + amount / travel).clamp(
                                        0.0,
                                        1.0,
                                      );
                                  if (_progress.value >= .85) _submit();
                                },
                          onHorizontalDragEnd: _canConfirm
                              ? (_) => _reset()
                              : null,
                          onHorizontalDragCancel: _canConfirm ? _reset : null,
                          dragStartBehavior: DragStartBehavior.down,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: widget.enabled
                                  ? Colors.white
                                  : scheme.surface,
                              shape: BoxShape.circle,
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x28000000),
                                  blurRadius: 8,
                                  offset: Offset(0, 3),
                                ),
                              ],
                            ),
                            child: SizedBox.square(
                              dimension: size,
                              child: _ForwardArrows(
                                enabled: widget.enabled,
                                progress: progress,
                                color: widget.enabled
                                    ? const Color(0xff189e6b)
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ForwardArrows extends StatelessWidget {
  const _ForwardArrows({
    required this.enabled,
    required this.progress,
    required this.color,
  });

  final bool enabled;
  final double progress;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final duration = motionDuration(
      context,
      const Duration(milliseconds: 1240),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: enabled ? duration : Duration.zero,
      builder: (_, value, _) {
        return Center(
          child: SizedBox(
            width: 36,
            height: 24,
            child: Stack(
              children: [
                for (var index = 0; index < 2; index++)
                  PositionedDirectional(
                    start: index * 10.0,
                    child: Transform.translate(
                      offset: Offset(
                        (rtl ? -1 : 1) *
                            (3 * _pulse(value, index) + 2 * progress),
                        0,
                      ),
                      child: Icon(
                        rtl
                            ? Icons.chevron_left_rounded
                            : Icons.chevron_right_rounded,
                        size: 24,
                        color: color.withValues(
                          alpha: index == 1
                              ? 1
                              : .50 + .45 * _pulse(value, index),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  double _pulse(double value, int index) {
    final staggered = ((value - index * .1) / .9).clamp(0.0, 1.0);
    final fraction = (2 * staggered) % 1;
    return Curves.easeInOut.transform(1 - (2 * fraction - 1).abs());
  }
}
