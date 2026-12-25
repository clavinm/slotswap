import '../../shared/activity_art.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';
import 'marketplace.dart';
import '../customer/favourite_button.dart';

List<String> marketCategoryPhotos(
  String category, [
  String? identity,
  String? service,
]) {
  const activities = {
    'badminton',
    'football',
    'cricket',
    'tennis',
    'swimming',
    'yoga',
  };
  for (final word in (service ?? '').toLowerCase().split(RegExp(r'\W+'))) {
    if (activities.contains(word)) return [word];
  }
  final photos = switch (category) {
    'Sports courts' => ['football', 'tennis', 'clay-court'],
    'Studios' => ['photo-studio'],
    'Coworking' => ['coworking'],
    'Fitness' => ['fitness-weights', 'yoga'],
    'Restaurants' => ['restaurant-dining'],
    'Hotels' => ['hotel-room'],
    'Salons' => ['salon-cut', 'salon-wash'],
    'Gaming centres' => ['gaming-desk', 'gaming-keys'],
    _ => const <String>[],
  };
  if (identity == null || photos.isEmpty) return photos;
  final start =
      identity.codeUnits.fold(0, (sum, unit) => sum + unit) % photos.length;
  return [...photos.skip(start), ...photos.take(start)];
}

class MarketImage extends StatelessWidget {
  const MarketImage(
    this.category, {
    super.key,
    this.uri,
    this.identity,
    this.service,
  });
  final String category;
  final Uri? uri;
  final String? identity, service;

  @override
  Widget build(BuildContext context) {
    final asset = marketCategoryPhotos(category, identity, service).firstOrNull;
    final fallback = asset == null
        ? ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.photo_outlined)),
          )
        : Photo(asset);
    final source = uri;
    if (source == null) return fallback;
    return LayoutBuilder(
      builder: (context, size) => Image(
        image: ResizeImage(
          NetworkImage(source.toString()),
          width: photoDecodeWidth(size, MediaQuery.devicePixelRatioOf(context)),
          policy: ResizeImagePolicy.fit,
        ),
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        excludeFromSemantics: true,
        frameBuilder: (_, child, frame, synchronous) =>
            frame != null || synchronous ? child : fallback,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

enum MarketCardSize { standard, grid, compact }

class MarketOfferCard extends ConsumerStatefulWidget {
  const MarketOfferCard(
    this.offer, {
    super.key,
    this.size = MarketCardSize.standard,
    this.onOpen,
  });
  final MarketOffer offer;
  final MarketCardSize size;
  final VoidCallback? onOpen;

  @override
  ConsumerState<MarketOfferCard> createState() => _MarketOfferCardState();
}

typedef MarketVenueEntry = ({MarketOffer offer, Object heroTag});

String liveVenueLocation(
  String id, {
  String? branch,
  String? slot,
  String? date,
}) => Uri(
  pathSegments: ['', 'venues', id],
  queryParameters: {
    if (branch != null) 'branch': branch,
    if (slot != null) 'slot': slot,
    if (date != null) 'date': date,
  },
).toString();

class _MarketOfferCardState extends ConsumerState<MarketOfferCard> {
  final Object _heroTag = Object();
  MarketOffer get offer => widget.offer;
  MarketCardSize get size => widget.size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final compact = size == MarketCardSize.compact;
    final grid = size == MarketCardSize.grid;
    final cutoff = offer.cutoffAt;
    final rating = offer.rating;
    final artwork = Stack(
      fit: StackFit.expand,
      children: [
        HeroMode(
          enabled: !MediaQuery.disableAnimationsOf(context),
          child: Hero(
            tag: _heroTag,
            child: MarketImage(
              offer.category,
              service: offer.service,
              uri: offer.image,
              identity: offer.businessId,
            ),
          ),
        ),
        if (rating != null && offer.reviewCount > 0)
          Positioned(
            bottom: 6,
            left: 6,
            right: 6,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Semantics(
                  label:
                      '${rating.toStringAsFixed(1)} out of 5, ${offer.reviewCount} reviews',
                  excludeSemantics: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xf5ffffff),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            rating.toStringAsFixed(1),
                            style: type(
                              11,
                              weight: 800,
                              color: const Color(0xff172722),
                            ),
                          ),
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: Color(0xff008458),
                          ),
                          Container(
                            width: 1,
                            height: 12,
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            color: const Color(0xffb9c3bf),
                          ),
                          Text(
                            '${offer.reviewCount}',
                            style: type(
                              11,
                              weight: 650,
                              color: const Color(0xff39453f),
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
        if (!compact && offer.discount > 0)
          Positioned(
            left: 8,
            top: 8,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: court,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                child: Text(
                  '${offer.discount}% off',
                  style: type(11, weight: 800, color: cream),
                ),
              ),
            ),
          ),
      ],
    );
    final information = Padding(
      padding: EdgeInsets.all(grid || compact ? 10 : 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            offer.business,
            maxLines: grid ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: type(grid || compact ? 14 : 17, weight: 800),
          ),
          const SizedBox(height: 3),
          Text(
            '${offer.category} · ${offer.locality} · ${offer.distance.toStringAsFixed(1)} km',
            maxLines: grid ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: type(11, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 5),
          Text(
            offer.availableCount == null
                ? marketAppointment(offer.startsAt, offer.timezone)
                : '${offer.availableCount} openings · From ${marketMoney(offer.startingPrice ?? offer.price)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type(11, weight: 700),
          ),
          const SizedBox(height: 6),
          MarketPrice(offer),
          if (offer.savings > 0 && !grid)
            Text(
              'Save ${marketMoney(offer.savings)}',
              style: type(11, weight: 800, color: SlotColors.success(context)),
            ),
          if (cutoff != null && !compact)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Book by ${marketAppointment(cutoff, offer.timezone)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: type(10, color: colors.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
    return Material(
      color: colors.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      child: Stack(
        children: [
          InkWell(
            onTap: () {
              widget.onOpen?.call();
              context.push(
                liveVenueLocation(
                  offer.businessId,
                  branch: offer.branchId,
                  slot: offer.id,
                ),
                extra: (offer: offer, heroTag: _heroTag),
              );
            },
            child: compact
                ? Row(
                    children: [
                      SizedBox(width: 92, height: 114, child: artwork),
                      Expanded(child: information),
                      const SizedBox(width: 40),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(height: grid ? 104 : 156, child: artwork),
                      information,
                    ],
                  ),
          ),
          Positioned(
            right: 5,
            top: 5,
            child: FavouriteButton(
              offer.businessId,
              style: IconButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class QuoteAmount extends StatelessWidget {
  const QuoteAmount(this.paise, {super.key, required this.style});
  final int paise;
  final TextStyle style;
  @override
  Widget build(BuildContext context) => Semantics(
    label: marketMoney(paise),
    excludeSemantics: true,
    child: TweenAnimationBuilder<int>(
      tween: IntTween(begin: paise, end: paise),
      duration: motionDuration(context, responseMotion),
      curve: motionCurve,
      builder: (_, value, _) => Text(marketMoney(value), style: style),
    ),
  );
}

class MarketPrice extends StatelessWidget {
  const MarketPrice(this.offer, {super.key});
  final MarketOffer offer;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      QuoteAmount(offer.price, style: type(17, weight: 800)),
      if (offer.savings > 0)
        Text(
          marketMoney(offer.original),
          style: type(
            11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ).copyWith(decoration: TextDecoration.lineThrough),
        ),
    ],
  );
}

final marketLinkLauncherProvider = Provider<Future<bool> Function(Uri)>((ref) {
  return (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
});

Future<void> openMarketLink(
  BuildContext context,
  WidgetRef ref,
  Uri uri,
) async {
  try {
    if (await ref.read(marketLinkLauncherProvider)(uri)) return;
  } catch (_) {
    // Let the customer retry without exposing platform or URL details.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not open this link in your browser.'),
      ),
    );
  }
}

class MarketStatus extends StatelessWidget {
  const MarketStatus({
    super.key,
    required this.title,
    this.detail,
    this.action,
    this.onAction,
    this.icon = Icons.search_off_rounded,
    this.art,
  });
  final String title;
  final String? detail, action;
  final VoidCallback? onAction;
  final IconData icon;
  final ActivityArt? art;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MotionEntrance(
          key: ValueKey(title),
          child:
              art?.image(74) ??
              CircleAvatar(
                radius: 25,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(
                  icon,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
        ),
        const SizedBox(height: 7),
        Text(title, textAlign: TextAlign.center, style: type(17, weight: 800)),
        if (detail case final detail?)
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Text(detail, textAlign: TextAlign.center),
          ),
        if (action case final action?)
          TextButton(onPressed: onAction, child: Text(action)),
      ],
    ),
  );
}

String marketError(Object? error) =>
    error is ApiFailure ? error.message : 'Check the connection and try again.';

enum LoadingLayout { listings, grid, slots, rows }

class MarketLoading extends StatelessWidget {
  const MarketLoading({
    super.key,
    this.layout = LoadingLayout.rows,
    this.label = 'Loading',
  });
  final LoadingLayout layout;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    final grid = layout == LoadingLayout.grid || layout == LoadingLayout.slots;
    final picture =
        layout == LoadingLayout.listings || layout == LoadingLayout.grid;
    return Semantics(
      label: label,
      liveRegion: true,
      child: MotionEntrance(
        duration: responseMotion,
        travel: 0,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Wrap(
            spacing: 9,
            runSpacing: 9,
            children: [
              for (var index = 0; index < (grid ? 4 : 2); index++)
                FractionallySizedBox(
                  widthFactor: grid ? .46 : 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (picture) ...[
                            _Placeholder(color, height: grid ? 104 : 156),
                            const SizedBox(height: 9),
                          ],
                          FractionallySizedBox(
                            widthFactor: .68,
                            child: _Placeholder(color, height: 13),
                          ),
                          const SizedBox(height: 8),
                          FractionallySizedBox(
                            widthFactor: .43,
                            child: _Placeholder(color, height: 9),
                          ),
                          const SizedBox(height: 9),
                          FractionallySizedBox(
                            widthFactor: .33,
                            child: _Placeholder(color, height: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder(this.color, {required this.height});
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(6),
    ),
  );
}
