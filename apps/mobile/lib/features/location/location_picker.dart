import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/setup_preferences.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';
import 'location_data.dart';
import 'location_map.dart';
export 'location_data.dart'
    show marketAreaProvider, areaLocatorProvider, LocationIssue;

class FirstLocationScreen extends ConsumerWidget {
  const FirstLocationScreen({super.key, this.destination});
  final String? destination;
  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: LocationPicker(
        onSelected: (area) async {
          final store = ref.read(setupStoreProvider);
          await store.rememberArea(area);
          await store.complete();
          if (!context.mounted) return;
          ref.read(marketAreaProvider.notifier).choose(area);
          ref.invalidate(setupPreferencesProvider);
          context.go(destination ?? '/home');
        },
      ),
    ),
  );
}

Future<void> showAreaPicker(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  useSafeArea: true,
  isScrollControlled: true,
  sheetAnimationStyle: sheetMotion(context),
  builder: (context) => Consumer(
    builder: (context, ref, _) => FractionallySizedBox(
      heightFactor: .96,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: LocationPicker(
          onSelected: (area) async {
            await ref.read(setupStoreProvider).rememberArea(area);
            if (!context.mounted) return;
            ref.read(marketAreaProvider.notifier).choose(area);
            ref.invalidate(setupPreferencesProvider);
            Navigator.pop(context);
          },
        ),
      ),
    ),
  ),
);

class LocationPicker extends ConsumerStatefulWidget {
  const LocationPicker({
    super.key,
    required this.onSelected,
    this.mapSearch = false,
  });
  final bool mapSearch;
  final Future<void> Function(MarketPlace) onSelected;
  @override
  ConsumerState<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends ConsumerState<LocationPicker> {
  final search = TextEditingController();
  Timer? debounce;
  String term = '';
  String? message;
  bool busy = false;
  @override
  void dispose() {
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  Future<void> select(FutureOr<MarketPlace> Function() getPlace) async {
    if (busy) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final value = await getPlace();
      if (mounted) await widget.onSelected(value);
    } catch (error) {
      if (mounted) {
        setState(
          () => message = error is LocationIssue ? error.message : 'Could not select this location. Try again or choose on the map.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openMap(MarketPlace? initial) async {
    final chosen = await Navigator.push<MarketPlace>(
      context,
      MaterialPageRoute(
        builder: (_) => LocationMap(
          initial: initial,
          searchPlaces: (mapContext) => showModalBottomSheet<MarketPlace>(
            context: mapContext,
            useSafeArea: true,
            isScrollControlled: true,
            builder: (sheet) => FractionallySizedBox(
              heightFactor: .94,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(sheet).bottom,
                ),
                child: LocationPicker(
                  mapSearch: true,
                  onSelected: (p) async => Navigator.pop(sheet, p),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (mounted && chosen != null) await select(() => chosen);
  }

  Widget group(String title, List<Widget> rows) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
          child: Text(
            title.toUpperCase(),
            style: type(
              11,
              weight: 800,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ).copyWith(letterSpacing: 1.5),
          ),
        ),
        Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 54),
                rows[i],
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget row(IconData icon, String title, String detail, VoidCallback action) =>
      ListTile(
        leading: Icon(
          icon,
          color: Theme.of(context).colorScheme.primary,
          size: 22,
        ),
        title: Text(title, style: type(15, weight: 700)),
        subtitle: detail.isEmpty
            ? null
            : Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right, size: 19),
        onTap: busy ? null : action,
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final area = ref.watch(marketAreaProvider);
    final previous =
        ref.watch(setupPreferencesProvider).value?.recentAreas ?? [];

    final addresses = term.length >= 2
        ? ref.watch(addressResultsProvider(term))
        : null;
    final city = addresses?.value?.where((p) => p.city).firstOrNull;
    final lookup = (
      term: city == null ? term : '',
      origin: city?.point ?? area?.point,
    );
    final venues = ref.watch(venuePinsProvider(lookup));
    final pins = venues.value ?? [];
    final neighbourhoods = <String, List<VenuePin>>{};
    for (final pin in pins) {
      if (pin.locality.isNotEmpty &&
          (term.isEmpty ||
              city != null ||
              pin.locality.toLowerCase().contains(term.toLowerCase()))) {
        neighbourhoods.putIfAbsent(pin.locality, () => []).add(pin);
      }
    }
    final history = previous.where(
      (p) => [
        p.tag,
        p.name,
        p.detail,
      ].join(' ').toLowerCase().contains(term.toLowerCase()),
    );
    void changed(String input) {
      debounce?.cancel();
      debounce = Timer(const Duration(milliseconds: 420), () {
        if (mounted) setState(() => term = input.trim());
      });
    }

    return Material(
      color: colors.surfaceContainerLow,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 18, 8),
            child: Row(
              children: [
                if (Navigator.canPop(context))
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.keyboard_arrow_down_rounded),
                  ),
                Expanded(
                  child: Text(
                    'Select a location',
                    style: type(23, weight: 800),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: search,
              autofocus: widget.mapSearch,
              onChanged: changed,
              maxLength: 100,
              decoration: InputDecoration(
                hintText: 'Search area, street or venue',
                counterText: '',
                prefixIcon: Icon(Icons.search, color: colors.primary),
                filled: true,
                fillColor: colors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (term.isEmpty)
                  group('Location options', [
                    row(
                      Icons.my_location_rounded,
                      'Use current location',
                      'Find openings around you',
                      () => select(ref.read(areaLocatorProvider)),
                    ),
                    if (!widget.mapSearch)
                      row(
                        Icons.add_location_alt_outlined,
                        'Choose on map',
                        'Drop a pin or save an address',
                        () => openMap(area ?? pins.firstOrNull?.place),
                      ),
                  ]),
                if (busy) const LinearProgressIndicator(),
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      message!,
                      style: TextStyle(color: colors.error),
                    ),
                  ),
                group('Saved addresses', [
                  for (final p in history.where((p) => p.tag.isNotEmpty))
                    row(
                      p.tag == 'Home'
                          ? Icons.home_outlined
                          : Icons.bookmark_outline,
                      p.tag,
                      [p.name, p.detail].where((s) => s.isNotEmpty).join(' · '),
                      () => select(() => p),
                    ),
                ]),
                group('Recent locations', [
                  for (final p in history.where((p) => p.tag.isEmpty))
                    row(Icons.history, p.name, p.detail, () => select(() => p)),
                ]),
                if (addresses != null)
                  group('Areas and streets', [
                    for (final p in addresses.value ?? <MarketPlace>[])
                      row(
                        Icons.place_outlined,
                        p.name,
                        p.detail,
                        () => select(() => p),
                      ),
                  ]),
                group(city == null ? 'Neighbourhoods' : 'Around ${city.name}', [
                  for (final entry in neighbourhoods.entries)
                    row(
                      Icons.location_city_outlined,
                      entry.key,
                      [
                        if (city != null) city.name,
                        if (city == null && area?.city == true && term.isEmpty)
                          'Near ${area!.name}',
                        '${entry.value.length} listed ${entry.value.length == 1 ? 'venue' : 'venues'}',
                      ].join(' · '),
                      () => select(() async {
                        final points = entry.value.map((v) => v.place.point);
                        final centre = LatLng(
                          points.fold(0.0, (sum, p) => sum + p.latitude) /
                              points.length,
                          points.fold(0.0, (sum, p) => sum + p.longitude) /
                              points.length,
                        );
                        final resolved = await describePoint(
                          centre,
                          search: entry.key,
                        );
                        return place(
                          entry.key,
                          centre,
                          detail: city?.name ?? resolved.detail,
                        );
                      }),
                    ),
                ]),
                group(
                  area == null || term.isNotEmpty
                      ? 'SlotSwap venues'
                      : 'Nearby venues',
                  [
                    for (final pin in pins)
                      row(
                        Icons.storefront_outlined,
                        pin.place.name,
                        [
                          pin.category,
                          pin.place.detail,
                          if (pin.km != null)
                            '${pin.km!.toStringAsFixed(1)} km',
                        ].join(' · '),
                        () => widget.mapSearch
                            ? select(() => pin.place)
                            : openMap(pin.place),
                      ),
                  ],
                ),
                if (venues.isLoading || addresses?.isLoading == true)
                  const Padding(
                    padding: EdgeInsets.all(18),
                    child: LinearProgressIndicator(),
                  ),
                if (venues.hasError)
                  TextButton(
                    onPressed: () => ref.invalidate(venuePinsProvider(lookup)),
                    child: const Text('Reload venue locations'),
                  ),
                if (term.isNotEmpty &&
                    pins.isEmpty &&
                    !venues.isLoading &&
                    addresses?.isLoading != true &&
                    (addresses?.value?.isEmpty ?? true))
                  if (!widget.mapSearch)
                    row(
                      Icons.map_outlined,
                      addresses?.hasError == true
                          ? 'Address lookup unavailable'
                          : 'No matching places',
                      'Choose a point on the map',
                      () => openMap(area),
                    ),
                if (widget.mapSearch &&
                    term.isNotEmpty &&
                    pins.isEmpty &&
                    (addresses?.value?.isEmpty ?? true) &&
                    addresses?.isLoading != true)
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'No matching locations. Try another area or street.',
                    ),
                  ),
                if (term.isEmpty && pins.isEmpty && venues.hasValue)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No SlotSwap venues in this area yet.'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
