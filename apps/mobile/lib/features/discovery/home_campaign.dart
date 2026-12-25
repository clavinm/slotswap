import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../../shared/festival_weather.dart';
import 'festival_scene.dart';

const homeSearchHero = 'slotswap-home-search';

enum CampaignMood {
  signature(Brand.primary, null, [], []),
  sports(
    Color(0xff235b43),
    'badminton',
    [0xffcde8bb, 0xffe8f4db, 0xffffffff],
    [0xff203c2b, 0xff17281f, 0xff101114],
  ),
  salon(
    Color(0xff83415d),
    'salon-cut',
    [0xffeed6ce, 0xfffaebe5, 0xffffffff],
    [0xff39292c, 0xff251d21, 0xff101114],
  ),
  gaming(
    Color(0xff5c458d),
    'gaming-desk',
    [0xffdde0ff, 0xfff0f0ff, 0xffffffff],
    [0xff24284f, 0xff181c35, 0xff101114],
  ),
  studio(
    Color(0xff394986),
    'photo-studio',
    [0xffd8e1fb, 0xffedf0fc, 0xffffffff],
    [0xff292e4b, 0xff202336, 0xff101114],
  ),
  coworking(
    Color(0xff185766),
    'coworking',
    [0xffc4e5e8, 0xffe2f4f3, 0xffffffff],
    [0xff1f393e, 0xff17292d, 0xff101114],
  ),
  fitness(
    Color(0xff92421e),
    'fitness-weights',
    [0xffffd9bd, 0xffffeee0, 0xffffffff],
    [0xff442d21, 0xff2a211c, 0xff101114],
  ),
  dining(
    Color(0xff873b32),
    'restaurant-dining',
    [0xfff5d3cb, 0xfffbeae5, 0xffffffff],
    [0xff452827, 0xff2b1d20, 0xff101114],
  ),
  hotel(
    Color(0xff775323),
    'hotel-room',
    [0xffeee0bd, 0xfff8f0dd, 0xffffffff],
    [0xff3d3322, 0xff29251e, 0xff101114],
  );

  const CampaignMood(this.accent, this.photo, this.light, this.dark);
  final Color accent;
  final String? photo;
  final List<int> light, dark;

  List<Color> colors(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (this == CampaignMood.signature) {
      return isDark
          ? const [Brand.darkSurface, Brand.darkTint, SlotColors.night]
          : const [Brand.soft, Brand.pale, SlotColors.canvas];
    }
    return (isDark ? dark : light).map(Color.new).toList(growable: false);
  }
}

/// A pinned marketplace entry.
class CampaignSearchHeader extends StatelessWidget {
  const CampaignSearchHeader({
    super.key,
    required this.onSearch,
    required this.onVoice,
    required this.masthead,
    required this.pages,
    required this.promos,
    required this.index,
    this.festival,
  });
  final VoidCallback onSearch, onVoice;
  final Widget masthead;
  final PageController pages;
  final List<HomePromotion> promos;
  final int index;
  final Festival? festival;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final theme = Theme.of(context);
    final event = festival;
    List<Color> palette(int i) {
      final sky = festival?.sky;
      return sky != null ? [sky, sky] : promos[i].mood.colors(context);
    }

    final header = event == null
        ? masthead
        : Theme(
            data: theme.copyWith(
              colorScheme: theme.colorScheme.copyWith(
                onSurface: Colors.white,
                onSurfaceVariant: Colors.white70,
                primary: event.gold,
              ),
              iconTheme: theme.iconTheme.copyWith(color: Colors.white),
            ),
            child: DefaultTextStyle.merge(
              style: const TextStyle(color: Colors.white),
              child: masthead,
            ),
          );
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
          (dark || event != null
                  ? SystemUiOverlayStyle.light
                  : SystemUiOverlayStyle.dark)
              .copyWith(statusBarColor: Colors.transparent),
      backgroundColor: palette(index).last,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: LayoutBuilder(
        builder: (context, size) {
          final visible =
              ((size.maxHeight - top - searchHeight) / mastheadHeight).clamp(
                0.0,
                1.0,
              );
          // Translate the sky with the carousel, keeping search and location fixed.
          return ListenableBuilder(
            listenable: pages,
            builder: (context, child) {
              final position =
                  (pages.hasClients && pages.position.hasContentDimensions
                          ? pages.page ?? index.toDouble()
                          : index.toDouble())
                      .clamp(0.0, promos.length - 1.0);
              return Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.hardEdge,
                children: [
                  for (int i = position.floor(); i <= position.ceil(); i++)
                    PositionedDirectional(
                      start: (i - position) * size.maxWidth,
                      width: size.maxWidth + 0.5,
                      top: 0,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: palette(i),
                          ),
                        ),
                      ),
                    ),
                  if (event != null)
                    Positioned.fill(
                      top: top,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: .56,
                          child: CustomPaint(
                            painter: FestivalWeather(event, 0),
                          ),
                        ),
                      ),
                    ),
                  ?child,
                ],
              );
            },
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
                      child: Opacity(opacity: visible, child: header),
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
          child: HomeSearchButton(onTap: onSearch, onVoice: onVoice),
        ),
      ),
    );
  }
}

class HomeSearchButton extends StatefulWidget {
  const HomeSearchButton({
    super.key,
    required this.onTap,
    required this.onVoice,
  });
  final VoidCallback onTap, onVoice;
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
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
                IconButton(
                  tooltip: 'Voice search',
                  icon: Icon(Icons.mic_rounded, color: colors.primary),
                  onPressed: widget.onVoice,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return MediaQuery.disableAnimationsOf(context)
        ? field
        : Hero(tag: homeSearchHero, child: field);
  }
}

typedef HomePromotion = ({
  CampaignMood mood,
  String headline,
  String? detail,
  String label,
  VoidCallback action,
});

class CampaignShowcase extends StatefulWidget {
  const CampaignShowcase({
    super.key,
    required this.masthead,
    required this.onSearch,
    required this.onVoice,
    required this.promos,
    this.festival,
    required this.content,
  });
  final Widget masthead;
  final VoidCallback onSearch, onVoice;
  final List<HomePromotion> promos;
  final Festival? festival;
  final List<Widget> content;
  @override
  State<CampaignShowcase> createState() => _CampaignShowcaseState();
}

class _CampaignShowcaseState extends State<CampaignShowcase>
    with WidgetsBindingObserver {
  final pages = PageController(keepPage: false);
  Timer? advance;
  int page = 0;
  bool foreground = true;
  bool touching = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    schedule();
  }

  @override
  void didUpdateWidget(CampaignShowcase old) {
    super.didUpdateWidget(old);
    if (old.festival?.id != widget.festival?.id) {
      page = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && pages.hasClients) pages.jumpToPage(0);
      });
      schedule();
    } else if (old.promos.length != widget.promos.length) {
      page = page.clamp(0, widget.promos.length - 1);
      schedule();
    }
  }

  void schedule() {
    advance?.cancel();
    if (!foreground ||
        touching ||
        !TickerMode.valuesOf(context).enabled ||
        MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context) ||
        widget.promos.length < 2) {
      return;
    }
    advance = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      final feedPosition = Scrollable.maybeOf(context)?.position;
      if (ModalRoute.isCurrentOf(context) != false &&
          pages.hasClients &&
          !pages.position.isScrollingNotifier.value &&
          feedPosition?.isScrollingNotifier.value != true &&
          (feedPosition?.pixels ?? 0) < 160) {
        if (page == widget.promos.length - 1) {
          pages.jumpToPage(0);
        } else {
          pages.animateToPage(
            page + 1,
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
          );
        }
      }
      schedule();
    });
  }

  @override
  void dispose() {
    advance?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final width = MediaQuery.sizeOf(context).width;
    double measure(String text, TextStyle style, double available) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: scaler,
      )..layout(maxWidth: math.max(1, available));
      final height = painter.height;
      painter.dispose();
      return height;
    }

    double stageHeight = 218;
    for (final promo in widget.promos.skip(widget.festival == null ? 0 : 1)) {
      final card =
          promo.mood == CampaignMood.signature || scaler.scale(16) > 22;
      final textWidth = card ? width * .72 - 32 : (width - 64) / 2;
      final headline = measure(
        promo.headline,
        type(card ? 29 : 30, weight: 850, height: card ? 1 : 1.02),
        textWidth,
      );
      final detail = promo.detail == null
          ? 0.0
          : 5 + measure(promo.detail!, type(card ? 12 : 13), textWidth);
      stageHeight = math.max(stageHeight, headline + detail + 110);
    }
    return SliverMainAxisGroup(
      slivers: [
        CampaignSearchHeader(
          pages: pages,
          index: page,
          promos: widget.promos,
          festival: widget.festival,
          masthead: widget.masthead,
          onSearch: widget.onSearch,
          onVoice: widget.onVoice,
        ),
        SliverToBoxAdapter(
          child: Listener(
            onPointerDown: (_) {
              touching = true;
              advance?.cancel();
            },
            onPointerUp: (_) {
              touching = false;
              schedule();
            },
            onPointerCancel: (_) {
              touching = false;
              schedule();
            },
            child: SizedBox(
              height: stageHeight,
              child: PageView.builder(
                controller: pages,
                itemCount: widget.promos.length,
                onPageChanged: (i) {
                  setState(() => page = i);
                  schedule();
                },
                itemBuilder: (_, i) {
                  final promo = widget.promos[i];
                  final event = widget.festival;
                  if (event != null) {
                    return FestivalScene(
                      key: ValueKey((event.id, promo.mood, i)),
                      festival: event,
                      index: i,
                      promotion: i == 0
                          ? null
                          : (
                              headline: promo.headline,
                              detail: promo.detail,
                              photo: promo.mood.photo,
                              label: promo.label,
                            ),
                      active: page == i,
                      count: widget.promos.length,
                      onPressed: promo.action,
                    );
                  }
                  return _CampaignScene(
                    key: ValueKey(widget.promos[i].mood),
                    promo: widget.promos[i],
                    active: i == page,
                    index: i,
                    count: widget.promos.length,
                  );
                },
              ),
            ),
          ),
        ),
        ...widget.content,
      ],
    );
  }
}

class _CampaignScene extends StatelessWidget {
  const _CampaignScene({
    super.key,
    required this.promo,
    required this.active,
    required this.index,
    required this.count,
  });
  final HomePromotion promo;
  final bool active;
  final int index, count;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tint = promo.mood.colors(context).first;
    final accent = promo.mood.accent;
    final photo = promo.mood.photo;
    final showPhoto =
        photo != null && MediaQuery.textScalerOf(context).scale(16) <= 22;
    final actionColor = promo.mood == CampaignMood.signature
        ? (dark ? Brand.soft : Brand.deep)
        : (dark ? Color.lerp(accent, Colors.white, .72)! : accent);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [promo.mood.colors(context).last, tint],
        ),
      ),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(active),
        tween: Tween(begin: reduced || !active ? 1 : 0, end: 1),
        duration: motionDuration(context, const Duration(milliseconds: 1050)),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CampaignBackdrop(
                    accent,
                    t,
                    dark,
                    promo.mood == CampaignMood.signature,
                  ),
                ),
              ),
            ),
            if (showPhoto)
              Positioned.fill(
                bottom: 60,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Row(
                    children: [
                      Expanded(
                        child: Transform.translate(
                          offset: Offset(-20 * (1 - t), 0),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                promo.headline,
                                style: type(
                                  30,
                                  weight: 850,
                                  height: 1.02,
                                  color: dark ? Colors.white : accent,
                                ),
                              ),
                              if (promo.detail case final d?)
                                Text(
                                  d,
                                  style: type(
                                    13,
                                    weight: 700,
                                    color: dark ? Colors.white70 : accent,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Transform(
                          alignment: Alignment.center,
                          transform: Matrix4.identity()
                            ..setEntry(3, 2, .002)
                            ..rotateY((1 - t) * .36)
                            ..rotateZ(.09 - .04 * t)
                            ..scaleByDouble(.92 + t * .08, .92 + t * .08, 1, 1),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 172,
                                maxHeight: 142,
                              ),
                              child: AspectRatio(
                                aspectRatio: 1.18,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: dark ? tint : Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    boxShadow: [
                                      BoxShadow(
                                        color: accent.withValues(
                                          alpha: dark ? .34 : .25,
                                        ),
                                        offset: const Offset(0, 6),
                                        blurRadius: 16,
                                      ),
                                    ],
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(3),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(17),
                                      child: Photo(photo),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Positioned.fill(
                bottom: 63,
                top: 12,
                child: Center(
                  child: FractionallySizedBox(
                    widthFactor: .72,
                    child: Transform(
                      alignment: Alignment.bottomCenter,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, .0018)
                        ..translateByDouble(0, (1 - t) * 24, 0, 1)
                        ..rotateX((1 - t) * -.55)
                        ..rotateZ(-.065 + (1 - t) * .11),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              Colors.white,
                              Color.lerp(Colors.white, accent, .14)!,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: .4),
                              offset: const Offset(0, 4),
                            ),
                            BoxShadow(
                              color: Colors.black.withValues(alpha: .17),
                              offset: const Offset(0, 9),
                              blurRadius: 15,
                            ),
                          ],
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                promo.headline,
                                textAlign: TextAlign.center,
                                style: type(
                                  29,
                                  weight: 850,
                                  color: accent,
                                  height: 1.0,
                                ),
                              ),
                              if (promo.detail case final detail?)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    detail,
                                    textAlign: TextAlign.center,
                                    style: type(12, weight: 700, color: ink),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            Positioned(
              bottom: 18,
              left: 20,
              right: 20,
              child: Align(
                alignment: showPhoto ? Alignment.centerLeft : Alignment.center,
                child: FilledButton(
                  onPressed: promo.action,
                  style: FilledButton.styleFrom(
                    backgroundColor: actionColor,
                    foregroundColor: dark ? ink : Colors.white,
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                  ),
                  child: Text(
                    promo.label,
                    style: type(13, weight: 800),
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ),
            if (count > 1)
              Positioned(
                bottom: 7,
                child: Semantics(
                  label: 'Promotion ${index + 1} of $count',
                  child: Row(
                    children: [
                      for (int i = 0; i < count; i++)
                        Container(
                          width: i == index ? 14 : 4,
                          height: 3,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: (dark ? Colors.white : accent).withValues(
                              alpha: i == index ? .85 : .3,
                            ),
                            borderRadius: BorderRadius.circular(3),
                          ),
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

class _CampaignBackdrop extends CustomPainter {
  const _CampaignBackdrop(this.accent, this.t, this.dark, this.mailer);
  final Color accent;
  final double t;
  final bool dark, mailer;
  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final center = Offset(w * .5, h * .64);
    final light = Color.lerp(accent, Colors.white, .5)!;
    final pen = Paint()..strokeCap = StrokeCap.round;
    // Printed rays, metal tokens and the folded mailer sit on separate planes.
    for (int i = 0; i < 24; i++) {
      final angle = i * math.pi / 12;
      Offset ray(double a, double d) =>
          center + Offset(math.cos(a), math.sin(a)) * d;
      c.drawPath(
        Path()
          ..moveTo(center.dx, center.dy)
          ..lineTo(ray(angle, w).dx, ray(angle, w).dy)
          ..lineTo(ray(angle + .065, w).dx, ray(angle + .065, w).dy)
          ..close(),
        pen..color = accent.withValues(alpha: dark ? .12 : .045),
      );
    }
    for (final (x, y, r, sign) in [
      if (mailer) (.09, .46, 13.0, -1.0),
      (.9, .29, 17.0, 1.0),
      (.84, .77, 8.0, -1.0),
    ]) {
      c.save();
      c.translate(w * x + (1 - t) * sign * 15, h * y + (1 - t) * 10);
      c.rotate(sign * (.36 + (1 - t) * .55));
      c.scale(.78, 1);
      final bounds = Rect.fromCircle(center: Offset.zero, radius: r);
      c.drawOval(bounds.shift(const Offset(2, 2)), pen..color = accent);
      pen.shader = LinearGradient(
        colors: [Colors.white, light, accent],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(bounds);
      c.drawOval(bounds, pen);
      pen.shader = null;
      c.drawOval(
        bounds.deflate(2),
        pen
          ..color = light
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
      pen.style = PaintingStyle.fill;
      c.drawPath(
        Path()
          ..moveTo(0, -r * .53)
          ..lineTo(r * .18, -r * .12)
          ..lineTo(r * .45, 0)
          ..lineTo(0, r * .5)
          ..lineTo(-r * .38, 0)
          ..close(),
        pen..color = accent,
      );
      c.restore();
    }
    if (!mailer) return;
    final rw = math.min(w * .64, 350.0), rh = h * .38;
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(.045);
    final rect = Rect.fromCenter(center: Offset.zero, width: rw, height: rh);
    final shape = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(9)));
    c.drawShadow(shape, Colors.black, .8, true);
    pen.shader = LinearGradient(
      colors: [light, accent],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(rect);
    c.drawPath(shape, pen);
    pen.shader = null;
    c.drawPath(
      Path()
        ..moveTo(rect.left, rect.top + 5)
        ..lineTo(0, rh * .17)
        ..lineTo(rect.right, rect.top + 5),
      pen
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: .55),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_CampaignBackdrop old) =>
      old.accent != accent ||
      old.t != t ||
      old.dark != dark ||
      old.mailer != mailer;
}
