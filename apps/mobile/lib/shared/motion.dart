import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const responseMotion = Duration(milliseconds: 160);
const entranceMotion = Duration(milliseconds: 340);
const motionCurve = Curves.easeOutCubic;

Duration motionDuration(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;

AnimationStyle sheetMotion(BuildContext context) =>
    MediaQuery.disableAnimationsOf(context)
    ? AnimationStyle.noAnimation
    : const AnimationStyle(
        duration: Duration(milliseconds: 280),
        reverseDuration: Duration(milliseconds: 220),
      );

void selectionFeedback(BuildContext context) {
  if (!MediaQuery.disableAnimationsOf(context)) {
    HapticFeedback.selectionClick();
  }
}

ChipAnimationStyle chipMotion(BuildContext context) {
  final style = AnimationStyle(
    duration: motionDuration(context, responseMotion),
    reverseDuration: motionDuration(context, responseMotion),
  );
  return ChipAnimationStyle(
    selectAnimation: style,
    avatarDrawerAnimation: style,
    enableAnimation: style,
  );
}

class AccessiblePageTransition extends PageTransitionsBuilder {
  const AccessiblePageTransition(this.platform);
  final PageTransitionsBuilder platform;

  @override
  Duration get transitionDuration => platform.transitionDuration;
  @override
  Duration get reverseTransitionDuration => platform.reverseTransitionDuration;
  @override
  DelegatedTransitionBuilder? get delegatedTransition {
    final delegated = platform.delegatedTransition;
    if (delegated == null) return null;
    return (context, animation, secondaryAnimation, allowSnapshotting, child) =>
        MediaQuery.disableAnimationsOf(context)
        ? child
        : delegated(
            context,
            animation,
            secondaryAnimation,
            allowSnapshotting,
            child,
          );
  }

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    // The Cupertino transition also hosts the system-style back gesture.
    final target = Theme.of(context).platform;
    if (reduced &&
        target != TargetPlatform.iOS &&
        target != TargetPlatform.macOS) {
      return child;
    }
    return platform.buildTransitions(
      route,
      context,
      reduced ? kAlwaysCompleteAnimation : animation,
      reduced ? kAlwaysDismissedAnimation : secondaryAnimation,
      child,
    );
  }
}

/// Discrete feedback for a changed label. Only the new value is interactive
/// and available to accessibility during the crossfade.
class MotionValue extends StatelessWidget {
  const MotionValue({
    super.key,
    required this.child,
    this.alignment = Alignment.centerLeft,
  });

  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSwitcher(
      duration: responseMotion,
      switchInCurve: motionCurve,
      layoutBuilder: (current, previous) => Stack(
        alignment: alignment,
        children: [
          for (final item in previous)
            IgnorePointer(child: ExcludeSemantics(child: item)),
          ?current,
        ],
      ),
      child: child,
    );
  }
}

class MotionResize extends StatelessWidget {
  const MotionResize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? child
      : AnimatedSize(
          duration: responseMotion,
          curve: motionCurve,
          alignment: Alignment.topCenter,
          child: child,
        );
}

/// A one-time reveal. The layout is already present and ready for input.
class MotionEntrance extends StatelessWidget {
  const MotionEntrance({
    super.key,
    required this.child,
    this.duration = entranceMotion,
    this.travel = 6,
  });

  final Widget child;
  final Duration duration;
  final double travel;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motionDuration(context, duration),
    curve: motionCurve,
    tween: Tween(begin: 0, end: 1),
    child: child,
    builder: (context, value, child) => Opacity(
      opacity: .68 + .32 * value,
      child: Transform.translate(
        offset: Offset(0, travel * (1 - value)),
        child: child,
      ),
    ),
  );
}

/// Keep a visible progress cue without an indefinite animation in reduced mode.
class MotionProgress extends StatelessWidget {
  const MotionProgress(this.label, {super.key, this.compact = false});

  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(
        child: compact
            ? SizedBox.square(
                dimension: 16,
                child: reduced
                    ? const Icon(Icons.hourglass_top_rounded, size: 16)
                    : const CircularProgressIndicator(strokeWidth: 2),
              )
            : LinearProgressIndicator(value: reduced ? .35 : null),
      ),
    );
  }
}

class ConfirmationMark extends StatelessWidget {
  const ConfirmationMark({
    super.key,
    required this.background,
    required this.foreground,
  });

  final Color background, foreground;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motionDuration(context, const Duration(milliseconds: 300)),
    curve: motionCurve,
    tween: Tween(begin: .84, end: 1),
    child: CircleAvatar(
      radius: 27,
      backgroundColor: background,
      child: Icon(Icons.check_rounded, size: 29, color: foreground),
    ),
    builder: (_, scale, child) =>
        scale == 1 ? child! : Transform.scale(scale: scale, child: child),
  );
}

/// Sections occupy their final space throughout the receipt reveal.
class ReceiptStage extends StatelessWidget {
  const ReceiptStage(this.start, {super.key, required this.child});
  final double start;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      duration: const Duration(milliseconds: 680),
      tween: Tween(begin: 0, end: 1),
      child: child,
      builder: (_, time, content) {
        final reveal = Interval(start, 1, curve: motionCurve).transform(time);
        return Opacity(
          opacity: .35 + .65 * reveal,
          child: Transform.translate(
            offset: Offset(0, -9 * (1 - reveal)),
            child: content,
          ),
        );
      },
    );
  }
}
