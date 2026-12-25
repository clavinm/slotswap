import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_client.dart';

class SearchPrivacy extends ConsumerStatefulWidget {
  const SearchPrivacy({super.key});

  @override
  ConsumerState<SearchPrivacy> createState() => _SearchPrivacyState();
}

class _SearchPrivacyState extends ConsumerState<SearchPrivacy> {
  bool? enabled;
  bool busy = false;
  String? notice;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh({bool? preference, bool clear = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      final value = await ref
          .read(apiClientProvider)
          .searchPreferences(enabled: preference, clear: clear);
      if (mounted) {
        setState(() {
          enabled = value;
          if (clear) notice = 'Account search history cleared.';
        });
      }
    } on Object catch (_) {
      if (mounted) {
        setState(
          () => notice = 'Could not update search privacy. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text('Search privacy', style: Theme.of(context).textTheme.titleLarge),
          if (enabled case final bool value) ...[
            SwitchListTile(
              title: const Text('Personalized search'),
              subtitle: const Text(
                'Remember searches in your account, rank favourites and recent booking categories, and measure bookings from search.',
              ),
              value: value,
              onChanged: busy ? null : (next) => refresh(preference: next),
            ),
            if (value)
              TextButton(
                onPressed: busy ? null : () => refresh(clear: true),
                child: const Text('Clear account search history'),
              ),
          ] else if (busy)
            const LinearProgressIndicator()
          else
            TextButton(onPressed: refresh, child: const Text('Retry')),
          if (notice case final String message)
            Semantics(liveRegion: true, child: Text(message)),
        ],
      ),
    );
  }
}
