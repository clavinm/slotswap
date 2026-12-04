import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'fixtures.dart';

typedef PreviewDiscovery = ({
  String area,
  Category? category,
  int searchRequests,
});

final previewDiscoveryProvider =
    NotifierProvider<PreviewDiscoveryController, PreviewDiscovery>(
      PreviewDiscoveryController.new,
    );

class PreviewDiscoveryController extends Notifier<PreviewDiscovery> {
  @override
  PreviewDiscovery build() =>
      (area: 'Mangaluru', category: null, searchRequests: 0);

  void chooseArea(String area) {
    state = (
      area: area,
      category: state.category,
      searchRequests: state.searchRequests,
    );
  }

  void browse(Category? category) {
    state = (
      area: state.area,
      category: category,
      searchRequests: state.searchRequests,
    );
  }

  void search() {
    state = (
      area: state.area,
      category: null,
      searchRequests: state.searchRequests + 1,
    );
  }
}

final savedVenuesProvider = NotifierProvider<SavedVenues, Set<Venue>>(
  SavedVenues.new,
);

class SavedVenues extends Notifier<Set<Venue>> {
  @override
  Set<Venue> build() => const {};

  void toggle(Venue venue) {
    final updated = {...state};
    if (!updated.add(venue)) updated.remove(venue);
    state = Set.unmodifiable(updated);
  }
}

final latestReceiptProvider = NotifierProvider<LatestReceipt, PreviewReceipt?>(
  LatestReceipt.new,
);

class LatestReceipt extends Notifier<PreviewReceipt?> {
  @override
  PreviewReceipt? build() => null;

  void remember(PreviewReceipt receipt) => state = receipt;
}
