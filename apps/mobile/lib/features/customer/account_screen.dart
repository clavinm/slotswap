import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../preview/preview_state.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../auth/account_session_panel.dart';
import '../auth/auth_repository.dart';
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
    final area = ref.watch(previewDiscoveryProvider).area;
    final appearance = ref.watch(appearanceProvider).value ?? ThemeMode.system;
    final personal = user != null && user.role != 'ADMIN';
    final inbox = personal ? ref.watch(inboxProvider(1)) : null;
    final unread = inbox?.isReloading == false ? inbox?.value?.unread ?? 0 : 0;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
        children: [
          Text('Account', style: type(31, weight: 800)),
          const SizedBox(height: 12),
          if (user != null) _Identity(user),
          if (user == null) const AccountSessionPanel(),
          if (personal) ...[
            const SizedBox(height: 13),
            CustomerSurface(
              child: Column(
                children: [
                  _entry(
                    context,
                    Icons.confirmation_number_outlined,
                    'Booking history',
                    () => context.go('/bookings'),
                  ),
                  _entry(
                    context,
                    Icons.favorite_border_rounded,
                    'Saved venues',
                    () => context.push('/account/saved'),
                  ),
                  _entry(
                    context,
                    Icons.notifications_active_outlined,
                    'Slot Alerts',
                    () => context.push('/account/alerts'),
                  ),
                  _entry(
                    context,
                    Icons.notifications_none_rounded,
                    'Notifications',
                    () => context.push('/account/notifications'),
                    note: unread > 0 ? '$unread unread' : null,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 13),
          CustomerSurface(
            child: Column(
              children: [
                if (personal)
                  _entry(
                    context,
                    Icons.tune_rounded,
                    'Notification preferences',
                    () => context.push('/account/notifications/preferences'),
                  ),
                _entry(
                  context,
                  Icons.place_outlined,
                  'Location',
                  () => showAreaPicker(context),
                  note: area,
                ),
                _entry(
                  context,
                  Icons.brightness_6_outlined,
                  'Appearance',
                  () => _theme(context, ref, appearance),
                  note: _themeLabel(appearance),
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),
          CustomerSurface(
            child: Column(
              children: [
                _entry(
                  context,
                  Icons.help_outline_rounded,
                  'Help & support',
                  () => context.push('/account/help'),
                ),
                _entry(
                  context,
                  Icons.privacy_tip_outlined,
                  'Privacy',
                  () => context.push('/account/privacy'),
                ),
                if (ref.watch(apiConfigProvider).configured)
                  _entry(
                    context,
                    Icons.network_check_rounded,
                    'Connection diagnostics',
                    () => context.push('/account/connection'),
                  ),
              ],
            ),
          ),
          if (user != null) ...[
            const SizedBox(height: 9),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: session.isLoading
                    ? null
                    : () async {
                        try {
                          await ref.read(authSessionProvider.notifier).logout();
                          if (context.mounted) {
                            customerMessage(context, 'Signed out.');
                          }
                        } catch (error) {
                          if (context.mounted) customerMessage(context, error);
                        }
                      },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  ListTile _entry(
    BuildContext context,
    IconData icon,
    String label,
    VoidCallback open, {
    String? note,
  }) => ListTile(
    leading: Icon(icon, size: 21, color: Theme.of(context).colorScheme.primary),
    title: Text(label, style: type(14, weight: 750)),
    subtitle: note == null ? null : Text(note, style: type(12)),
    trailing: const Icon(Icons.chevron_right_rounded, size: 20),
    onTap: open,
  );

  String _themeLabel(ThemeMode value) => switch (value) {
    ThemeMode.system => 'Use device setting',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  Future<void> _theme(
    BuildContext context,
    WidgetRef ref,
    ThemeMode current,
  ) async {
    final choice = await showModalBottomSheet<ThemeMode>(
      context: context,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final value in ThemeMode.values)
              ListTile(
                title: Text(_themeLabel(value)),
                trailing: value == current
                    ? const Icon(Icons.check_rounded)
                    : null,
                onTap: () => Navigator.pop(context, value),
              ),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    try {
      await ref.read(appearanceProvider.notifier).choose(choice);
    } catch (error) {
      if (context.mounted) customerMessage(context, error);
    }
  }
}

class _Identity extends StatelessWidget {
  const _Identity(this.user);
  final SessionUser user;

  @override
  Widget build(BuildContext context) {
    final first = user.name.trim().split(RegExp(r'\s+')).first;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xff122d25),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 23,
            backgroundColor: const Color(0xffe3f1e8),
            child: Text(
              first.characters.firstOrNull?.toUpperCase() ?? '?',
              style: type(19, weight: 800, color: const Color(0xff122d25)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.name,
                  style: type(19, weight: 800, color: Colors.white),
                ),
                const SizedBox(height: 3),
                Text(
                  user.email,
                  style: type(12, color: const Color(0xffd3e4d9)),
                ),
              ],
            ),
          ),
          if (user.role != 'ADMIN')
            IconButton(
              tooltip: 'Edit personal information',
              color: Colors.white,
              onPressed: () => context.push('/account/profile'),
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
        ],
      ),
    );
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
          Text('Email address', style: type(13, weight: 800)),
          SelectableText(user.email),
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
            'Choose a locality manually or grant approximate location to find a supported neighbourhood. The app stores your recent neighbourhoods on this device.',
          ),
          _Info(
            'Payments and tickets',
            'Test payments use preset choices. Your check-in QR is available from the booking and can be redeemed once. Only share it with the venue during check-in.',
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
