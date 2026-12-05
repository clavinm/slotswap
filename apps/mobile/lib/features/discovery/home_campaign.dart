import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';

const homeSearchHero = 'slotswap-home-search';

enum CampaignMood {
  signature(
    [0xffFF7A18, 0xffFFD5AB, 0xffFFF8F1],
    [0xff50200C, 0xff2C1B14, 0xff101114],
  ),
  sports(
    [0xffCDE8BB, 0xffE8F4DB, 0xffffffff],
    [0xff203C2B, 0xff17281F, 0xff101114],
  ),
  salon(
    [0xffEED6CE, 0xffFAEBE5, 0xffffffff],
    [0xff39292C, 0xff251D21, 0xff101114],
  ),
  gaming(
    [0xffDDE0FF, 0xffF0F0FF, 0xffffffff],
    [0xff24284F, 0xff181C35, 0xff101114],
  ),
  festive(
    [0xffFFC46B, 0xffFFE5AF, 0xffFFF9EF],
    [0xff503015, 0xff2B2117, 0xff101114],
  );

  const CampaignMood(this.light, this.dark);
  final List<int> light, dark;

  List<Color> colors(BuildContext context) =>
      (Theme.of(context).brightness == Brightness.dark ? dark : light)
          .map(Color.new)
          .toList(growable: false);
}

/// A pinned entry shared by the demonstration and the live marketplace.
class CampaignSearchHeader extends StatelessWidget {
  const CampaignSearchHeader({
    super.key,
    required this.onSearch,
    required this.masthead,
  });
  final VoidCallback onSearch;
  final Widget masthead;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final colors = CampaignMood.signature.colors(context);
    final top = MediaQuery.paddingOf(context).top;
    final searchHeight = MediaQuery.textScalerOf(context).scale(14) > 23
        ? 80.0
        : 70.0;
    final mastheadHeight = MediaQuery.textScalerOf(context).scale(14) > 23
        ? 78.0
        : 60.0;
    return SliverAppBar(
      automaticallyImplyLeading: false,
      pinned: true,
      toolbarHeight: 0,
      expandedHeight: mastheadHeight + searchHeight,
      systemOverlayStyle:
          (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
      backgroundColor: colors.last,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: LayoutBuilder(
        builder: (context, size) {
          final visible =
              ((size.maxHeight - top - searchHeight) / mastheadHeight).clamp(
                0.0,
                1.0,
              );
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
            ),
            child: visible < .25
                ? null
                : Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        SlotSpace.page,
                        top + 3,
                        SlotSpace.page,
                        0,
                      ),
                      child: Opacity(opacity: visible, child: masthead),
                    ),
                  ),
          );
        },
      ),
      bottom: PreferredSize(
        preferredSize: Size.fromHeight(searchHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            SlotSpace.page,
            5,
            SlotSpace.page,
            10,
          ),
          child: HomeSearchButton(onTap: onSearch),
        ),
      ),
    );
  }
}

class HomeSearchButton extends StatefulWidget {
  const HomeSearchButton({super.key, required this.onTap});
  final VoidCallback onTap;
  @override
  State<HomeSearchButton> createState() => _HomeSearchButtonState();
}

class _HomeSearchButtonState extends State<HomeSearchButton>
    with WidgetsBindingObserver {
  static const prompts = [
    'Search courts, salons and more',
    'Search football turfs',
    'Search badminton courts',
    'Search salon deals',
    'Search gaming centres',
    'Search last-minute experiences',
    'Search offers near you',
  ];
  Timer? _timer;
  bool _enabled = false;
  bool _foreground = true;
  int _prompt = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled =
        TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  void _sync() {
    _timer?.cancel();
    if (_foreground && _enabled) {
      _timer = Timer.periodic(const Duration(milliseconds: 2800), (_) {
        if (ModalRoute.isCurrentOf(context) != false) {
          setState(() => _prompt = (_prompt + 1) % prompts.length);
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final field = Material(
      color: Theme.of(context).brightness == Brightness.dark
          ? SlotColors.input
          : colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SlotSpace.radius),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(SlotSpace.radius),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Icon(Icons.search_rounded, color: colors.primary, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: ClipRect(
                    child: AnimatedSwitcher(
                      duration: motionDuration(context, responseMotion),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0, .45),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      ),
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      child: Text(
                        prompts[_enabled ? _prompt : 0],
                        key: ValueKey(_enabled ? _prompt : 0),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type(
                          14,
                          weight: 650,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: colors.primary,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final accessible = Semantics(
      label: prompts.first,
      button: true,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: field,
    );
    return MediaQuery.disableAnimationsOf(context)
        ? accessible
        : Hero(tag: homeSearchHero, child: accessible);
  }
}

class CampaignHero extends StatelessWidget {
  const CampaignHero({
    super.key,
    this.mood = CampaignMood.signature,
    required this.headline,
    required this.photo,
    required this.label,
    required this.action,
    this.detail,
  });
  final CampaignMood mood;
  final String headline, photo, label;
  final String? detail;
  final VoidCallback action;

  static bool showsPhoto(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(16) < 25;
  static double textWidth(BuildContext context, double width) =>
      (width -
              SlotSpace.page -
              (showsPhoto(context)
                  ? width * (width >= 600 ? .51 : .46)
                  : SlotSpace.page))
          .clamp(0.0, double.infinity);
  static TextStyle headlineStyle(double width, Color? color) =>
      type(width >= 600 ? 38 : 33, weight: 850, color: color, height: 1.03);
  static final detailStyle = type(13, weight: 650);
  static final actionStyle = type(13, weight: 800);

  static double heightFor(
    BuildContext context,
    double width,
    String headline,
    String? detail,
    String action,
  ) {
    final textArea = textWidth(context, width);
    double measure(String value, TextStyle style, double maximum) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: maximum.clamp(1.0, double.infinity));
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final textHeight =
        measure(headline, headlineStyle(width, null), textArea) +
        (detail == null ? 0 : 8 + measure(detail, detailStyle, textArea));
    return 49 +
        textHeight +
        math.max(48.0, 16 + measure(action, actionStyle, textArea - 26)) +
        6;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = mood.colors(context);
    final text = theme.colorScheme.onSurface;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [palette.last, theme.scaffoldBackgroundColor],
        ),
      ),
      child: LayoutBuilder(
        builder: (context, size) {
          final wide = size.maxWidth >= 600;
          final showImage = showsPhoto(context);
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              if (showImage)
                Positioned(
                  top: 8,
                  bottom: 14,
                  right: wide ? 24 : 0,
                  width: size.maxWidth * (wide ? .48 : .45),
                  child: ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(72),
                      bottomLeft: Radius.circular(10),
                      topRight: Radius.circular(10),
                    ),
                    child: Photo(photo, alignment: Alignment.centerRight),
                  ),
                ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  SlotSpace.page,
                  18,
                  showImage
                      ? size.maxWidth * (wide ? .51 : .46)
                      : SlotSpace.page,
                  19,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(headline, style: headlineStyle(size.maxWidth, text)),
                    if (detail case final detail?) ...[
                      const SizedBox(height: 8),
                      Text(
                        detail,
                        style: detailStyle.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: action,
                      style: FilledButton.styleFrom(
                        backgroundColor: theme.brightness == Brightness.dark
                            ? SlotColors.darkOrange
                            : SlotColors.strong,
                        foregroundColor: ink,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 8,
                        ),
                        minimumSize: const Size(0, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        label,
                        style: actionStyle,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
