import 'package:flutter_test/flutter_test.dart';
import 'package:slotswap_mobile/features/discovery/catalogue_search.dart';

void main() {
  test(
    'search suggests catalogue names for typos and prioritizes prefixes',
    () {
      expect(catalogueSuggestions('tenis', ['Clayline Tennis Club']), [
        'Clayline Tennis Club',
      ]);
      expect(
        catalogueSuggestions('tennis', [
          'Clayline Tennis Club',
          'Tennis court',
        ]),
        ['Tennis court', 'Clayline Tennis Club'],
      );
      expect(catalogueSuggestions('tn', ['Clayline Tennis Club']), isEmpty);
    },
  );
}
