import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/api_config.dart';

final venueLiveUpdatesProvider = Provider<Stream<void> Function()>((ref) {
  final origin = ref.watch(apiConfigProvider).origin;
  return origin == null ? () => const Stream.empty() : () => _updates(origin);
});

Stream<void> _updates(Uri origin) {
  late final StreamController<void> stream;
  HttpClient? client;
  bool active = true;
  Timer? reconnect;

  Future<void> listen() async {
    final connection = HttpClient()
      ..connectionTimeout = const Duration(seconds: 6);
    client = connection;
    try {
      final uri = origin.replace(
        path: '/api/events',
        queryParameters: {'scope': 'marketplace'},
      );
      final request = await connection.getUrl(uri);
      request.followRedirects = false;
      request.headers.set(HttpHeaders.acceptHeader, 'text/event-stream');
      final response = await request.close().timeout(
        const Duration(seconds: 10),
      );
      if (response.statusCode == 200 &&
          response.headers.contentType?.mimeType == 'text/event-stream') {
        await for (final _ in venueEventNames(response)) {
          if (!active) break;
          stream.add(null);
        }
      }
    } on Object {
      // REST remains authoritative while a public stream reconnects.
    } finally {
      connection.close(force: true);
      if (active) reconnect = Timer(const Duration(seconds: 3), listen);
    }
  }

  stream = StreamController<void>(
    onListen: listen,
    onCancel: () {
      active = false;
      reconnect?.cancel();
      client?.close(force: true);
    },
  );
  return stream.stream;
}

Stream<String> venueEventNames(Stream<List<int>> bytes) async* {
  const accepted = {
    'sync',
    'availability.changed',
    'deal.updated',
    'marketplace.updated',
  };
  String? event;
  await for (final line
      in bytes
          .timeout(const Duration(seconds: 35))
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
    if (line.isEmpty) {
      if (event != null && accepted.contains(event)) yield event;
      event = null;
    } else if (line.startsWith('event:')) {
      event = line.substring(6).trim();
    }
  }
}
