String normalizeArabicSearch(String input) {
  return input
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
      .replaceAll('\u0640', '')
      .replaceAll(RegExp(r'[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp(r'\s+'), ' ');
}

String normalizeEnglishSearch(String input) {
  return input.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
}

/// Returns 0 when [normalizedQuery] matches the start of the full name,
/// 1 when it matches the start of a later word, and -1 for a mid-word or
/// missing match. Both inputs must already be normalized.
int prefixSearchRank(String normalizedName, String normalizedQuery) {
  if (normalizedQuery.isEmpty) {
    return -1;
  }
  if (normalizedName.startsWith(normalizedQuery)) {
    return 0;
  }
  final List<String> words = normalizedName.split(' ');
  for (final String word in words.skip(1)) {
    if (word.startsWith(normalizedQuery)) {
      return 1;
    }
  }
  return -1;
}
