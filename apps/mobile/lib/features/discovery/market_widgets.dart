import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import 'marketplace.dart';

List<String> marketCategoryPhotos(String category, [String? identity]) {
  final photos = switch (category) {
    'Sports courts' => ['football', 'tennis', 'clay-court'],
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
  const MarketImage(this.category, {super.key, this.uri, this.identity});
  final String category;
  final Uri? uri;
  final String? identity;

  @override
  Widget build(BuildContext context) {
    final asset = marketCategoryPhotos(category, identity).firstOrNull;
    final fallback = asset == null
        ? ColoredBox(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: const Center(child: Icon(Icons.photo_outlined)),
          )
        : Photo(asset);
    final source = uri;
    if (source == null) return fallback;
    return Image.network(
      source.toString(),
      width: double.infinity,
      height: double.infinity,
      cacheWidth: (480 * MediaQuery.devicePixelRatioOf(context)).round(),
      fit: BoxFit.cover,
      excludeFromSemantics: true,
      frameBuilder: (_, child, frame, synchronous) =>
          frame != null || synchronous ? child : fallback,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

enum MarketCardSize { standard, grid, compact }

class MarketOfferCard extends ConsumerStatefulWidget {
  const MarketOfferCard(
    this.offer, {
    super.key,
    this.size = MarketCardSize.standard,
  });
  final MarketOffer offer;
  final MarketCardSize size;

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
    final saved = ref.watch(
      marketSavedProvider.select(
        (items) => items.containsKey(offer.businessId),
      ),
    );
    final compact = size == MarketCardSize.compact;
    final grid = size == MarketCardSize.grid;
    final cutoff = offer.cutoffAt;
    final rating = offer.rating;
    final artwork = Stack(
      fit: StackFit.expand,
      children: [
        Hero(
          tag: _heroTag,
          child: MarketImage(
            offer.category,
            uri: offer.image,
            identity: offer.businessId,
          ),
        ),
        if (!compact && offer.discount > 0)
          Positioned(
            left: 8,
            bottom: 8,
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
            '${offer.category} · ${offer.locality} · ${offer.distance.toStringAsFixed(1)} km'
            '${rating == null ? '' : ' · ★ ${rating.toStringAsFixed(1)}'}',
            maxLines: grid ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: type(11, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 5),
          Text(
            marketAppointment(offer.startsAt, offer.timezone),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: type(11, weight: 700),
          ),
          const SizedBox(height: 6),
          MarketPrice(offer),
          if (offer.savings > 0 && !grid)
            Text(
              'Save ${marketMoney(offer.savings)}',
              style: type(11, weight: 800, color: colors.primary),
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
            onTap: () => context.push(
              liveVenueLocation(
                offer.businessId,
                branch: offer.branchId,
                slot: offer.id,
              ),
              extra: (offer: offer, heroTag: _heroTag),
            ),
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
            child: IconButton(
              tooltip: saved ? 'Remove saved venue' : 'Save venue',
              icon: Icon(
                saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                size: 19,
              ),
              style: IconButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.primary,
              ),
              onPressed: () => ref.read(marketSavedProvider.notifier).toggle((
                id: offer.businessId,
                name: offer.business,
                branch: offer.branchId,
                slot: offer.id,
              )),
            ),
          ),
        ],
      ),
    );
  }
}

class MarketPrice extends StatelessWidget {
  const MarketPrice(this.offer, {super.key});
  final MarketOffer offer;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(marketMoney(offer.price), style: type(17, weight: 800)),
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
      const SnackBar(content: Text('Could not open SlotSwap in your browser.')),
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
  });
  final String title;
  final String? detail, action;
  final VoidCallback? onAction;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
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

class MarketLoading extends StatelessWidget {
  const MarketLoading({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading openings',
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Column(
        children: [
          const LinearProgressIndicator(),
          const SizedBox(height: 14),
          for (var i = 0; i < 2; i++)
            Container(
              height: 90,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
        ],
      ),
    ),
  );
}
