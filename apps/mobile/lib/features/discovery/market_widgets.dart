import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import 'marketplace.dart';

class MarketImage extends StatelessWidget {
  const MarketImage(this.category, {super.key, this.uri, this.identity});
  final String category;
  final Uri? uri;
  final String? identity;

  @override
  Widget build(BuildContext context) {
    final alternatives = switch (category) {
      'Sports courts' => ['football', 'tennis', 'clay-court'],
      'Salons' => ['salon-cut', 'salon-wash'],
      'Gaming centres' => ['gaming-desk', 'gaming-keys'],
      _ => const <String>[],
    };
    final asset = identity != null && alternatives.isNotEmpty
        ? alternatives[identity!.codeUnits.fold(0, (sum, unit) => sum + unit) %
              alternatives.length]
        : alternatives.firstOrNull;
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

class MarketOfferCard extends ConsumerWidget {
  const MarketOfferCard(
    this.offer, {
    super.key,
    this.size = MarketCardSize.standard,
  });
  final MarketOffer offer;
  final MarketCardSize size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        MarketImage(
          offer.category,
          uri: offer.image,
          identity: offer.businessId,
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
            onTap: () => showMarketOffer(context, ref, offer),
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
              onPressed: () =>
                  ref.read(marketSavedProvider.notifier).toggle(offer),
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

void showMarketOffer(BuildContext context, WidgetRef ref, MarketOffer offer) {
  final origin = ref.read(apiConfigProvider).origin;
  if (origin == null) return;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                height: 140,
                child: MarketImage(
                  offer.category,
                  uri: offer.image,
                  identity: offer.businessId,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(offer.business, style: type(25, weight: 800)),
            const SizedBox(height: 6),
            Text('${offer.service} · ${offer.resource}'),
            Text(marketAppointment(offer.startsAt, offer.timezone)),
            if (offer.rating case final rating?)
              Text('Rated ${rating.toStringAsFixed(1)} out of 5'),
            const SizedBox(height: 12),
            MarketPrice(offer),
            if (offer.cutoffAt case final cutoff?)
              Text('Book by ${marketAppointment(cutoff, offer.timezone)}'),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: PrimaryAction(
                'View on SlotSwap web',
                icon: Icons.open_in_new_rounded,
                onPressed: () =>
                    openMarketLink(sheetContext, ref, offer.detailUri(origin)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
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
