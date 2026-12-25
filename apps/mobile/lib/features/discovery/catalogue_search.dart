import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_campaign.dart';
import 'category_art.dart';
import 'market_widgets.dart';

import '../../shared/design.dart';
import '../../shared/motion.dart';

bool _nearWord(String typed, String word) {
  if (typed == word) return true;
  if (typed.length < 4 || (typed.length - word.length).abs() > 1) return false;
  var i = 0;
  while (i < typed.length && i < word.length && typed[i] == word[i]) {
    i++;
  }
  if (typed.length == word.length) {
    if (typed.substring(i + 1) == word.substring(i + 1)) return true;
    return i + 1 < typed.length &&
        typed[i] == word[i + 1] &&
        typed[i + 1] == word[i] &&
        typed.substring(i + 2) == word.substring(i + 2);
  }
  return typed.length > word.length
      ? typed.substring(i + 1) == word.substring(i)
      : typed.substring(i) == word.substring(i + 1);
}

/// Prioritize prefix and literal matches. Offer a one-letter correction only
/// when the customer can select a known catalogue name explicitly.
List<String> catalogueSuggestions(String input, Iterable<String> names) {
  final q = input.trim().toLowerCase();
  if (q.isEmpty) return [];
  final words = q.split(RegExp(r'\s+'));
  final groups = [<String>[], <String>[], <String>[]];
  for (final name in names.toSet()) {
    final label = name.toLowerCase();
    if (label == q) continue;
    if (label.startsWith(q)) {
      groups[0].add(name);
      continue;
    }
    if (words.every(label.contains)) {
      groups[1].add(name);
      continue;
    }
    final parts = label.split(RegExp(r'\s+'));
    if (words.every(
      (term) =>
          label.contains(term) || parts.any((word) => _nearWord(term, word)),
    )) {
      groups[2].add(name);
    }
  }
  return groups.expand((group) => group).take(5).toList();
}

/// Suggestions come from the current catalogue. Submitted queries stay in this
/// device’s memory unless the customer enables local history.
class CatalogueSearch extends StatefulWidget {
  const CatalogueSearch({
    super.key,
    required this.controller,
    required this.focus,
    required this.options,
    required this.onChanged,
    required this.onSubmitted,
    required this.hint,
    this.sharedEntry = false,
    this.onVoice,
    this.suggest,
    this.onSuggestion,
    this.discover,
  });
  final TextEditingController controller;
  final FocusNode focus;
  final Iterable<String> options;
  final ValueChanged<String> onChanged;
  final void Function(String, bool) onSubmitted;
  final VoidCallback? onSuggestion;
  final Future<List<({String title, List<String> labels})>> Function()?
  discover;
  final String hint;
  final bool sharedEntry;
  final Future<String?> Function()? onVoice;
  final Future<List<({String label, String? category})>> Function(String)?
  suggest;

  @override
  State<CatalogueSearch> createState() => _CatalogueSearchState();
}

class _CatalogueSearchState extends State<CatalogueSearch> {
  static const _historyKey = 'slotswap.catalogue.searches.v1';
  static const _rememberKey = 'slotswap.catalogue.remember.v1';
  bool rememberDevice = false;
  SharedPreferencesAsync get _preferences => SharedPreferencesAsync();
  final recent = <String>[];
  final categories = <String, String?>{};
  final known = <String>{};
  bool keyboardSelecting = false;
  bool hasOptions = false;
  bool _historyChanged = false;

  @override
  void initState() {
    super.initState();
    _rememberOptions();
    _restore();
  }

  @override
  void didUpdateWidget(CatalogueSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _rememberOptions();
  }

  Future<void> _restore() async {
    try {
      final enabled = await _preferences.getBool(_rememberKey) ?? false;
      final saved = enabled
          ? await _preferences.getStringList(_historyKey)
          : null;
      if (mounted && !_historyChanged) {
        setState(() {
          rememberDevice = enabled;
          if (saved != null) recent.addAll(saved.take(5));
        });
      }
    } on Object catch (_) {
      // A search is usable when local storage is unavailable.
    }
  }

  Future<void> _save() async {
    try {
      if (rememberDevice) {
        await _preferences.setStringList(_historyKey, List.of(recent));
      } else {
        await _preferences.remove(_historyKey);
      }
    } on Object catch (_) {}
  }

  Future<void> _showSuggestions() async {
    widget.focus.unfocus();
    final discovery = widget.discover?.call();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      sheetAnimationStyle: sheetMotion(context),
      builder: (context) => SafeArea(
        top: false,
        child: StatefulBuilder(
          builder: (context, update) => ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            children: [
              SwitchListTile(
                title: const Text('Remember searches on this device'),
                value: rememberDevice,
                onChanged: (enabled) async {
                  _historyChanged = true;
                  update(() {
                    rememberDevice = enabled;
                    if (!enabled) recent.clear();
                  });
                  try {
                    await _preferences.setBool(_rememberKey, enabled);
                    await _save();
                  } on Object catch (_) {}
                },
              ),
              if (recent.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Recent searches',
                        style: type(18, weight: 800),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        _historyChanged = true;
                        update(recent.clear);
                        _save();
                      },
                      child: const Text('Clear history'),
                    ),
                  ],
                ),
                for (final query in recent)
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: Text(
                      query,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () => Navigator.pop(context, query),
                  ),
              ],
              if (discovery != null)
                FutureBuilder(
                  future: discovery,
                  builder: (context, snapshot) {
                    const suffix = {
                      'Popular near you': ' within 5 km',
                      'Popular this weekend': ' this weekend',
                      'Available today': ' today',
                      'Last-minute deals': ' last minute offers',
                    };
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final group
                            in snapshot.data ??
                                <({String title, List<String> labels})>[]) ...[
                          if (group.labels.isNotEmpty)
                            Text(group.title, style: type(18, weight: 800)),
                          Wrap(
                            spacing: 6,
                            children: [
                              for (final label in group.labels)
                                ActionChip(
                                  label: Text(label),
                                  onPressed: () => Navigator.pop(
                                    context,
                                    label + (suffix[group.title] ?? ''),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    );
                  },
                ),
              Text('Suggested searches', style: type(18, weight: 800)),
              const SizedBox(height: 6),
              if (known.isEmpty)
                const Text('Search for a venue, service or neighbourhood.'),
              for (final query in known.take(6))
                ListTile(
                  leading: const Icon(Icons.search),
                  title: Text(
                    query,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.pop(context, query),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || chosen == null) return;
    widget.controller.text = chosen;
    submit(chosen);
  }

  void _rememberOptions() {
    known.addAll(widget.options);
    while (known.length > 120) {
      known.remove(known.first);
    }
  }

  void submit(String input, {bool remember = true}) {
    keyboardSelecting = false;
    final query = input.trim();
    if (remember && rememberDevice && query.isNotEmpty) {
      _historyChanged = true;
      recent.removeWhere((value) => value.toLowerCase() == query.toLowerCase());
      recent.insert(0, query);
      if (recent.length > 5) recent.removeLast();
      _save();
    }
    widget.focus.unfocus();
    widget.onSubmitted(query, !remember);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final field = LayoutBuilder(
      builder: (context, size) => RawAutocomplete<String>(
        textEditingController: widget.controller,
        focusNode: widget.focus,
        optionsBuilder: (value) async {
          final q = value.text.trim().toLowerCase();
          if (q.isEmpty) {
            hasOptions = recent.isNotEmpty;
            return recent;
          }
          final local = catalogueSuggestions(q, [...recent, ...known]);
          hasOptions = local.isNotEmpty;
          if (widget.suggest == null) return local;
          await Future<void>.delayed(const Duration(milliseconds: 200));
          if (!mounted || widget.controller.text.trim().toLowerCase() != q) {
            return <String>[];
          }
          try {
            final matches = await widget.suggest!(q);
            if (!mounted || widget.controller.text.trim().toLowerCase() != q) {
              return <String>[];
            }
            categories
              ..clear()
              ..addEntries(matches.map((m) => MapEntry(m.label, m.category)));
            final options = {
              ...matches.map((m) => m.label),
              ...local,
            }.take(8).toList();
            if (mounted && widget.controller.text.trim().toLowerCase() == q) {
              hasOptions = options.isNotEmpty;
            }
            return options;
          } on Object catch (_) {
            return local;
          }
        },
        onSelected: (value) {
          widget.onSuggestion?.call();
          submit(value);
        },
        fieldViewBuilder: (context, controller, focus, select) => Focus(
          canRequestFocus: false,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                (event.logicalKey == LogicalKeyboardKey.arrowDown ||
                    event.logicalKey == LogicalKeyboardKey.arrowUp)) {
              keyboardSelecting = true;
            }
            return KeyEventResult.ignored;
          },
          child: TextField(
            controller: controller,
            focusNode: focus,
            textInputAction: TextInputAction.search,
            inputFormatters: [LengthLimitingTextInputFormatter(100)],
            onChanged: (text) {
              keyboardSelecting = false;
              widget.onChanged(text);
            },
            onSubmitted: (input) {
              if (keyboardSelecting && hasOptions) {
                select();
              } else {
                submit(input);
              }
              keyboardSelecting = false;
            },
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: widget.sharedEntry
                  ? IconButton(
                      tooltip: 'Close search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => Navigator.maybePop(context),
                    )
                  : Icon(Icons.search_rounded, color: colors.primary),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListenableBuilder(
                    listenable: controller,
                    builder: (_, _) => controller.text.isEmpty
                        ? IconButton(
                            tooltip: 'Search suggestions',
                            onPressed: _showSuggestions,
                            icon: const Icon(Icons.history_rounded),
                          )
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              controller.clear();
                              widget.onChanged('');
                            },
                          ),
                  ),
                  if (widget.onVoice != null)
                    Container(
                      width: 1,
                      height: 20,
                      color: colors.outlineVariant,
                    ),
                  if (widget.onVoice != null)
                    IconButton(
                      tooltip: 'Voice search',
                      icon: Icon(Icons.mic_rounded, color: colors.primary),
                      onPressed: () async {
                        widget.focus.unfocus();
                        final q = await widget.onVoice!();
                        if (mounted && q != null) {
                          controller.text = q;
                          submit(q, remember: false);
                        }
                      },
                    ),
                ],
              ),
              filled: true,
              fillColor: colors.surfaceContainerLow,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 12,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.primary, width: 1.2),
              ),
            ),
          ),
        ),
        optionsViewBuilder: (context, choose, options) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: size.maxWidth,
            child: Material(
              elevation: 2,
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight:
                      (MediaQuery.sizeOf(context).height -
                          MediaQuery.viewInsetsOf(context).bottom) *
                      .68,
                ),
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: [
                    for (final (index, name) in options.indexed)
                      ListTile(
                        selected:
                            index == AutocompleteHighlightedOption.of(context),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: SizedBox.square(
                            dimension: 42,
                            child:
                                marketCategoryPhotos(categories[name] ?? '')
                                    .isNotEmpty
                                ? MarketImage(categories[name]!, identity: name)
                                : CategoryArt(
                                    categories[name] ?? name,
                                    fallback: ColoredBox(
                                      color: colors.surfaceContainerHighest,
                                      child: Icon(
                                        recent.contains(name)
                                            ? Icons.history_rounded
                                            : Icons.place_outlined,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        title: Text(
                          name,
                          style: type(14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(Icons.search_rounded, size: 19),
                        onTap: () => choose(name),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return widget.sharedEntry && !MediaQuery.disableAnimationsOf(context)
        ? Hero(
            tag: homeSearchHero,
            child: Material(type: MaterialType.transparency, child: field),
          )
        : field;
  }
}
