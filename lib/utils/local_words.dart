// lib/utils/local_words.dart
//
// Names of units, currencies, functions and tasks as they are written in
// German, French and Spanish, and with capitals as a phone writes them:
// `180 cm in Fuß`, `100 € en dollars`, `Ableitung von x^3`, `Sinus von 30 Grad`.

import '../engine/calc/calc_units.dart';
import '../engine/currency_evaluator.dart';
import 'number_separators.dart' show gradIsDegree;
import 'typed_units.dart';

const _l = 'A-Za-zÀ-ÖØ-öø-ÿ';
RegExp _re(String p) => RegExp(p, caseSensitive: false);

const _units = {
  'mi': 'meilen?|milles?|millas?', 'ft': 'fuß|fuss|pieds?|pies?', //
  'in': 'zoll|pouces?|pulgadas?', 'yd': 'yardas?',
  'nmi': 'seemeilen?|milles?\\s+marins?|millas?\\s+náuticas?',
  'L': 'litros?', 'mL': 'milliliter|mililitros?', 'gal': 'gallonen?|galon(?:es)?|galón',
  'lb': 'livres?|libras?', 'oz': 'unzen?|onces?|onzas?',
  't': 'tonnen?|toneladas?', 'g': 'gramm|grammes?|gramos?',
  'kg': 'kilogramm|kilogrammes?|kilogramos?|kilos?',
  'km': 'kilomètres?|kilometres?|kilómetros?|kilometros?',
  'm': 'mètres?|metros?', 'cm': 'zentimeter|centimètres?|centímetros?',
  'mm': 'millimètres?|milímetros?',
  'h': 'stunden?|heures?|horas?', 'min': 'minuten?|minutos?',
  's': 'sekunden?|secondes?|segundos?', 'days': 'tage?n?|jours?|d[ií]as?',
  'weeks': 'wochen?|semaines?|semanas?', 'months': 'monate?n?', 'years': 'jahre?n?|années?|años?',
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
  if (word == 'Grad' || gradIsDegree && word.toLowerCase() == 'grad') return '°';
  // Nobody asks for the one of the French king.
  if (_re('^pouces?\$').hasMatch(word)) return 'in';
  final capitals = unitWithCapitals(word);
  if (capitals != null) return capitals;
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

/// Whether [word] is a unit or a currency, in any language of the app and with
/// any capitals.
bool isUnitWord(String word) =>
    CalcUnits.byName(word) != null || _name(word) != null;

/// `Quadratmeter`, `cubic feet`, `mètres carrés`
const _lengths = {
  'mm': 'millimet(?:er|re)s?|millimètres?|milímetros?', //
  'cm': 'centimet(?:er|re)s?|zentimeter|centimètres?|centímetros?|centimetros?',
  'dm': 'decimet(?:er|re)s?|dezimeter|décimètres?|decímetros?',
  'km': 'kilomet(?:er|re)s?|kilomètres?|kilómetros?|kilometros?',
  'm': 'met(?:er|re)s?|mètres?|metros?',
  'in': 'inch(?:es)?|zoll|pouces?|pulgadas?',
  'ft': 'foot|feet|fuß|fuss|pieds?|pies?',
  'yd': 'yards?|yardas?', 'mi': 'miles?|meilen?|milles?|millas?',
};
final _lengthWord = _lengths.values.join('|');
const _asUnit = '(?<=\\d\\s?|(?<![$_l])(?:to|in|into|as|nach|en|à|a|per|pro|par|por)\\s+|/\\s?)';
final _powers = [
  (_re('$_asUnit(?:(square|sq\\.?)|cubic|cu\\.?)\\s+($_lengthWord)(?![$_l\\d_])'), false),
  (_re('$_asUnit(?:(quadrat)|kubik)($_lengthWord)n?(?![$_l\\d_])'), false),
  (_re('$_asUnit($_lengthWord)\\s+(?:(carrés?|cuadrad[oa]s?)|cubes?|cúbic[oa]s?|cubic[oa]s?)(?![$_l\\d_])'), true),
];
final _mayHavePower = _re('squ?|cu|quadrat|kubik|carr|cuadr|cúb');
final _perUnit = _re('$_asUnit($_words(?:\\^[23])?)\\s*(?:(?:per|pro|par|por)\\s+|/\\s*|\\s(?:à\\s+l\'|a\\s+la\\s+))'
    '($_words(?:\\^[23])?)(?![$_l\\w(])');
final _moneyPer = _re('([€\$£]\\s*(?:/|per\\s|pro\\s|par\\s|por\\s)\\s*)($_words)(?![$_l\\w(])');

String _lengthOf(String word) => _lengths.entries
    .firstWhere((e) => _re('^(?:${e.value})\$').hasMatch(word))
    .key;

String? _unitOf(String word) {
  final power = word.indexOf('^');
  if (power >= 0) return word;
  return _name(word) ?? (CalcUnits.byName(word) == null ? null : word);
}

/// `5 Quadratmeter`, `100 Kilometer pro Stunde`, `12 €/Stunde`
String _readCompoundUnits(String s) {
  if (_mayHavePower.hasMatch(s)) {
    for (final (pattern, after) in _powers) {
      s = s.replaceAllMapped(
          pattern,
          (m) => '${_lengthOf(m[after ? 1 : 2]!)}'
              '^${m[after ? 2 : 1] == null ? 3 : 2}');
    }
  }
  s = s.replaceAllMapped(_perUnit, (m) {
    final over = _unitOf(m[1]!), under = _unitOf(m[2]!);
    return over == null || under == null ||
            over == m[1] && under == m[2]
        ? m[0]!
        : '$over/${_single(under)}';
  });
  return s.replaceAllMapped(_moneyPer, (m) {
    final unit = _name(m[2]!);
    return unit == null ? m[0]! : '${m[1]![0]}/${_single(unit)}';
  });
}

String _single(String unit) =>
    const {'days': 'day', 'weeks': 'week', 'months': 'month', 'years': 'year'}[unit] ?? unit;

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
final _intoCompound = _re('^(.*\\d.*)\\s+(?:nach|en|à)\\s+'
    '($_words(?:\\^[23])?(?:/$_words(?:\\^[23])?)?)\$');
final _factorial = _re('^(\\d+)\\s+(?:fakultät|factorial|factorielle)\$');
final _endless = _re('(?<![$_l\\d_])(?:infinity|unendlich|infini|infinito|inf)(?![$_l\\d_(])');
final _anyWord = RegExp('[$_l]{2}');

/// [source] with the words of this file as the app knows them. [known] are
/// names with a value, which stay as they are.
String readLocalWords(String source, {Set<String> known = const {}}) {
  if (source.length > 300) return source;
  if (known.isNotEmpty &&
      RegExp('[$_l][$_l\\d_]*').allMatches(source).any((m) => known.contains(m[0]))) {
    return source;
  }
  source = readUnitCapitals(source);
  if (!_anyWord.hasMatch(source)) return source;
  // `lim` and the sums know `inf` by that name.
  var s = _readCompoundUnits(source).replaceAllMapped(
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
  // `… en m/s`, `… nach ft^2`
  s = s.replaceFirstMapped(_intoCompound,
      (m) => m[2]!.split('/').every((u) => _unitOf(u) != null) ? '${m[1]} to ${m[2]}' : m[0]!);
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
