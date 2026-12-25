import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_failure.dart';
import '../../shared/design.dart';
import '../../shared/ticket_refresh_indicator.dart';
import '../../shared/motion.dart';
import '../auth/auth_session.dart';
import '../checkout/cart_review.dart';
import '../../core/networking/api_client.dart';
import '../customer/customer_data.dart';
import '../discovery/market_widgets.dart';
import '../discovery/marketplace.dart';
import 'live_venue_data.dart';
import 'live_venue_screen.dart';
import 'venue_live_updates.dart';

class LiveSlotRoute extends ConsumerWidget {
  const LiveSlotRoute({
    super.key,
    required this.venueKey,
    required this.onBack,
    this.date,
  });
  final VenueKey venueKey;
  final DateTime? date;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(venueDetailsProvider(venueKey));
    final venue = result.value;
    if (venue != null) {
      return LiveSlotScreen(
        venue: venue,
        date: venue.initialDate(date),
        preferredSlot: venueKey.slot,
        onBack: onBack,
      );
    }
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: onBack),
        title: const Text('Choose a time'),
      ),
      body: result.hasError
          ? MarketStatus(
              title: 'Times couldn’t load',
              detail: marketError(result.error),
              action: 'Try again',
              onAction: () => ref.invalidate(venueDetailsProvider(venueKey)),
            )
          : const Padding(padding: EdgeInsets.all(20), child: MarketLoading()),
    );
  }
}

class LiveSlotScreen extends ConsumerStatefulWidget {
  const LiveSlotScreen({
    super.key,
    required this.venue,
    required this.date,
    required this.preferredSlot,
    required this.onBack,
  });
  final LiveVenue venue;
  final DateTime date;
  final String? preferredSlot;
  final VoidCallback onBack;
  @override
  ConsumerState<LiveSlotScreen> createState() => _LiveSlotState();
}

class _LiveSlotState extends ConsumerState<LiveSlotScreen> {
  late final AppLifecycleListener _lifecycle;
  late DateTime _date = widget.date;
  late DateTime _today = widget.venue.today;
  late DateTime _lastDate = widget.venue.lastDate;
  String? _service, _resource, _notice;
  LiveSlot? _selection;
  String? _initialSlot;
  int? _nextPage;
  List<LiveSlot> _slots = [];
  CancelToken? _request;
  Object? _error;
  bool _loading = true;
  bool _adding = false;
  bool _reserving = false;
  bool _appendFailed = false;
  bool _refreshPending = false;
  bool _active = true;
  final _scroll = ScrollController();
  StreamSubscription<void>? _stream;
  Timer? _debounce, _deadline, _retry;

  LiveVenue get venue => widget.venue;

  @override
  void initState() {
    super.initState();
    _initialSlot = widget.preferredSlot;
    _lifecycle = AppLifecycleListener(onStateChange: _lifecycleChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_active) return;
      _connect();
      unawaited(_load());
    });
  }

  void _lifecycleChanged(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_active) {
      _active = true;
      _connect();
      unawaited(_load());
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _active = false;
      _disconnect();
    }
  }

  void _connect() {
    _stream ??= ref.read(venueLiveUpdatesProvider)().listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 250), _invalidate);
    });
  }

  void _disconnect() {
    _stream?.cancel();
    _stream = null;
    _debounce?.cancel();
    _deadline?.cancel();
    _retry?.cancel();
    _refreshPending = false;
  }

  void _invalidate() {
    if (!mounted || !_active) return;
    if (_request != null) {
      _refreshPending = true;
      return;
    }
    unawaited(_load());
  }

  Future<bool> _load({bool append = false}) async {
    if (!mounted || !_active) return false;
    final page = append ? _nextPage : 1;
    if (page == null) return false;
    final previous = _selection;
    final preferred = _initialSlot ?? previous?.id;
    final query = (
      id: venue.id,
      branch: venue.branch.id,
      date: _date,
      service: _service,
      resource: _resource,
      preferred: append ? _pagePriority : preferred,
    );
    _request?.cancel();
    _retry?.cancel();
    final cancel = CancelToken();
    _request = cancel;
    setState(() {
      _error = null;
      _loading = !append;
      _adding = append;
    });
    try {
      final result = await ref
          .read(venueRepositoryProvider)
          .slots(query, cancel, page: page);
      if (!mounted || _request != cancel) return false;
      _pagePriority = query.preferred;
      final values = {
        if (append)
          for (final slot in _slots) slot.id: slot,
        for (final slot in result.items) slot.id: slot,
      };
      final slots = values.values.toList()
        ..sort((a, b) {
          final time = a.startsAt.compareTo(b.startsAt);
          return time == 0 ? a.id.compareTo(b.id) : time;
        });
      final updated = preferred == null ? null : values[preferred];
      setState(() {
        _slots = slots;
        _nextPage = result.nextPage;
        _today = result.today;
        _lastDate = result.lastDate;
        _initialSlot = null;
        if (preferred != null && updated?.quote == null) {
          _selection = null;
          _notice = 'That time is unavailable. Choose another opening.';
        } else if (previous != null && previous.quote != updated?.quote) {
          _selection = null;
          _notice = 'The price changed. Select the time again to accept the new price.';
        } else {
          _selection = updated;
        }
      });
      _scheduleRefresh(result.observedAt, slots);
      return true;
    } catch (error) {
      if (mounted && _request == cancel) {
        setState(() {
          _error = error;
          _appendFailed = append;
        });
        if (!append &&
            error is ApiFailure &&
            error.kind == ApiFailureKind.invalidInput) {
          final local = marketLocalTime(DateTime.now(), venue.timezone);
          final today = DateTime(local.year, local.month, local.day);
          if (_date.isBefore(today)) {
            _retry = Timer(Duration.zero, () => _change(date: today));
          }
        }
      }
      return false;
    } finally {
      if (mounted && _request == cancel) {
        _request = null;
        setState(() {
          _loading = false;
          _adding = false;
        });
        if (_refreshPending) {
          _refreshPending = false;
          _invalidate();
        }
      }
    }
  }

  String? _pagePriority;

  void _scheduleRefresh(DateTime observedAt, List<LiveSlot> slots) {
    _deadline?.cancel();
    if (!_active) return;
    final points = [
      for (final slot in slots) ...[
        slot.startsAt,
        slot.quote?.cutoff,
        slot.quote?.nextPrice,
      ],
    ];
    Duration? delay;
    for (final point in points.whereType<DateTime>()) {
      final delta = point.difference(observedAt);
      if (delta > Duration.zero && (delay == null || delta < delay)) {
        delay = delta;
      }
    }
    if (delay != null) {
      _deadline = Timer(delay + const Duration(milliseconds: 150), _invalidate);
    }
  }

  void _change({
    DateTime? date,
    String? service,
    String? resource,
    bool selectingFilter = false,
  }) {
    _debounce?.cancel();
    _deadline?.cancel();
    _refreshPending = false;
    setState(() {
      if (date != null) _date = date;
      if (selectingFilter) {
        _service = service;
        _resource = resource;
      }
      _selection = null;
      _initialSlot = null;
      _notice = null;
      _slots = [];
      _nextPage = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    unawaited(_load());
  }

  Future<void> _calendar() async {
    final date = await showDatePicker(
      context: context,
      firstDate: _today,
      lastDate: _lastDate,
      initialDate: _date.isBefore(_today) ? _today : _date,
      currentDate: _today,
    );
    if (mounted && date != null && date != _date) _change(date: date);
  }

  Future<void> _reserve() async {
    final selected = _selection;
    final quote = selected?.quote;
    if (selected == null ||
        quote == null ||
        _loading ||
        _adding ||
        _reserving ||
        _error != null) {
      return;
    }
    setState(() {
      _reserving = true;
      _notice = null;
    });
    try {
      var user = ref.read(authSessionProvider).value;
      if (user == null) {
        await context.push('/booking-sign-in');
        if (!mounted) return;
        user = ref.read(authSessionProvider).value;
      }
      if (user == null ||
          _selection?.id != selected.id ||
          _selection?.quote != quote) {
        return;
      }
      if (user.role == 'ADMIN') {
        setState(() => _notice = 'Use a personal booking account to reserve.');
        return;
      }
      final cart = await ref
          .read(apiClientProvider)
          .post(
            '/api/cart',
            {
              'action': 'select',
              'slotId': selected.id,
              if (quote.dealId != null) 'dealId': quote.dealId,
            },
            (j) => j as CartJson,
            authenticated: true,
          );
      if (!mounted || ref.read(authSessionProvider).value?.id != user.id) {
        return;
      }
      final id = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => CartReview(initial: cart, expectedPrice: quote.price),
        ),
      );
      if (!mounted || id == null) return;
      ref.invalidate(bookingHistoryProvider);
      if (ref.read(authSessionProvider).value?.id == user.id) {
        await context.push('/reservation/$id');
      }
    } on ApiFailure catch (issue) {
      if (!mounted) return;
      if (issue.kind == ApiFailureKind.conflict ||
          issue.kind == ApiFailureKind.notFound) {
        setState(() {
          _selection = null;
          _notice = switch (issue.code) {
            'PRICE_CHANGED' => 'The price changed. Select the time again to accept the new price.',
            'DEAL_UNAVAILABLE' =>
              'That offer ended. Review the current price before selecting.',
            _ => 'That time is unavailable. Choose another opening.',
          };
        });
        await _load();
      } else {
        setState(() => _notice = issue.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _notice = 'Could not open checkout. Try again.');
      }
    } finally {
      if (mounted) setState(() => _reserving = false);
    }
  }

  @override
  void dispose() {
    _active = false;
    _disconnect();
    _lifecycle.dispose();
    _request?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = _selection;
    final quote = selected?.quote;
    final ready =
        quote != null && !_loading && !_adding && !_reserving && _error == null;
    final days =
        <DateTime>{
              for (var n = 0; n < 7; n++)
                DateTime(_date.year, _date.month, _date.day + n),
              ...venue.dates,
            }
            .where((day) => !day.isBefore(_today) && !day.isAfter(_lastDate))
            .toList()
          ..sort();
    final groups = [
      for (final period in _DayPart.values)
        _slots
            .where(
              (slot) => period.matches(
                marketLocalTime(slot.startsAt, venue.timezone).hour,
              ),
            )
            .toList(),
    ];
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(onPressed: widget.onBack),
        title: const Text('Choose a time'),
        actions: [
          IconButton(
            tooltip: 'Refresh times',
            onPressed: _loading || _adding ? null : _invalidate,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: TicketRefreshIndicator(
        onRefresh: () async {
          await _load();
        },
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
          children: [
            Text(venue.name, style: type(25, weight: 800)),
            const SizedBox(height: 3),
            Text(
              '${venue.branch.locality} · ${marketLocalTime(DateTime.now(), venue.timezone).timeZoneName}',
              style: type(13, color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('EEEE, d MMMM').format(_date),
                    style: type(17, weight: 800),
                  ),
                ),
                IconButton(
                  tooltip: 'Open calendar',
                  onPressed: _calendar,
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
              ],
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: 8,
                children: [
                  for (final day in days)
                    ChoiceChip(
                      chipAnimationStyle: chipMotion(context),
                      label: Text(
                        day == _today
                            ? 'Today'
                            : day == _today.add(const Duration(days: 1))
                            ? 'Tomorrow'
                            : DateFormat('EEE d').format(day),
                      ),
                      selected: day == _date,
                      showCheckmark: false,
                      onSelected: day == _date
                          ? null
                          : (_) => _change(date: day),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                if (venue.resources.length > 1)
                  OutlinedButton.icon(
                    onPressed: () => _filter(false),
                    icon: const Icon(Icons.meeting_room_outlined, size: 17),
                    label: Text(
                      venue.resources
                              .where((item) => item.id == _resource)
                              .firstOrNull
                              ?.name ??
                          'All resources',
                    ),
                  ),
                if (venue.services.length > 1)
                  OutlinedButton.icon(
                    onPressed: () => _filter(true),
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: Text(
                      venue.services
                              .where((item) => item.id == _service)
                              .firstOrNull
                              ?.name ??
                          'All services',
                    ),
                  ),
              ],
            ),
            if (_notice case final notice?)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Semantics(
                  liveRegion: true,
                  child: Text(notice, style: type(13, color: colors.primary)),
                ),
              ),
            if (_loading && _slots.isEmpty)
              const MarketLoading(
                layout: LoadingLayout.slots,
                label: 'Loading appointment times',
              ),
            if (_loading && _slots.isNotEmpty)
              const LinearProgressIndicator(semanticsLabel: 'Refreshing times'),
            if (_error case final error?)
              MarketStatus(
                title: 'Times couldn’t load',
                detail: marketError(error),
                action: 'Try again',
                onAction: () => _load(append: _appendFailed),
              ),
            if (!_loading && _error == null && _slots.isEmpty)
              const MarketStatus(
                title: 'No times on this date',
                detail: 'Try another date or change the filters.',
              ),
            if (_slots.isNotEmpty) _Timeline(groups),
            for (final (index, group) in groups.indexed)
              if (group.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  _DayPart.values[index].label,
                  style: type(19, weight: 800),
                ),
                const SizedBox(height: 7),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const gap = 9.0;
                    final columns =
                        constraints.maxWidth < 280 ||
                            MediaQuery.textScalerOf(context).scale(14) > 19
                        ? 1
                        : (constraints.maxWidth < 540 ? 2 : 3);
                    final width =
                        (constraints.maxWidth - (columns - 1) * gap) / columns;
                    return Wrap(
                      spacing: gap,
                      runSpacing: gap,
                      children: [
                        for (final slot in group)
                          SizedBox(
                            key: ValueKey(slot.id),
                            width: width,
                            child: _SlotTile(
                              slot: slot,
                              timezone: venue.timezone,
                              selected: selected?.id == slot.id,
                              onSelect:
                                  slot.quote == null ||
                                      _loading ||
                                      _error != null
                                  ? null
                                  : () {
                                      if (selected?.id == slot.id) return;
                                      selectionFeedback(context);
                                      setState(() {
                                        _selection = slot;
                                        _notice = null;
                                      });
                                    },
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ],
            if (_nextPage != null && _error == null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton(
                  onPressed: _adding || _loading
                      ? null
                      : () => _load(append: true),
                  child: Text(_adding ? 'Loading times…' : 'Load more times'),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: VenueDock(
        title: quote == null ? 'Select a time' : marketMoney(quote.price),
        subtitle: selected == null
            ? 'Your appointment'
            : '${DateFormat('h:mm a').format(marketLocalTime(selected.startsAt, venue.timezone))} · ${selected.resource}',
        details: selected == null
            ? null
            : '${venue.name} · ${DateFormat('EEE, d MMM').format(marketLocalTime(selected.startsAt, venue.timezone))} · ${selected.endsAt.difference(selected.startsAt).inMinutes} min${quote != null && quote.original > quote.price ? '\nSlot price ${marketMoney(quote.original)} · Saving ${marketMoney(quote.original - quote.price)}' : ''}',
        action: _reserving ? 'Opening review…' : 'Review booking',
        onPressed: ready ? _reserve : null,
      ),
    );
  }

  Future<void> _filter(bool service) async {
    final values = service
        ? widget.venue.services.map((item) => (id: item.id, name: item.name))
        : widget.venue.resources.map((item) => (id: item.id, name: item.name));
    final current = service ? _service : _resource;
    final selected = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      sheetAnimationStyle: sheetMotion(context),
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            ListTile(
              title: Text(service ? 'All services' : 'All resources'),
              selected: current == null,
              onTap: () => Navigator.pop(context, ''),
            ),
            for (final item in values)
              ListTile(
                title: Text(item.name),
                selected: current == item.id,
                onTap: () => Navigator.pop(context, item.id),
              ),
          ],
        ),
      ),
    );
    if (!mounted ||
        selected == null ||
        (selected.isEmpty ? null : selected) == current) {
      return;
    }
    final value = selected.isEmpty ? null : selected;
    _change(
      service: service ? value : _service,
      resource: service ? _resource : value,
      selectingFilter: true,
    );
  }
}

enum _DayPart {
  morning('Morning'),
  afternoon('Afternoon'),
  evening('Evening');

  const _DayPart(this.label);
  final String label;
  bool matches(int hour) =>
      this ==
      (hour < 12
          ? morning
          : hour < 17
          ? afternoon
          : evening);
}

class _Timeline extends StatelessWidget {
  const _Timeline(this.groups);
  final List<List<LiveSlot>> groups;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final open = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xff9ad5b8)
        : const Color(0xff176b4a);
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.outlineVariant),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Day at a glance', style: type(14, weight: 800)),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, group) in groups.indexed)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _DayPart.values[index].label,
                          style: type(11, weight: 800),
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: Row(
                            children: [
                              if (group.isEmpty)
                                Expanded(
                                  child: Container(
                                    height: 6,
                                    color: colors.outlineVariant,
                                  ),
                                ),
                              for (final slot in group)
                                Expanded(
                                  child: Container(
                                    height: 6,
                                    color: slot.quote != null
                                        ? open
                                        : colors.outlineVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${group.where((slot) => slot.quote != null).length} open',
                          style: type(11, color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({
    required this.slot,
    required this.timezone,
    required this.selected,
    this.onSelect,
  });
  final LiveSlot slot;
  final String timezone;
  final bool selected;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final quote = slot.quote;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final open = dark ? const Color(0xff9ad5b8) : const Color(0xff176b4a);
    final time = DateFormat('h:mm a')
        .format(marketLocalTime(slot.startsAt, timezone));
    final stateColor = quote == null ? colors.onSurfaceVariant : open;
    return Semantics(
      button: true,
      selected: selected,
      enabled: onSelect != null,
      child: AnimatedContainer(
        duration: motionDuration(context, responseMotion),
        decoration: BoxDecoration(
          color: selected ? colors.primaryContainer : colors.surface,
          border: Border.all(
            color: selected ? colors.primary : colors.outlineVariant,
            width: selected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(13),
            onTap: onSelect,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(time, style: type(17, weight: 800))),
                      if (selected)
                        Icon(
                          Icons.check_circle_rounded,
                          color: colors.primary,
                          size: 18,
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    slot.resource,
                    style: type(12, color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 5),
                  if (quote != null)
                    Wrap(
                      spacing: 5,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        QuoteAmount(quote.price, style: type(15, weight: 800)),
                        if (quote.price < quote.original)
                          Text(
                            marketMoney(quote.original),
                            style: type(
                              11,
                              color: colors.onSurfaceVariant,
                            ).copyWith(decoration: TextDecoration.lineThrough),
                          ),
                      ],
                    ),
                  Text(
                    selected
                        ? 'Selected'
                        : quote != null && quote.discount > 0
                        ? '${quote.discount}% off'
                        : slot.state.label,
                    style: type(11, weight: 800, color: stateColor),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
