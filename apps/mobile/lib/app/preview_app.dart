import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/auth_session.dart';
import '../shared/design.dart';
import '../features/customer/account_screen.dart';
import 'app_router.dart';

class SlotSwapPreview extends ConsumerStatefulWidget {
  const SlotSwapPreview({super.key});

  @override
  ConsumerState<SlotSwapPreview> createState() => _AppState();
}

class _AppState extends ConsumerState<SlotSwapPreview> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () => ref.read(authSessionProvider.notifier).refresh(),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'SlotSwap',
    debugShowCheckedModeBanner: false,
    theme: slotTheme(Brightness.light),
    darkTheme: slotTheme(Brightness.dark),
    themeMode: ref.watch(appearanceProvider).value ?? ThemeMode.system,
    routerConfig: ref.watch(routerProvider),
  );
}
