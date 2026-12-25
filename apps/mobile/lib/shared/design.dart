import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';

import 'bolt_mark.dart';
import 'motion.dart';
import 'festival_style.dart';
export 'festival_style.dart';
import 'palette.dart';
export 'palette.dart';

const court = Color(0xff122d25);
const cream = Color(0xfffafbfe);
const ink = SlotColors.ink;
const paper = SlotColors.canvas;

ThemeData slotTheme(Brightness brightness, {Festival? festival}) {
  final dark = brightness == Brightness.dark;
  final base = dark ? SlotColors.night : paper;
  final background = festival?.tint(base, dark ? .115 : .066) ?? base;
  Color surface(Color normal) =>
      festival?.tint(normal, dark ? .105 : .028) ?? normal;
  final color = ColorScheme.fromSeed(
    seedColor: festival?.glow ?? Brand.seed,
    brightness: brightness,
    primary: dark
        ? festival?.light ?? Brand.light
        : festival?.primary ?? Brand.primary,
    onPrimary: dark ? ink : Colors.white,
    surface: surface(dark ? SlotColors.charcoal : Colors.white),
    onSurface: dark ? SlotColors.snow : ink,
    onSurfaceVariant: dark ? SlotColors.nightSubtle : SlotColors.subtle,
    primaryContainer: dark
        ? festival?.sky ?? Brand.darkSurface
        : festival?.soft ?? Brand.soft,
    onPrimaryContainer: dark
        ? festival?.gold ?? Brand.soft
        : festival?.sky ?? Brand.strong,
    surfaceContainerLow: surface(
      dark ? SlotColors.charcoal : const Color(0xfff8f8fa),
    ),
    surfaceContainer: surface(
      dark ? SlotColors.raised : const Color(0xfff8f8fa),
    ),
    surfaceContainerHighest: surface(
      dark ? SlotColors.input : const Color(0xffeff0f3),
    ),
    outlineVariant: surface(dark ? SlotColors.nightLine : SlotColors.line),
    error: dark ? SlotColors.nightDanger : SlotColors.danger,
    errorContainer: dark
        ? SlotColors.nightDangerSurface
        : SlotColors.dangerSurface,
  );
  return ThemeData(
    colorScheme: color,
    useMaterial3: true,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        for (final entry in const PageTransitionsTheme().builders.entries)
          entry.key: AccessiblePageTransition(entry.value),
      },
    ),
    fontFamily: 'Manrope',
    scaffoldBackgroundColor: background,
    dividerColor: surface(dark ? SlotColors.nightDivider : SlotColors.divider),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: color.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: color.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: color.primary, width: 2),
      ),
    ),
    chipTheme: ChipThemeData(
      selectedColor: color.primaryContainer,
      secondarySelectedColor: color.primaryContainer,
      checkmarkColor: color.primary,
    ),

    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: color.surface,
      modalBackgroundColor: color.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: background,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: color.surface,
        systemNavigationBarIconBrightness: dark
            ? Brightness.light
            : Brightness.dark,
      ),
      foregroundColor: color.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
  );
}

TextStyle type(
  double size, {
  int weight = 700,
  Color? color,
  double? tracking,
  double height = 1.2,
}) => TextStyle(
  fontFamily: 'Manrope',
  fontSize: size,
  height: height,
  color: color,
  fontWeight: FontWeight.values[(weight ~/ 100 - 1).clamp(0, 8)],
  fontVariations: [FontVariation('wght', weight.toDouble())],
  letterSpacing: tracking ?? (size >= 24 ? -size * .038 : 0),
);

int photoDecodeWidth(
  BoxConstraints size,
  double density, {
  bool bundled = false,
}) {
  final width = size.hasBoundedWidth ? size.maxWidth : 0;
  final height = size.hasBoundedHeight ? size.maxHeight : 0;
  final pixels = math.max(width, height * 4 / 3) * density;
  // Nearby layout sizes share a cache key across cards, sheets and thumbnails.
  final widths = bundled
      ? (width >= 600 ? const [320, 640, 848, 1250] : const [320, 640, 848])
      : const [256, 512, 768, 1024, 1536];
  return widths.firstWhere(
    (width) => width >= pixels,
    orElse: () => widths.last,
  );
}

class Photo extends StatelessWidget {
  const Photo(
    this.name, {
    super.key,
    this.alignment = Alignment.center,
    this.fit = BoxFit.cover,
  });
  final String name;
  final Alignment alignment;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, size) => Image(
      image: ResizeImage(
        AssetImage('assets/images/$name.webp'),
        width: photoDecodeWidth(
          size,
          MediaQuery.devicePixelRatioOf(context),
          bundled: true,
        ),
        policy: ResizeImagePolicy.fit,
      ),
      fit: fit,
      alignment: alignment,
      width: double.infinity,
      height: double.infinity,
      excludeFromSemantics: true,
      errorBuilder: (context, error, stackTrace) => const ColoredBox(
        color: court,
        child: Icon(Icons.sports_tennis_rounded, color: cream),
      ),
    ),
  );
}

class TicketSeal extends StatelessWidget {
  const TicketSeal({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motionDuration(context, const Duration(milliseconds: 600)),
    tween: Tween(begin: 0, end: 1),
    curve: motionCurve,
    builder: (context, progress, _) => SizedBox.square(
      dimension: 60,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (progress < 1)
            Opacity(
              opacity: 1 - progress,
              child: Transform.scale(
                scale: 1 - progress * .25,
                child: const BoltMark(size: 56),
              ),
            ),
          Opacity(
            opacity: progress,
            child: Transform.scale(
              scale: .72 + .28 * progress,
              child: CircleAvatar(
                radius: 28,
                backgroundColor: SlotColors.successSurface(context),
                child: SizedBox.square(
                  dimension: 30,
                  child: CustomPaint(
                    painter: _ReceiptCheck(
                      progress,
                      SlotColors.success(context),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _ReceiptCheck extends CustomPainter {
  const _ReceiptCheck(this.progress, this.color);
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * .19, size.height * .51)
      ..lineTo(size.width * .42, size.height * .73)
      ..lineTo(size.width * .82, size.height * .29);
    final metric = path.computeMetrics().single;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ReceiptCheck old) =>
      old.progress != progress || old.color != color;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.light = false, this.compact = false});

  final bool light;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: motionDuration(context, const Duration(milliseconds: 620)),
        builder: (_, progress, _) =>
            BoltMark(size: compact ? 29 : 34, sheen: progress),
      ),
      const SizedBox(width: 7),
      Flexible(
        child: Text.rich(
          const TextSpan(
            children: [
              TextSpan(text: 'slotswap'),
              TextSpan(
                text: '.',
                style: TextStyle(color: Brand.primary),
              ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: type(
            compact ? 21 : 24,
            weight: 800,
            color: light ? cream : null,
          ),
        ),
      ),
    ],
  );
}

class PrimaryAction extends StatefulWidget {
  const PrimaryAction(
    this.label, {
    super.key,
    this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    this.dark = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData icon;
  final bool dark;

  @override
  State<PrimaryAction> createState() => _PrimaryActionState();
}

class _PrimaryActionState extends State<PrimaryAction> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) {
      if (widget.onPressed != null) setState(() => pressed = true);
    },
    onPointerUp: (_) => setState(() => pressed = false),
    onPointerCancel: (_) => setState(() => pressed = false),
    child: AnimatedScale(
      scale: pressed ? .98 : 1,
      duration: motionDuration(context, const Duration(milliseconds: 110)),
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: widget.dark
              ? court
              : Theme.of(context).colorScheme.primary,
          foregroundColor: widget.dark
              ? cream
              : Theme.of(context).colorScheme.onPrimary,
          minimumSize: const Size(0, SlotSpace.action),
          tapTargetSize: MaterialTapTargetSize.padded,
          textStyle: type(14, weight: 800),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
        ),
        onPressed: widget.onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(widget.label, textAlign: TextAlign.center)),
            const SizedBox(width: 9),
            Icon(widget.icon, size: 18),
          ],
        ),
      ),
    ),
  );
}
