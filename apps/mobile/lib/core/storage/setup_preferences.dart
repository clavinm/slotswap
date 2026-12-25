import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

typedef MarketPlace = ({
  String name,
  String detail,
  LatLng point,
  String tag,
  bool city,
});
MarketPlace place(
  String name,
  LatLng point, {
  String detail = '',
  String tag = '',
  bool city = false,
}) => (name: name, point: point, detail: detail, tag: tag, city: city);

class SetupPreferences {
  const SetupPreferences({required this.completed, required this.recentAreas});
  final bool completed;
  final List<MarketPlace> recentAreas;
  MarketPlace? get area => recentAreas.firstOrNull;
}

abstract interface class SetupStore {
  Future<SetupPreferences> read();
  Future<void> rememberArea(MarketPlace area);
  Future<void> complete();
}

final setupStoreProvider = Provider<SetupStore>(
  (ref) => DeviceSetupStore(SharedPreferencesAsync()),
);

class DeviceSetupStore implements SetupStore {
  DeviceSetupStore(this._prefs);
  final SharedPreferencesAsync _prefs;
  static const _key = 'slotswap.locations.v2';

  @override
  Future<SetupPreferences> read() async {
    final stored = await _prefs.getStringList(_key);
    final areas = <MarketPlace>[];
    if (stored == null) {
      // Restore only locations the user actually selected on the old picker.
      for (final name
          in await _prefs.getStringList('slotswap.neighbourhoods.v1') ??
              <String>[]) {
        final point = const {
          'Mangaluru': LatLng(12.869, 74.843),
          'Kadri': LatLng(12.879, 74.852),
          'Bejai': LatLng(12.889, 74.838),
        }[name];
        if (point != null) {
          areas.add(
            place(
              name,
              point,
              detail: name == 'Mangaluru'
                  ? 'Karnataka'
                  : 'Mangaluru, Karnataka',
              city: name == 'Mangaluru',
            ),
          );
        }
      }
    } else {
      for (final row in stored) {
        try {
          if (jsonDecode(row) case {
            'name': final String name,
            'detail': final String detail,
            'lat': final num lat,
            'lng': final num lng,
            'tag': final String tag,
            'city': final bool city,
          }) {
            final point = LatLng(lat.toDouble(), lng.toDouble());
            if (point.isValid && name.isNotEmpty) {
              areas.add(
                place(name, point, detail: detail, tag: tag, city: city),
              );
            }
          }
        } on FormatException {
          continue;
        }
      }
    }
    return SetupPreferences(
      completed:
          await _prefs.getBool('slotswap.onboarding.completed.v1') ?? false,
      recentAreas: areas,
    );
  }

  @override
  Future<void> rememberArea(MarketPlace area) async {
    final old = (await read()).recentAreas;
    var recentCount = 0;
    final keep = [
      area,
      ...old.where((p) => p != area && (area.tag.isEmpty || p.tag != area.tag)),
    ].where((p) => p.tag.isNotEmpty || ++recentCount <= 8);
    await _prefs.setStringList(
      _key,
      keep
          .map(
            (p) => jsonEncode({
              'name': p.name,
              'detail': p.detail,
              'lat': p.point.latitude,
              'lng': p.point.longitude,
              'tag': p.tag,
              'city': p.city,
            }),
          )
          .toList(),
    );
  }

  @override
  Future<void> complete() =>
      _prefs.setBool('slotswap.onboarding.completed.v1', true);
}

final setupPreferencesProvider = FutureProvider<SetupPreferences>(
  (ref) => ref.watch(setupStoreProvider).read(),
  retry: (_, _) => null,
);
