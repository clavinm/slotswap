import 'dart:math' as math;

import 'package:flutter/services.dart';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'motion.dart';
import 'palette.dart';
export 'palette.dart';

const orange = SlotColors.orange;
const court = Color(0xff122d25);
const cream = Color(0xfffff8ef);
const ink = SlotColors.ink;
const paper = SlotColors.canvas;

ThemeData slotTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final background = dark ? SlotColors.night : paper;
  final color = ColorScheme.fromSeed(
    seedColor: orange,
    brightness: brightness,
    primary: dark ? SlotColors.darkOrange : const Color(0xff9b3905),
    onPrimary: dark ? ink : Colors.white,
    surface: dark ? SlotColors.charcoal : Colors.white,
    onSurface: dark ? SlotColors.snow : ink,
    onSurfaceVariant: dark ? SlotColors.nightSubtle : SlotColors.subtle,
    secondary: dark ? const Color(0xff49cb88) : const Color(0xff176934),
    primaryContainer: dark ? SlotColors.nightSoft : SlotColors.soft,
    onPrimaryContainer: dark
        ? const Color(0xffffcaac)
        : const Color(0xff6d2d0c),
    secondaryContainer: dark
        ? const Color(0xff173326)
        : const Color(0xffeaf7ee),
    onSecondaryContainer: dark
        ? const Color(0xffc5f2d8)
        : const Color(0xff185c2f),
    surfaceContainerLow: dark ? SlotColors.charcoal : const Color(0xfff8f8fa),
    surfaceContainer: dark ? SlotColors.raised : const Color(0xfff8f8fa),
    surfaceContainerHighest: dark ? SlotColors.input : const Color(0xffeff0f3),
    outlineVariant: dark ? SlotColors.nightLine : SlotColors.line,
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
    dividerColor: dark ? SlotColors.nightDivider : SlotColors.divider,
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

final _rupees = NumberFormat.decimalPattern('en_IN');

String money(int rupees) =>
    "${rupees < 0 ? '-' : ''}₹${_rupees.format(rupees.abs())}";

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

class TicketMark extends StatelessWidget {
  const TicketMark({
    super.key,
    this.size = 36,
    this.progress = 1,
    this.monochrome = false,
  });
  final double size, progress;
  final bool monochrome;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _TicketPainter(progress, monochrome)),
  );
}

/// A successful payment changes the orange ticket into the receipt seal.
class TicketSeal extends StatelessWidget {
  const TicketSeal({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: motionDuration(context, const Duration(milliseconds: 620)),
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
                child: const TicketMark(size: 56),
              ),
            ),
          Opacity(
            opacity: progress,
            child: Transform.scale(
              scale: .72 + .28 * progress,
              child: const CircleAvatar(
                radius: 26,
                backgroundColor: Color(0xff16865c),
                child: Icon(Icons.check_rounded, color: Colors.white, size: 32),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TicketPainter extends CustomPainter {
  const _TicketPainter(this.progress, this.monochrome);
  final bool monochrome;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 40);
    canvas.rotate(-.09);
    canvas.translate(-1, 2);
    final spread =
        (1 - Curves.easeOut.transform((progress / .62).clamp(0, 1))) * 6;
    final ticket = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(3, 6, 34, 27),
          const Radius.circular(6),
        ),
      );
    final cuts = Path()
      ..addOval(Rect.fromCircle(center: const Offset(3, 19.5), radius: 3))
      ..addOval(Rect.fromCircle(center: const Offset(37, 19.5), radius: 3));
    final shape = Path.combine(PathOperation.difference, ticket, cuts);
    for (final left in [true, false]) {
      canvas.save();
      canvas.translate(left ? -spread : spread, 0);
      canvas.clipRect(
        left
            ? const Rect.fromLTWH(0, 0, 20, 40)
            : const Rect.fromLTWH(20, 0, 20, 40),
        doAntiAlias: false,
      );
      canvas.drawPath(shape, Paint()..color = monochrome ? ink : orange);
      canvas.restore();
    }
    final bolt = Path()
      ..moveTo(23, 9)
      ..lineTo(13, 21)
      ..lineTo(19, 21)
      ..lineTo(17, 30)
      ..lineTo(28, 17)
      ..lineTo(21, 17)
      ..close();
    canvas.drawPath(
      bolt,
      Paint()
        ..color = (monochrome ? cream : ink).withValues(
          alpha: ((progress - .35) / .45).clamp(0, 1),
        ),
    );
  }

  @override
  bool shouldRepaint(_TicketPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.monochrome != monochrome;
}

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.light = false, this.compact = false});

  final bool light;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      TicketMark(size: compact ? 29 : 34),
      const SizedBox(width: 7),
      Flexible(
        child: Text.rich(
          const TextSpan(
            children: [
              TextSpan(text: 'slotswap'),
              TextSpan(
                text: '.',
                style: TextStyle(color: orange),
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
          backgroundColor: widget.dark ? court : orange,
          foregroundColor: widget.dark ? cream : ink,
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

class PreviewTag extends StatelessWidget {
  const PreviewTag({super.key, this.light = false});
  final bool light;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: light ? cream.withValues(alpha: .13) : c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: light ? cream.withValues(alpha: .28) : c.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          'Design preview',
          style: type(
            10,
            weight: 800,
            color: light ? cream : c.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class BookingDock extends StatelessWidget {
  const BookingDock({
    super.key,
    required this.caption,
    required this.amount,
    required this.action,
  });
  final String caption, amount;
  final Widget action;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(20, 10, 20, 10),
        child: LayoutBuilder(
          builder: (context, limits) {
            final totals = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(caption, style: type(12, color: c.onSurfaceVariant)),
                Text(amount, style: type(24, weight: 800)),
              ],
            );
            return limits.maxWidth < 290 ||
                    MediaQuery.textScalerOf(context).scale(14) > 20
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [totals, const SizedBox(height: 8), action],
                  )
                : Row(
                    children: [
                      Expanded(child: totals),
                      const SizedBox(width: 12),
                      Flexible(child: action),
                    ],
                  );
          },
        ),
      ),
    );
  }
}
