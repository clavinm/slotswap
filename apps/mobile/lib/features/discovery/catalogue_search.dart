import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/design.dart';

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
/// screen's memory and are discarded when the screen is disposed.
class CatalogueSearch extends StatefulWidget {
  const CatalogueSearch({
    super.key,
    required this.controller,
    required this.focus,
    required this.options,
    required this.onChanged,
    required this.onSubmitted,
    required this.hint,
  });
  final TextEditingController controller;
  final FocusNode focus;
  final Iterable<String> options;
  final ValueChanged<String> onChanged, onSubmitted;
  final String hint;

  @override
  State<CatalogueSearch> createState() => _CatalogueSearchState();
}

class _CatalogueSearchState extends State<CatalogueSearch> {
  final recent = <String>[];
  final known = <String>{};
  bool keyboardSelecting = false;

  @override
  void initState() {
    super.initState();
    _rememberOptions();
  }

  @override
  void didUpdateWidget(CatalogueSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    _rememberOptions();
  }

  void _rememberOptions() {
    known.addAll(widget.options);
    while (known.length > 120) {
      known.remove(known.first);
    }
  }

  void submit(String input) {
    keyboardSelecting = false;
    final query = input.trim();
    if (query.isNotEmpty) {
      recent.removeWhere((value) => value.toLowerCase() == query.toLowerCase());
      recent.insert(0, query);
      if (recent.length > 5) recent.removeLast();
    }
    widget.focus.unfocus();
    widget.onSubmitted(query);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, size) => RawAutocomplete<String>(
        textEditingController: widget.controller,
        focusNode: widget.focus,
        optionsBuilder: (value) {
          final q = value.text.trim().toLowerCase();
          if (q.isEmpty) return recent;
          return catalogueSuggestions(q, [...recent, ...known]);
        },
        onSelected: submit,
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
              if (keyboardSelecting &&
                  catalogueSuggestions(input, [
                    ...recent,
                    ...known,
                  ]).isNotEmpty) {
                select();
              } else {
                submit(input);
              }
              keyboardSelecting = false;
            },
            decoration: InputDecoration(
              hintText: widget.hint,
              prefixIcon: Icon(Icons.search_rounded, color: colors.primary),
              suffixIcon: ListenableBuilder(
                listenable: controller,
                builder: (_, _) => controller.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          controller.clear();
                          widget.onChanged('');
                        },
                      ),
              ),
              filled: true,
              fillColor: colors.surface,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 12,
                horizontal: 14,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: colors.outlineVariant),
              ),
            ),
          ),
        ),
        optionsViewBuilder: (context, choose, options) => Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: size.maxWidth,
            child: Material(
              elevation: 5,
              color: colors.surface,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 192),
                child: ListView(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  children: [
                    for (final (index, name) in options.indexed)
                      ListTile(
                        selected:
                            index == AutocompleteHighlightedOption.of(context),
                        leading: Icon(
                          recent.contains(name)
                              ? Icons.history_rounded
                              : Icons.search,
                          size: 19,
                        ),
                        title: Text(
                          name,
                          style: type(14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const Icon(
                          Icons.north_west_rounded,
                          size: 16,
                        ),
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
  }
}
