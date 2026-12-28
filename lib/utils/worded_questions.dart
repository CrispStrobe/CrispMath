// lib/utils/worded_questions.dart
//
// Questions that need a table or a formula: `molar mass of H2O`, `1 cup flour
// in grams`, `line through (1,2) and (3,8)`, `gravity on mars`. Like those of
// everyday_questions.dart they become input of the calculator language.

import 'number_separators.dart' show readNumbers;
import 'number_words.dart';
import '../engine/calc/calc_convert.dart' show hasMeaning;
import '../engine/calc/calc_datasets.dart';
import '../engine/calc/calc_units.dart';
import '../engine/polynomial.dart' show Rational;
import 'physics_questions.dart';
import 'school_questions.dart';

final _patterns = <String, RegExp>{};
RegExp _re(String pattern) =>
    _patterns[pattern] ??= RegExp(pattern, caseSensitive: false);

const _number = r'(\d+(?:\.\d+)?)';

/// [s], which has single spaces and no question mark, as a formula or null.
String? readWordedQuestion(String s) =>
    _substance(s) ??
    readSchoolQuestion(s) ??
    _points(s) ??
    _vectors(s) ??
    _data(s) ??
    _divided(s) ??
    _kitchen(s) ??
    _spans(s) ??
    _interest(s) ??
    _counting(s) ??
    _motion(s) ??
    readPhysics(s) ??
    _named(s) ??
    _written(s);

// === Numbers and how they are written ======================================

final _amountUnit = _re(r'^(?:kg|kilos?|g|grams?|gramm|mg|lbs?|pounds?|pfund|oz|ounces?|l|liters?|litres?|ml|cl|gal|gallons?|m|cm|mm|km|miles?|mi|ft|feet|yd|h|hours?|stunden?|min|minutes?|minuten?|days?|tage?)$');

const _ordinals = {
  'third': 3, 'dritte': 3, 'fourth': 4, 'vierte': 4, 'fifth': 5, //
  'fünfte': 5, 'sixth': 6, 'sechste': 6, 'seventh': 7, 'eighth': 8,
  'ninth': 9, 'tenth': 10, 'zehnte': 10,
};
const _places = {
  'whole number': 0, 'integer': 0, 'whole': 0, 'unit': 0, 'one': 0, //
  'tenth': 1, 'hundredth': 2, 'thousandth': 3,
  'ten': -1, 'hundred': -2, 'thousand': -3, 'million': -6,
};

/// `5th root of 32`, `17/5 as mixed number`, `round 2.56 to nearest tenth`
String? _written(String s) {
  final root = _re('^(?:the )?(?:(\\d+)(?:st|nd|rd|th|te|\\.|e|ª|ᵉ)|(${_ordinals.keys.join('|')})) '
          r'(?:root|wurzel|racine|raíz) (?:(?:of|von|aus|de) )?(\d[\d.]*|\([^()]+\))$')
      .firstMatch(s);
  if (root != null) {
    return 'root(${root[3]}, ${root[1] ?? _ordinals[root[2]!.toLowerCase()]})';
  }
  final form = _re(r'^(.*\d.*?) (?:as|in|to|into|als) (?:an? )?(mixed|improper) (?:number|fraction)s?$')
      .firstMatch(s);
  if (form != null) {
    return '${form[1]} to ${form[2]!.toLowerCase() == 'mixed' ? 'fraction' : 'improper'}';
  }
  final science = _re(r'^(?:the )?(scientific|engineering) (?:notation|form) (?:of|for) (.*\d.*)$')
      .firstMatch(s);
  if (science != null) {
    return '${science[2]} to ${science[1]!.toLowerCase() == 'scientific' ? 'sci' : 'eng'}';
  }
  final round = _re('^(?:round )?(\\S*\\d\\S*)(?: rounded)? to (?:the )?nearest (?:(${_places.keys.join('|')})s?|$_number)\$')
      .firstMatch(s);
  if (round != null) {
    final digits = _places[round[2]?.toLowerCase()];
    if (digits != null && digits > 0) return '${round[1]} to $digits decimals';
    final step = round[3] ?? '1${'0' * -digits!}';
    return step == '1' ? 'round(${round[1]})' : 'round((${round[1]})/$step)*$step';
  }
  // `45 with 18% tip`
  final extra = _re(r'^(\S*\d\S*)(?: (?:eur|usd|€|\$))? (?:with|plus|incl\.?|including|mit|avec|con) (?:an? )?(\d+(?:\.\d+)?) ?% (?:tip|gratuity|service|trinkgeld|pourboire|propina)$')
      .firstMatch(s);
  if (extra != null) return '${extra[1]} + ${extra[2]}%';
  final wrong = _re('^(?:percent(?:age)?|relative) error (?:of )?$_number (?:vs\\.?|versus|and|from|to|for) $_number\$')
      .firstMatch(s);
  if (wrong != null) return 'abs(${wrong[1]} - ${wrong[2]}) / ${wrong[2]} to percent';
  // `2 dozen eggs`
  final dozen = _re(r'^(\d+(?:\.\d+)?|an?) ?(?:dozen|dutzend|douzaines?|docenas?)(?: (?:of |de )?[a-zà-ÿ]{3,})?$').firstMatch(s);
  if (dozen != null) return '${int.tryParse(dozen[1]!) ?? (dozen[1]!.startsWith('a') ? 1 : dozen[1])} * 12';
  // `permutations of 5 2`, `combinations of 5 and 2`
  final choose = _re(r'^(?:number of )?(permutations?|combinations?|permutationen|kombinationen|combinaisons?|permutaciones|combinaciones) (?:(?:of|von|de) )?(\d+)(?:,| and| und| et| y| choose| taken)? (\d+)$').firstMatch(s);
  if (choose != null) {
    return '${choose[1]!.toLowerCase().startsWith('p') ? 'nPr' : 'nCr'}(${choose[2]}, ${choose[3]})';
  }
  final often = _re(r'^(?:the )?(?:mode|modus|modalwert|moda) (?:of |von |de )?((?:-?\d+(?:\.\d+)?(?:, ?| and | ))+-?\d+(?:\.\d+)?)$').firstMatch(s);
  if (often != null) return 'mode(${often[1]!.split(_re(', ?| and | ')).join(', ')})';
  // `(1,2,3) dot (4,5,6)`, `length of (3,4)`, `unit vector (3,4)`
  const entries = r'((?:-?\d+(?:\.\d+)?, ?)+-?\d+(?:\.\d+)?)';
  final product = _re('^(?:vectors? )?[(\\[]$entries[)\\]] ?(dot|·|cross|x|×) ?(?:vector )?[(\\[]$entries[)\\]]\$').firstMatch(s);
  if (product != null) {
    final name = _re('dot|·').hasMatch(product[2]!) ? 'dot' : 'cross';
    return '$name([${product[1]}], [${product[3]}])';
  }
  final vector = _re('^(?:(unit vector|einheitsvektor)|(?:length|magnitude|norm|betrag|länge|norme|longueur|módulo)) (?:(?:of|von|de|in direction) )?(?:(?:the )?vector )?[(\\[]$entries[)\\]]\$').firstMatch(s);
  if (vector != null) {
    final v = '[${vector[2]}]';
    return vector[1] == null ? 'norm($v)' : '$v/norm($v)';
  }
  // `x^2 + 3x + 2 factor`, `sqrt 50 simplified`
  final after = _re(r'^(.*[\dx)]) (factor(?:ed|i[sz]ed?)?|expand(?:ed)?|simplif(?:y|ied)|faktorisieren?|faktorisiert|vereinfacht|ausmultipliziert)$').firstMatch(s);
  if (after != null && !_re(r'[a-z]{3,} [a-z]{3,}').hasMatch(after[1]!)) {
    final how = after[2]!.toLowerCase();
    final f = after[1]!.replaceFirstMapped(_re(r'^sqrt (\S+)$'), (m) => 'sqrt(${m[1]})');
    if (!f.contains('x')) return f;
    return how.startsWith('fa')
        ? 'factor($f)'
        : how.startsWith('exp') || how.startsWith('aus')
            ? 'expand($f)'
            : 'simplify($f)';
  }
  // `product of 3, 9, 4`
  final times = _re(r'^(?:the )?(?:product|produkt|produit|producto) (?:of|von|de) (-?\d+(?:\.\d+)?(?:(?:, ?| and | und | et | y )-?\d+(?:\.\d+)?)+)$').firstMatch(s);
  if (times != null) return times[1]!.split(_re(', ?| and | und | et | y ')).map((n) => '($n)').join('*');
  // `difference between 20 and 8`, `quotient of 20 and 4`, `5 less than 12`
  const value = r'(-?\d+(?:\.\d+)?(?: ?(?:[$€£]|[a-zµ]+(?:/[a-z]+)?))?)';
  final two = _re('^(?:the )?(?:(difference|differenz|unterschied|différence|diferencia)|(?:quotient|ratio|cociente)) '
          '(?:between|of|zwischen|von|aus|entre|de) $value (?:and|und|et|y) $value\$')
      .firstMatch(s);
  if (two != null) {
    return two[1] == null
        ? '(${two[2]}) / (${two[3]})'
        : 'abs((${two[2]}) - (${two[3]}))';
  }
  final than = _re('^(\\d+(?:\\.\\d+)? ?%|$value) (?:(more|greater|mehr|de plus|más)|less|fewer|smaller|weniger|de moins|menos) (?:than|als|que) $value\$')
      .firstMatch(s);
  if (than != null) {
    final share = than[1]!.contains('%');
    final sign = than[3] == null ? '-' : '+';
    return share
        ? '${than[4]} $sign ${than[1]}'
        : '(${than[4]}) $sign (${than[1]})';
  }
  // `45 l 600 km fuel consumption`
  final fuel = _re(r'^(?:(?:the )?(?:fuel|gas|petrol)(?: (?:consumption|economy|usage))?|consumption|(?:sprit|benzin|kraftstoff)?verbrauch|consommation|consumo)[: ] ?(?:of |von |de )?'
          r'(\d+(?:\.\d+)?) ?(?:l|liters?|litres?|litros?) (?:(?:on|for|per|in|over|auf|für|pour|sur|en|por|,|/) ?)?(\d+(?:\.\d+)?) ?km$')
      .firstMatch(s);
  if (fuel != null) return '${fuel[1]} L / (${fuel[2]} km) to L/100km';
  // `how far at 80 km/h in 3 hours`
  final far = _re(r'^(?:how far|distance|wie weit)(?: (?:do|can|would|will) (?:i|you|we) (?:get|go|travel|drive))? (?:at|with|mit|bei) (\d+(?:[.,]\d+)? ?(?:km/h|kmh|mph|m/s)) (?:in|for|during) (\d+(?:[.,]\d+)? ?[a-z]+)$').firstMatch(s);
  if (far != null) return '${far[1]!.replaceFirst('kmh', 'km/h')} * ${far[2]} to ${far[1]!.contains('mph') ? 'mi' : far[1]!.contains('m/s') ? 'm' : 'km'}';
  // `12345 in words`, `80 en toutes lettres`
  final written = _re(r'^(?:(?:write|spell)(?: out)? )?(-?\d[\d.,]*(?:e\+?\d{1,2})?) (?:(?:in|as|to) (words)|in (worten)|en (?:toutes )?(lettres)|en (letras|palabras))$').firstMatch(s) ??
      _re(r'^spell(?: out)? (-?\d[\d.,]*)$').firstMatch(s);
  if (written != null) {
    // `1e3`
    final power = _re(r'^(-?\d+)e\+?(\d+)$').firstMatch(written[1]!);
    final number = readNumbers(
        power == null ? written[1]! : '${power[1]}${'0' * int.parse(power[2]!)}');
    String? asked(int i) => written.groupCount < i ? null : written[i];
    final words = number.problem != null
        ? null
        : numberInWords(number.text.replaceFirst(',', '.'),
            asked(3) != null ? 'de' : asked(4) != null ? 'fr' : asked(5) != null ? 'es' : 'en');
    if (words != null) return '"$words"';
  }
  // `1/x + 1/(x+1) as one fraction`
  final joined = _re(r'^(?:(?:write|combine) )?(.*[a-z].*?) (?:(?:as|into|to) (?:one|a (?:single|common)) fraction|als (?:ein(?:en)? )?(?:gemeinsame[rn]? )?bruch|en una sola fracción|en une seule fraction)$').firstMatch(s);
  if (joined != null && joined[1]!.contains('/')) return 'simplify(${joined[1]})';
  // `if 3 kg cost 12 €, how much is 5 kg`, `3 Äpfel kosten 2 €, was kosten 7`
  final three = _re('^(?:if |when |wenn |si )?(\\d+(?:\\.\\d+)?) ?([a-zà-öø-ÿ]+)? (?:costs?|are|is|kosten|kostet|coûtent|coûte|cuestan|cuesta) '
          '([€\$£]? ?\\d+(?:[.,]\\d+)? ?(?:[€\$£]|[a-z]{3})?),? '
          '(?:(?:then |dann )?(?:how much|what|was|wie ?viel|combien|cuánto) (?:(?:do|does|is|are|will|would|for|about|kosten|kostet|coûtent|coûte|cuestan|cuesta) )*)?'
          '(\\d+(?:\\.\\d+)?)(?: ?([a-zà-öø-ÿ]+))??(?: (?:costs?|kosten))?\$')
      .firstMatch(s);
  if (three != null) {
    final one = three[2], other = three[5] ?? one;
    final measured = one != null && other != null && _amountUnit.hasMatch(one) && _amountUnit.hasMatch(other);
    String amount(String n, String? unit) => measured ? '($n $unit)' : n;
    if (measured || one == null || !_amountUnit.hasMatch(other!)) {
      return '${three[3]} / ${amount(three[1]!, one)} * ${amount(three[4]!, other)}';
    }
  }
  // `1920x1080 aspect ratio`
  final screen = _re(r'^(?:(?:aspect ratio|seitenverhältnis)(?: (?:of|for|von))? )?(\d{2,5}) ?[x×:] ?(\d{2,5})(?: (?:aspect ratio|seitenverhältnis))?$').firstMatch(s);
  if (screen != null && _re('aspect|seitenv').hasMatch(s)) {
    final a = int.parse(screen[1]!), b = int.parse(screen[2]!), d = a.gcd(b);
    if (d > 0) return '"${a ~/ d}:${b ~/ d}"';
  }
  // `1.75 m to ft in`, `1000000 s in days hours minutes`
  final mixed = _re(r'^(.*\d.*?) (to|in|as|nach) ((?:(?:ft|feet|foot|yd|yards?|in|inch(?:es)?|lbs?|pounds?|oz|ounces?|weeks?|days?|d|hours?|h|min|minutes?|s|seconds?)(?:, ?(?:and )?| and | |$)){2,})$').firstMatch(s);
  if (mixed != null) {
    return '${mixed[1]} to ${mixed[3]!.trim().split(_re(', ?(?:and )?| and | ')).join(' + ')}';
  }
  // `2/3 als Dezimalzahl`
  final decimal = _re(r'^(.*\d.*) (?:as a|als|en|como|comme) (?:decimal(?: number)?|dezimal(?:zahl|bruch)|kommazahl|nombre décimal|número decimal)$').firstMatch(s);
  if (decimal != null) return '${decimal[1]} to decimal';
  // Drinks: `12 oz in ml`
  final ounces = _re(r'^(\d[\d.]*) ?oz (to|in|as|en) (ml|cl|l|liters?|litres?|cups?)$').firstMatch(s);
  if (ounces != null) return '${ounces[1]} fl_oz to ${ounces[3]}';
  // `10k parallel 4.7k`, resistors
  final beside = _re(r'^\d[\d.]*(?: ?(?:k|m)?(?: ?ohms?|Ω|Ω)?)?(?: ?(?:\|\||∥|parallel(?: (?:to|with|zu|mit))?) ?\d[\d.]*(?: ?(?:k|m)?(?: ?ohms?|Ω|Ω)?)?)+$').hasMatch(s);
  if (beside) {
    final parts = s.split(_re(r' ?(?:\|\||∥|parallel(?: (?:to|with|zu|mit))?) ?')).map((p) => p
        .replaceFirst(RegExp(r' ?k$'), '*1000')
        .replaceFirst(RegExp(r' ?M$'), '*10^6'));
    return 'parallel(${parts.join(', ')})';
  }
  if (_re(r'^(?:the )?root \d[\d.]*$').hasMatch(s)) return 'sqrt(${s.split(' ').last})';
  // `10 permute 3`
  final order = _re(r'^(\d+) (?:permute|pick|permutations? of) (\d+)$').firstMatch(s);
  if (order != null) return 'nPr(${order[1]}, ${order[2]})';
  // `binomial n=10 p=0.5 k=3`
  final tries = _re(r'^binomial(?: distribution)?,? n ?= ?(\d+),? p ?= ?(\d*\.?\d+ ?%?),? (?:k|x) ?= ?(\d+)$').firstMatch(s);
  if (tries != null) return 'binompmf(${tries[3]}, ${tries[1]}, ${tries[2]})';
  // `0.333... as fraction`: the last digits repeat
  final again = _re(r'^(\d*)\.(\d*?)(\d+?)\3{2,}\d?(?:\.{3}|…)(?: (?:as|to|als|in)(?: an?)? (?:fraction|bruch))?$').firstMatch(s);
  if (again != null) {
    final zeros = '0' * again[2]!.length, nines = '9' * again[3]!.length;
    final whole = again[1]!.isEmpty ? '0' : again[1]!;
    return '($whole${again[2]}${again[3]} - $whole${again[2]})/$nines$zeros to fraction';
  }
  // Gas mark 1 is 275 °F, and each one more 25 °F.
  final gas = _re(r'^(?:gas (?:mark )?|gasstufe )(\d{1,2})(?: (?:in|to|as) (?:°?([cf])|celsius|fahrenheit))?$').firstMatch(s);
  if (gas != null) {
    final n = int.parse(gas[1]!);
    if (n > 0 && n < 11) {
      final hot = 250 + 25 * n;
      return gas[2]?.toLowerCase() == 'f' || s.endsWith('fahrenheit') ? '$hot °F' : '$hot °F to °C to 0 decimals';
    }
  }
  // `12/18 in lowest terms`
  final reduced = _re(r'^(?:(?:simplify|reduce|kürze) )?(-?\d+ ?/ ?\d+) (?:(?:in|to|as) (?:(?:its|the) )?(?:lowest|simplest) (?:terms|form)|simplified|reduced|gekürzt)$').firstMatch(s);
  if (reduced != null) return reduced[1];
  // `150 lb 5'10 bmi`
  final mass = _re('^(?:bmi (?:of |for )?)?(\\d+(?:\\.\\d+)?) ?(lbs?|pounds?|kg),? (?:and |at )?'
          '(\\d) ?(?:\'|′|ft|feet) ?(\\d+)? ?(?:"|″|in|inch(?:es)?)?(?: bmi)?\$')
      .firstMatch(s);
  if (mass != null && _re('bmi').hasMatch(s)) {
    return 'bmi(${mass[1]} ${mass[2]!.toLowerCase() == 'kg' ? 'kg' : 'lb'}, '
        '${mass[3]} ft${mass[4] == null ? '' : ' ${mass[4]} in'})';
  }
  // `hex ff to dec`
  final based = _re(r'^(hex|bin|oct)(?:adecimal|ary|al)? ?([0-9a-f]+)(?: (?:to|in|as|en|nach) (\S+))?$').firstMatch(s);
  if (based != null) {
    final kind = based[1]!.toLowerCase();
    final (radix, prefix) = kind == 'hex'
        ? (16, '0x')
        : kind == 'bin' ? (2, '0b') : (8, '0o');
    if (int.tryParse(based[2]!, radix: radix) != null) {
      return '$prefix${based[2]}${based[3] == null ? '' : ' to ${based[3]}'}';
    }
  }
  final parity = _re(r'^(?:is )?(\d+) (?:an )?(even|odd)(?: number)?$').firstMatch(s);
  if (parity != null) {
    return 'mod(${parity[1]}, 2) == ${parity[2]!.toLowerCase() == 'odd' ? 1 : 0}';
  }
  final spread = _re(r'^(?:the )?range of ((?:-?\d[\d.]*(?:, ?| and |, and | ))+-?\d[\d.]*)$').firstMatch(s);
  if (spread != null) {
    final list = spread[1]!.split(RegExp(r'[, ]+(?:and )?')).join(', ');
    return 'max($list) - min($list)';
  }
  const coefficient = r'(-?\d+(?:\.\d+)?(?:/\d+)?)';
  final quadratic = _re('^(?:solve )?(?:the )?quadratic(?: formula| equation)?(?: (?:with|for))? '
          '(?:a ?= ?)?$coefficient,? ?(?:b ?= ?)?$coefficient,? ?(?:and )?(?:c ?= ?)?$coefficient\$')
      .firstMatch(s);
  if (quadratic != null) {
    return 'solve((${quadratic[1]})*x^2 + (${quadratic[2]})*x + (${quadratic[3]}) = 0, x)';
  }
  if (_sequence(s) case final next?) return next;
  // `70 f c`
  final warm = _re(r'^(-?\d+(?:\.\d+)?) ?°?([cf]) °?([cf])$').firstMatch(s);
  if (warm != null && warm[2]!.toLowerCase() != warm[3]!.toLowerCase()) {
    return '(${warm[1]}) °${warm[2]!.toUpperCase()} to °${warm[3]!.toUpperCase()}';
  }
  // `5 miles km`
  final units = _re(r'^(-?\d+(?:\.\d+)?) ([a-z°/]+\d?) ([a-z°/]+\d?)$').firstMatch(s);
  if (units != null) {
    final a = CalcUnits.byName(units[2]!), b = CalcUnits.byName(units[3]!);
    if (a != null && b != null && a.dim == b.dim && a.dim.toString() != '' &&
        !identical(a, b) && units[2]!.length + units[3]!.length > 3) {
      return '${units[1]} ${units[2]} to ${units[3]}';
    }
  }
  final division = _re(r'^(?:long division(?: of)? (\d+) ?(?:/|÷|:|by) ?(\d+)|'
          r'(\d+) (?:divided by|/|÷) (\d+) (?:with|and) (?:a )?remainder|'
          r'(?:quotient and remainder|remainder and quotient) of (\d+) ?(?:/|÷|and|by|divided by) ?(\d+))$')
      .firstMatch(s);
  if (division != null) {
    final a = BigInt.parse(division[1] ?? division[3] ?? division[5]!);
    final b = BigInt.parse(division[2] ?? division[4] ?? division[6]!);
    return b == BigInt.zero ? '$a/0' : '"${a ~/ b} R ${a % b}"';
  }
  final all = _re(r'^(?:the )?(sum|product|summe|produkt|somme|produit|suma|producto) (?:of |from |von |de |der |des |del )*(?:(?:all |the )?(?:whole |natural )?(?:numbers|integers|zahlen|nombres|números) )?(?:from |von |de )?(-?\d{1,6}) (?:to|bis|à|a|hasta) (-?\d{1,6})$')
      .firstMatch(s);
  if (all != null && int.parse(all[2]!) <= int.parse(all[3]!)) {
    return '${all[1]!.toLowerCase().startsWith('p') ? 'product' : 'sum'}(k, k, ${all[2]}, ${all[3]})';
  }
  // `60 beats / 1 min`, `84 / 3 people`
  final counted = _re(r'^(\d+(?:\.\d+)?) ([a-zäöüéèñ]{3,}) ?/ ?(\d+(?:\.\d+)?) ?([a-z]+)$').firstMatch(s);
  if (counted != null &&
      _plainUnit(counted[2]!) == null &&
      CalcUnits.byName(counted[2]!) == null &&
      !hasMeaning(counted[2]!) &&
      (_plainUnit(counted[4]!) != null || CalcUnits.byName(counted[4]!) != null)) {
    // Not in hertz
    final unit = _plainUnit(counted[4]!) ?? counted[4];
    return '${counted[1]} / (${counted[3]} $unit) to 1/$unit';
  }
  final heads = _re(r'^(\d+(?:\.\d+)?) ?/ ?(\d+) (?:people|persons|friends|guests|kids|personen|leute|personnes|personas)$').firstMatch(s);
  if (heads != null) return '${heads[1]} / ${heads[2]}';
  final first = _re(r'^(?:the )?sum of (?:the )?first (\d+) (natural |whole |positive |even |odd |square |)(numbers|integers|squares|cubes)$')
      .firstMatch(s);
  if (first != null) {
    final kind = '${first[2]!.toLowerCase().trim()} ${first[3]!.toLowerCase()}';
    final term = kind.startsWith('even')
        ? '2k'
        : kind.startsWith('odd')
            ? '2k-1'
            : kind.contains('square')
                ? 'k^2'
                : kind.contains('cubes')
                    ? 'k^3'
                    : 'k';
    return 'sum($term, k, 1, ${first[1]})';
  }
  final angle = _re(r'^(?:the )?angle between (?:vectors )?([(\[][^()\[\]]+[)\]]) and ([(\[][^()\[\]]+[)\]])$')
      .firstMatch(s);
  if (angle != null) {
    String list(String v) => '[${v.substring(1, v.length - 1)}]';
    final a = list(angle[1]!), b = list(angle[2]!);
    return 'acos(dot($a, $b)/(norm($a)*norm($b))) to deg';
  }
  return null;
}

/// `first 10 primes`, `is 144 a perfect square`, `ratio 24:36`
String? _named(String s) {
  final first = _re(r'^(?:the |list )?first (\d{1,3}) (?:primes?(?: numbers)?)$').firstMatch(s) ??
      _re(r'^(?:die )?ersten (\d{1,3}) primzahlen$').firstMatch(s);
  if (first != null) {
    final n = int.parse(first[1]!);
    if (n < 1) return null;
    return '[${_primes().take(n).join(', ')}]';
  }
  final range = _re(r'^(?:the |all |list )?(?:primes|prime numbers|primzahlen|nombres premiers|números primos) '
          r'(?:between|from|zwischen|von|entre|de) (\d{1,6}) (?:and|to|und|bis|et|à|y|a) (\d{1,6})$')
      .firstMatch(s);
  if (range != null) {
    final from = int.parse(range[1]!), to = int.parse(range[2]!);
    if (to < from || to - from > 2000) return null;
    return '[${_primes().skipWhile((p) => p < from).takeWhile((p) => p <= to).join(', ')}]';
  }
  final square = _re(r'^(?:is )?(\d{1,15}) (?:is )?(?:an? )?(?:perfect )?(square|cube)(?: number)?$').firstMatch(s);
  if (square != null && _re('is|perfect').hasMatch(s)) {
    return square[2]!.toLowerCase() == 'square'
        ? 'round(sqrt(${square[1]}))^2 == ${square[1]}'
        : 'round(cbrt(${square[1]}))^3 == ${square[1]}';
  }
  final whole = _re(r'^is (\d{1,9}) (?:an? )?perfect(?: number)?$').firstMatch(s);
  if (whole != null) return 'sum(divisors(${whole[1]})) == 2*${whole[1]}';
  final ratio = _re(r'^(?:the |simplify )?(?:ratio|verhältnis)(?: (?:of|von))? (\d{1,12}) ?(?::|/|to|and|zu|und) ?(\d{1,12})$').firstMatch(s);
  if (ratio != null && int.parse(ratio[2]!) != 0) return '${ratio[1]}/${ratio[2]}';
  // `3 is to 4 as x is to 12`
  final like = _re(r'^(\S+) is to (\S+) as (\S+) is to (\S+)$').firstMatch(s);
  if (like != null) return '${like[1]}/${like[2]} = ${like[3]}/${like[4]}';
  final form = _re(r'^(?:scientific notation|wissenschaftliche schreibweise)(?: (?:of|for|von))?:? (\S*\d\S*)$').firstMatch(s);
  if (form != null) return '${form[1]} to sci';
  final roman = _re(r'^(?:the )?(?:roman numerals?|römische zahl)(?: (?:of|for|von|für))? (\d{1,4})$').firstMatch(s);
  if (roman != null) return '${roman[1]} to roman';
  final score = _re(r'^z[- ]?score(?: (?:of|for))? (-?[\d.]+),? (?:with )?(?:mean|average|mu|μ) ?=? ?(-?[\d.]+),?(?: and)? (?:sd|stdev|std|sigma|σ|standard deviation) ?=? ?([\d.]+)$').firstMatch(s);
  if (score != null) return '(${score[1]} - (${score[2]}))/${score[3]}';
  final normal = _re(r'^(?:the )?(?:standard )?normal (?:cdf|distribution)(?: (?:of|at|for))? (-?[\d.]+)$').firstMatch(s);
  if (normal != null) return 'normcdf(${normal[1]})';
  // `half life 5 years 100 g after 12 years`
  final decay = _re('^half[- ]?life(?: (?:of|is))? $_number ([a-z]+),? (?:with |and |of )?$_number ?([a-z%]+)?(?: left)? (?:after|in) $_number ([a-z]+)\$').firstMatch(s);
  if (decay != null) {
    return '${decay[3]} ${decay[4] ?? ''} * 0.5^((${decay[5]} ${decay[6]})/(${decay[1]} ${decay[2]}))';
  }
  return null;
}

Iterable<int> _primes() sync* {
  for (var n = 2;; n++) {
    var prime = true;
    for (var d = 2; d * d <= n && prime; d++) {
      prime = n % d != 0;
    }
    if (prime) yield n;
  }
}

/// `1, 3, 5, 7, ...` and `next number in 2, 4, 8, 16`: how it goes on, if the
/// rule is plain enough.
String? _sequence(String s) {
  final m = _re(r'^(?:(?:what is |what comes )?(?:the )?next (?:numbers?|terms?)? ?(?:in|of|after)?:? ?(?:the )?(?:sequence|series)?:? ?|'
              r'(?:the )?(?:(?:arithmetic|geometric|number) (?:sequence|series|progression)|(?:arithmetische|geometrische)? ?folge|zahlenfolge):? ?)?'
              r'((?:-?\d+(?:\.\d+)?, ?){2,}-?\d+(?:\.\d+)?),? ?(\.{2,3}|…|\?)?$')
      .firstMatch(s);
  // `10th term of 3, 7, 11`, `sum of the first 10 terms of 3, 7, 11`
  final far = _re(r'^(?:the )?(?:(\d+)(?:st|nd|rd|th)? term|sum of (?:the )?first (\d+) terms) (?:of|in) (?:the )?(?:sequence|series)?:? ?'
          r'((?:-?\d+(?:\.\d+)?, ?){2,}-?\d+(?:\.\d+)?),? ?(?:\.{2,3}|…)?$')
      .firstMatch(s);
  if (far == null &&
      (m == null || m[2] == null && !_re('next|sequence|series|folge').hasMatch(s))) {
    return null;
  }
  final given = [
    for (final n in (far?[3] ?? m![1]!).split(',').map((n) => n.trim()))
      Rational(BigInt.parse(n.replaceFirst('.', '')),
          BigInt.from(10).pow(n.contains('.') ? n.length - n.indexOf('.') - 1 : 0))
  ];
  final terms = [...given];
  List<Rational> steps(List<Rational> l) =>
      [for (var i = 1; i < l.length; i++) l[i] - l[i - 1]];
  bool same(List<Rational> l) => l.every((d) => (d - l.first).isZero);
  final first = steps(given), second = steps(first);
  final Rational Function(List<Rational>) next;
  if (far != null) {
    final n = far[1] ?? far[2]!, a = given.first;
    final d = first.first, sum = far[2] != null;
    if (same(first)) {
      return sum ? '$n*(2*($a) + ($n - 1)*($d))/2' : '$a + ($n - 1)*($d)';
    }
    if (given.any((v) => v.isZero)) return null;
    final by = given[1] / a;
    for (var i = 1; i < given.length; i++) {
      if (given[i] / given[i - 1] != by) return null;
    }
    return sum ? '($a)*(1 - ($by)^$n)/(1 - ($by))' : '($a)*($by)^($n - 1)';
  }
  if (same(first)) {
    next = (l) => l.last + first.first;
  } else if (given.every((n) => !n.isZero) &&
      same([for (var i = 1; i < given.length; i++) given[i] / given[i - 1]])) {
    final by = given[1] / given[0];
    next = (l) => l.last * by;
  } else if (given.length >= 4 &&
      [for (var i = 2; i < given.length; i++) i]
          .every((i) => (given[i] - given[i - 1] - given[i - 2]).isZero)) {
    next = (l) => l.last + l[l.length - 2];
  } else if (given.length >= 4 && same(second)) {
    next = (l) => l.last + (l.last - l[l.length - 2]) + second.first;
  } else {
    return null;
  }
  for (var i = 0; i < 3; i++) {
    terms.add(next(terms));
  }
  return '[${terms.skip(given.length).join(', ')}]';
}

// === Chemistry =============================================================

const _substances = {
  'H2O': 'water|wasser|eau|agua',
  'NaCl': 'salt|table salt|sodium chloride|kochsalz|natriumchlorid|sel|sal',
  'C6H12O6': 'glucose|glukose|traubenzucker|glucosa',
  'C12H22O11': 'sucrose|sugar|zucker|saccharose|sucre|azúcar|sacarosa',
  'CO2': 'carbon dioxide|kohlendioxid|kohlenstoffdioxid|dioxyde de carbone|dióxido de carbono',
  'O2': 'oxygen|sauerstoff|oxygène|oxígeno',
  'N2': 'nitrogen|stickstoff|azote|nitrógeno',
  'H2': 'hydrogen|wasserstoff|hydrogène|hidrógeno',
  'NH3': 'ammonia|ammoniak|ammoniac|amoníaco',
  'CH4': 'methane|methan|méthane|metano',
  'C2H5OH': 'ethanol|alcohol|alkohol|éthanol|etanol',
  'H2SO4': 'sulfuric acid|sulphuric acid|schwefelsäure|acide sulfurique|ácido sulfúrico',
  'HCl': 'hydrochloric acid|salzsäure|acide chlorhydrique|ácido clorhídrico',
  'NaOH': 'sodium hydroxide|natronlauge|natriumhydroxid|soude|sosa',
  'CaCO3': 'calcium carbonate|calciumcarbonat|kalk|calcaire|carbonato de calcio',
};

final _symbols = {for (final e in elements) e.$1};

String? _substance(String s) {
  final m = _re(r'^(?:the )?(?:molar mass|molecular (?:mass|weight)|formula weight|molmasse|'
              r'molare masse|masse molaire|masa molar|peso molecular)(?: (?:of|von|de|du|del))? (.+)$')
      .firstMatch(s);
  if (m == null) return null;
  var formula = m[1]!.trim();
  for (final e in _substances.entries) {
    if (e.value.split('|').contains(formula.toLowerCase())) formula = e.key;
  }
  final sum = _atoms(formula);
  return sum == null ? null : '($sum) * 1 g/mol to 3 decimals';
}

/// `2*atom(H) + atom(O)` for `H2O`; null if a symbol is no element.
String? _atoms(String formula) {
  const low = '₀₁₂₃₄₅₆₇₈₉';
  final text = formula.replaceAllMapped(
      RegExp('[$low]'), (m) => '${low.indexOf(m[0]!)}');
  final counts = <String, int>{};
  final groups = [<String, int>{}];
  final token = RegExp(r'([A-Z][a-z]?)(\d*)|([(\[])|[)\]](\d*)|([·*.])(\d*)');
  var at = 0, times = 1;
  void close(Map<String, int> into, Map<String, int> from, int n) =>
      from.forEach((k, v) => into[k] = (into[k] ?? 0) + v * n);
  while (at < text.length) {
    final m = token.matchAsPrefix(text, at);
    if (m == null) return null;
    at = m.end;
    if (m[1] != null) {
      if (!_symbols.contains(m[1])) return null;
      close(groups.last, {m[1]!: 1}, int.parse(m[2]!.isEmpty ? '1' : m[2]!));
    } else if (m[3] != null) {
      groups.add({});
    } else if (m[5] != null) {
      // `CuSO4·5H2O`
      if (groups.length > 1) return null;
      close(counts, groups.single, times);
      groups.single.clear();
      times = int.parse(m[6]!.isEmpty ? '1' : m[6]!);
    } else {
      if (groups.length < 2) return null;
      final inner = groups.removeLast();
      close(groups.last, inner, int.parse(m[4]!.isEmpty ? '1' : m[4]!));
    }
  }
  if (groups.length > 1) return null;
  close(counts, groups.single, times);
  if (counts.isEmpty) return null;
  return [
    for (final e in counts.entries)
      e.value == 1 ? 'atom(${e.key})' : '${e.value}*atom(${e.key})'
  ].join(' + ');
}

// === Points and lines ======================================================

String? _points(String s) {
  const c = r'([-−]?\d+(?:\.\d+)?)';
  const point = '(?:[A-Z]\\s?=?\\s?)?\\(\\s*$c\\s*[,;|]\\s*$c(?:\\s*[,;|]\\s*$c)?\\s*\\)';
  // `slope of the line through …`
  s = s.replaceFirstMapped(
      _re(r'^((?:the )?(?:slope|gradient|steigung|pente|pendiente|length|länge)) (?:of|der|von|de) (?:(?:the |a |la )?(?:line(?: segment)?|gerade|strecke|droite|recta) )?(?:through|between|from|durch|zwischen|von|par|por) '),
      (m) => '${_re('length|länge').hasMatch(m[1]!) ? 'distance' : m[1]} ');
  final m = _re('^(?:the )?(?:equation of (?:the |a )?)?'
              '(?:(distance|abstand|entfernung|distancia)|'
              '(slope|gradient|steigung|pente|pendiente)|'
              '(midpoint|mittelpunkt|milieu|punto medio)|'
              '(line|gerade|geradengleichung|droite|recta))'
              '(?: (?:of|between|through|from|von|zwischen|durch|entre|de|par|por|que pasa por|passant par))?'
              '(?: (?:the |den |die |les |los )?(?:points?|punkten?|puntos?))? ?'
              '$point(?:,| and| to| und| nach| et| à| y| a)? ?$point\$')
      .firstMatch(s);
  if (m == null) return null;
  final all = [for (var i = 5; i < 11; i++) m[i]?.replaceFirst('−', '-')];
  if ((all[2] == null) != (all[5] == null)) return null;
  final flat = all[2] == null;
  final a = [for (final v in all.sublist(0, 3)) if (v != null) v];
  final b = [for (final v in all.sublist(3)) if (v != null) v];
  String signed(String v) => v.startsWith('-') ? '($v)' : v;
  String minus(int i) => '${b[i]} - ${signed(a[i])}';
  if (m[1] != null) {
    return 'sqrt(${[for (var i = 0; i < a.length; i++) '(${minus(i)})^2'].join(' + ')})';
  }
  if (m[3] != null) {
    return '[${[for (var i = 0; i < a.length; i++) '(${a[i]} + ${signed(b[i])})/2'].join(', ')}]';
  }
  if (!flat) return null;
  final p = [for (final v in a) _exact(v)], q = [for (final v in b) _exact(v)];
  final run = q[0] - p[0];
  if (m[2] != null) return '(${minus(1)})/(${minus(0)})';
  if (run.isZero) return q[1] == p[1] ? null : '"x = ${p[0]}"';
  final rise = (q[1] - p[1]) / run, start = p[1] - rise * p[0];
  final lead = rise == Rational.one
      ? 'x'
      : rise == -Rational.one
          ? '-x'
          : rise.isInteger
              ? '${rise}x'
              : '${rise.numerator}x/${rise.denominator}'.replaceFirst(RegExp(r'^1x'), 'x').replaceFirst('-1x', '-x');
  final rest = start.isZero ? '' : ' ${start.sign < 0 ? '-' : '+'} ${start.abs}';
  return rise.isZero ? '"y = $start"' : '"y = $lead$rest"';
}

Rational _exact(String v) {
  final digits = v.contains('.') ? v.length - v.indexOf('.') - 1 : 0;
  return Rational(BigInt.parse(v.replaceFirst('.', '')), BigInt.from(10).pow(digits));
}

/// `cross product (1,2,3) and (4,5,6)`, `Skalarprodukt [1,2] [3,4]`
String? _vectors(String s) {
  const v = r'(?:[A-Za-z] ?= ?)?[(\[<]([^()\[\]<>]*[,;|][^()\[\]<>]*)[)\]>]';
  final m = _re('^(?:the |das )?(?:(cross|vector|kreuz|vektor|produit vectoriel|producto vectorial)|(?:dot|scalar|inner|skalar|produit scalaire|producto escalar))'
          '(?: ?-?(?:product|produkt))?(?: (?:of|von|de|between))? ?$v(?:,| and| x| und| et| y)? ?$v\$')
      .firstMatch(s);
  if (m == null) return null;
  String list(String t) => '[${t.split(RegExp('[,;|]')).map((p) => p.trim()).join(', ')}]';
  return '${m[1] != null ? 'cross' : 'dot'}(${list(m[2]!)}, ${list(m[3]!)})';
}

/// `quartiles 1 2 3 4 5`, `linear regression (1,2) (2,4) (3,5)`,
/// `correlation (1,2) (2,4) (3,5)`, `poisson lambda 3 k 2`
String? _data(String s) {
  const n = r'[-−]?\d+(?:\.\d+)?';
  final quarters = _re('^(?:the )?(?:quartiles?|quartile|cuartiles) (?:(?:of|von|de|der) )?\\[?($n(?:(?:, ?|; ?| )(?:and |und )?$n)+)\\]?\$').firstMatch(s);
  if (quarters != null) {
    final list = '[${RegExp(n).allMatches(quarters[1]!).map((m) => m[0]).join(', ')}]';
    return '[quartile($list, 1), quartile($list, 2), quartile($list, 3)]';
  }
  const p = r'\(\s*[-−]?\d+(?:\.\d+)?\s*[,;|]\s*[-−]?\d+(?:\.\d+)?\s*\)';
  final points = _re('^(?:the )?(?:(correlation|korrelation|corrélation|correlación)(?: coefficient)?|'
          '(?:linear |lineare |least squares )?(?:regression|fit)(?: line| linéaire)?|line of best fit|best fit line|ausgleichsgerade|regressionsgerade|(?:régression|regresión)(?: linéaire| lineal)?|droite de régression|recta de regresión)'
          '(?: (?:of|for|through|von|für|durch|de|pour|para))?:? ?($p(?:,? ?$p)+)\$')
      .firstMatch(s);
  if (points != null) {
    final all = [
      for (final m in RegExp(p).allMatches(points[2]!))
        [for (final v in RegExp(n).allMatches(m[0]!)) v[0]!.replaceFirst('−', '-')]
    ];
    if (points[1] != null) {
      return all.length < 3 ? null : 'cor([${all.map((q) => q[0]).join(', ')}], [${all.map((q) => q[1]).join(', ')}])';
    }
    return _bestLine([for (final q in all) (double.parse(q[0]), double.parse(q[1]))]);
  }
  final rare = _re('^poisson(?: distribution)?,? (?:with )?(?:lambda|λ|mean|mu|μ|rate) ?=? ?(\\d+(?:\\.\\d+)?),? (?:and )?[kx] ?=? ?(\\d+)\$').firstMatch(s);
  return rare == null ? null : 'poissonpdf(${rare[1]}, ${rare[2]})';
}

String? _bestLine(List<(double, double)> points) {
  final n = points.length;
  var mx = 0.0, my = 0.0;
  for (final (x, y) in points) {
    mx += x / n;
    my += y / n;
  }
  var xx = 0.0, xy = 0.0, yy = 0.0;
  for (final (x, y) in points) {
    xx += (x - mx) * (x - mx);
    xy += (x - mx) * (y - my);
    yy += (y - my) * (y - my);
  }
  if (xx == 0) return null;
  final slope = xy / xx, start = my - slope * mx;
  String show(double v) => v
      .toStringAsPrecision(6)
      .replaceFirstMapped(RegExp(r'(\.\d*?)0+(?=e|$)'), (m) => m[1] == '.' ? '' : m[1]!);
  final tail = start.abs() < 1e-12 ? '' : ' ${start < 0 ? '-' : '+'} ${show(start.abs())}';
  final fit = yy == 0 ? '' : ', r² = ${show(xy * xy / (xx * yy))}';
  return '"y = ${show(slope)}x$tail$fit"';
}

/// `long division (x^3 - 1) / (x - 1)`, `Polynomdivision (x^3-1):(x-1)`
String? _divided(String s) {
  final m = _re(r'^(?:(?:polynomial |synthetic )?(?:long )?division|divide polynomials?|polynomdivision|division (?:euclidienne|de polynômes)|división de polinomios)(?: (?:of|von|de))? (.*[a-z].*?)(?: ?[/:÷] ?(?=\()| (?:by|durch|par|entre|por) )(.*[a-z].*)$')
      .firstMatch(s);
  String bare(String t) {
    t = t.trim();
    return RegExp(r'^\([^()]*\)$').hasMatch(t) ? t.substring(1, t.length - 1) : t;
  }
  if (m != null) return 'polydiv(${bare(m[1]!)}, ${bare(m[2]!)})';
  final root = _re(r'^(?:rationali[sz]e(?: the denominator(?: of)?)?|nenner rational machen|rationaliser|racionalizar) (\S.*)$').firstMatch(s);
  return root == null ? null : 'simplify(${bare(root[1]!)})';
}

// === Kitchen ===============================================================

/// Grams in a cup of 236.6 mL, as in the food tables of the USDA.
const _cups = {
  125: 'flour|all-purpose flour|plain flour|wheat flour|mehl|weizenmehl|farine|harina',
  200: 'sugar|white sugar|granulated sugar|zucker|sucre|azúcar',
  220: 'brown sugar|brauner zucker|sucre roux|azúcar moreno',
  120: 'powdered sugar|icing sugar|puderzucker|sucre glace|azúcar glas',
  227: 'butter|beurre|mantequilla',
  339: 'honey|honig|miel',
  244: 'milk|milch|lait|leche',
  237: 'water|wasser|eau|agua',
  218: 'oil|vegetable oil|olive oil|öl|olivenöl|huile|huile d\'olive|aceite|aceite de oliva',
  185: 'rice|reis|riz|arroz',
  81: 'oats|rolled oats|oatmeal|haferflocken|flocons d\'avoine|avena|copos de avena',
  86: 'cocoa|cocoa powder|kakao|kakaopulver|cacao',
  292: 'salt|table salt|salz|sel|sal',
  238: 'cream|sahne|crème|crema|nata',
  245: 'yogurt|yoghurt|joghurt|yaourt|yogur',
};

String? _kitchen(String s) {
  // `100 g in cups flour`, `100 g in cups of flour`
  final turned = _re('^([\\d./ ]+ ?[a-zé.]+) (?:in|to|en) ([a-zéü]+) (?:of |de |von )?([a-zäöüéè\' ]+)\$').firstMatch(s);
  if (turned != null &&
      _measure(turned[2]!) != null &&
      _cups.values.any((names) => names.split('|').contains(turned[3]!.toLowerCase()))) {
    s = '${turned[1]} ${turned[3]} in ${turned[2]}';
  }
  final m = _re('^(\\d+(?:\\.\\d+)?|(?:\\d+ )?\\d+/\\d+|an?|eine?) ?([a-zé.]+)(?: of| de| d\'| von)? '
              '(.+?)(?: (?:in|to|into|en|à|a) (?:the )?([a-zéü]+))?\$')
      .firstMatch(s);
  if (m == null) return null;
  final food = m[3]!.toLowerCase();
  int? grams;
  for (final e in _cups.entries) {
    if (e.value.split('|').contains(food)) grams = e.key;
  }
  if (grams == null) return null;
  final from = _measure(m[2]!), to = m[4] == null ? null : _measure(m[4]!);
  if (from == null || m[4] != null && to == null) return null;
  final amount = RegExp(r'^\d').hasMatch(m[1]!) ? '(${m[1]!.replaceFirst(' ', ' + ')})' : '1';
  final heavy = _weights.contains(from);
  // `100 g flour in oz` needs no table.
  if (to != null && _weights.contains(to) == heavy) return '$amount $from to $to';
  // The table is no better than three digits.
  return heavy
      ? '$amount $from / ($grams g/cup) to ${to ?? 'cup'} to 3 digits'
      : '$amount $from * $grams g/cup to ${to ?? 'g'} to 3 digits';
}

const _weights = {'g', 'kg', 'oz', 'lb'};

String? _measure(String word) {
  const names = {
    'cup': 'cups?|tassen?|tasses?|tazas?',
    'tbsp': 'tbsps?|tablespoons?|el|esslöffel|cs|cuillères?|cucharadas?',
    'tsp': 'tsps?|teaspoons?|tl|teelöffel|cc|cucharaditas?',
    'mL': 'ml|millilit(?:er|re)s?|mililitros?',
    'L': 'l|lit(?:er|re)s?|litros?',
    'fl_oz': 'floz',
    'g': 'g|gr|grams?|grammes?|gramm|gramos?',
    'kg': 'kg|kilos?|kilograms?|kilogramm',
    'oz': 'oz|ounces?|unzen?|onces?|onzas?',
    'lb': 'lbs?|pounds?|libras?',
  };
  for (final e in names.entries) {
    if (_re('^(?:${e.value})\$').hasMatch(word.replaceAll('.', ''))) return e.key;
  }
  return null;
}

// === One unit in another ===================================================

String? _spans(String s) {
  // `seconds in a day`, `Sekunden in einem Tag`
  final m = _re(r'^(?:how many |wie ?viele |combien (?:de |d.)|cuántos |cuántas )?'
              r'([a-zäöüéíñ]+) (?:are |is )?(?:there )?(?:in|per|pro|dans|par|en|por|hat|hay en) '
              r'(?:an? |one |the |einem |einer |eine? |une? |una? )([a-zäöüéíñ]+)$')
      .firstMatch(s);
  if (m == null) return null;
  final small = _plainUnit(m[1]!), large = _plainUnit(m[2]!);
  return small == null || large == null || small == large
      ? null
      : '${large == 'year' ? '365 days' : '1 $large'} to $small';
}

String? _plainUnit(String word) {
  const times = {
    's': 'sekunden?|secondes?|segundos?|seconds?',
    'min': 'minuten?|minutos?|minutes?',
    'h': 'stunden?|heures?|horas?|hours?',
    'day': 'tage?n?|jours?|journée|días?|days?',
    'week': 'wochen?|semaines?|semanas?|weeks?',
    'month': 'monate?n?|mois|mes|meses|months?',
    'year': 'jahre?n?|années?|ans?|años?|years?',
  };
  for (final e in times.entries) {
    if (_re('^(?:${e.value})\$').hasMatch(word)) return e.key;
  }
  final w = word.toLowerCase();
  if (w == 'feet' || w == 'foot') return 'ft';
  if (w.length < 4) return null;
  for (final name in [w, if (w.endsWith('es')) w.substring(0, w.length - 2), if (w.endsWith('s')) w.substring(0, w.length - 1)]) {
    if (CalcUnits.byName(name) != null) return name;
  }
  return null;
}

// === Money =================================================================

String? _interest(String s) {
  // `45 L at 1.75 €/L`
  final priced = _re(r'^(\d+(?:\.\d+)? ?([a-z]+)) (?:at|à|a|zu|für|for|@) ((?:[$€£] ?)?\d+(?:\.\d+)? ?(?:[$€£]|eur|usd|gbp|chf)? ?(?:/|per|pro|par|por) ?([a-z]+))$')
      .firstMatch(s);
  if (priced != null && RegExp(r'[$€£]|eur|usd|gbp|chf', caseSensitive: false).hasMatch(priced[3]!)) {
    final per = priced[3]!.replaceFirst(_re(' ?(?:per|pro|par|por) ?'), '/');
    return '${priced[1]} * $per';
  }
  const amount = r'([$€£]?\s?\d+(?:\.\d+)?(?:\s?(?:[$€£]|EUR|USD|GBP|CHF)(?![a-z]))?)';
  const rate = '$_number ?(?:%|percent|prozent)';
  const years = r'(\d+(?:\.\d+)?) ?(?:years?|yrs?|jahre?n?|ans|années|años)';
  // `inflation 100 € 3% 10 years`: what costs 100 € now costs then.
  final dearer = _re('^(?:inflation|teuerung|inflación)(?: (?:of|on|for|auf|von|für|sur|de|sobre))? $amount,?(?: (?:at|bei|mit|zu|à|al))? $rate,?(?: (?:for|over|in|after|über|nach|sur|pendant|en|durante))? $years\$')
      .firstMatch(s);
  final later = _re('^$amount (?:in|after|nach|dans|en) $years (?:at|with|bei|mit|avec|con) $rate (?:inflation|teuerung|d.inflation|de inflación)\$')
      .firstMatch(s);
  if (dearer != null || later != null) {
    final (price, percent, time) = dearer != null
        ? (dearer[1], dearer[2], dearer[3])
        : (later![1], later[3], later[2]);
    return '$price * (1 + $percent/100)^$time to 2 decimals';
  }
  // `1000 at 5% for 10 years compounded monthly`
  final often = _re('^(?:(compound interest|interest)(?: (?:on|of))? )?$amount,? (?:at |with )?$rate,? (?:for |over )?$years,? '
          r'(?:compound(?:ed|ing) )?(annually|yearly|semi-?annually|quarterly|monthly|weekly|daily)$')
      .firstMatch(s);
  if (often != null) {
    final n = switch (often[5]!.toLowerCase()[0]) {
      'q' => 4, 'm' => 12, 'w' => 52, 'd' => 365, 's' => 2, _ => 1, //
    };
    final growth = '(1 + ${often[3]}/${100 * n})^($n*${often[4]})';
    return often[1] == null
        ? '${often[2]} * $growth to 2 decimals'
        : '${often[2]} * ($growth - 1) to 2 decimals';
  }
  // The interest alone; `1000 at 5% for 10 years` is what it grows to.
  final earned = _re('^(?:(compound|simple) )?(?:interest|zinsen|intérêts|intereses)(?: (?:on|of|for|auf|für|von|sur|sobre|de))? $amount,?(?: (?:at|bei|zu|mit|à|al))? $rate,?'
              '(?: (?:for|over|für|über|in|pendant|sur|durante|en))? $years\$')
      .firstMatch(s);
  if (earned != null) {
    final [p, r, n] = [for (var i = 2; i < 5; i++) earned[i]!];
    return earned[1]?.toLowerCase() == 'simple'
        ? '$p * $r/100 * $n to 2 decimals'
        : '$p * ((1 + $r/100)^$n - 1) to 2 decimals';
  }
  final monthly = _re('^(?:the )?(?:monthly )?(?:payments?|instal?lments?|rate) (?:on |for |of )?$amount,?'
              '(?: at)? $rate,?(?: (?:for|over))? $years\$')
      .firstMatch(s);
  if (monthly != null) return 'loan(${monthly[1]}, ${monthly[2]}%, ${monthly[3]})';
  // `save 100 monthly for 10 years at 5%`, `100 a month at 5% for 10 years`
  final saved = _re('^(?:sav(?:e|ing)|invest(?:ing)?|spare|sparen|sparplan|épargner|ahorrar)?:? ?$amount '
              r'(?:monthly|per month|a month|each month|every month|monatlich|im monat|pro monat|par mois|al mes)'
              ',? (?:(?:for |over |für |pendant |durante )?$years,? (?:at |with |zu |mit |bei |à |al )?$rate|'
              '(?:at |with |zu |mit |bei |à |al )?$rate,? (?:for |over |für |pendant |durante )?$years)\$')
      .firstMatch(s);
  if (saved != null) {
    final n = saved[2] ?? saved[5]!, r = saved[3] ?? saved[4]!;
    return double.parse(r) == 0
        ? '${saved[1]} * 12 * $n'
        : '${saved[1]} * ((1 + $r/1200)^(12*$n) - 1) / ($r/1200) to 2 decimals';
  }
  final twice = _re('^(?:how long (?:does it take )?to |time to |years to )?double (?:$amount |money |your money )?(?:at|with) $rate\$')
      .firstMatch(s);
  if (twice != null) return '(ln(2)/ln(1 + ${twice[2]}/100)) years to 2 decimals';
  return null;
}

// === Counting and chance ===================================================

String? _counting(String s) {
  final power = _re('^(?:the )?(square|cube) of $_number\$').firstMatch(s);
  if (power != null) return '${power[2]}^${power[1]!.toLowerCase() == 'cube' ? 3 : 2}';
  final ways = _re(r'^(?:the )?(?:number of )?(permutations?|combinations?) of (\d+)(?: (from|in|out of|taken|choose) (\d+)(?: at a time)?)?(?: (?:things|items|objects|elements))?$')
      .firstMatch(s);
  if (ways != null) {
    final all = ways[1]!.toLowerCase().startsWith('p');
    if (ways[4] == null) return all ? '${ways[2]}!' : null;
    // `3 from 10`, but `10 taken 3 at a time`
    final turned = const {'taken', 'choose'}.contains(ways[3]!.toLowerCase());
    final n = ways[turned ? 2 : 4]!, k = ways[turned ? 4 : 2]!;
    return '${all ? 'nPr' : 'nCr'}($n, $k)';
  }
  final coins = _re(r'^(?:(?:the )?(?:probability|chance|odds) of (?:getting )?)?(exactly |at least |at most )?(\d+) (?:heads|tails) in (\d+) (?:coin )?(?:flips|tosses|throws|coins)$')
      .firstMatch(s);
  if (coins != null) {
    final k = int.parse(coins[2]!), n = int.parse(coins[3]!);
    return switch (coins[1]?.trim().toLowerCase()) {
      'at least' => k == 0 ? '1' : '1 - binomcdf(${k - 1}, $n, 1/2)',
      'at most' => 'binomcdf($k, $n, 1/2)',
      _ => 'binompmf($k, $n, 1/2)',
    };
  }
  return null;
}

// === Motion and the sky ====================================================

/// Gravity at the surface in m/s², from NASA's fact sheets.
const _gravity = {
  'moon|mond|lune|luna': '1.62',
  'mercury|merkur|mercure|mercurio': '3.7',
  'venus|vénus': '8.87',
  'earth|erde|terre|tierra': '9.80665',
  'mars|marte': '3.73',
  'jupiter|júpiter': '24.79',
  'saturn|saturne|saturno': '10.44',
  'uranus|urano': '8.87',
  'neptune|neptun|neptuno': '11.15',
  'pluto|pluton|plutón': '0.62',
  'sun|sonne|soleil|sol': '274',
};

String? _motion(String s) {
  final where = _re(r"^(?:(?:the )?(?:gravity|schwerkraft|gravité|gravedad)|(?:the )?(?:weight|gewicht|poids|peso) (?:of |von |de )?(\d+(?:\.\d+)? ?(?:kg|lbs?|g)))"
              r" (?:on|of|auf|sur|en) (?:the |dem |der |la |le |el )?([a-zéúó]+)$")
      .firstMatch(s);
  if (where != null) {
    for (final e in _gravity.entries) {
      if (e.key.split('|').contains(where[2]!.toLowerCase())) {
        return where[1] == null
            ? '${e.value} m/s^2'
            : '${where[1]} * ${e.value} m/s^2 to N';
      }
    }
    return null;
  }
  // `speed 150 km in 2 h`
  // One amount of time
  final asked = s;
  s = s.replaceAllMapped(_re(r'(\d+) ?h(?:ours?)? ?(\d+) ?min(?:utes?)?(?![a-z])'),
      (m) => '${int.parse(m[1]!) * 60 + int.parse(m[2]!)} min');
  final speed = _re('^(?:average )?(?:speed|geschwindigkeit|vitesse|velocidad)(?: of| for| von| de)? '
              '$_number ?(km|m|miles?|mi) (?:(?:in|en) )?$_number ?(h|hours?|min|minutes?|s|seconds?|stunden?|minuten?|sekunden?)\$')
      .firstMatch(s);
  if (speed != null) {
    return '${speed[1]} ${speed[2]} / (${speed[3]} ${_plainUnit(speed[4]!) ?? speed[4]})'
        '${asked == s ? '' : speed[2]!.startsWith('k') ? ' to km/h' : speed[2] == 'm' ? ' to m/s' : ' to mph'}';
  }
  // `marathon in 4 hours pace`, `40 min for 5 miles`
  s = s.replaceFirstMapped(_re(r'\b(half[- ]?|halb)?marathon\b'), (m) => m[1] == null ? '42.195 km' : '21.0975 km');
  final run = _re('^$_number ?(h|hours?|min|minutes?|minuten?) (?:for|für|pour|para) $_number ?(km|miles?|mi)(?: (?:pace|tempo|allure|ritmo))?\$').firstMatch(s);
  if (run != null) s = '${run[3]} ${run[4]} in ${run[1]} ${run[2]} pace';
  // `pace 10 km 50 min`, `10 km in 50 min pace`
  final pace = _re('^(?:(?:my |running )?(?:pace|tempo|allure|ritmo)(?: of| for| von| bei| de)? )$_number ?(km|miles?|mi) (?:in |en )?$_number ?(h|hours?|min|minutes?|minuten?)\$')
          .firstMatch(s) ??
      _re('^$_number ?(km|miles?|mi) (?:in|en) $_number ?(h|hours?|min|minutes?|minuten?) (?:pace|tempo|allure|ritmo)\$').firstMatch(s);
  if (pace != null) {
    final far = pace[2]!.toLowerCase().startsWith('m') ? 'mi' : 'km';
    // `5:41 min/km`, as a watch shows it
    final seconds = (double.parse(pace[3]!) *
            (pace[4]!.toLowerCase().startsWith('h') ? 3600 : 60) /
            double.parse(pace[1]!));
    if (seconds.isFinite && seconds.round() % 60 != 0) {
      final s = seconds.round();
      return '"${s ~/ 60}:${'${s % 60}'.padLeft(2, '0')} min/$far"';
    }
    return '${pace[3]} ${pace[4]!.toLowerCase().startsWith('h') ? 'h' : 'min'} / (${pace[1]} $far) to min/$far';
  }
  // `40 h/week * 25 €/h`: hours over weeks would be a mere number.
  final wage = _re('^$_number ?(?:h|hours?|stunden?|heures?|horas?) ?(?:/|per|a|an|pro|die|par|por|a la) ?'
          r'(day|week|month|year|tag|woche|monat|jahr|jour|semaine|mois|an|día|semana|mes|año) ?(?:\*|x|×|at|à|for|zu|für|a) ?'
          '([\$€£¥]? ?\\d+(?:[.,]\\d+)? ?(?:[\$€£¥]|[A-Z]{3})?) ?(?:/|per|an|pro|die|par|por|la) ?(?:h|hour|stunde|heure|hora)\$')
      .firstMatch(s);
  if (wage != null && RegExp(r'[$€£¥]|[A-Z]{3}').hasMatch(wage[3]!)) {
    const spans = {
      'day': 'day|tag|jour|día', 'week': 'week|woche|semaine|semana', //
      'month': 'month|monat|mois|mes', 'year': 'year|jahr|an|año',
    };
    final span = spans.entries
        .firstWhere((e) => e.value.split('|').contains(wage[2]!.toLowerCase()))
        .key;
    return '${wage[1]} * ${wage[3]!.trim()}/$span';
  }
  final digits = _digits(s);
  if (digits != null) return digits;
  // `correlation 1 2 3, 2 4 7`
  const list = r'[\[(]?((?:-?\d+(?:\.\d+)?[ ,]+)+-?\d+(?:\.\d+)?)[\])]?';
  final pairs = _re('^(?:the )?(?:correlation|korrelation|corrélation|correlación)(?: coefficient)?(?: of| between| von| zwischen| de| entre)? '
              '$list ?(?:;| and | und | et | y |, ) ?$list\$')
          .firstMatch(s);
  if (pairs != null) {
    List<String> items(String t) => [for (final m in RegExp(r'-?\d+(?:\.\d+)?').allMatches(t)) m[0]!];
    final x = items(pairs[1]!), y = items(pairs[2]!);
    if (x.length == y.length) return 'pearson([${x.join(', ')}], [${y.join(', ')}])';
  }
  // `6.5 l/100km for 450 km`
  final fuel = _re('^$_number ?l ?/ ?100 ?km (?:for|over|für|auf|pour|para|sur) $_number ?km\$').firstMatch(s);
  if (fuel != null) return '${fuel[1]} L/100 km * ${fuel[2]} km';
  final steep = _re('^(?:the )?(?:angle|winkel)(?: of| von| for| bei)?(?: an?)? (?:slope|grade|gradient|steigung|gefälle)(?: of| von)? $_number ?%\$')
          .firstMatch(s) ??
      _re('^(?:slope|grade|steigung|gefälle) $_number ?% (?:in|to) (?:degrees|deg|°|grad)\$').firstMatch(s);
  if (steep != null) return 'atan(${steep[1]}/100) to deg';
  return null;
}

/// `number of digits in 2^100`, `last digit of 7^100`, `Quersumme von 12345`
String? _digits(String s) {
  const of = '(?:in|of|von|de|del|du)';
  final count = _re('^(?:(?:the )?(?:number|count) of digits|how many digits(?: (?:are|does|has))?|(?:anzahl der|wie viele) (?:stellen|ziffern)|'
          'nombre de chiffres|número de (?:cifras|dígitos)) ?$of? (.+?)(?: have)?\$')
      .firstMatch(s);
  if (count != null && RegExp(r'\d').hasMatch(count[1]!)) return 'count(integerDigits(${count[1]}))';
  final last = _re('^(?:the )?(?:last|letzte[n]?|dernier|último)s? (?:(\\d+|two|three) )?(?:digits?|stellen?|ziffern?|chiffres?|dígitos?) $of (.+)\$')
      .firstMatch(s);
  if (last != null && RegExp(r'\d').hasMatch(last[2]!)) {
    final n = switch (last[1]?.toLowerCase()) {
      null => 1, 'two' => 2, 'three' => 3, final t => int.parse(t) };
    return n < 1 || n > 20 ? null : 'mod(${last[2]}, ${'1'.padRight(n + 1, '0')})';
  }
  final sum = _re('^(?:the )?(?:(?:sum of (?:the )?digits|digit(?:al)? sum|cross sum|quersumme|somme des chiffres|suma de (?:las cifras|los dígitos))) ?$of? (.+)\$')
      .firstMatch(s);
  return sum == null || !RegExp(r'\d').hasMatch(sum[1]!) ? null : 'digitSum(${sum[1]})';
}
