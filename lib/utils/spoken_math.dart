// lib/utils/spoken_math.dart
//
// Sums as people say them, in the four languages of the app: `15% off 80`,
// `half of 30`, `square root of 2`, `die Wurzel aus 2`, `3 fois 4`. They become
// ordinary input; everything else stays as it is.

import '../engine/currency_evaluator.dart';

const _l = 'A-Za-zÀ-ÖØ-öø-ÿ';
RegExp _word(String words) =>
    RegExp('(?<![$_l\\d_])(?:$words)(?![$_l\\d_(])', caseSensitive: false);

/// Words that make a text worth reading. Most input has none.
final _worth = _word(
    'plus|minus|moins|menos|times|multiplied|mal|fois|por|divided|geteilt|'
    'divisé|dividido|entre|power|hoch|puissance|elevado|squared|cubed|quadrat|'
    'carré|cuadrado|root|quadratwurzel|wurzel|racine|raíz|raiz|half|hälfte|moitié|mitad|'
    r'double|twice|doppelte|percent|prozent|pourcent|cent|ciento|off|on|auf|'
    'rabatt|von|de|average|mean|median|sum|durchschnitt|mittelwert|summe|'
    'moyenne|somme|promedio|media|suma|what|calculate|compute|wie|was|combien|'
    'cuánto|cuanto|third|quarter|drittel|viertel|tiers|quart|tercio|cuarto');
final _money = RegExp(
    r'^(.*[\d.)]\s*)([A-Za-z]{3})(\s+(?:to|in|as|nach|en|à|a)\s+|\s*(?:->|→)\s*)([A-Za-z]{3})$');
final _warmth = RegExp(
    r'^\s*([-−+]?\d+(?:[.,]\d+)?)\s*°?\s*([FCfc])(\s+(?:to|in|as|nach|en|à|a)\s+|\s*(?:->|→)\s*)°?\s*([FCKfck])\s*$');

const _operand = r'(\d+(?:[.,]\d+)*%?|[A-Za-z]\w*|\([^()]*\))';
const _of = r'(?:of|von|vom|aus|der|de|del|du|des)';

String _to(String word) => word.trim() == 'in' ? 'in' : 'to';

/// [source] with phrases as formulas. [known] are names with a value, which
/// are never taken for words.
String readPhrases(String source, {Set<String> known = const {}}) {
  if (source.length > 300) return source;
  // `100 usd to eur`
  final money = _money.firstMatch(source);
  if (money != null) {
    final from = money[2]!.toUpperCase(), to = money[4]!.toUpperCase();
    final codes = CurrencyEvaluator.ratesPerUsd;
    if (codes.containsKey(from) &&
        codes.containsKey(to) &&
        !known.contains(money[2]) &&
        !known.contains(money[4])) {
      return '${money[1]}$from ${_to(money[3]!)} $to';
    }
  }
  // `72 F to C` is about the weather and not about farads and coulombs.
  final warmth = _warmth.firstMatch(source);
  if (warmth != null && !known.contains(warmth[2])) {
    String unit(String s) =>
        s.toUpperCase() == 'K' ? 'K' : '°${s.toUpperCase()}';
    return '${warmth[1]} ${unit(warmth[2]!)} ${_to(warmth[3]!)} '
        '${unit(warmth[4]!)}';
  }
  if (!_worth.hasMatch(source)) return source;
  if (_worth.allMatches(source).any((m) => known.contains(m[0]))) return source;

  var s = source;
  void say(String words, String formula) =>
      s = s.replaceAllMapped(_word(words), (_) => formula);
  void between(String words, String sign) => s = s.replaceAllMapped(
      RegExp('(?<=[\\w)%²³!°])\\s+(?:$words)\\s+(?=[-\\w(√])',
          caseSensitive: false),
      (_) => ' $sign ');

  // `what % of 200 is 40` has a rule of its own.
  if (RegExp(r'^\s*(?:what|wie\s?viel|quel|qu[ée])\s+(?:%|percent|prozent|'
          r'pour\s?cent|por\s*ciento)',
          caseSensitive: false)
      .hasMatch(s)) {
    return source;
  }
  s = s
      .replaceFirst(
          RegExp(
              r"^\s*(?:what(?:\s+is|'s|’s)|how\s+much\s+is|calculate|compute|"
              r'was\s+ist|wie\s?viel\s+(?:ist|sind)|berechne|'
              r'combien\s+(?:font|fait)|calcule[rz]?|cu[áa]nto\s+(?:es|son)|'
              r'calcula)\s+(?:the\s+|die\s+|der\s+|das\s+|la\s+|le\s+|el\s+)?',
              caseSensitive: false),
          '')
      .replaceFirst(RegExp(r'\s*\?+\s*$'), '')
      .replaceFirst(
          RegExp(r'^\s*(?:the|die|der|das|la|le|el)\s+(?=[' '$_l' r']{4})',
              caseSensitive: false),
          '');

  s = s.replaceAllMapped(
      RegExp(
          r'(?<=[\d)])\s*(?:percent|per\s+cent|prozent|pour\s?cent|'
          r'por\s?ciento)(?![' '$_l' '])',
          caseSensitive: false),
      (_) => '%');
  const number = r'(\(?\d+(?:[.,]\d+)?\)?)\s*%';
  // `15% off 80`, `20% Rabatt auf 80`
  s = s.replaceAllMapped(
      RegExp(
          '$number\\s+(?:off(?:\\s+(?:of|from))?|discount\\s+on|rabatt\\s+auf|'
          'de\\s+r[ée]duction\\s+sur|de\\s+descuento\\s+(?:en|sobre))\\s+$_operand',
          caseSensitive: false),
      (m) => '(${m[2]} - ${m[1]}%)');
  s = s.replaceAllMapped(
      RegExp('$number\\s+(?:von|vom|de|del|du)\\s+(?=[\\w(])',
          caseSensitive: false),
      (m) => '${m[1]}% of ');

  final list = RegExp(
          '^\\s*(average|mean|median|sum|durchschnitt|mittelwert|summe|moyenne|'
          'médiane|somme|promedio|media|mediana|suma)\\s+$_of\\s+(.+)\$',
          caseSensitive: false)
      .firstMatch(s);
  if (list != null) {
    final items = list[2]!
        .split(RegExp(r'\s*[,;]\s*(?:(?:and|und|et|y)\s+)?|\s+(?:and|und|et|y)\s+'));
    if (items.length > 1 && items.every((i) => i.trim().isNotEmpty)) {
      final name = switch (list[1]!.toLowerCase()) {
        'median' || 'médiane' || 'mediana' => 'median',
        'sum' || 'summe' || 'somme' || 'suma' => 'sum',
        _ => 'mean',
      };
      // `sum(a, b, c, d)` would be one over an index.
      return name == 'sum' ? items.join(' + ') : '$name(${items.join(', ')})';
    }
  }

  s = s
      .replaceAllMapped(
          RegExp(
              '(?:cube\\s+root|kubikwurzel|dritte\\s+wurzel|racine\\s+cubique|'
              'ra[íi]z\\s+c[úu]bica)\\s+$_of\\s+$_operand',
              caseSensitive: false),
          (m) => 'cbrt(${m[1]})')
      .replaceAllMapped(
          RegExp(
              '(?:square\\s+root|root|quadratwurzel|wurzel|racine\\s+carrée|'
              'racine|ra[íi]z\\s+cuadrada|ra[íi]z)\\s+$_of\\s+$_operand',
              caseSensitive: false),
          (m) => 'sqrt(${m[1]})');
  for (final (words, factor) in const [
    ('half|hälfte|moitié|mitad', '1/2'),
    ('double|twice|doppelte|das\\s+doppelte|doble', '2'),
    ('(?:a\\s+|one\\s+|ein\\s+|un\\s+)?(?:third|drittel|tiers|tercio)', '1/3'),
    ('(?:a\\s+|one\\s+|ein\\s+|un\\s+)?(?:quarter|viertel|quart|cuarto)', '1/4'),
  ]) {
    s = s.replaceAllMapped(
        RegExp(
            '(?<![$_l\\d_])(?:$words)\\s+(?:$_of\\s+(?=[\\w(])'
            '${factor == '2' ? '|(?=[\\d(])' : ''})',
            caseSensitive: false),
        (_) => '$factor * ');
  }

  between(
      'to\\s+the\\s+power\\s+(?:of)?|hoch|(?:à\\s+la\\s+)?puissance|elevado\\s+a',
      '^');
  s = s.replaceAll('^ ', '^').replaceAll(' ^', '^');
  s = s
      .replaceAllMapped(
          RegExp(
              '(?<=[\\w)])\\s+(?:squared|zum\\s+quadrat|im\\s+quadrat|au\\s+carré|'
              'al\\s+cuadrado)(?![$_l])',
              caseSensitive: false),
          (_) => '^2')
      .replaceAllMapped(
          RegExp('(?<=[\\w)])\\s+(?:cubed|au\\s+cube|al\\s+cubo)(?![$_l])',
              caseSensitive: false),
          (_) => '^3');
  between(
      'divided\\s+by|geteilt\\s+durch|divisé\\s+par|dividido\\s+(?:por|entre)|entre',
      '/');
  between('times|multiplied\\s+by|mal|fois|multiplicado\\s+por|por', '*');
  between('plus|más', '+');
  between('minus|moins|menos', '-');
  say('minus|moins|menos', '-');
  return s.replaceAll(RegExp(r'(?<=^|[(+*/-]\s?)-\s+(?=\d)'), '-');
}

/// Words side by side that mean nothing here, `what is love`. A product of
/// them is no answer. Empty if there are none.
List<String> unknownWords(String source, bool Function(String) isKnown) {
  final text = source.replaceAll(RegExp(r'"[^"]*"'), '');
  final out = <String>[];
  final words = RegExp('[$_l][$_l\\d_]*').allMatches(text).toList();
  bool unknown(Match m) =>
      m[0]!.length > 1 &&
      !isKnown(m[0]!) &&
      !(m.end < text.length && text[m.end] == '(');
  for (var i = 0; i + 1 < words.length; i++) {
    final a = words[i], b = words[i + 1];
    final gap = text.substring(a.end, b.start);
    if (gap.isEmpty || gap.trim().isNotEmpty) continue;
    if (!unknown(a) || !unknown(b)) continue;
    for (final m in [a, b]) {
      if (!out.contains(m[0])) out.add(m[0]!);
    }
  }
  return out;
}

/// `3 + 4i` with the `I` of the engine. An `i` with a value of its own, one
/// that is a counter, `sum(i, i, 1, 9)`, and the only unknown of an equation
/// stay letters.
String readImaginary(String source, {Set<String> known = const {}}) {
  final unit = RegExp(r'(?<![A-Za-z_.])i(?![A-Za-z_\d(])');
  if (known.contains('i') ||
      !unit.hasMatch(source) ||
      RegExp(r',\s*i\s*[,)]').hasMatch(source)) {
    return source;
  }
  if (RegExp(r'(?<![<>=!])=(?!=)').hasMatch(source) &&
      !RegExp(r'(?<![A-Za-z_])(?!(?:pi|e|i|E|I)(?![A-Za-z_]))[A-Za-z]\w*(?!\w|\()')
          .hasMatch(source)) {
    return source;
  }
  return source.replaceAll(unit, 'I');
}
