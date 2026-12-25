import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../shared/design.dart';
import '../../shared/ticket_refresh_indicator.dart';
import '../auth/account_session_panel.dart';
import '../../shared/activity_art.dart';
import 'account_components.dart';
import '../discovery/festival.dart';
import '../discovery/search_privacy.dart';
import '../checkout/coupon_history.dart';
import 'appearance_transition.dart';
import '../auth/auth_session.dart';
import '../location/location_picker.dart';
import 'customer_data.dart';
import 'customer_widgets.dart';

final appearanceProvider = AsyncNotifierProvider<Appearance, ThemeMode>(
  Appearance.new,
  retry: (_, _) => null,
);

class Appearance extends AsyncNotifier<ThemeMode> {
  final _prefs = SharedPreferencesAsync();
  static const _key = 'slotswap.appearance.v1';
  @override
  Future<ThemeMode> build() async {
    final saved = await _prefs.getString(_key);
    return ThemeMode.values.where((value) => value.name == saved).firstOrNull ??
        ThemeMode.system;
  }

  Future<void> choose(ThemeMode value) async {
    await _prefs.setString(_key, value.name);
    if (ref.mounted) state = AsyncData(value);
  }
}

class CustomerAccountScreen extends ConsumerWidget {
  const CustomerAccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authSessionProvider);
    final user = session.value;
    final area = ref.watch(marketAreaProvider)?.name ?? 'Choose location';
    final appearance = ref.watch(appearanceProvider).value ?? ThemeMode.system;
    final personal = user != null && user.role != 'ADMIN';
    final inbox = personal ? ref.watch(inboxProvider(1)) : null;
    final unread = inbox?.isReloading == false ? inbox?.value?.unread ?? 0 : 0;
    final shortcuts = [
      ActivityShortcut(
        ActivityArt.saved,
        'Saved venues',
        () => context.push('/account/saved'),
      ),
      if (personal)
        ActivityShortcut(
          ActivityArt.alerts,
          'Slot Alerts',
          () => context.push('/account/alerts'),
        )
      else
        ActivityShortcut(
          ActivityArt.nearby,
          'Nearby',
          () => context.go('/explore'),
        ),
    ];
    Widget heading(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 15, 0, 8),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 8),
          Text(title, style: type(15, weight: 800)),
        ],
      ),
    );
    final pinIdentity =
        MediaQuery.sizeOf(context).height >= 540 &&
        MediaQuery.textScalerOf(context).scale(14) < 22;
    final identity = ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: AccountCard(
        onBookings: user?.role == 'ADMIN'
            ? null
            : () => context.go('/bookings'),
        name:
            user?.name ??
            (session.isLoading ? 'Your profile' : 'Guest profile'),
        detail: user?.contact ?? area,
        edit: personal ? () => context.push('/account/profile') : null,
        sessionActions: user == null ? const AccountSessionPanel() : null,
      ),
    );
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Column(
          children: [
            Row(
              children: [
                BackButton(onPressed: () => context.go('/home')),
                Expanded(child: Text('Account', style: type(18, weight: 800))),
              ],
            ),
            Expanded(
              child: TicketRefreshIndicator(
                onRefresh: () async {
                  await ref.read(authSessionProvider.notifier).refresh();
                  if (!context.mounted ||
                      ref.read(customerIdProvider) == null) {
                    return;
                  }
                  await ref
                      .refresh(inboxProvider(1).future)
                      .then<void>((_) {}, onError: (Object _, StackTrace _) {});
                },
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    if (pinIdentity)
                      PinnedHeaderSliver(child: identity)
                    else
                      SliverToBoxAdapter(child: identity),
                    SliverList.list(
                      children: [
                        if (user?.role != 'ADMIN') ...[
                          const SizedBox(height: 10),
                          LayoutBuilder(
                            builder: (context, bounds) {
                              final columns =
                                  MediaQuery.textScalerOf(context).scale(14) <
                                      24
                                  ? 2
                                  : 1;
                              return Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final item in shortcuts)
                                    SizedBox(
                                      width:
                                          (bounds.maxWidth -
                                              (columns - 1) * 8) /
                                          columns,
                                      child: item,
                                    ),
                                ],
                              );
                            },
                          ),
                        ],
                        heading('Preferences'),
                        CustomerSurface(
                          child: Column(
                            children: [
                              AccountRow(
                                Icons.place_outlined,
                                'Location',
                                () => showAreaPicker(context),
                                note: area,
                              ),
                              AccountRow(
                                Icons.contrast_rounded,
                                'Appearance',
                                () => chooseTheme(context, ref, appearance),
                                note: themeModeLabel(appearance),
                              ),
                              if (Platform.isIOS)
                                AccountRow(
                                  Icons.apps_rounded,
                                  'App icon',
                                  () => chooseFestivalIcon(
                                    context,
                                    ref.read(festivalProvider).value,
                                  ),
                                ),
                              if (personal)
                                AccountRow(
                                  Icons.manage_search_rounded,
                                  'Search privacy',
                                  () => showModalBottomSheet<void>(
                                    context: context,
                                    showDragHandle: true,
                                    useSafeArea: true,
                                    builder: (_) => const SearchPrivacy(),
                                  ),
                                ),
                              if (personal)
                                AccountRow(
                                  Icons.tune_rounded,
                                  'Notification preferences',
                                  () => context.push(
                                    '/account/notifications/preferences',
                                  ),
                                ),
                            ],
                          ),
                        ),
                        heading('More'),
                        CustomerSurface(
                          child: Column(
                            children: [
                              if (personal)
                                AccountRow(
                                  Icons.notifications_none_rounded,
                                  'Notifications',
                                  () => context.push('/account/notifications'),
                                  note: unread > 0 ? '$unread unread' : null,
                                ),
                              if (personal)
                                AccountRow(
                                  Icons.local_offer_outlined,
                                  'Coupon history',
                                  () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const CouponHistory(),
                                    ),
                                  ),
                                ),
                              AccountRow(
                                Icons.help_outline_rounded,
                                'Help & support',
                                () => context.push('/account/help'),
                              ),
                              AccountRow(
                                Icons.privacy_tip_outlined,
                                'Privacy',
                                () => context.push('/account/privacy'),
                              ),
                              if (ref.watch(apiConfigProvider).configured)
                                AccountRow(
                                  Icons.network_check_rounded,
                                  'Connection diagnostics',
                                  () => context.push('/account/connection'),
                                ),
                              if (user != null) ...[
                                const Divider(height: 1),
                                AccountRow(
                                  Icons.power_settings_new_rounded,
                                  'Log out',
                                  () async {
                                    final signedOut = await confirmLogout(
                                      context,
                                      ref
                                          .read(authSessionProvider.notifier)
                                          .logout,
                                    );
                                    if (signedOut && context.mounted) {
                                      customerMessage(context, 'Signed out.');
                                    }
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String themeModeLabel(ThemeMode value) => switch (value) {
  ThemeMode.system => 'Use device setting',
  ThemeMode.light => 'Light',
  ThemeMode.dark => 'Dark',
};

Future<void> chooseTheme(
  BuildContext context,
  WidgetRef ref,
  ThemeMode current,
) async {
  try {
    await presentAppearance(
      context,
      current,
      (choice) => ref.read(appearanceProvider.notifier).choose(choice),
    );
  } catch (error) {
    if (context.mounted) customerMessage(context, error);
  }
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Personal information')),
    body: const CustomerGate(child: _Profile()),
  );
}

class _Profile extends ConsumerStatefulWidget {
  const _Profile();
  @override
  ConsumerState<_Profile> createState() => _ProfileState();
}

class _ProfileState extends ConsumerState<_Profile> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  bool _busy = false;
  @override
  void initState() {
    super.initState();
    _name = TextEditingController(
      text: ref.read(authSessionProvider).value!.name,
    );
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final session = ref.read(authSessionProvider.notifier);
      await ref.read(customerRepositoryProvider).rename(_name.text.trim());
      if (!mounted) return;
      context.pop();
      await session.refresh();
    } catch (error) {
      if (mounted) customerMessage(context, error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authSessionProvider).value!;
    return Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Center(
            child: CircleAvatar(
              radius: 43,
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Text(
                user.name.trim().isEmpty
                    ? 'S'
                    : user.name.trim().characters.first.toUpperCase(),
                style: type(
                  34,
                  weight: 800,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            user.phoneNumber == null ? 'Email address' : 'Mobile number',
            style: type(13, weight: 800),
          ),
          SelectableText(user.contact),
          const SizedBox(height: 18),
          TextFormField(
            key: const ValueKey('profile-name'),
            controller: _name,
            maxLength: 100,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Display name'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter your display name.'
                : null,
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Saving…' : 'Save changes'),
          ),
        ],
      ),
    );
  }
}

class AccountHelpScreen extends StatelessWidget {
  const AccountHelpScreen({super.key, this.privacy = false});
  final bool privacy;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(privacy ? 'Privacy' : 'Help & support')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (privacy) ...[
          _Info(
            'Account and reservations',
            'SlotSwap stores your profile, bookings, payment status, saved venues and alerts with your account. Sign out to clear the session from this device.',
          ),
          _Info(
            'Location',
            'Search an area, place a pin or use your device location to find nearby venues. Saved and recent locations are stored on this device.',
          ),
          _Info(
            'Payments and tickets',
            'Your check-in QR is available from the booking and can be redeemed once. Only share it with the venue during check-in.',
          ),
          OutlinedButton(
            onPressed: () => context.push('/account/notifications/preferences'),
            child: const Text('Manage notification preferences'),
          ),
        ] else ...[
          _Info(
            'Booking and check-in',
            'Open your booking to see the venue, time, directions and check-in QR. Take the QR to the venue when you arrive.',
          ),
          _Info(
            'Changes and refunds',
            'Open booking details to see whether you can cancel and to check the current refund status. Use Directions to reach the venue.',
          ),
          _Info(
            'Slot Alerts',
            'An alert watches a price and time window. You can change or delete it under Slot Alerts.',
          ),
          OutlinedButton(
            onPressed: () => context.go('/bookings'),
            child: const Text('Open My bookings'),
          ),
        ],
      ],
    ),
  );
}

class _Info extends StatelessWidget {
  const _Info(this.title, this.description);
  final String title, description;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 17),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: type(18, weight: 800)),
        const SizedBox(height: 4),
        Text(description),
      ],
    ),
  );
}
