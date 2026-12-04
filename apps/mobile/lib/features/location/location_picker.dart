import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/storage/setup_preferences.dart';
import '../../preview/preview_state.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';

class LocationIssue implements Exception {
  const LocationIssue(this.message);
  final String message;
}

final areaLocatorProvider = Provider<Future<String> Function()>(
  (ref) => _locateArea,
);

Future<String> _locateArea() async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const LocationIssue(
      'Turn on location services or choose an area below.',
    );
  }
  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission != LocationPermission.whileInUse &&
      permission != LocationPermission.always) {
    throw const LocationIssue(
      'Location permission is off. Choose an area below.',
    );
  }

  final position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.low,
      timeLimit: Duration(seconds: 8),
    ),
  );
  return nearestSupportedArea(position.latitude, position.longitude);
}

String nearestSupportedArea(double latitude, double longitude) {
  const centres = {
    'Mangaluru': (12.869, 74.843),
    'Kadri': (12.879, 74.852),
    'Bejai': (12.889, 74.838),
  };
  if (!latitude.isFinite ||
      !longitude.isFinite ||
      Geolocator.distanceBetween(latitude, longitude, 12.869, 74.843) > 8000) {
    throw const LocationIssue(
      'You are outside our Mangaluru service area. Choose an area to explore.',
    );
  }
  double distance(MapEntry<String, (double, double)> entry) =>
      Geolocator.distanceBetween(
        latitude,
        longitude,
        entry.value.$1,
        entry.value.$2,
      );
  return centres.entries
      .reduce((a, b) => distance(a) <= distance(b) ? a : b)
      .key;
}

class FirstLocationScreen extends ConsumerWidget {
  const FirstLocationScreen({super.key, this.destination});
  final String? destination;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(),
    body: SafeArea(
      child: LocationPicker(
        onSelected: (area) async {
          final store = ref.read(setupStoreProvider);
          await store.rememberArea(area);
          await store.complete();
          if (!context.mounted) return;
          ref.read(previewDiscoveryProvider.notifier).chooseArea(area);
          ref.invalidate(setupPreferencesProvider);
          context.go(destination ?? '/home');
        },
      ),
    ),
  );
}

Future<void> showAreaPicker(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  sheetAnimationStyle: sheetMotion(context),
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => Consumer(
    builder: (context, ref, _) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(
          heightFactor: .77,
          child: LocationPicker(
            onSelected: (area) async {
              await ref.read(setupStoreProvider).rememberArea(area);
              if (!context.mounted) return;
              ref.read(previewDiscoveryProvider.notifier).chooseArea(area);
              ref.invalidate(setupPreferencesProvider);
              Navigator.pop(context);
            },
          ),
        ),
      ),
    ),
  ),
);

class LocationPicker extends ConsumerStatefulWidget {
  const LocationPicker({super.key, required this.onSelected});

  final Future<void> Function(String) onSelected;

  @override
  ConsumerState<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends ConsumerState<LocationPicker> {
  String query = '';
  String? message;
  bool locating = false;
  bool saving = false;

  Future<void> _select(String area) async {
    if (saving) return;
    setState(() {
      saving = true;
      message = null;
    });
    try {
      await widget.onSelected(area);
    } catch (_) {
      if (mounted) {
        setState(() {
          saving = false;
          message = 'Could not save this area. Try again.';
        });
      }
    }
  }

  Future<void> _current() async {
    setState(() {
      locating = true;
      message = null;
    });
    try {
      final area = await ref.read(areaLocatorProvider)();
      if (mounted && !saving) await _select(area);
    } on LocationIssue catch (error) {
      if (mounted && !saving) setState(() => message = error.message);
    } on TimeoutException {
      if (mounted && !saving) {
        setState(
          () => message = 'Location took too long. Choose an area below.',
        );
      }
    } catch (_) {
      if (mounted && !saving) {
        setState(
          () => message = 'Location is unavailable. Choose an area below.',
        );
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final selection = ref.watch(previewDiscoveryProvider).area;
    final recent =
        ref.watch(setupPreferencesProvider).value?.recentAreas ?? const [];
    final term = query.trim().toLowerCase();
    final visible = serviceAreas.where(
      (area) =>
          area.toLowerCase().contains(term) ||
          (term == 'mangalore' && area == serviceAreas.first),
    );
    final colors = Theme.of(context).colorScheme;
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      children: [
        Text('Choose a neighbourhood', style: type(27, weight: 800)),
        const SizedBox(height: 12),
        TextField(
          onChanged: (value) => setState(() => query = value),
          decoration: InputDecoration(
            hintText: 'Search city or area',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        const SizedBox(height: 10),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.my_location, color: colors.primary),
          title: Text(locating ? 'Finding your area…' : 'Use my location'),
          onTap: locating || saving ? null : _current,
        ),
        if (message != null)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(message!, style: TextStyle(color: colors.error)),
            ),
          ),
        if (term.isEmpty && recent.isNotEmpty) ...[
          const Divider(),
          Text('Recent', style: type(14, weight: 800)),
          for (final area in recent)
            _areaTile(area, selection, Icons.history, recent: true),
        ],
        const Divider(),
        Text('Service areas', style: type(14, weight: 800)),
        for (final area in visible)
          _areaTile(area, selection, Icons.place_outlined),
        if (visible.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('No matching areas. Try Mangaluru, Kadri or Bejai.'),
          ),
      ],
    );
  }

  Widget _areaTile(
    String area,
    String selection,
    IconData icon, {
    bool recent = false,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    selected: area == selection,
    title: Text(recent ? 'Recent: $area' : area),
    trailing: area == selection ? const Icon(Icons.check_rounded) : null,
    onTap: saving ? null : () => _select(area),
  );
}
