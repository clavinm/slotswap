import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const serviceAreas = ['Mangaluru', 'Kadri', 'Bejai'];

class SetupPreferences {
  const SetupPreferences({required this.completed, required this.recentAreas});
  final bool completed;
  final List<String> recentAreas;
  String get area => recentAreas.firstOrNull ?? serviceAreas.first;
}

abstract interface class SetupStore {
  Future<SetupPreferences> read();
  Future<void> rememberArea(String area);
  Future<void> complete();
}

final setupStoreProvider = Provider<SetupStore>(
  (ref) => DeviceSetupStore(SharedPreferencesAsync()),
);

class DeviceSetupStore implements SetupStore {
  DeviceSetupStore(this._prefs);
  final SharedPreferencesAsync _prefs;

  static const _completedKey = 'slotswap.onboarding.completed.v1';
  static const _areasKey = 'slotswap.neighbourhoods.v1';

  @override
  Future<SetupPreferences> read() async {
    final values = await Future.wait<Object?>([
      _prefs.getBool(_completedKey),
      _prefs.getStringList(_areasKey),
    ]);
    final areas = values[1] as List<String>? ?? const [];
    return SetupPreferences(
      completed: values[0] == true,
      recentAreas: areas
          .where(serviceAreas.contains)
          .toSet()
          .toList(growable: false),
    );
  }

  @override
  Future<void> rememberArea(String area) async {
    if (!serviceAreas.contains(area)) {
      throw ArgumentError('Unknown service area');
    }
    final previous = (await read()).recentAreas;
    await _prefs.setStringList(_areasKey, [
      area,
      ...previous.where((item) => item != area),
    ]);
  }

  @override
  Future<void> complete() => _prefs.setBool(_completedKey, true);
}

final setupPreferencesProvider = FutureProvider<SetupPreferences>(
  (ref) => ref.watch(setupStoreProvider).read(),
  retry: (_, _) => null,
);
