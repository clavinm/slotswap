import 'package:material_ui/material_ui.dart';

import 'design.dart';
import 'motion.dart';

enum ActivityArt {
  tickets('tickets', Color(0xffedf1ff), Color(0xff28314a)),
  saved('saved', Color(0xffe8f5ef), Color(0xff233732)),
  nearby('nearby', Color(0xfff1edfa), Color(0xff332d40)),
  alerts('alerts', Color(0xfff1edfa), Color(0xff332d40));

  const ActivityArt(this.asset, this.light, this.dark);
  final String asset;
  final Color light, dark;

  Widget image(double size) => Image.asset(
    'assets/account/$asset.png',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

class ActivityShortcut extends StatefulWidget {
  const ActivityShortcut(this.art, this.label, this.open, {super.key});
  final ActivityArt art;
  final String label;
  final VoidCallback open;
  @override
  State<ActivityShortcut> createState() => _ActivityShortcutState();
}

class _ActivityShortcutState extends State<ActivityShortcut> {
  bool pressed = false;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final duration = motionDuration(context, const Duration(milliseconds: 180));
    return AnimatedScale(
      scale: pressed ? .965 : 1,
      duration: duration,
      curve: Curves.easeOutCubic,
      child: Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (down) => setState(() => pressed = down),
          onTap: () {
            selectionFeedback(context);
            widget.open();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: pressed ? -.025 : 0,
                  duration: duration,
                  child: widget.art.image(32),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(widget.label, style: type(13, weight: 750)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SavedHeart extends StatelessWidget {
  const SavedHeart(this.saved, {super.key, this.color, this.size = 21});
  final bool saved;
  final Color? color;
  final double size;
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: motionDuration(context, const Duration(milliseconds: 260)),
    reverseDuration: motionDuration(context, const Duration(milliseconds: 105)),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: animation
            .drive(CurveTween(curve: Curves.easeOutBack))
            .drive(Tween<double>(begin: .68, end: 1)),
        child: child,
      ),
    ),
    child: Icon(
      saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      key: ValueKey(saved),
      size: size,
      color: color,
    ),
  );
}
