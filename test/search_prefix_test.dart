import 'package:flutter_test/flutter_test.dart';
import 'package:hypertension_reminder/data/catalog/search_normalizer.dart';

void main() {
  test('English autocomplete matches name and word prefixes only', () {
    final String query = normalizeEnglishSearch('ta');

    expect(prefixSearchRank(normalizeEnglishSearch('Tahor'), query), 0);
    expect(prefixSearchRank(normalizeEnglishSearch('Pioglitazone'), query), -1);
    expect(
      prefixSearchRank(normalizeEnglishSearch('Sodium Valproate'), 'val'),
      1,
    );
  });

  test('Arabic autocomplete keeps normalized prefix matching', () {
    final String query = normalizeArabicSearch('أم');

    expect(prefixSearchRank(normalizeArabicSearch('املور'), query), 0);
    expect(prefixSearchRank(normalizeArabicSearch('داباغليفلوزين'), query), -1);
  });
}
