import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:slotswap_mobile/features/location/location_data.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/app/slotswap_app.dart';
import 'package:slotswap_mobile/core/storage/setup_preferences.dart';

final testCity = place('Mangaluru', const LatLng(12.87, 74.84), city: true);
final testArea = place(
  'Kadri',
  const LatLng(12.88, 74.85),
  detail: 'Mangaluru, Karnataka',
);
final testBejai = place(
  'Bejai',
  const LatLng(12.89, 74.84),
  detail: 'Mangaluru, Karnataka',
);

class MemorySetupStore implements SetupStore {
  MemorySetupStore({this.completed = true})
    : recent = completed ? [testCity] : [];
  bool completed;
  List<MarketPlace> recent;

  @override
  Future<SetupPreferences> read() async =>
      SetupPreferences(completed: completed, recentAreas: recent);

  @override
  Future<void> rememberArea(MarketPlace area) async {
    recent = [area, ...recent.where((item) => item != area)];
  }

  @override
  Future<void> complete() async {
    completed = true;
  }
}

Widget readyApp({
  MemorySetupStore? setup,
  Future<MarketPlace> Function()? locate,
}) => ProviderScope(
  overrides: [
    setupStoreProvider.overrideWithValue(setup ?? MemorySetupStore()),
    addressResultsProvider.overrideWith(
      (ref, term) async => [testCity, testArea, testBejai]
          .where((p) => p.name.toLowerCase().contains(term.toLowerCase()))
          .toList(),
    ),
    venuePinsProvider.overrideWith((ref, lookup) async => []),
    if (locate != null) areaLocatorProvider.overrideWithValue(locate),
  ],
  child: const SlotSwapApp(),
);
