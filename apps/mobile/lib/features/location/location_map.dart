import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/storage/setup_preferences.dart';
import '../../shared/design.dart';
import 'location_data.dart';

class LocationMap extends ConsumerStatefulWidget {
  const LocationMap({super.key, this.initial, required this.searchPlaces});
  final Future<MarketPlace?> Function(BuildContext) searchPlaces;
  final MarketPlace? initial;
  @override
  ConsumerState<LocationMap> createState() => _LocationMapState();
}

class _LocationMapState extends ConsumerState<LocationMap> {
  final map = MapController();
  final address = TextEditingController();
  Timer? idle;
  late MarketPlace? selected = widget.initial;
  LatLng? centre;
  bool resolving = false, locating = false;
  String tag = '';
  late int zoomLevel = widget.initial == null ? 2 : 15;

  @override
  void dispose() {
    idle?.cancel();
    address.dispose();
    map.dispose();
    super.dispose();
  }

  void moved(LatLng point) {
    if (centre == point) return;
    centre = point;
    idle?.cancel();
    if (!resolving) setState(() => resolving = true);
    idle = Timer(const Duration(milliseconds: 450), () async {
      final result = await describePoint(point);
      if (mounted && centre == point) {
        setState(() {
          selected = result;
          resolving = false;
        });
      }
    });
  }

  void jump(MarketPlace target) {
    idle?.cancel();
    centre = target.point;
    map.move(target.point, 15);
    setState(() {
      selected = target;
      resolving = false;
    });
  }

  Future<void> locate() async {
    setState(() => locating = true);
    try {
      final target = await ref.read(areaLocatorProvider)();
      if (mounted) jump(target);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is LocationIssue ? error.message : 'Could not find your location. Move the map to choose a spot.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  List<List<VenuePin>> clusters(List<VenuePin> venues) {
    // Combine pins whose tap targets would overlap at this zoom.
    final metresPerPixel =
        156543.03 *
        math.cos((selected?.point.latitude ?? 0) * math.pi / 180) /
        math.pow(2, zoomLevel);
    const distance = Distance();
    final groups = <List<VenuePin>>[];
    for (final venue in venues) {
      final group = groups
          .where(
            (g) =>
                distance(g.first.place.point, venue.place.point) <
                42 * metresPerPixel,
          )
          .firstOrNull;
      if (group == null) {
        groups.add([venue]);
      } else {
        group.add(venue);
      }
    }
    return groups;
  }

  Future<void> chooseMarker(List<VenuePin> group) async {
    if (group.length == 1) {
      jump(group.first.place);
      return;
    }
    final chosen = await showModalBottomSheet<MarketPlace>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text('Venues in this area', style: type(19, weight: 800)),
            ),
            for (final pin in group)
              ListTile(
                title: Text(pin.place.name),
                subtitle: Text('${pin.category} · ${pin.locality}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.pop(sheet, pin.place),
              ),
          ],
        ),
      ),
    );
    if (mounted && chosen != null) jump(chosen);
  }

  IconData venueIcon(String category) {
    final kind = category.toLowerCase();
    if (kind.contains('sport') || kind.contains('turf')) {
      return Icons.sports_soccer;
    }
    if (kind.contains('salon')) return Icons.content_cut;
    if (kind.contains('gaming')) return Icons.sports_esports_outlined;
    return Icons.storefront_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final current = selected;
    final nearby = ref.watch(
      venuePinsProvider((term: '', origin: current?.point)),
    );
    final venues = nearby.value ?? [];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Choose on map'),
        actions: [
          IconButton(
            tooltip: 'Search area or street',
            icon: const Icon(Icons.search),
            onPressed: () async {
              final found = await widget.searchPlaces(context);
              if (mounted && found != null) jump(found);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  FlutterMap(
                    mapController: map,
                    options: MapOptions(
                      initialCenter:
                          widget.initial?.point ?? const LatLng(0, 0),
                      initialZoom: widget.initial == null ? 2 : 15,
                      minZoom: 2,
                      maxZoom: 19,
                      onPositionChanged: (camera, gesture) {
                        final zoom = camera.zoom.round();
                        if (zoom != zoomLevel) setState(() => zoomLevel = zoom);
                        if (gesture) moved(camera.center);
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.slotswap.slotswap_mobile',
                        maxNativeZoom: 19,
                      ),
                      MarkerLayer(
                        markers: [
                          for (final group in clusters(venues))
                            Marker(
                              point: group.first.place.point,
                              width: 38,
                              height: 38,
                              child: Material(
                                color: colors.surface,
                                elevation: 2,
                                shape: CircleBorder(
                                  side: BorderSide(
                                    color: colors.outlineVariant,
                                  ),
                                ),
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: () => chooseMarker(group),
                                  child: Center(
                                    child: Semantics(
                                      label: group.length == 1
                                          ? group.first.place.name
                                          : '${group.length} nearby venues',
                                      button: true,
                                      child: group.length == 1
                                          ? Icon(
                                              venueIcon(group.first.category),
                                              size: 18,
                                              color: colors.primary,
                                            )
                                          : Text(
                                              '${group.length}',
                                              style: type(
                                                13,
                                                weight: 800,
                                                color: colors.primary,
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      SimpleAttributionLayer.singleLink(
                        text: '© OpenStreetMap contributors',
                        onTap: () => launchUrl(
                          Uri.parse('https://www.openstreetmap.org/copyright'),
                        ),
                      ),
                    ],
                  ),
                  IgnorePointer(
                    child: Transform.translate(
                      offset: const Offset(0, -19),
                      child: Icon(
                        Icons.location_pin,
                        color: colors.primary,
                        size: 46,
                        shadows: const [
                          Shadow(color: Colors.black38, blurRadius: 5),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 12,
                    child: Material(
                      borderRadius: BorderRadius.circular(20),
                      color: colors.inverseSurface,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        child: Text(
                          'Move the map to position the pin',
                          style: type(12, color: colors.onInverseSurface),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 12,
                    bottom: 12,
                    child: FilledButton.tonalIcon(
                      onPressed: locating ? null : locate,
                      icon: const Icon(Icons.my_location, size: 16),
                      label: Text(
                        locating ? 'Locating…' : 'Use current location',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              flex: 0,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * .38,
                ),
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.place, color: colors.primary),
                      title: Text(
                        resolving
                            ? 'Finding address…'
                            : current?.name ?? 'Choose a spot',
                        style: type(19, weight: 800),
                      ),
                      subtitle: Text(
                        current?.detail ??
                            'Zoom in or use your current location',
                        maxLines: 2,
                      ),
                    ),
                    if (!resolving && current != null && nearby.hasValue)
                      Text(
                        venues.isEmpty
                            ? 'No SlotSwap venues within 15 km'
                            : 'Nearest venue · ${venues.first.place.name} · ${venues.first.km?.toStringAsFixed(1)} km',
                        style: type(12, color: colors.onSurfaceVariant),
                      ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 7,
                      children: [
                        for (final label in ['Home', 'Work', 'Other'])
                          ChoiceChip(
                            label: Text(label),
                            selected: tag == label,
                            onSelected: (active) =>
                                setState(() => tag = active ? label : ''),
                          ),
                      ],
                    ),
                    if (tag.isNotEmpty)
                      TextField(
                        controller: address,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Address details (optional)',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: resolving || current == null
                      ? null
                      : () {
                          final detail = [
                            if (tag.isNotEmpty &&
                                address.text.trim().isNotEmpty)
                              address.text.trim(),
                            current.detail,
                          ].where((s) => s.isNotEmpty).join(' · ');
                          Navigator.pop(
                            context,
                            place(
                              current.name,
                              current.point,
                              detail: detail,
                              tag: tag,
                              city: current.city,
                            ),
                          );
                        },
                  child: Text(
                    tag.isEmpty ? 'Use this location' : 'Save and use location',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
