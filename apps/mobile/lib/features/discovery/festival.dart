import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../core/networking/api_client.dart';
import '../../core/networking/api_failure.dart';
import '../../shared/festival_style.dart';
import 'marketplace.dart';

export '../../shared/festival_style.dart' show Festival;

Festival? currentFestival(
  List<dynamic> events,
  List<dynamic> catalogue,
  DateTime instant,
) {
  final today = marketLocalTime(
    instant,
    'Asia/Kolkata',
  ).toIso8601String().substring(0, 10);
  for (final row in events) {
    if (row is! Map || row['enabled'] == false) continue;
    final start = row['start'], end = row['end'];
    if (start is! String ||
        end is! String ||
        start.compareTo(today) > 0 ||
        end.compareTo(today) < 0) {
      continue;
    }
    final theme = catalogue
        .where((item) => item['id'] == row['id'])
        .firstOrNull;
    if (theme == null) continue;
    Color color(String key) => Color(
      int.parse((theme[key] as String).replaceFirst('#', 'ff'), radix: 16),
    );
    final category = row['destination'];
    return Festival(
      id: theme['id'],
      name: theme['name'],
      headline: row['headline'] as String? ?? theme['headline'],
      button: row['button'] as String? ?? theme['button'],
      destination: category == 'All openings' ? null : category as String?,
      icon: row['icon'] != false,
      sky: color('sky'),
      glow: color('glow'),
      gold: color('gold'),
    );
  }
  return null;
}

const festivalChannel = MethodChannel('slotswap/festival');

final _catalogue = FutureProvider<List>(
  (ref) async =>
      jsonDecode(await rootBundle.loadString('assets/festivals/catalogue.json'))
          as List,
);

String _cacheKey(Uri origin) => 'slotswap.festivals.v1.${origin.host}';

Future<List> _localEvents(String key, List catalogue) async {
  try {
    final saved = await SharedPreferencesAsync().getString(key);
    if (saved != null) {
      final cached = jsonDecode(saved);
      // An empty list is an explicit admin opt-out.
      if (cached is List) return cached;
    }
  } on PlatformException {
    // Device storage unavailable.
  } on FormatException {
    // Use the bundled calendar if the saved one is damaged.
  } on MissingPluginException {
    // Non-native test shell.
  }
  return catalogue;
}

// Paint the launch scene from disk without delaying the live schedule check.
final _launchFestival = FutureProvider.autoDispose<Festival?>((ref) async {
  final origin = ref.watch(apiConfigProvider).origin;
  if (origin == null) return null;
  final catalogue = await ref.watch(_catalogue.future);
  final events = await _localEvents(_cacheKey(origin), catalogue);
  return currentFestival(events, catalogue, DateTime.now());
});

final activeFestivalProvider = Provider<Festival?>((ref) {
  final live = ref.watch(festivalProvider);
  return live.hasValue ? live.value : ref.watch(_launchFestival).value;
});

final festivalProvider = FutureProvider<Festival?>((ref) async {
  final origin = ref.watch(apiConfigProvider).origin;
  if (origin == null) return null;
  final client = ref.watch(apiClientProvider);
  final catalogue = await ref.watch(_catalogue.future);
  if (!ref.mounted) return null;
  final key = _cacheKey(origin);
  List events;
  try {
    events = await client.get(
      '/api/festivals',
      (data) => (data as Map)['events'] as List,
    );
    if (!ref.mounted) return null;
    try {
      await SharedPreferencesAsync().setString(key, jsonEncode(events));
    } on PlatformException {
      /* Still use the network response. */
    }
  } on ApiFailure {
    events = await _localEvents(key, catalogue);
  }
  if (!ref.mounted) return null;
  final now = DateTime.now();
  final local = marketLocalTime(now, 'Asia/Kolkata');
  final midnight = DateTime.utc(
    local.year,
    local.month,
    local.day + 1,
  ).subtract(const Duration(hours: 5, minutes: 30));
  final untilMidnight = midnight.difference(now);
  const refresh = Duration(minutes: 15);
  final timer = Timer(
    untilMidnight < refresh ? untilMidnight : refresh,
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return currentFestival(events, catalogue, now);
}, retry: (_, _) => null);

Future<void> updateAndroidIcon(Festival? festival) async {
  if (!Platform.isAndroid) return;
  try {
    await festivalChannel.invokeMethod<void>(
      'setIcon',
      festival?.icon == true ? festival!.id : null,
    );
  } on PlatformException {
    // A launcher can refuse a change. Retry on the next successful calendar sync.
  } on MissingPluginException {
    // Widget tests and non-native shells have no launcher.
  }
}

Future<void> chooseFestivalIcon(
  BuildContext context,
  Festival? festival,
) async {
  final selected = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('App icon', style: Theme.of(sheet).textTheme.titleLarge),
          if (festival != null && festival.icon)
            ListTile(
              leading: Image.asset(festival.image, width: 36),
              title: Text(festival.name),
              onTap: () => Navigator.pop(sheet, festival.id),
            ),
          ListTile(
            leading: const Icon(Icons.bolt_rounded),
            title: const Text('Original SlotSwap'),
            onTap: () => Navigator.pop(sheet, 'default'),
          ),
        ],
      ),
    ),
  );
  if (selected == null || !context.mounted) return;
  try {
    await festivalChannel.invokeMethod<void>(
      'setIcon',
      selected == 'default' ? null : selected,
    );
  } on PlatformException {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not change the app icon. Please try again.'),
        ),
      );
    }
  }
}
