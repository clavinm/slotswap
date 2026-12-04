import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/networking/api_failure.dart';
import 'customer_data.dart';
import '../../shared/motion.dart';

final _favouriteBatch = Provider<_FavouriteBatch>((ref) {
  final customer = ref.watch(customerIdProvider);
  final batch = _FavouriteBatch(
    ref.watch(customerRepositoryProvider),
    () => ref.mounted && ref.read(customerIdProvider) == customer,
  );
  return batch;
});

final favouriteProvider = FutureProvider.autoDispose.family<bool, String>((
  ref,
  id,
) {
  if (ref.watch(customerIdProvider) == null) return false;
  return ref.watch(_favouriteBatch).lookup(id);
}, retry: (_, _) => null);

class _FavouriteBatch {
  _FavouriteBatch(this.repository, this.current);
  final CustomerRepository repository;
  final bool Function() current;
  final _queued = <String, Completer<bool>>{};
  Timer? _timer;

  Future<bool> lookup(String id) {
    _timer ??= Timer(const Duration(milliseconds: 20), _flush);
    return _queued.putIfAbsent(id, Completer<bool>.new).future;
  }

  Future<void> _flush() async {
    _timer = null;
    final queued = Map.of(_queued);
    _queued.clear();
    while (queued.isNotEmpty) {
      final ids = queued.keys.take(50).toList();
      try {
        if (!current()) throw const ApiFailure(ApiFailureKind.cancelled);
        final saved = await repository.savedIds(ids);
        for (final id in ids) {
          queued.remove(id)!.complete(current() && saved.contains(id));
        }
      } catch (error, stack) {
        for (final id in ids) {
          queued.remove(id)!.completeError(error, stack);
        }
      }
    }
  }
}

final _favouriteChanges =
    NotifierProvider<_FavouriteChanges, Map<String, bool>>(
      _FavouriteChanges.new,
    );

class _FavouriteChanges extends Notifier<Map<String, bool>> {
  @override
  Map<String, bool> build() {
    ref.watch(customerIdProvider);
    return {};
  }

  Future<void> change(String venue, bool saved) async {
    final id = ref.read(customerIdProvider);
    if (id == null || state.containsKey(venue)) return;
    state = {...state, venue: saved};
    try {
      await ref.read(customerRepositoryProvider).save(venue, saved);
      if (!ref.mounted || ref.read(customerIdProvider) != id) return;
      ref.invalidate(savedListProvider);
    } finally {
      if (ref.mounted && ref.read(customerIdProvider) == id) {
        try {
          await ref.refresh(favouriteProvider(venue).future).then<void>((_) {});
        } catch (_) {
          // A subsequent tap or refresh can retry the status check.
        }
        if (ref.mounted && ref.read(customerIdProvider) == id) {
          state = {...state}..remove(venue);
        }
      }
    }
  }
}

class FavouriteButton extends ConsumerWidget {
  const FavouriteButton(this.id, {super.key, this.knownSaved, this.style});
  final String id;
  final bool? knownSaved;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final customer = ref.watch(customerIdProvider);
    final current = ref.watch(favouriteProvider(id));
    final pending = ref.watch(_favouriteChanges.select((state) => state[id]));
    final saved =
        pending ??
        (current.isReloading ? null : current.value) ??
        knownSaved ??
        false;
    return IconButton(
      tooltip: saved ? 'Remove saved venue' : 'Save venue',
      style: style,
      icon: AnimatedSwitcher(
        duration: motionDuration(context, responseMotion),
        switchInCurve: motionCurve,
        transitionBuilder: (child, animation) =>
            ScaleTransition(scale: animation, child: child),
        child: Icon(
          saved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          key: ValueKey(saved),
          size: 21,
        ),
      ),
      onPressed:
          pending != null ||
              (customer != null && current.isLoading && knownSaved == null)
          ? null
          : () async {
              if (customer == null) {
                if (context.mounted) await context.push('/booking-sign-in');
                return;
              }
              try {
                final original = current.hasError && knownSaved == null
                    ? await ref.refresh(favouriteProvider(id).future)
                    : saved;
                if (!context.mounted ||
                    ref.read(customerIdProvider) != customer) {
                  return;
                }
                selectionFeedback(context);
                await ref
                    .read(_favouriteChanges.notifier)
                    .change(id, !original);
              } catch (error) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      error is ApiFailure
                          ? error.message
                          : 'Could not update saved venues.',
                    ),
                  ),
                );
              }
            },
    );
  }
}
