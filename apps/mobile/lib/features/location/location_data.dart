import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../../core/networking/api_client.dart';
import '../../core/storage/setup_preferences.dart';

class LocationIssue implements Exception {
  const LocationIssue(this.message);
  final String message;
}

final marketAreaProvider = NotifierProvider<MarketArea, MarketPlace?>(
  MarketArea.new,
);

class MarketArea extends Notifier<MarketPlace?> {
  @override
  MarketPlace? build() => null;
  void choose(MarketPlace? area) => state = area;
}

final areaLocatorProvider = Provider<Future<MarketPlace> Function()>(
  (ref) => () async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationIssue(
        'Turn on device location, or search for an area.',
      );
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw const LocationIssue(
        'Location permission is off. You can still search or choose on the map.',
      );
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 10),
      ),
    );
    return describePoint(
      LatLng(position.latitude, position.longitude),
      fallback: 'Current location',
    );
  },
);

String coordinates(LatLng p) =>
    '${p.latitude.toStringAsFixed(4)}, ${p.longitude.toStringAsFixed(4)}';
String _normalize(String value) =>
    value.toLowerCase().replaceAll('mangalore', 'mangaluru').trim();

Future<MarketPlace> describePoint(
  LatLng point, {
  String fallback = 'Pinned location',
  String? search,
}) async {
  try {
    final marks = await Geocoding()
        .placemarkFromCoordinates(point.latitude, point.longitude)
        .timeout(const Duration(seconds: 4));
    final mark = marks.first;
    final city =
        search != null &&
        _normalize(mark.locality ?? '') == _normalize(search.split(',').first);
    final parts =
        [
              if (!city) mark.subLocality,
              mark.locality,
              mark.administrativeArea,
              mark.country,
            ]
            .whereType<String>()
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toSet();
    final label = city
        ? mark.locality!
        : (search ?? parts.firstOrNull ?? fallback);
    return place(
      label,
      point,
      city: city,
      detail: parts.where((p) => _normalize(p) != _normalize(label)).join(', '),
    );
  } catch (_) {
    return place(search ?? fallback, point, detail: coordinates(point));
  }
}

final addressResultsProvider = FutureProvider.autoDispose
    .family<List<MarketPlace>, String>((ref, term) async {
      if (term.length < 2) return [];
      final matches = await Geocoding()
          .locationFromAddress(term)
          .timeout(const Duration(seconds: 6));
      return Future.wait(
        matches
            .take(4)
            .map(
              (p) =>
                  describePoint(LatLng(p.latitude, p.longitude), search: term),
            ),
      );
    }, retry: (_, _) => null);

typedef VenuePin = ({
  String businessId,
  String branchId,
  MarketPlace place,
  String category,
  String locality,
  double? km,
});
typedef VenueLookup = ({String term, LatLng? origin});
final venuePinsProvider = FutureProvider.autoDispose
    .family<List<VenuePin>, VenueLookup>((ref, lookup) {
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref
          .watch(apiClientProvider)
          .get(
            '/api/marketplace/locations',
            (json) {
              final items = (json as Map)['items'] as List;
              return items.map((row) {
                final point = LatLng(
                  (row['latitude'] as num).toDouble(),
                  (row['longitude'] as num).toDouble(),
                );
                final branch = row['branch'] as String;
                final business = row['business'] as String;
                final locality = row['locality'] as String;
                return (
                  businessId: row['businessId'] as String,
                  branchId: row['id'] as String,
                  place: place(
                    business,
                    point,
                    detail: {
                      if (branch != business) branch,
                      locality,
                    }.join(' · '),
                  ),
                  category: row['categories'] as String,
                  locality: locality,
                  km: (row['distance'] as num?)?.toDouble(),
                );
              }).toList();
            },
            query: {
              'q': lookup.term,
              if (lookup.origin case final p?) ...{
                'lat': p.latitude,
                'lng': p.longitude,
              },
            },
            cancelToken: cancel,
          );
    }, retry: (_, _) => null);
