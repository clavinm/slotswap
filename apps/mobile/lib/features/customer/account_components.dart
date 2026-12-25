import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/market_widgets.dart';

class AccountCard extends StatelessWidget {
  const AccountCard({
    super.key,
    required this.name,
    required this.detail,
    this.sessionActions,
    this.edit,
    this.onBookings,
  });
  final String name, detail;
  final Widget? sessionActions;
  final VoidCallback? edit, onBookings;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: c.primaryContainer,
                  child: Text(
                    name.trim().isEmpty
                        ? 'S'
                        : name.trim().characters.first.toUpperCase(),
                    style: type(23, color: c.primary, weight: 800),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: type(19, weight: 850)),
                      Text(detail, style: type(12, color: c.onSurfaceVariant)),
                      if (sessionActions case final actions?) actions,
                      if (edit != null)
                        Tooltip(
                          message: 'Edit personal information',
                          child: TextButton.icon(
                            onPressed: edit,
                            icon: const Icon(Icons.edit_outlined, size: 15),
                            label: const Text('Edit profile'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (onBookings != null)
            Material(
              color: (Festival.of(context)?.sky ?? Brand.deep),
              child: InkWell(
                onTap: onBookings,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Image.asset(
                        'assets/account/tickets.png',
                        width: 29,
                        height: 29,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'My bookings',
                          style: type(
                            15,
                            weight: 800,
                            color: (Festival.of(context)?.soft ?? Brand.soft),
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right,
                        color: Colors.white,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class AccountRow extends StatelessWidget {
  const AccountRow(this.icon, this.title, this.open, {super.key, this.note});
  final IconData icon;
  final String title;
  final String? note;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(13, 0, 8, 0),
      minTileHeight: 55,
      leading: Container(
        width: 33,
        height: 33,
        decoration: BoxDecoration(
          color: colors.primaryContainer,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, size: 19, color: colors.primary),
      ),
      title: Text(title, style: type(14, weight: 750)),
      subtitle: note == null || MediaQuery.textScalerOf(context).scale(12) < 18
          ? null
          : Text(
              note!,
              style: type(12, weight: 530, color: colors.onSurfaceVariant),
            ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (note != null && MediaQuery.textScalerOf(context).scale(12) < 18)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * .26,
              ),
              child: Text(
                note!,
                overflow: TextOverflow.ellipsis,
                style: type(12, color: colors.onSurfaceVariant),
              ),
            ),
          Icon(
            Icons.chevron_right_rounded,
            size: 19,
            color: colors.onSurfaceVariant,
          ),
        ],
      ),
      onTap: open,
    );
  }
}

Future<bool> confirmLogout(
  BuildContext context,
  Future<void> Function() logout,
) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: sheetMotion(context),
      builder: (_) => _LogoutDialog(logout: logout),
    ) ??
    false;

class _LogoutDialog extends StatefulWidget {
  const _LogoutDialog({required this.logout});
  final Future<void> Function() logout;

  @override
  State<_LogoutDialog> createState() => _LogoutDialogState();
}

class _LogoutDialogState extends State<_LogoutDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _confirm() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.logout();
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = marketError(error);
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final stay = OutlinedButton(
      autofocus: true,
      onPressed: _busy ? null : () => Navigator.pop(context, false),
      child: const Text('Stay signed in', textAlign: TextAlign.center),
    );
    final logout = FilledButton(
      onPressed: _busy ? null : _confirm,
      child: _busy
          ? const Text('Signing out…', textAlign: TextAlign.center)
          : const Text('Log out', textAlign: TextAlign.center),
    );
    return PopScope(
      canPop: !_busy,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
        constraints: const BoxConstraints(maxWidth: 390, minWidth: 240),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        backgroundColor: colors.surface,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(19),
                  border: Border.all(
                    color: colors.primary.withValues(alpha: .16),
                  ),
                ),
                child: Icon(
                  Icons.logout_rounded,
                  size: 28,
                  color: colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(height: 17),
              Semantics(
                header: true,
                child: Text(
                  'Log out of SlotSwap?',
                  style: type(24, weight: 850),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Sign in again to access your bookings and saved venues.',
                style: type(14, height: 1.45, color: colors.onSurfaceVariant),
              ),
              if (_error case final error?) ...[
                const SizedBox(height: 14),
                Semantics(
                  liveRegion: true,
                  child: Text(error, style: type(13, color: colors.error)),
                ),
              ],
              const SizedBox(height: 22),
              if (_busy) ...[
                Semantics(
                  liveRegion: true,
                  label: 'Signing out',
                  child: const LinearProgressIndicator(),
                ),
                const SizedBox(height: 9),
              ],
              LayoutBuilder(
                builder: (context, bounds) {
                  if (bounds.maxWidth < 240 ||
                      MediaQuery.textScalerOf(context).scale(14) > 20) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [stay, const SizedBox(height: 7), logout],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: stay),
                      const SizedBox(width: 10),
                      Expanded(child: logout),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
