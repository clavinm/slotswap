import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';

Future<void> presentAppearance(
  BuildContext context,
  ThemeMode current,
  Future<void> Function(ThemeMode) save,
) async {
  final choice = await showModalBottomSheet<ThemeMode>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    sheetAnimationStyle: sheetMotion(context),
    builder: (_) => _AppearanceSheet(current),
  );
  if (choice == null || choice == current || !context.mounted) return;
  final target = choice == ThemeMode.system
      ? MediaQuery.platformBrightnessOf(context)
      : choice == ThemeMode.dark
      ? Brightness.dark
      : Brightness.light;
  if (MediaQuery.disableAnimationsOf(context) ||
      target == Theme.of(context).brightness) {
    await save(choice);
    return;
  }
  final failure = await showGeneralDialog<Object>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.transparent,
    transitionDuration: Duration.zero,
    pageBuilder: (_, _, _) =>
        _ModeReveal(target: target, save: () => save(choice)),
  );
  if (failure != null) throw failure;
}

class _AppearanceSheet extends StatefulWidget {
  const _AppearanceSheet(this.current);
  final ThemeMode current;
  @override
  State<_AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends State<_AppearanceSheet> {
  late ThemeMode choice = widget.current;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filled(
              tooltip: 'Close',
              onPressed: () => Navigator.pop(context),
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xff242631),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.close),
            ),
            const SizedBox(height: 10),
            Material(
              color: c.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Appearance', style: type(21, weight: 800)),
                    const SizedBox(height: 8),
                    for (final mode in [
                      ThemeMode.light,
                      ThemeMode.dark,
                      ThemeMode.system,
                    ])
                      Semantics(
                        checked: choice == mode,
                        inMutuallyExclusiveGroup: true,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(switch (mode) {
                            ThemeMode.light => 'Light theme',
                            ThemeMode.dark => 'Dark theme',
                            ThemeMode.system => 'Use device theme',
                          }, style: type(15, weight: 650)),
                          trailing: Icon(
                            choice == mode
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            color: choice == mode ? c.primary : c.outline,
                          ),
                          onTap: () => setState(() => choice = mode),
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, choice),
                      child: const Text('Save preference'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeReveal extends StatefulWidget {
  const _ModeReveal({required this.target, required this.save});
  final Brightness target;
  final Future<void> Function() save;
  @override
  State<_ModeReveal> createState() => _ModeRevealState();
}

class _ModeRevealState extends State<_ModeReveal>
    with SingleTickerProviderStateMixin {
  late final anim = AnimationController(vsync: this);
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => run());
  }

  Future<void> run() async {
    if (!mounted) return;
    try {
      await anim
          .animateTo(.12, duration: const Duration(milliseconds: 165))
          .orCancel;
      await widget.save();
      if (!mounted) return;
      await anim
          .animateTo(.74, duration: const Duration(milliseconds: 1180))
          .orCancel;
      await anim
          .animateTo(
            1,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeInCubic,
          )
          .orCancel;
      if (mounted) Navigator.pop(context);
    } on TickerCanceled {
      return;
    } catch (error) {
      if (mounted) Navigator.pop(context, error);
    }
  }

  @override
  void dispose() {
    anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.target == Brightness.dark;
    final fg = dark
        ? (Festival.of(context)?.soft ?? Brand.soft)
        : (Festival.of(context)?.primary ?? Brand.strong);
    return PopScope(
      canPop: false,
      child: AnimatedBuilder(
        animation: anim,
        builder: (_, child) {
          final t = anim.value;
          return ClipPath(
            clipper: _RevealHole(((t - .74) / .26).clamp(0, 1)),
            child: Opacity(
              opacity: (t / .12).clamp(0, 1),
              child: ColoredBox(
                color: dark ? const Color(0xff14151c) : const Color(0xfffafbff),
                child: Center(
                  child: Opacity(
                    opacity: (1 - (t - .66) / .12).clamp(0, 1),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.rotate(
                          angle:
                              (1 -
                                  Curves.easeOut.transform(
                                    (t / .45).clamp(0, 1),
                                  )) *
                              -.55,
                          child: CircleAvatar(
                            radius: 33,
                            backgroundColor: dark
                                ? const Color(0xff262834)
                                : (Festival.of(context)?.soft ?? Brand.soft),
                            child: Icon(
                              dark
                                  ? Icons.nightlight_round
                                  : Icons.wb_sunny_rounded,
                              color: fg,
                              size: 28,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          dark
                              ? 'Switching to dark mode'
                              : 'Switching to light mode',
                          style: type(
                            14,
                            weight: 650,
                            color: fg,
                          ).copyWith(decoration: TextDecoration.none),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RevealHole extends CustomClipper<Path> {
  const _RevealHole(this.progress);
  final double progress;
  @override
  Path getClip(Size size) {
    final p = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (progress > 0) {
      p.addOval(
        Rect.fromCircle(
          center: size.center(Offset.zero),
          radius: size.longestSide * math.sqrt(2) * progress,
        ),
      );
    }
    return p;
  }

  @override
  bool shouldReclip(_RevealHole old) => old.progress != progress;
}
