import 'food_catalogue.dart';

/// Cleans a raw classifier label for display and search.
///
/// AIY labels are stored either with spaces or underscores. This keeps the
/// readable label, collapses whitespace, and strips a trailing period.
String normalizeFoodLabel(String raw) {
  final cleaned = raw
      .replaceAll('_', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim()
      .replaceFirst(RegExp(r'[.]+$'), '');
  if (cleaned.isEmpty) return cleaned;
  return '${cleaned[0].toUpperCase()}${cleaned.substring(1)}';
}

/// Finds the catalogue food that best matches a classifier label.
///
/// Matching is token based so a label such as "Chicken breast" still maps to
/// "Chicken breast, roasted". A match is returned only when the score is high
/// enough; otherwise callers should fall back to USDA search.
CatalogueFood? matchCatalogueFood(
  Iterable<CatalogueFood> foods,
  String label, {
  double minimumScore = 0.75,
}) {
  final target = _tokens(label);
  if (target.isEmpty) return null;

  CatalogueFood? best;
  var bestScore = 0.0;
  for (final food in foods) {
    final score = _score(target, _tokens(food.name));
    if (score > bestScore) {
      best = food;
      bestScore = score;
    }
  }
  return bestScore >= minimumScore ? best : null;
}

const _stopWords = <String>{
  'a',
  'an',
  'and',
  'baked',
  'boiled',
  'canned',
  'cooked',
  'dry',
  'dried',
  'fat',
  'firm',
  'fresh',
  'grilled',
  'hard',
  'in',
  'of',
  'plain',
  'raw',
  'reduced',
  'roasted',
  'smooth',
  'steamed',
  'the',
  'water',
  'whole',
};

Set<String> _tokens(String value) {
  final tokens = <String>{};
  for (final raw in normalizeFoodLabel(
    value,
  ).toLowerCase().split(RegExp(r'[^a-z0-9]+'))) {
    if (raw.isEmpty || _stopWords.contains(raw)) continue;
    tokens.add(_stem(raw));
  }
  return tokens;
}

String _stem(String token) {
  if (token.length <= 3) return token;
  if (token.endsWith('ies')) return '${token.substring(0, token.length - 3)}y';
  if (token.endsWith('oes')) return token.substring(0, token.length - 2);
  if (token.endsWith('s') && !token.endsWith('ss')) {
    return token.substring(0, token.length - 1);
  }
  return token;
}

double _score(Set<String> label, Set<String> food) {
  if (label.isEmpty || food.isEmpty) return 0;
  if (label.length == food.length && label.containsAll(food)) return 1;
  if (label.every(food.contains)) return 0.9;
  final intersection = label.intersection(food).length;
  final union = label.union(food).length;
  return union == 0 ? 0 : intersection / union;
}
