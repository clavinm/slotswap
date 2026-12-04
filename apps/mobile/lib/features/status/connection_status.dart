import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_client.dart';
import '../../core/networking/api_failure.dart';
import '../../core/networking/live_stream.dart';
import '../../shared/design.dart';
import '../discovery/marketplace.dart';
import '../live/mobile_live.dart';

class HealthV1 {
  const HealthV1({required this.postgres, required this.redis});

  final bool postgres, redis;

  factory HealthV1.fromJson(Object? json) => switch (json) {
    {'postgres': final bool postgres, 'redis': final bool redis} => HealthV1(
      postgres: postgres,
      redis: redis,
    ),
    _ => throw const FormatException('Unexpected health response'),
  };
}

final healthProvider = FutureProvider.autoDispose<HealthV1>((ref) {
  final cancel = CancelToken();
  ref.onDispose(cancel.cancel);
  return ref
      .watch(apiClientProvider)
      .get('/api/health', HealthV1.fromJson, cancelToken: cancel);
}, retry: (_, _) => null);

class ConnectionStatusScreen extends ConsumerWidget {
  const ConnectionStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(healthProvider);
    final enabled = ref.watch(liveMarketProvider);
    final live = ref.watch(liveConnectionProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Connection diagnostics')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (enabled) ...[
              Text('Live updates', style: type(20, weight: 800)),
              Semantics(
                liveRegion: true,
                child: Text(switch (live) {
                  LiveConnection.connected => 'Live updates connected',
                  LiveConnection.connecting => 'Connecting live updates',
                  LiveConnection.reconnecting => 'Reconnecting live updates',
                  LiveConnection.inactive => 'Live updates paused',
                }),
              ),
              const SizedBox(height: 18),
            ],
            ...health.when(
              loading: () => const [
                Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: 'Checking connection',
                  ),
                ),
              ],
              error: (error, _) => [
                Text(
                  error is ApiFailure
                      ? error.message
                      : 'Could not check the connection.',
                ),
                const SizedBox(height: 12),
                PrimaryAction(
                  'Retry',
                  onPressed: () => ref.invalidate(healthProvider),
                ),
              ],
              data: (status) => [
                Text('Server responding', style: type(24, weight: 800)),
                const SizedBox(height: 12),
                Text(
                  status.postgres
                      ? 'Database connected'
                      : 'Database unavailable',
                ),
                Text(status.redis ? 'Redis connected' : 'Redis unavailable'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => ref.invalidate(healthProvider),
                  child: const Text('Check again'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
