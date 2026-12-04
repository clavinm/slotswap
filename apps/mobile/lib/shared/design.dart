import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import 'motion.dart';

const orange = Color(0xfffc601d);
const court = Color(0xff122d25);
const cream = Color(0xfffff8ef);
const ink = Color(0xff19231d);
const paper = Color(0xfff7f7f3);

ThemeData slotTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final color = ColorScheme.fromSeed(
    seedColor: orange,
    brightness: brightness,
    primary: dark ? const Color(0xffff9568) : const Color(0xffaa3511),
    onPrimary: dark ? ink : Colors.white,
    surface: dark ? const Color(0xff222823) : Colors.white,
    onSurface: dark ? cream : ink,
    onSurfaceVariant: dark ? const Color(0xffc1c9c0) : const Color(0xff525f56),
    outlineVariant: dark ? const Color(0xff475149) : const Color(0xffdbe0d9),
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
    scaffoldBackgroundColor: dark ? const Color(0xff171c18) : paper,
    dividerColor: color.outlineVariant,
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? const Color(0xff171c18) : paper,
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

class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.light = false, this.compact = false});

  final bool light;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: compact ? 28 : 31,
        height: compact ? 28 : 31,
        decoration: BoxDecoration(
          color: orange,
          borderRadius: BorderRadius.circular(9),
        ),
        child: const Icon(Icons.bolt_rounded, color: ink, size: 22),
      ),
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

class PrimaryAction extends StatelessWidget {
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
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: dark ? court : orange,
      foregroundColor: dark ? cream : ink,
      minimumSize: const Size(0, 52),
      tapTargetSize: MaterialTapTargetSize.padded,
      textStyle: type(14, weight: 800),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    ),
    onPressed: onPressed,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Text(label, textAlign: TextAlign.center)),
        const SizedBox(width: 9),
        Icon(icon, size: 18),
      ],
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
