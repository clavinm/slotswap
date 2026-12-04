import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../shared/design.dart';
import 'app_router.dart';

class SlotSwapPreview extends StatelessWidget {
  const SlotSwapPreview({super.key});

  @override
  Widget build(BuildContext context) => const ProviderScope(child: _App());
}

class _App extends ConsumerWidget {
  const _App();

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'SlotSwap',
    debugShowCheckedModeBanner: false,
    theme: slotTheme(Brightness.light),
    darkTheme: slotTheme(Brightness.dark),
    routerConfig: ref.watch(routerProvider),
  );
}
