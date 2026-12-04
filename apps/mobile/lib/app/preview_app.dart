import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../features/checkout/checkout.dart';
import '../features/discovery/discovery.dart';
import '../features/onboarding/onboarding.dart';
import '../features/venue/venue.dart';
import '../preview/fixtures.dart';
import '../shared/design.dart';

class SlotSwapPreview extends StatefulWidget {
  const SlotSwapPreview({super.key});

  @override
  State<SlotSwapPreview> createState() => _PreviewState();
}

class _PreviewState extends State<SlotSwapPreview> {
  final shell = GlobalKey<_ShellState>();

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'SlotSwap',
    debugShowCheckedModeBanner: false,
    theme: slotTheme(Brightness.light),
    darkTheme: slotTheme(Brightness.dark),
    home: PreviewShell(key: shell),
    onGenerateRoute: (settings) {
      final data = settings.arguments;
      return switch ((settings.name, data)) {
        ('/checkout', final PreviewBooking booking) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => CheckoutScreen(
            booking,
            onPaid: (receipt) => shell.currentState?.remember(receipt),
          ),
        ),
        ('/confirmation', final PreviewReceipt receipt) =>
          MaterialPageRoute<void>(
            settings: settings,
            builder: (context) => ConfirmationScreen(
              receipt,
              onDone: (viewBooking) {
                shell.currentState?.showTab(viewBooking ? 2 : 0);
                Navigator.of(context).popUntil((route) => route.isFirst);
              },
            ),
          ),
        _ => null,
      };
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
  int searchRequests = 0;
  PreviewReceipt? latestReceipt;
  Category? category;
  String area = 'Mangaluru';

  void explore(Category? selected) => setState(() {
    category = selected;
    tab = 1;
  });

  void search() => setState(() {
    category = null;
    tab = 1;
    searchRequests++;
  });

  void showTab(int index) => setState(() => tab = index);

  void remember(PreviewReceipt receipt) =>
      setState(() => latestReceipt = receipt);

  void save(Venue venue) => setState(() {
    if (!saved.add(venue)) saved.remove(venue);
  });

  void open(Venue venue, [int day = 0]) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => VenueScreen(
        venue,
        saved: saved.contains(venue),
        day: day,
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
    final receipt = latestReceipt;
    return Scaffold(
      body: IndexedStack(
        index: tab,
        children: [
          HomeScreen(
            area: area,
            onArea: pickArea,
            onSearch: search,
            onExplore: explore,
            onVenue: open,
            saved: saved,
            toggleSaved: save,
          ),
          ExploreScreen(
            category: category,
            area: area,
            searchRequests: searchRequests,
            onCategory: (next) => setState(() => category = next),
            onVenue: open,
            saved: saved,
            toggleSaved: save,
          ),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Bookings', style: type(32, weight: 800)),
                    ),
                    const PreviewTag(),
                  ],
                ),
                const SizedBox(height: 16),
                if (receipt == null) ...[
                  const Text(
                    'Try a demo booking to see your sample ticket here.',
                  ),
                  const SizedBox(height: 12),
                  PrimaryAction(
                    'Explore openings',
                    onPressed: () => explore(null),
                  ),
                ] else
                  _SampleBooking(
                    receipt,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => ConfirmationScreen(
                          receipt,
                          fromBookings: true,
                          onDone: (_) => Navigator.of(context).pop(),
                        ),
                      ),
                    ),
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
                      onTap: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        showTab(i);
                      },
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

class _SampleBooking extends StatelessWidget {
  const _SampleBooking(this.receipt, {required this.onTap});
  final PreviewReceipt receipt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final booking = receipt.booking;
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: SizedBox(
                  width: 60,
                  height: 68,
                  child: Photo(booking.venue.photos.first),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(booking.venue.name, style: type(16, weight: 800)),
                    const SizedBox(height: 4),
                    Text(
                      "${DateFormat('EEE, d MMM').format(booking.date)} · ${booking.slot.label}",
                      style: type(12, color: colors.onSurfaceVariant),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'View sample ticket',
                      style: type(12, color: colors.primary),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: colors.primary),
            ],
          ),
        ),
      ),
    );
  }
}
