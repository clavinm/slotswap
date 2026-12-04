import 'package:material_ui/material_ui.dart';

import '../features/checkout/checkout.dart';
import '../features/discovery/discovery.dart';
import '../features/onboarding/onboarding.dart';
import '../features/venue/venue.dart';
import '../preview/fixtures.dart';
import '../shared/design.dart';

class SlotSwapPreview extends StatelessWidget {
  const SlotSwapPreview({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SlotSwap',
    debugShowCheckedModeBanner: false,
    theme: slotTheme(Brightness.light),
    darkTheme: slotTheme(Brightness.dark),
    home: const PreviewShell(),
    onGenerateRoute: (settings) {
      final data = settings.arguments;
      if (data is! PreviewBooking) return null;
      final screen = switch (settings.name) {
        '/checkout' => CheckoutScreen(data),
        '/confirmation' => ConfirmationScreen(data),
        _ => null,
      };
      if (screen == null) return null;
      return MaterialPageRoute<void>(
        settings: settings,
        builder: (_) => screen,
      );
    },
  );
}

class PreviewShell extends StatefulWidget {
  const PreviewShell({super.key});

  @override
  State<PreviewShell> createState() => _ShellState();
}

class _ShellState extends State<PreviewShell> {
  final saved = <Venue>{};
  int tab = 0;
  Category? category;
  String area = 'Mangaluru';

  void explore(Category? selected) => setState(() {
    category = selected;
    tab = 1;
  });

  void save(Venue venue) => setState(() {
    if (!saved.add(venue)) saved.remove(venue);
  });

  void open(Venue venue) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => VenueScreen(
        venue,
        saved: saved.contains(venue),
        onSave: () => save(venue),
      ),
    ),
  );

  Future<void> pickArea() async {
    final selection = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Choose a neighbourhood', style: type(24, weight: 800)),
              for (final place in ['Mangaluru', 'Kadri', 'Bejai'])
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(place),
                  trailing: place == area
                      ? const Icon(Icons.check_rounded)
                      : null,
                  onTap: () => Navigator.pop(context, place),
                ),
            ],
          ),
        ),
      ),
    );
    if (selection != null && mounted) setState(() => area = selection);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: IndexedStack(
        index: tab,
        children: [
          HomeScreen(
            area: area,
            onArea: pickArea,
            onAccount: () => setState(() => tab = 3),
            onExplore: explore,
            onVenue: open,
            saved: saved,
            toggleSaved: save,
          ),
          ExploreScreen(
            category: category,
            onCategory: (next) => setState(() => category = next),
            onVenue: open,
            saved: saved,
            toggleSaved: save,
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text('Bookings', style: type(32, weight: 800)),
                const SizedBox(height: 12),
                const Text(
                  'Your bookings will appear here when account integration is connected.',
                ),
                const SizedBox(height: 12),
                PrimaryAction(
                  'Explore openings',
                  onPressed: () => explore(null),
                ),
              ],
            ),
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text('Account', style: type(32, weight: 800)),
                    ),
                    const PreviewTag(),
                  ],
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(Icons.bolt_rounded),
                  title: const Text('Preview onboarding'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const OnboardingPreview(),
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.place_outlined),
                  title: Text(area),
                  subtitle: const Text('Neighbourhood'),
                  onTap: pickArea,
                ),
                if (saved.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text('Saved in this preview', style: type(19, weight: 800)),
                  for (final venue in saved)
                    ListTile(
                      title: Text(venue.name),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => open(venue),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.outlineVariant)),
        ),
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(8, 3, 8, 4),
          child: Row(
            children: [
              for (final (i, item) in [
                ('Home', Icons.home_outlined, Icons.home_rounded),
                ('Explore', Icons.explore_outlined, Icons.explore_rounded),
                (
                  'Bookings',
                  Icons.confirmation_number_outlined,
                  Icons.confirmation_number_rounded,
                ),
                ('Account', Icons.person_outline_rounded, Icons.person_rounded),
              ].indexed)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == tab,
                    child: InkWell(
                      onTap: () => setState(() => tab = i),
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 3,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: reduced
                                  ? Duration.zero
                                  : const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: i == tab
                                    ? orange.withValues(alpha: .18)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                i == tab ? item.$3 : item.$2,
                                size: 21,
                                color: i == tab
                                    ? c.primary
                                    : c.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.$1,
                              textAlign: TextAlign.center,
                              style: type(
                                11,
                                weight: i == tab ? 800 : 650,
                                color: i == tab
                                    ? c.primary
                                    : c.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
