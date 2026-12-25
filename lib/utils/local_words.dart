// lib/utils/local_words.dart
//
// Names of units, currencies, functions and tasks as they are written in
// German, French and Spanish, and with capitals as a phone writes them:
// `180 cm in Fuß`, `100 € en dollars`, `Ableitung von x^3`, `Sinus von 30 Grad`.

import '../engine/calc/calc_units.dart';
import '../engine/currency_evaluator.dart';

const _l = 'A-Za-zÀ-ÖØ-öø-ÿ';
RegExp _re(String p) => RegExp(p, caseSensitive: false);

const _units = {
  'mi': 'meilen?|milles?|millas?', 'ft': 'fuß|fuss|pieds?|pies?', //
  'in': 'zoll|pouces?|pulgadas?', 'yd': 'yardas?',
  'nmi': 'seemeilen?|milles?\\s+marins?|millas?\\s+náuticas?',
  'L': 'litros?', 'mL': 'milliliter|mililitros?', 'gal': 'gallonen?|galon(?:es)?|galón',
  'lb': 'pfund|livres?|libras?', 'oz': 'unzen?|onces?|onzas?',
  't': 'tonnen?|toneladas?', 'g': 'gramm|grammes?|gramos?',
  'kg': 'kilogramm|kilogrammes?|kilogramos?|kilos?',
  'km': 'kilomètres?|kilometres?|kilómetros?|kilometros?',
  'm': 'mètres?|metros?', 'cm': 'zentimeter|centimètres?|centímetros?',
  'mm': 'millimètres?|milímetros?',
  'h': 'stunden?|heures?|horas?', 'min': 'minuten?|minutos?',
  's': 'sekunden?|secondes?|segundos?', 'days': 'tage?n?|jours?|d[ií]as?',
  'weeks': 'wochen?|semaines?|semanas?', 'years': 'jahre?n?|années?|años?',
  'cup': 'tassen?|tasses?|tazas?',
  'tbsp': 'esslöffel|el|cuillères?\\s+à\\s+soupe|cucharadas?',
  'tsp': 'teelöffel|tl|cuillères?\\s+à\\s+café|cucharaditas?',
  'ha': 'hektar|hectáreas?', 'km/h': 'stundenkilometer',
  '°C': 'grad\\s+celsius|degrés?\\s+celsius|grados?\\s+(?:celsius|centígrados)|'
      'degrees?\\s+celsius|celsius',
  '°F': 'grad\\s+fahrenheit|degrés?\\s+fahrenheit|grados?\\s+fahrenheit|'
      'degrees?\\s+fahrenheit|fahrenheit',
};
const _money = {
  'USD': 'us-?dollars?|dollars?|dólar(?:es)?', 'EUR': 'euros?', //
  'CHF': 'franken|francs?\\s+suisses?|francos?\\s+suizos?|swiss\\s+francs?',
  'GBP': 'britische\\s+pfund|pfund\\s+sterling|livres?\\s+sterling|libras?\\s+esterlinas?|'
      'pounds?\\s+sterling|british\\s+pounds?',
  'JPY': 'yen', 'CNY': 'yuan', 'INR': 'rupees?|rupien|roupies?|rupias?',
  'PLN': 'zloty|złoty|zlotys',
};
final _named = [
  for (final table in [_money, _units])
    for (final MapEntry(:key, :value) in table.entries)
      (RegExp('^(?:$value)\$', caseSensitive: false), key)
];

const _words = '[$_l°][$_l°-]*';
final _quantity = _re('(\\d\\s?|[€\$£]\\s?)($_words(?:\\s+(?:celsius|fahrenheit|centígrados|marins?|'
    'náuticas?|suisses?|suizos?|sterling|esterlinas?|à\\s+(?:soupe|café)))?)(?![$_l\\w(])');
final _conversion = _re('^(.*\\d.*?|.*[€\$£].*?)\\s+(to|in|into|as|nach|en|à|a)\\s+'
    '((?:swiss|british|us)?\\s*$_words(?:\\s+(?:celsius|fahrenheit|centígrados|marins?|náuticas?|suisses?|'
    'suizos?|sterling|esterlinas?|pounds?|pfund|francs?|dollars?))?)\\s*\\??\$');

/// The name in the app of a unit or currency in [word], null if it is none or
/// is one already.
String? _name(String word) {
  if (word == 'Grad') return '°';
  if (word == '€' || CalcUnits.byName(word) != null && word.toLowerCase() != 'euro') {
    return null;
  }
  for (final (pattern, name) in _named) {
    if (pattern.hasMatch(word)) return name;
  }
  // `5 Miles to Km`; two letters can be another unit with a capital.
  final small = word.toLowerCase();
  if (small != word &&
      (word.length > 2 || const {'Km', 'Kg', 'Cm'}.contains(word)) &&
      !CurrencyEvaluator.ratesPerUsd.containsKey(word) &&
      CalcUnits.byName(small) != null) {
    return small;
  }
  return null;
}

const _from = '(?:of|von|vom|der|des|de|du|del|d)';
final _tasks = [
  for (final (words, name) in const [
    ('löse|auflösen|résous|résoudre|resuelve|resolver', 'solve'),
    ('ableitung|leite\\s+ab|dérivée|deriver|dériver|derivada|derivar', 'derivative of'),
    ('stammfunktion|integriere|intégrale|intégrer|integrar|integral', 'integral of'),
    ('grenzwert|limes|limite|límite', 'limit of'),
    ('faktorisiere|factoriser|factorise|factorizar|factoriza', 'factor'),
    ('vereinfache|simplifier|simplifie|simplificar|simplifica', 'simplify'),
    ('ausmultiplizieren|développer|développe|desarrollar|expandir', 'expand'),
  ])
    (_re('^(?:die\\s+|der\\s+|das\\s+|la\\s+|le\\s+|el\\s+)?(?:$words)\\s+(?:$_from\\s+|l\')?(?=[^\\s=])'), name)
];
final _range = _re('\\s+(?:von|de|from|desde)\\s+(\\S+)\\s+(?:bis|à|a|hasta|to)\\s+(\\S+)\$');
final _toward = _re('\\s+(?:für|quand|cuando|as|for|when)\\s+([a-z])\\s*'
    '(?:->|→|gegen|tend\\s+vers|tiende\\s+a|goes\\s+to|approaches|tends\\s+to)\\s*(\\S+)\$');
const _functions = {
  'sin': 'sinus|sine|seno|sin', 'cos': 'kosinus|cosinus|cosine|coseno|cos', //
  'tan': 'tangens|tangent|tangente|tan',
  'ln': 'natural\\s+log(?:arithm)?|natürlicher\\s+logarithmus|logarithme\\s+naturel|'
      'logaritmo\\s+natural|ln',
  'log': 'logarithm|logarithmus|logarithme|logaritmo|log',
};
final _spokenCalls = [
  for (final MapEntry(:key, :value) in _functions.entries)
    (_re('(?<![$_l\\d_])(?:$value)\\s+$_from\\s+'
        '(\\([^()]*\\)|\\d+(?:[.,]\\d+)?(?:\\s*(?:°|deg(?:rees?)?|rad|grad|degrés?|grados?)(?![$_l]))?|[a-z]\\w*)'),
        key)
];
final _factorial = _re('^(\\d+)\\s+(?:fakultät|factorial|factorielle)\$');
final _endless = _re('(?<![$_l\\d_])(?:infinity|unendlich|infini|infinito|inf)(?![$_l\\d_(])');
final _anyWord = RegExp('[$_l]{2}');

/// [source] with the words of this file as the app knows them. [known] are
/// names with a value, which stay as they are.
String readLocalWords(String source, {Set<String> known = const {}}) {
  if (!_anyWord.hasMatch(source) || source.length > 300) return source;
  if (known.isNotEmpty &&
      RegExp('[$_l][$_l\\d_]*').allMatches(source).any((m) => known.contains(m[0]))) {
    return source;
  }
  // `lim` and the sums know `inf` by that name.
  var s = source.replaceAllMapped(
      _endless, (m) => source.contains(RegExp('lim|int|sum')) ? m[0]! : 'oo');
  if (_factorial.firstMatch(s.trim()) case final m?) return '${m[1]}!';
  for (final (pattern, name) in _tasks) {
    final m = pattern.firstMatch(s);
    if (m == null) continue;
    // `integral of …` is read already and stays as it was typed.
    s = '$name ${s.substring(m.end)}';
    if (name.startsWith('integral')) {
      s = s.replaceFirstMapped(_range, (m) => ' from ${m[1]} to ${m[2]}');
    }
    break;
  }
  if (s.startsWith('limit')) {
    s = s.replaceFirstMapped(_toward, (m) => ' as ${m[1]} -> ${m[2]}');
  }
  for (final (pattern, name) in _spokenCalls) {
    s = s.replaceAllMapped(pattern, (m) {
      final inner = m[1]!.replaceFirst(
          _re('\\s*(?:°|deg(?:rees?)?|grad|degrés?|grados?)\$'), '°');
      return '$name(${inner.startsWith('(') ? inner.substring(1, inner.length - 1) : inner})';
    });
  }
  final conversion = _conversion.firstMatch(s);
  if (conversion != null) {
    // `to jour` asks a date for its weekday.
    final to = conversion[2] == 'to' && RegExp(r'^\d{4}-').hasMatch(s)
        ? null
        : _name(conversion[3]!.trim());
    final foreign = !const {'to', 'in', 'as'}.contains(conversion[2]);
    final unit = CalcUnits.byName(conversion[3]!) != null;
    if (to != null || foreign && unit) {
      s = '${conversion[1]} to ${to ?? conversion[3]}';
    }
  }
  return s.replaceAllMapped(_quantity, (m) {
    final name = _name(m[2]!);
    return name == null ? m[0]! : '${m[1]!.trimRight()}${name == '°' ? '' : ' '}$name';
  });
}
