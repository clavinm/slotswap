import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:slotswap_mobile/app/preview_app.dart';
import 'package:slotswap_mobile/core/storage/setup_preferences.dart';
import 'package:slotswap_mobile/features/location/location_picker.dart';

class MemorySetupStore implements SetupStore {
  MemorySetupStore({this.completed = true});
  bool completed;
  List<String> recent = [];

  @override
  Future<SetupPreferences> read() async =>
      SetupPreferences(completed: completed, recentAreas: recent);

  @override
  Future<void> rememberArea(String area) async {
    recent = [area, ...recent.where((item) => item != area)];
  }

  @override
  Future<void> complete() async {
    completed = true;
  }
}

Widget readyPreview({
  MemorySetupStore? setup,
  Future<String> Function()? locate,
}) => ProviderScope(
  overrides: [
    setupStoreProvider.overrideWithValue(setup ?? MemorySetupStore()),
    if (locate != null) areaLocatorProvider.overrideWithValue(locate),
  ],
  child: const SlotSwapPreview(),
);
