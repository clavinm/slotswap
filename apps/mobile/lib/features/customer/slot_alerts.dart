import '../../shared/activity_art.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../location/location_picker.dart';
import '../../shared/design.dart';
import '../../shared/motion.dart';
import '../discovery/market_widgets.dart';
import '../discovery/marketplace.dart';
import 'customer_data.dart';
import 'customer_widgets.dart';
import 'inbox_screen.dart';

const _zone = 'Asia/Kolkata';

class SlotAlertsScreen extends StatelessWidget {
  const SlotAlertsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Slot Alerts'),
      actions: [
        IconButton(
          tooltip: 'Notification preferences',
          onPressed: () => context.push('/account/notifications/preferences'),
          icon: const Icon(Icons.tune_rounded),
        ),
      ],
    ),
    body: const CustomerGate(child: _Alerts()),
  );
}

class _Alerts extends ConsumerStatefulWidget {
  const _Alerts();
  @override
  ConsumerState<_Alerts> createState() => _AlertsState();
}

class _AlertsState extends ConsumerState<_Alerts> {
  int _page = 1;
  bool _matches = false;
  String? _removing;

  Future<void> _form([SlotAlert? alert]) async {
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) => _AlertForm(alert),
    );
    if (changed == true && mounted) {
      ref.invalidate(alertsProvider);
      ref.invalidate(matchesProvider);
      setState(() => _page = 1);
      customerMessage(
        context,
        alert == null ? 'Slot Alert created.' : 'Slot Alert updated.',
      );
    }
  }

  Future<void> _remove(SlotAlert alert) async {
    if (_removing != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this Slot Alert?'),
        content: Text(
          'Updates for ${alert.category} in ${alert.criteria.locality} will stop.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep alert'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete alert'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _removing != null) return;
    setState(() => _removing = alert.id);
    try {
      await ref.read(customerRepositoryProvider).deleteAlert(alert.id);
      if (!mounted) return;
      ref.invalidate(alertsProvider);
      ref.invalidate(matchesProvider);
      setState(() => _page = 1);
      customerMessage(context, 'Slot Alert deleted.');
    } catch (error) {
      if (mounted) customerMessage(context, error);
    } finally {
      if (mounted) setState(() => _removing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final header = [
      Text(
        'Get notified when a matching deal opens. An alert does not reserve a slot.',
        style: type(13, color: colors.onSurfaceVariant),
      ),
      const SizedBox(height: 11),
      FilledButton.icon(
        onPressed: () => _form(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Create alert'),
      ),
      const SizedBox(height: 7),
      Wrap(
        spacing: 8,
        children: [
          for (final (value, label) in [
            (false, 'Active alerts'),
            (true, 'Matching deals'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: value == _matches,
              onSelected: (_) => setState(() {
                _matches = value;
                _page = 1;
              }),
            ),
        ],
      ),
      const SizedBox(height: 9),
    ];
    if (_matches) {
      final provider = matchesProvider(_page);
      return CustomerList<MatchingSlot>(
        header: header,
        result: ref.watch(provider),
        page: _page,
        onPage: (value) => setState(() => _page = value),
        refresh: () async {
          ref.invalidate(provider);
        },
        empty: const MarketStatus(
          art: ActivityArt.alerts,
          title: 'No matching deals right now',
          detail: 'New openings appear here when they fit an active alert.',
        ),
        item: (slot) => CustomerSurface(
          child: InkWell(
            onTap: () => context.push(
              liveVenueLocation(
                slot.venue.id,
                branch: slot.venue.branch,
                slot: slot.id,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Row(
                children: [
                  VenueThumbnail(slot.venue),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(slot.venue.name, style: type(15, weight: 800)),
                        Text(slot.service, style: type(12)),
                        Text(
                          marketAppointment(slot.starts, slot.zone),
                          style: type(12),
                        ),
                        Text(
                          marketMoney(slot.amount),
                          style: type(15, weight: 800),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final provider = alertsProvider(_page);
    return CustomerList<SlotAlert>(
      header: header,
      result: ref.watch(provider),
      page: _page,
      onPage: (value) => setState(() => _page = value),
      refresh: () async {
        ref.invalidate(provider);
      },
      empty: const MarketStatus(
        art: ActivityArt.alerts,
        title: 'No active alerts',
        detail: 'Choose a time and price to watch for.',
      ),
      item: (alert) => CustomerSurface(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.notifications_active_outlined,
                    size: 20,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(alert.category, style: type(16, weight: 800)),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                [
                  alert.business,
                  alert.resource,
                  alert.criteria.locality,
                ].nonNulls.join(' · '),
                style: type(13),
              ),
              Text(
                '${marketAppointment(alert.criteria.starts, _zone)} to ${marketAppointment(alert.criteria.ends, _zone)}',
                style: type(12),
              ),
              Text(
                'Up to ${marketMoney(alert.criteria.budget)}',
                style: type(13, weight: 800),
              ),
              Text(
                alert.criteria.channels
                    .map((value) => channelLabels[value])
                    .nonNulls
                    .join(', '),
                style: type(11, color: colors.onSurfaceVariant),
              ),
              Wrap(
                spacing: 6,
                children: [
                  TextButton(
                    onPressed: _removing == null ? () => _form(alert) : null,
                    child: const Text('Edit alert'),
                  ),
                  TextButton(
                    onPressed: _removing == null ? () => _remove(alert) : null,
                    child: const Text('Delete alert'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AlertForm extends ConsumerStatefulWidget {
  const _AlertForm(this.alert);
  final SlotAlert? alert;

  @override
  ConsumerState<_AlertForm> createState() => _AlertFormState();
}

class _AlertFormState extends ConsumerState<_AlertForm> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _locality;
  late final TextEditingController _budget;
  late DateTime _date;
  late TimeOfDay _from, _to;
  late int _savedDaySpan;
  late Set<String> _channels;
  NamedChoice? _category, _venue;
  String? _error;
  (Object, String)? _lastSave;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final alert = widget.alert;
    final data = alert?.criteria;
    final start = data == null ? null : marketLocalTime(data.starts, _zone);
    final end = data == null ? null : marketLocalTime(data.ends, _zone);
    final today = marketToday();
    _date = start == null
        ? DateTime(today.year, today.month, today.day + 1)
        : DateTime(start.year, start.month, start.day);
    _from = start == null
        ? const TimeOfDay(hour: 8, minute: 0)
        : TimeOfDay.fromDateTime(start);
    _to = end == null
        ? const TimeOfDay(hour: 20, minute: 0)
        : TimeOfDay.fromDateTime(end);
    _locality = TextEditingController(
      text: data?.locality ?? ref.read(marketAreaProvider)?.name ?? '',
    );
    _budget = TextEditingController(
      text: data == null
          ? ''
          : (data.budget / 100).toStringAsFixed(data.budget % 100 == 0 ? 0 : 2),
    );
    _channels = {
      ...(data?.channels ?? const {'in_app'}),
    };
    _savedDaySpan = start == null || end == null
        ? 0
        : DateTime.utc(
            end.year,
            end.month,
            end.day,
          ).difference(DateTime.utc(start.year, start.month, start.day)).inDays;
    if (alert != null) {
      _category = (id: data!.categoryId, name: alert.category);
      if (data.businessId case final String id) {
        _venue = (id: id, name: alert.business ?? 'Selected venue');
      }
    }
  }

  @override
  void dispose() {
    _locality.dispose();
    _budget.dispose();
    super.dispose();
  }

  DateTime _instant(TimeOfDay time, {int days = 0}) => DateTime.utc(
    _date.year,
    _date.month,
    _date.day + days,
    time.hour,
    time.minute,
  ).subtract(const Duration(hours: 5, minutes: 30));

  int? get _paise {
    final text = _budget.text.trim();
    if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(text)) return null;
    final parts = text.split('.');
    final value =
        int.parse(parts.first) * 100 +
        (parts.length == 1 ? 0 : int.parse(parts.last.padRight(2, '0')));
    return value <= 2147483647 ? value : null;
  }

  int get _endDaySpan => _savedDaySpan > 0
      ? _savedDaySpan
      : (_instant(_to).isAfter(_instant(_from)) ? 0 : 1);

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final start = _instant(_from);
    final end = _instant(_to, days: _endDaySpan);
    final previous = widget.alert?.criteria;
    if (_category == null ||
        _channels.isEmpty ||
        !end.isAfter(DateTime.now())) {
      setState(
        () => _error = _category == null
            ? 'Choose a category.'
            : _channels.isEmpty
            ? 'Select a delivery channel.'
            : 'Choose a future time window.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final AlertCriteria criteria = (
        categoryId: _category!.id,
        businessId: _venue?.id,
        resourceId:
            previous != null &&
                previous.categoryId == _category?.id &&
                previous.businessId == _venue?.id &&
                previous.locality == _locality.text.trim()
            ? previous.resourceId
            : null,
        locality: _locality.text.trim(),
        starts: start,
        ends: end,
        budget: _paise!,
        channels: _channels,
      );
      final signature = (
        category: criteria.categoryId,
        venue: criteria.businessId,
        resource: criteria.resourceId,
        locality: criteria.locality,
        start: criteria.starts,
        end: criteria.ends,
        price: criteria.budget,
        delivery: (criteria.channels.toList()..sort()).join(','),
      );
      final attempt = _lastSave;
      final key = attempt?.$1 == signature ? attempt!.$2 : const Uuid().v4();
      _lastSave = (signature, key);
      await ref
          .read(customerRepositoryProvider)
          .saveAlert(criteria, id: widget.alert?.id, key: key);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = marketError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _chooseCategory() async {
    final list = await showModalBottomSheet<NamedChoice>(
      context: context,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final options = ref.watch(marketCategoriesProvider);
          return options.when(
            data: (items) => ListView(
              children: [
                for (final category in items)
                  ListTile(
                    title: Text(category.name),
                    onTap: () => Navigator.pop(context, category),
                  ),
              ],
            ),
            loading: () => const MarketLoading(),
            error: (error, _) => MarketStatus(
              title: 'Categories couldn’t load',
              detail: marketError(error),
              action: 'Try again',
              onAction: () => ref.invalidate(marketCategoriesProvider),
            ),
          );
        },
      ),
    );
    if (list != null && mounted) {
      setState(() {
        if (_category?.id != list.id) _venue = null;
        _category = list;
      });
    }
  }

  Future<void> _chooseVenue() async {
    if (_category == null || _locality.text.trim().isEmpty) {
      setState(() => _error = 'Choose a category and enter a locality first.');
      return;
    }
    final venue = await showModalBottomSheet<NamedChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (_) => _AlertVenuePicker(
        category: _category!.id,
        locality: _locality.text.trim(),
      ),
    );
    if (venue != null && mounted) {
      setState(() => _venue = venue.id.isEmpty ? null : venue);
    }
  }

  Future<void> _chooseDate() async {
    final today = marketToday();
    final limit = DateTime(today.year + 1, today.month, today.day);
    final date = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: _date.isAfter(limit) ? _date : limit,
      initialDate: _date.isBefore(today) ? today : _date,
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  Future<void> _chooseTime(bool start) async {
    final time = await showTimePicker(
      context: context,
      initialTime: start ? _from : _to,
    );
    if (time == null || !mounted) return;
    setState(() {
      if (start) {
        _from = time;
      } else {
        _to = time;
      }
    });
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SafeArea(
      top: false,
      child: Form(
        key: _form,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
          children: [
            Text(
              widget.alert == null ? 'Create Slot Alert' : 'Edit Slot Alert',
              style: type(25, weight: 800),
            ),
            const SizedBox(height: 12),
            _choice(
              Icons.category_outlined,
              'Category',
              _category?.name ?? 'Select category',
              _chooseCategory,
            ),
            const SizedBox(height: 8),
            TextFormField(
              key: const ValueKey('alert-locality'),
              controller: _locality,
              enabled: !_busy,
              maxLength: 120,
              decoration: const InputDecoration(
                labelText: 'Neighbourhood or locality',
                counterText: '',
                hintText: 'e.g. Kadri',
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter a locality'
                  : null,
              onChanged: (_) {
                if (_venue != null) setState(() => _venue = null);
              },
            ),
            const SizedBox(height: 8),
            _choice(
              Icons.place_outlined,
              'Preferred venue',
              _venue?.name ?? 'Any venue',
              _chooseVenue,
            ),
            const SizedBox(height: 8),
            _choice(
              Icons.calendar_today_outlined,
              'Preferred date',
              DateFormat('EEE, d MMM yyyy').format(_date),
              _chooseDate,
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _chooseTime(true),
                  icon: const Icon(Icons.schedule_rounded, size: 16),
                  label: Text('From ${_from.format(context)}'),
                ),
                OutlinedButton(
                  onPressed: _busy ? null : () => _chooseTime(false),
                  child: Text('To ${_to.format(context)}'),
                ),
              ],
            ),
            if (_endDaySpan > 0)
              Text(
                'Ends ${DateFormat('EEE, d MMM').format(DateTime(_date.year, _date.month, _date.day + _endDaySpan))}.',
              ),
            const SizedBox(height: 8),
            TextFormField(
              key: const ValueKey('alert-budget'),
              controller: _budget,
              enabled: !_busy,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Maximum price',
                prefixText: '₹ ',
              ),
              validator: (_) =>
                  _paise == null ? 'Enter a valid price in rupees.' : null,
            ),
            const SizedBox(height: 10),
            Text('Delivery channels', style: type(14, weight: 800)),
            ChannelChoices(
              values: _channels,
              onChanged: _busy
                  ? null
                  : (values) => setState(() => _channels = values),
            ),
            if (_error != null)
              Text(
                _error!,
                style: type(12, color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save alert'),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _choice(
    IconData icon,
    String label,
    String value,
    VoidCallback action,
  ) => CustomerSurface(
    child: ListTile(
      leading: Icon(icon),
      title: Text(label, style: type(11, weight: 800)),
      subtitle: Text(value, style: type(14, weight: 750)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: _busy ? null : action,
    ),
  );
}

class _AlertVenuePicker extends ConsumerStatefulWidget {
  const _AlertVenuePicker({required this.category, required this.locality});
  final String category, locality;
  @override
  ConsumerState<_AlertVenuePicker> createState() => _AlertVenuePickerState();
}

class _AlertVenuePickerState extends ConsumerState<_AlertVenuePicker> {
  int _page = 1;
  String _query = '';
  late Future<CustomerPage<NamedChoice>> _venues;

  @override
  void initState() {
    super.initState();
    _venues = _fetch();
  }

  Future<CustomerPage<NamedChoice>> _fetch() => ref
      .read(customerRepositoryProvider)
      .alertVenues(widget.category, widget.locality, _query, _page);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: SizedBox(
      height: MediaQuery.sizeOf(context).height * .56,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                labelText: 'Search venues',
                prefixIcon: Icon(Icons.search),
              ),
              onSubmitted: (value) => setState(() {
                _query = value.trim();
                _page = 1;
                _venues = _fetch();
              }),
            ),
          ),
          ListTile(
            title: const Text('Any venue'),
            onTap: () => Navigator.pop(context, (id: '', name: 'Any venue')),
          ),
          Expanded(
            child: FutureBuilder<CustomerPage<NamedChoice>>(
              future: _venues,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const MarketLoading();
                }
                if (snapshot.hasError) {
                  return MarketStatus(
                    title: 'Venues couldn’t load',
                    detail: marketError(snapshot.error),
                    action: 'Try again',
                    onAction: () => setState(() => _venues = _fetch()),
                  );
                }
                final data = snapshot.data!;
                return ListView(
                  children: [
                    for (final venue in data.items)
                      ListTile(
                        title: Text(venue.name),
                        onTap: () => Navigator.pop(context, venue),
                      ),
                    if (data.items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No venues match this search.'),
                      ),
                    if (_page > 1 || data.next != null)
                      Wrap(
                        children: [
                          if (_page > 1)
                            TextButton(
                              onPressed: () => setState(() {
                                _page--;
                                _venues = _fetch();
                              }),
                              child: const Text('Previous'),
                            ),
                          if (data.next != null)
                            TextButton(
                              onPressed: () => setState(() {
                                _page = data.next!;
                                _venues = _fetch();
                              }),
                              child: const Text('Next'),
                            ),
                        ],
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
