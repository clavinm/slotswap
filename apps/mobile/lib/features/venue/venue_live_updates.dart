import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../live/mobile_live.dart';

final venueLiveUpdatesProvider = Provider.autoDispose<Stream<void> Function()>((
  ref,
) {
  final live = ref.watch(mobileLiveProvider);
  return () => live.availability;
});
