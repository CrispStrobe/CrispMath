// lib/utils/school_questions.dart
//
// `sector area radius 5 angle 60`, `radius of a circle with area 50`,
// `anagrams of banana`, `confidence interval mean 50 sd 10 n 100`, `pH of
// 0.001 M`: figures, counting, samples and solutions. A table says what is
// asked for and which values it takes; those without a name fill the places
// that are left, in order.

import '../engine/calc/calc_units.dart';

final _patterns = <String, RegExp>{};
RegExp _re(String pattern) =>
    _patterns[pattern] ??= RegExp(pattern, caseSensitive: false);

/// What the values are called.
const _roles = {
  'r': 'radius|r|halbmesser|rayon|radio',
  'd': 'diameter|d|durchmesser|diamètre|diámetro',
  'w': 'central angle|angle|θ|winkel|mittelpunktswinkel|ángulo',
  'h': 'height|h|altitude|höhe|hauteur|altura',
  's': 'side length|sides|side|edges|edge|s|seitenlänge|seite|kantenlänge|kante|côté|arête|lado|arista',
  'g': 'base|b|grundseite|grundlinie|basis',
  'q': 'diagonals|diagonal|diagonalen|diagonale',
  'A': 'base area|area|a|surface area|grundfläche|surface|fläche|flächeninhalt|oberfläche|aire|área',
  'V': 'volume|v|volumen',
  'C': 'circumference|perimeter|c|umfang|circonférence|périmètre|circunferencia|perímetro',
  'm': 'mean|average|mu|μ|x̄|mittelwert|moyenne|media',
  'σ': 'standard deviation|std dev|stdev|sd|s|sigma|σ|standardabweichung|écart-type|écart type|desviación estándar',
  'n': 'sample size|n|stichprobe|stichprobengröße',
  'p': 'proportion|p|anteil',
  'z': 'confidence level|confidence|level|konfidenzniveau|niveau',
};

const _n = r'\d+(?:\.\d+)?(?:e-?\d+)?(?:/\d+)?';

/// The values in [text] with their roles, or null if anything else is there.
/// [places] are the roles that count here, `s` is a side or a deviation.
List<(String?, String)>? _values(String text, String places) {
  final names = [
    for (final role in places.split(''))
      for (final word in _roles[role]!.split('|')) (word, role)
  ]..sort((a, b) => b.$1.length.compareTo(a.$1.length));
  final word = names.map((n) => RegExp.escape(n.$1)).join('|');
  final item = _re('\\s*(?:[,;]|\\b(?:and|und|et|y|with|mit|avec|con|of|von|de|by|x|a|an|the|einem?r?|at|bei|equal)\\b|×)*\\s*'
      '(?:($word)(?![A-Za-zÀ-ÿ])\\s*(?:=|:|is|of|von|de)?\\s*)?(-?$_n)\\s*(%|°|[A-Za-zµ]+(?:\\^?[23²³])?(?![\\wÀ-ÿ]))?');
  final joins = _re('^(?:and|und|et|y|with|mit|avec|con|by|x|at|bei)\$');
  final out = <(String?, String)>[];
  var end = 0;
  while (end < text.length) {
    if (text.substring(end).trim().isEmpty) break;
    final m = item.matchAsPrefix(text, end);
    if (m == null || m.end == end) return null;
    var unit = m[3] ?? '';
    end = m.end;
    if (unit.isNotEmpty) {
      final isName = names.any((n) => n.$1 == unit.toLowerCase());
      final known = unit == '%' || unit == '°' ||
          CalcUnits.byName(unit.replaceFirst(RegExp(r'\^?[23²³]$'), '')) != null;
      if (joins.hasMatch(unit) || isName && !known || isName && places.contains('m')) {
        end -= unit.length;
        unit = '';
      } else if (!known) {
        return null;
      }
    }
    final role = m[1] == null
        ? null
        : names.firstWhere((n) => n.$1 == m[1]!.toLowerCase(), orElse: () => (m[1]!, '')).$2;
    if (role == '') return null;
    // `m2` is a square metre.
    unit = unit.replaceFirstMapped(RegExp(r'(?<=[A-Za-z])\^?([23²³])$'),
        (m) => '^${const {'²': '2', '³': '3'}[m[1]] ?? m[1]}');
    out.add((role, unit.isEmpty ? (m[2]!.contains('/') ? '(${m[2]})' : m[2]!) : '(${m[2]}${unit == '%' || unit == '°' ? '' : ' '}$unit)'));
  }
  return out;
}

/// [values] at the [places] of a formula: by name, the others in order.
Map<String, String>? _placed(List<(String?, String)> values, String places) {
  final slots = places.split('');
  if (values.length != slots.length) return null;
  final out = <int, String>{};
  for (final (role, value) in values) {
    if (role == null) continue;
    final at = [for (var i = 0; i < slots.length; i++) if (slots[i] == role && !out.containsKey(i)) i].firstOrNull;
    if (at == null) return null;
    out[at] = value;
  }
  for (final (role, value) in values) {
    if (role != null) continue;
    out[[for (var i = 0; i < slots.length; i++) if (!out.containsKey(i)) i].first] = value;
  }
  // Two sides of one kind are `s` and `s2`.
  return {
    for (var i = 0; i < slots.length; i++)
      '${slots[i]}${slots.indexOf(slots[i]) == i ? '' : '2'}': out[i]!
  };
}

const _area = 'area|surface(?: area)?|fläche|flächeninhalt|oberfläche|aire|superficie|área';
const _volume = 'volume|volumen';
const _around = 'perimeter|circumference|umfang|périmètre|circonférence|perímetro|circunferencia';
const _circle = 'circle|kreis(?:es)?|cercle|círculo';
const _sphere = 'sphere|ball|kugel|sphère|esfera';

/// What is asked for, of what, the values in their order and the formula.
const _figures = <(String, String, String, String)>[
  ('radius|halbmesser|rayon|radio', _circle, 'A', 'sqrt({A}/pi)'),
  ('radius|halbmesser|rayon|radio', _circle, 'C', '{C}/(2*pi)'),
  ('radius|halbmesser|rayon|radio', _circle, 'd', '{d}/2'),
  ('diameter|durchmesser|diamètre|diámetro', _circle, 'A', '2*sqrt({A}/pi)'),
  ('diameter|durchmesser|diamètre|diámetro', _circle, 'C', '{C}/pi'),
  ('diameter|durchmesser|diamètre|diámetro', _circle, 'r', '2*{r}'),
  (_area, _circle, 'C', '{C}^2/(4*pi)'),
  (_around, _circle, 'A', '2*sqrt(pi*{A})'),
  ('radius|halbmesser|rayon|radio', _sphere, 'V', 'cbrt(3*{V}/(4*pi))'),
  ('radius|halbmesser|rayon|radio', _sphere, 'A', 'sqrt({A}/(4*pi))'),
  ('side(?: length)?|seite|seitenlänge|côté|lado', 'square|quadrats?|carré|cuadrado', 'A', 'sqrt({A})'),
  ('side(?: length)?|seite|seitenlänge|côté|lado', 'square|quadrats?|carré|cuadrado', 'C', '{C}/4'),
  ('side(?: length)?|seite|seitenlänge|côté|lado', 'square|quadrats?|carré|cuadrado', 'q', '{q}/sqrt(2)'),
  ('side(?: length)?|edge|seite|kante|kantenlänge|arête|arista', 'cube|würfels?|cubo', 'V', 'cbrt({V})'),
  ('height|höhe|hauteur|altura', 'triangle|dreiecks?|triángulo', 'Ag', '2*{A}/{g}'),
  ('height|höhe|hauteur|altura', 'equilateral triangle|gleichseitigen dreiecks?', 's', 'sqrt(3)/2*{s}'),
  ('base|grundseite|basis', 'triangle|dreiecks?|triángulo', 'Ah', '2*{A}/{h}'),
  ('height|höhe|hauteur|altura', 'cylinder|zylinders?|cylindre|cilindro', 'Vr', '{V}/(pi*{r}^2)'),
  ('radius|halbmesser|rayon|radio', 'cylinder|zylinders?|cylindre|cilindro', 'Vh', 'sqrt({V}/(pi*{h}))'),
  ('height|höhe|hauteur|altura', 'cone|kegels?|cône|cono', 'Vr', '3*{V}/(pi*{r}^2)'),
  (_area, '(?:circular )?sector|kreissektors?|kreisausschnitts?|secteur|sector circular', 'rw', '{w}/360*pi*{r}^2'),
  ('arc length|length|bogenlänge|länge|longueur|longitud', '|arc|(?:circle |circular )?arc|sector|kreisbogens?|kreissektors?', 'rw', '{w}/360*2*pi*{r}'),
  ('chord length|length|sehnenlänge|länge', '|chord|kreissehne|sehne', 'rw', '2*{r}*sin(({w}/2)°)'),
  (_area, 'trapezoid|trapezium|trapez(?:es)?|trapèze|trapecio', 'ggh', '({g} + {g2})/2*{h}'),
  (_area, 'parallelogram|parallelogramms?|parallélogramme|paralelogramo', 'gh', '{g}*{h}'),
  (_area, 'rhombus|kite|raute|drachens?|drachenvierecks?|losange|rombo', 'qq', '{q}*{q2}/2'),
  (_area, 'ellipse|oval|elipse', 'rr', 'pi*{r}*{r2}'),
  (_area, '(?:circular )?ring|annulus|kreisrings?|anneau|corona circular', 'rr', 'pi*({r}^2 - {r2}^2)'),
  (_area, 'equilateral triangle|gleichseitigen dreiecks?|triangle équilatéral|triángulo equilátero', 's', 'sqrt(3)/4*{s}^2'),
  (_volume, 'hemisphere|half sphere|halbkugel|hémisphère|semiesfera', 'r', '2/3*pi*{r}^3'),
  (_volume, 'torus|donut|toro?|tore', 'rr', '2*pi^2*{r}*{r2}^2'),
  (_area, 'torus|donut|toro?|tore', 'rr', '4*pi^2*{r}*{r2}'),
  (_volume, '(?:square )?pyramid|pyramide|pirámide', 'gh', '{g}^2*{h}/3'),
  (_volume, '(?:rectangular )?pyramid|pyramide|pirámide', 'ggh', '{g}*{g2}*{h}/3'),
  (_volume, 'pyramid|cone|pyramide|kegels?|cône|pirámide|cono', 'Ah', '{A}*{h}/3'),
  (_volume, 'prism|cylinder|prismas?|zylinders?|prisme|cylindre|cilindro', 'Ah', '{A}*{h}'),
];

const _corners = {
  3: 'triangle|dreiecks?|triángulo', 4: 'quadrilateral|vierecks?|quadrilatère|cuadrilátero', //
  5: 'pentagon|fünfecks?|pentagone|pentágono', 6: 'hexagon|sechsecks?|hexagone|hexágono',
  7: 'heptagon|siebenecks?|heptagone|heptágono', 8: 'octagon|achtecks?|octogone|octógono',
  9: 'nonagon|neunecks?', 10: 'decagon|zehnecks?|décagone|decágono', 12: 'dodecagon|zwölfecks?',
};

const _start = r'^(?:calculate |find |what is |berechne )?(?:the |die |der |das |den |la |le |el )?';
const _ofA = r"(?: (?:of|for|in|von|vom|in|de|du|del|eines?r?|des|der))*(?: (?:an?|the|einem|einer|une?|una?|d'un|d'une))? ?";

/// [s], which has single spaces and no question mark, as a formula or null.
String? readSchoolQuestion(String s) =>
    _figure(s) ?? _polygon(s) ?? _count(s) ?? _dice(s) ?? _shopping(s) ?? _sample(s) ?? _average(s) ?? _chemistry(s) ?? _daily(s);

String? _figure(String s) {
  for (final (what, shape, places, formula) in _figures) {
    // `sector area radius 5`, `area of a sector radius 5`
    final m = _re('$_start(?:(?:$what)$_ofA(?:regular )?(?:$shape)|(?:$shape) (?:$what))(?: (?:with|mit|avec|con|if|whose|when))?(?: (?:an?|the|einem|einer))? (\\S.*)\$')
        .firstMatch(s);
    if (m == null) continue;
    final given = _values(m[1]!, places.split('').toSet().join());
    final at = given == null ? null : _placed(given, places);
    if (at == null) continue;
    // What is no name decides nothing between area and circumference.
    if (what.startsWith('radius') || what.startsWith('diam') || what.startsWith('side') || places == 'Ah' && what == _volume) {
      if (places.length == 1 && given!.single.$1 == null) continue;
      if (places == 'Ah' && given!.every((g) => g.$1 != 'A')) continue;
    }
    if (at['w'] case final angle?) {
      final degrees = angle.replaceFirst(_re(r'\s*(?:°|deg(?:rees?)?|grad)\)$'), ')');
      if (degrees.contains(_re('[a-z]'))) {
        // Radians
        final w = degrees.replaceFirst(_re(r'\s*rad(?:ians?)?\)$'), ')');
        if (w.contains(_re('[a-z]'))) return null;
        at['w'] = '($w*180/pi)';
      } else {
        at['w'] = degrees.replaceAll(RegExp('[()]'), '');
      }
    }
    return formula.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => at[m[1]]!);
  }
  // `volume 30 cm x 20 cm x 10 cm`, `area 30x20 cm`
  final sides = _re('$_start(?:($_volume)|$_area)(?:$_ofA(?:box|room|rectangle|cuboid|rechtecks?|quaders?|raum(?:es)?|caja|boîte))?(?: (?:of|von|de))? ((?:$_n ?(?:[a-z]{1,2})? ?(?:x|×|by|mal) ?){1,2}$_n ?(?:[a-z]{1,2})?)\$')
      .firstMatch(s);
  if (sides != null) {
    final all = sides[2]!.split(_re(r' ?(?:x|×|by|mal) ?(?=\d)'));
    final last = _re(r'[a-z]+$').firstMatch(all.last)?[0];
    if (all.length != (sides[1] != null ? 3 : 2) || last != null && CalcUnits.byName(last) == null) return null;
    return all.map((v) => last == null || v.contains(_re(r'[a-z]$')) ? v : '$v $last').join(' * ');
  }
  final screen = _re('$_start(?:diagonal(?:e)?)$_ofA(\\d+(?:\\.\\d+)?) ?(?:x|×|by|mal) ?(\\d+(?:\\.\\d+)?)( ?[a-z]{1,2})?\$').firstMatch(s);
  if (screen == null) return null;
  final unit = screen[3]?.trim();
  String side(String v) => unit == null ? v : '($v $unit)';
  return 'sqrt(${side(screen[1]!)}^2 + ${side(screen[2]!)}^2)';
}

String? _polygon(String s) {
  final kinds = [for (final e in _corners.entries) '(?:${e.value})'].join('|');
  int? corners(String word) {
    final digits = RegExp(r'^\d+').firstMatch(word)?[0];
    if (digits != null) return int.parse(digits);
    for (final e in _corners.entries) {
      if (_re('^(?:${e.value})\$').hasMatch(word)) return e.key;
    }
    return null;
  }

  final m = _re('$_start(?:(sum of (?:the )?(?:interior )?angles|(?:interior )?angle sum|innenwinkelsumme|winkelsumme)|(interior angles?|innenwinkel)|(exterior angles?|außenwinkel)|(?:number of )?(diagonals|diagonalen))'
          '$_ofA(?:regular |regelmäßigen? )?($kinds|\\d+[- ]?(?:gon|ecks?|sided polygon))\$')
      .firstMatch(s);
  if (m != null) {
    final n = corners(m[5]!);
    if (n == null || n < 3) return null;
    if (m[1] != null) return '"${(n - 2) * 180}°"';
    if (m[4] != null) return '$n*($n - 3)/2';
    final angle = m[2] != null ? (n - 2) * 180 / n : 360 / n;
    return '"${angle == angle.roundToDouble() ? angle.toInt() : angle.toStringAsPrecision(8)}°"';
  }
  final size = _re('$_start(?:($_area)|($_around))$_ofA(?:regular |regelmäßigen? )?($kinds|\\d+[- ]?(?:gon|ecks?)) (?:with |mit )?(\\S.*)\$').firstMatch(s);
  if (size == null) return null;
  final n = corners(size[3]!);
  final at = _values(size[4]!, 's');
  if (n == null || n < 5 || at == null || at.length != 1) return null;
  final side = at.single.$2;
  return size[2] != null ? '$n*$side' : '$n*$side^2/(4*tan((180/$n)°))';
}

String? _count(String s) {
  // `anagrams of BANANA`
  final word = _re(r"^(?:number of |how many )?(?:distinct )?(?:anagrams?|permutations?|arrangements?|anagramme|permutationen|anagrammes|anagramas|permutaciones)(?: (?:of|von|de|for))?(?: the)?(?: (?:letters?(?: (?:in|of))?|word))* ?(?:the word )?([a-zäöüéèñ]{3,20})$")
      .firstMatch(s)?[1];
  if (word != null && !const {'days', 'weeks', 'objects', 'things'}.contains(word.toLowerCase())) {
    final letters = <String, int>{};
    for (final c in word.toLowerCase().split('')) {
      letters[c] = (letters[c] ?? 0) + 1;
    }
    final twice = [for (final n in letters.values) if (n > 1) '$n!'];
    return '${word.length}!${twice.isEmpty ? '' : '/(${twice.join('*')})'}';
  }
  final row = _re(r'^(?:in )?(?:how many|number of) ways (?:(?:can|could) (?:you |i |we )?|(?:are there )?to )?(?:arrange|order|line up|seat) (\d{1,4}) [a-z]+(?: (?:be )?(?:arranged|ordered|seated))?(?: in a (?:row|line)| on a shelf)?$')
          .firstMatch(s) ??
      _re(r'^(?:in )?(?:how many|number of) ways can (\d{1,4}) [a-z]+ be (?:arranged|ordered|seated|lined up)(?: in a (?:row|line))?$').firstMatch(s);
  if (row != null) return '${row[1]}!';
  final chosen = _re(r'^(?:in )?(?:how many|number of) (?:ways|combinations|possibilities) (?:(?:are there )?to |can (?:you |i |we ))?(?:choose|pick|select) (\d{1,4}) (?:[a-z]+ )?(?:from|out of|of) (\d{1,4})(?: [a-z]+)?$').firstMatch(s);
  if (chosen != null) return 'nCr(${chosen[2]}, ${chosen[1]})';
  const times = {'once': 1, 'twice': 2, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6};
  // `probability of rolling a 6 twice`, `chance of 3 heads in a row`,
  // `probability of at least one 6 in 4 rolls`
  final least = _re(r'^(?:the )?(?:probability|chance|odds) (?:of|to) (?:(?:get|getting|roll|rolling) )?at least (?:one|a) (six|[1-6]|heads?|tails?) (?:in|with|from) (\d{1,3}|two|three|four|five|six) (?:rolls?|throws?|dice|tosses|flips|coins?)$')
      .firstMatch(s);
  if (least != null) {
    final n = int.tryParse(least[2]!) ?? times[least[2]!.toLowerCase()];
    return _re('head|tail').hasMatch(least[1]!) ? '1 - (1/2)^$n' : '1 - (5/6)^$n';
  }
  final row2 = _re(r'^(?:the )?(?:probability|chance) (?:of|to) (?:(?:get|getting|roll|rolling|throw|throwing|flip|flipping|toss|tossing) )?(?:an? |two |three |four |five |(\d{1,3}) )?(six(?:es)?|[1-6](?:s|es)?|heads?|tails?)(?: (?:(once|twice)|(\d{1,3}|two|three|four|five|six) times))?(?: in a row)?$')
      .firstMatch(s);
  if (row2 != null) {
    final said = _re(r' (two|three|four|five) (?:sixes|heads|tails|[1-6]s)').firstMatch(s)?[1];
    final counted = row2[1] ?? row2[4];
    final n = int.tryParse(counted ?? '') ?? times[(said ?? counted ?? row2[3] ?? 'once').toLowerCase()] ?? 1;
    final one = _re('head|tail').hasMatch(row2[2]!) ? '1/2' : '1/6';
    return n == 1 ? one : '($one)^$n';
  }
  return null;
}

String? _dice(String s) {
  const words = {'two': 2, 'three': 3, 'four': 4, 'zwei': 2, 'drei': 3, 'vier': 4};
  final m = _re(r'^(?:the )?(?:probability|chance|odds|wahrscheinlichkeit)(?: (?:of|to|for|von|für))? (?:(?:get|getting|roll|rolling|throw|throwing) )?(?:an? |the )?(?:(?:sum|total|summe|augensumme)(?: of| von)? )?(at least |at most |mindestens |höchstens )?(\d{1,2}) (?:with|on|from|mit|in) (\d|two|three|four|zwei|drei|vier) (?:dice|würfeln?|dés|dados)$')
      .firstMatch(s);
  if (m == null) return null;
  final sum = int.parse(m[2]!), dice = int.tryParse(m[3]!) ?? words[m[3]!.toLowerCase()]!;
  if (dice < 2 || dice > 8) return null;
  // How many throws have each sum
  var ways = <int, int>{0: 1};
  var all = 1;
  for (var i = 0; i < dice; i++) {
    final next = <int, int>{};
    ways.forEach((total, count) {
      for (var face = 1; face <= 6; face++) {
        next[total + face] = (next[total + face] ?? 0) + count;
      }
    });
    ways = next;
    all *= 6;
  }
  final bound = m[1]?.trim().toLowerCase();
  var good = 0;
  ways.forEach((total, count) {
    if (bound == null
        ? total == sum
        : bound == 'at least' || bound == 'mindestens'
            ? total >= sum
            : total <= sum) {
      good += count;
    }
  });
  return '$good/$all';
}

String? _shopping(String s) {
  const money = r'[\$€£]? ?\d+(?:\.\d+)? ?(?:[\$€£]|euros?|dollars?|eur|usd)?';
  const amount = r'(\d+(?:\.\d+)?) ?(kg|g|mg|l|ml|cl|dl|oz|lb|pcs|pieces|items|stück|m|cm|ft|gb|tb)';
  String figure(String t) => RegExp(r'\d+(?:\.\d+)?').firstMatch(t)![0]!;
  final sign = RegExp(r'[\$€£]').firstMatch(s)?[0] ?? '';
  // `500 g for 3.99 or 750 g for 5.49`
  final offers = _re('^(?:(?:which|what) is (?:cheaper|better|the better deal)|compare(?: prices?)?|better deal|was ist günstiger|günstiger)[:,]? $amount (?:for|at|für) ($money) (?:or|vs\\.?|and|oder|und) $amount (?:for|at|für) ($money)\$').firstMatch(s);
  if (offers != null) {
    // Grams and litres do not compare.
    const kinds = [
      {'kg': 1000.0, 'g': 1.0, 'mg': 0.001, 'oz': 28.349523125, 'lb': 453.59237},
      {'l': 1000.0, 'ml': 1.0, 'cl': 10.0, 'dl': 100.0},
      {'m': 100.0, 'cm': 1.0, 'ft': 30.48},
      {'gb': 1.0, 'tb': 1000.0},
      {'pcs': 1.0, 'pieces': 1.0, 'items': 1.0, 'stück': 1.0},
    ];
    final (u, v) = (offers[2]!.toLowerCase(), offers[5]!.toLowerCase());
    final kind = kinds.where((k) => k.containsKey(u) && k.containsKey(v)).firstOrNull;
    if (kind == null) return null;
    final (x, y) = (double.parse(offers[1]!) * kind[u]!, double.parse(offers[4]!) * kind[v]!);
    if (x == 0 || y == 0) return null;
    final a = double.parse(figure(offers[3]!)) / x, b = double.parse(figure(offers[6]!)) / y;
    final german = _re('günstiger').hasMatch(s);
    if ((a - b).abs() < 1e-12 * (a + b)) return german ? '"gleich"' : '"the same"';
    final less = (1 - (a < b ? a / b : b / a)) * 100;
    final best = a < b ? '${offers[1]} ${offers[2]}' : '${offers[4]} ${offers[5]}';
    return '"$best, ${less.toStringAsFixed(1)}% ${german ? 'günstiger' : 'cheaper'}"';
  }
  final each = _re('^(?:unit price|price per unit|grundpreis|stückpreis|prix unitaire|precio unitario)(?: (?:of|for|von))? (?:($money) (?:for|per|für|pour|por|/) ?$amount|$amount (?:for|at|für|pour|por) ($money))\$').firstMatch(s);
  if (each != null) {
    final price = figure(each[1] ?? each[6]!), size = each[2] ?? each[4]!, unit = (each[3] ?? each[5]!);
    final per = const {'g': 'kg', 'mg': 'kg', 'kg': 'kg', 'ml': 'L', 'cl': 'L', 'dl': 'L', 'l': 'L', 'oz': 'lb', 'lb': 'lb', 'cm': 'm'}[unit.toLowerCase()];
    if (per == null) return '$sign$price/$size';
    return '($sign$price)/(($size $unit) / (1 $per))';
  }
  final fuel = _re('^(?:fuel cost|gas cost|petrol cost|spritkosten|benzinkosten|kraftstoffkosten|coût (?:du )?carburant)(?: (?:for|of|für|pour))? (\\d+(?:\\.\\d+)?) ?km(?:,| at| with| bei| mit)? (\\d+(?:\\.\\d+)?) ?(?:l|litres?|liters?|liter)?(?: ?(?:/|per|pro|auf) ?100 ?km)(?:,| at| and| bei| zu| und)? ($money)(?: ?(?:/|per|pro) ?(?:l|litre|liter))?\$').firstMatch(s);
  if (fuel != null) return '$sign${figure(fuel[3]!)}*${fuel[1]}*${fuel[2]}/100';
  const to = r'(?: (?:from|von|de))? ([\$€£]? ?\d+(?:\.\d+)?)(?:,| to| and| auf| nach| à| a)? ([\$€£]? ?\d+(?:\.\d+)?)';
  final back = _re('^(?:roi|return on investment|rendite)$to\$').firstMatch(s);
  if (back != null) return '(${figure(back[2]!)} - ${figure(back[1]!)})/${figure(back[1]!)} to %';
  final yearly = _re('^(?:cagr|annual growth(?: rate)?|jährliches wachstum)$to(?:,| in| over| for)? (\\d+(?:\\.\\d+)?) (?:years?|yrs?|jahren?)\$').firstMatch(s);
  if (yearly != null) return '((${figure(yearly[2]!)}/${figure(yearly[1]!)})^(1/${yearly[3]}) - 1) to %';
  // `half life 5730 years 25%`: how long until a quarter is left
  final decay = _re('^(?:half[- ]?life|halbwertszeit|demi-vie|vida media)(?: (?:of|von|de|=))? ([\\d.]+) ?([a-zäéñ]+)(?:,| to| until| auf| bis)? ([\\d.]+) ?%(?: (?:left|remaining|übrig))?\$').firstMatch(s);
  if (decay != null && CalcUnits.byName(decay[2]!) != null) {
    return '${decay[1]} ${decay[2]} * log2(100/${decay[3]})';
  }
  // `break even fixed 1000 price 10 cost 6`, in any order
  final even = _re('^(?:break[- ]?even(?: point)?|gewinnschwelle|seuil de rentabilité) (.*)\$').firstMatch(s);
  if (even != null) {
    // `1000 fixed 10 price 6 cost`: the number comes first.
    final before = even[1]!.startsWith(RegExp(r'[\$€£]?\d'));
    String? named(String words) => _re(before
            ? '($_n) ?[€£]? (?:$words)'
            : '(?:$words)(?: costs?| kosten)?(?: per unit)? ?=? ?[\\\$€£]?($_n)(?!\\w)')
        .firstMatch(even[1]!)?[1];
    final (f, p, c) = (named('fixed|fixkosten|fixe'), named('price|preis|prix|precio'), named('variable|unit|(?<!fixed )cost|(?<!fix)kosten|coût'));
    if (f != null && p != null && c != null) return '$f/($p - $c)';
  }
  return null;
}

/// The limit of the normal distribution for a confidence of [level] percent.
String _limit(String? level) {
  final p = double.tryParse((level ?? '95').replaceAll(RegExp('[()%]'), '')) ?? 95;
  final tail = (p > 1 ? p / 100 : p) / 2 + 0.5;
  return 'invNorm(${tail.toStringAsFixed(6).replaceFirst(RegExp(r'0+$'), '')})';
}

String? _sample(String s) {
  final share = _re(r'^(?:(\d{2}(?:\.\d+)?) ?% )').firstMatch(s);
  final body = share == null ? s : s.substring(share.end);
  // `… at 99%`
  final level = _re(r',? (?:at |with |bei |mit )?(\d{2}(?:\.\d+)?) ?%(?: (?:confidence|level|confidence level|konfidenz))?$').firstMatch(body);
  final z = _limit(share?[1] ?? level?[1]);
  final rest = level == null ? body : body.substring(0, level.start);
  Map<String, String>? of(String names, String places) {
    final m = _re('^(?:the )?(?:$names)(?: (?:of|for|with|von|für|mit))? (\\S.*)\$').firstMatch(rest);
    final given = m == null ? null : _values(m[1]!, places);
    // Three numbers without names could be anything.
    return given == null || given.any((g) => g.$1 == null) ? null : _placed(given, places);
  }

  // `normal distribution P(X < 85) mean 70 sd 10`
  final under = _re('^(?:normal(?: distribution| probability)?|normalverteilung|loi normale|(?:distribución )?normal|probability|wahrscheinlichkeit)?,? ?p\\( ?(?:($_n) ?(?:<|≤|<=) ?)?[xz] ?(<=|>=|<|>|≤|≥) ?(-?$_n) ?\\),? ?(.*)\$').firstMatch(rest);
  if (under != null) {
    final given = under[4]!.trim().isEmpty ? {'m': '0', 'σ': '1'} : switch (_values(under[4]!, 'mσ')) {
      final v? when v.every((g) => g.$1 != null) => _placed(v, 'mσ'),
      _ => null,
    };
    if (given == null) return null;
    final (m, d) = (given['m']!, given['σ']!);
    String below(String v) => 'normcdf(($v - $m)/$d)';
    if (under[2]!.startsWith(RegExp('[>≥]'))) {
      return under[1] != null ? null : '1 - ${below(under[3]!)}';
    }
    return '${below(under[3]!)}${under[1] == null ? '' : ' - ${below(under[1]!)}'}';
  }
  final interval = of('confidence interval|ci|konfidenzintervall|intervalle de confiance|intervalo de confianza', 'mσn');
  if (interval != null) {
    return '${interval['m']} + [-1, 1]*$z*${interval['σ']}/sqrt(${interval['n']})';
  }
  final part = of('confidence interval|ci|konfidenzintervall|intervalle de confiance|intervalo de confianza', 'pn');
  if (part != null) {
    final p = part['p']!;
    return '$p + [-1, 1]*$z*sqrt($p*(1 - $p)/${part['n']})';
  }
  final wide = of('margin of error|fehlerspanne|fehlertoleranz|marge d.erreur|margen de error', 'σn');
  if (wide != null) return '$z*${wide['σ']}/sqrt(${wide['n']})';
  const margin = 'margin of error|fehlerspanne|fehlertoleranz|marge d.erreur|margen de error';
  final poll = of(margin, 'pn');
  if (poll != null) return '$z*sqrt(${poll['p']}*(1 - ${poll['p']})/${poll['n']}) to %';
  // Without a share, the widest there is
  final worst = of(margin, 'n');
  if (worst != null) return '$z*sqrt(1/4/${worst['n']}) to %';
  final error = of('standard error|sem|standardfehler|erreur[- ]type|error estándar', 'σn');
  return error == null ? null : '${error['σ']}/sqrt(${error['n']})';
}

String? _average(String s) {
  final kind = _re('^(?:the )?(?:(geometric|geometrisches|géométrique|geométrica)|harmonic|harmonisches|harmonique|armónica) (?:mean|average|mittel)(?: (?:of|von))? ((?:$_n)(?:(?:, ?| and | und | )(?:and )?$_n)+)\$').firstMatch(s);
  if (kind != null) {
    final list = RegExp(_n).allMatches(kind[2]!).map((m) => m[0]).join(', ');
    return '${kind[1] != null ? 'geomean' : 'harmmean'}([$list])';
  }
  // `weighted average 90 30% 80 70%`, `grade 85 weight 40% 92 weight 60%`
  final parts = _re('^(?:weighted (?:average|mean)|gewichteter (?:durchschnitt|mittelwert)|gewichtetes mittel|final grade|grade|moyenne pondérée|media ponderada)(?: (?:of|von|for|de))?:? ((?:$_n (?:(?:with )?weight |at |x |mit |\\()?$_n ?%?\\)?(?:, ?|; ?| and | und | )?)+)\$').firstMatch(s);
  if (parts != null) {
    final all = [for (final m in RegExp('($_n)( ?%)?').allMatches(parts[1]!)) (m[1]!, m[2] != null)];
    if (all.length >= 4 && all.length.isEven) {
      final top = <String>[], bottom = <String>[];
      for (var i = 0; i < all.length; i += 2) {
        // Every second one is a weight.
        if (all[i].$2 || all[i + 1].$2 != all[1].$2) return null;
        top.add('${all[i].$1}*${all[i + 1].$1}');
        bottom.add(all[i + 1].$1);
      }
      return '(${top.join(' + ')})/(${bottom.join(' + ')})';
    }
  }
  final gpa = _re('^gpa(?: (?:of|for))? ($_n(?:(?:, ?| )$_n)+)\$').firstMatch(s);
  if (gpa != null) return 'mean(${RegExp(_n).allMatches(gpa[1]!).map((m) => m[0]).join(', ')})';
  // `percent error 9.5 10`: measured, then true
  final wrong = _re('^(?:percent(?:age)?|relative|relativer|prozentualer) (?:error|fehler)(?: (?:of|for|von))? (?:measured |experimental |observed )?($_n)(?:,| and| und| vs| actual| true| expected| theoretical)* ($_n)\$').firstMatch(s);
  return wrong == null ? null : 'abs(${wrong[1]} - ${wrong[2]})/${wrong[2]} to %';
}

String? _chemistry(String s) {
  final acid = _re('^(p?oh|ph)(?:[- ]?wert)?(?: (?:of|von|for|de))? ($_n) ?(?:m|mol/l|molar)\$').firstMatch(s);
  if (acid != null) return '-log10(${acid[2]})';
  final sour = _re('^(?:h\\+|\\[h\\+\\]|hydrogen ion concentration|concentration)(?: (?:of|at|for|bei|von))? ph ?=? ?($_n)\$').firstMatch(s);
  if (sour != null) return '10^(-${sour[1]})';
  const substance = r'((?:[A-Z][a-z]?\d*|\((?:[A-Z][a-z]?\d*)+\)\d*)+)';
  // Capitals tell `Co` from `CO`.
  final amount = RegExp(r'^(?:(?:how many|number of) )?([Mm]oles?|[Mm]ol|[Aa]toms|[Mm]olecules|Moleküle|Atome|Stoffmenge)(?: (?:are |is )?(?:there )?(?:in|of|von))? '
          '($_n) ?(kg|g|mg|grams?|Gramm)(?: (?:of|von|de))? $substance\$')
      .firstMatch(s);
  if (amount != null) {
    final unit = amount[3]!.toLowerCase().startsWith('gr') ? 'g' : amount[3]!;
    final moles = '${amount[2]} $unit / molmass(${amount[4]})';
    if (amount[1]!.toLowerCase().startsWith('mol') && !amount[1]!.toLowerCase().startsWith('molec') && !amount[1]!.toLowerCase().startsWith('molek') || amount[1] == 'Stoffmenge') {
      return '$moles to mol';
    }
    // Atoms of a compound are more than its molecules.
    if (amount[1]!.toLowerCase().startsWith('atom') && !RegExp(r'^[A-Z][a-z]?$').hasMatch(amount[4]!)) return null;
    return '$moles * N_A';
  }
  final mass = RegExp(r'^(?:(?:how many )?(?:[Gg]rams?|g|[Mm]ass|Masse|Gramm)(?: (?:are |is )?(?:in|of|von))? )'
          '($_n) ?(?:mol|moles?)(?: (?:of|von|de))? $substance\$')
      .firstMatch(s);
  if (mass != null) return '${mass[1]} mol * molmass(${mass[2]}) to g';
  // `ideal gas law n=1 T=300 P=101325`: what is missing is asked for.
  final gas = _re(r'^(?:ideal gas(?: law| equation)?|ideales? gas(?:gesetz)?|gaz parfait|gas ideal)[:,]? (\S.*)$').firstMatch(s);
  if (gas == null) return null;
  final given = <String, String>{};
  final item = RegExp('([nTPVptv])\\s*=\\s*($_n)\\s*(mol|K|°C|Pa|kPa|hPa|bar|atm|L|l|m\\^?3|m³|mL)?(?:,|;| and)?\\s*');
  var end = 0;
  final text = gas[1]!;
  while (end < text.length) {
    final m = item.matchAsPrefix(text, end);
    if (m == null) return null;
    end = m.end;
    final name = m[1] == 'n' ? 'n' : m[1]!.toUpperCase();
    final unit = m[3]?.replaceFirst(RegExp(r'^m(?:\^?3|³)$'), 'm^3').replaceFirst(RegExp(r'^l$'), 'L') ??
        const {'n': 'mol', 'T': 'K', 'P': 'Pa', 'V': 'm^3'}[name]!;
    given[name] = unit == '°C' ? '(${m[2]} + 273.15) K' : '(${m[2]} $unit)';
  }
  if (given.length != 3) return null;
  final (n, t, p, v) = (given['n'], given['T'], given['P'], given['V']);
  const r = '(8.31446261815324 J/(mol*K))';
  if (v == null) return '$n * $r * $t / $p to L';
  if (p == null) return '$n * $r * $t / $v to kPa';
  if (t == null) return '$p * $v / ($n * $r) to K';
  return '$p * $v / ($r * $t) to mol';
}

String? _daily(String s) {
  // `celsius to fahrenheit 37`, `km to miles 5`
  final turned = _re('^([a-zµ°]+) (?:to|in|into|nach|en|à|a) ([a-zµ°]+):? (-?$_n)\$').firstMatch(s);
  if (turned != null) {
    final a = CalcUnits.byName(turned[1]!) ?? CalcUnits.byName(turned[1]!.toLowerCase());
    final b = CalcUnits.byName(turned[2]!) ?? CalcUnits.byName(turned[2]!.toLowerCase());
    if (a != null && b != null) return '${turned[3]} ${turned[1]} to ${turned[2]}';
  }
  final goal = _re('^(?:savings? goal|save|sparziel) ([\$€£]? ?$_n ?[\$€£]?) (?:in|within|over) (\\d+) (months?|weeks?|years?|monaten?|wochen|jahren?)\$').firstMatch(s);
  if (goal != null) return '${goal[1]} / ${goal[2]}';
  final rule = _re('^rule of (72|70|69) (?:at |for |with )?($_n) ?%?\$').firstMatch(s);
  if (rule != null) return '${rule[1]}/${rule[2]}';
  // `tiles 30x30 cm for 12 m2`
  final tiles = _re('^(?:how many )?(?:tiles?|fliesen)(?: of)? ($_n) ?(?:cm)? ?(?:x|×|by|mal) ?($_n) ?(cm|mm|m|in|ft)?(?: tiles?)? (?:for|für|on|in) ($_n) ?(?:m2|m²|m\\^2|(?:sq|square) ?(?:m|met(?:er|re)s?))\$').firstMatch(s);
  if (tiles != null) {
    final u = tiles[3] ?? 'cm';
    return 'ceil((${tiles[4]} m^2)/((${tiles[1]} $u)*(${tiles[2]} $u)))';
  }
  // `10k in 50:00`, `marathon at 5:30/km`, `marathon in 4:00:00`
  const races = {'marathon': '42.195', 'half marathon': '21.0975', 'halbmarathon': '21.0975', '5k': '5', '10k': '10'};
  final race = _re('^(?:pace (?:for |of )?)?(?:an? )?(${races.keys.join('|')})(?: pace)? (at|in|bei|mit) (\\d{1,2}):(\\d\\d)(?::(\\d\\d))?(?: ?(?:min)?/ ?km| pace)?\$').firstMatch(s);
  if (race != null) {
    final km = races[race[1]!.toLowerCase()]!;
    final a = int.parse(race[3]!), b = int.parse(race[4]!), c = int.parse(race[5] ?? '0');
    if (const {'at', 'bei', 'mit'}.contains(race[2]!.toLowerCase())) {
      return race[5] != null ? null : '"${_clock(double.parse(km) * (a * 60 + b))}"';
    }
    // `4:00` for a marathon are hours, `50:00` for 10 km minutes.
    final seconds = race[5] != null
        ? a * 3600 + b * 60 + c
        : a < 10 && double.parse(km) > 11
            ? a * 3600 + b * 60
            : a * 60 + b;
    return '"${_clock(seconds / double.parse(km))}/km"';
  }
  // `5 km in 27:30`
  final run = _re(r'^(?:run |ran |pace )?(\d+(?:\.\d+)?) ?(km|mi|miles?|meilen) in (?:(\d{1,2}):)?(\d{1,2}):(\d\d)$').firstMatch(s);
  if (run != null) {
    final seconds = int.parse(run[3] ?? '0') * 3600 + int.parse(run[4]!) * 60 + int.parse(run[5]!);
    return '"${_clock(seconds / double.parse(run[1]!))}/${run[2]!.toLowerCase() == 'km' ? 'km' : 'mi'}"';
  }
  // `9:30 to 17:15 minus 30 min break`: a day at work
  final work = _re(r'^(?:from |von |de )?(\d{1,2}):([0-5]\d) ?(?:to|until|till|bis|à|a|(-|–)) ?(\d{1,2}):([0-5]\d),? ?'
          r'(?:-|–|minus|less|without|with|ohne|mit|moins|menos)? ?(\d+) ?(min(?:utes?|uten|utos)?|h|hours?|stunden?|heures?|horas?)(?: (?:of )?(?:break|lunch|pause|mittag|descanso))?$')
      .firstMatch(s);
  if (work != null) {
    int at(int h) => int.parse(work[h]!) * 60 + int.parse(work[h + 1]!);
    // `17:15 - 8:30 - 30 min` is a sum as it stands.
    if (work[3] != null && at(1) > at(4)) return null;
    final whole = (at(4) - at(1)) % 1440;
    final minutes = whole - int.parse(work[6]!) * (work[7]!.toLowerCase().startsWith('m') ? 1 : 60);
    if (minutes > 0 && at(1) < 1440 && at(4) <= 1440) return '$minutes min to h + min';
  }
  // `350 km at 6.5 l/100km`, `… at 1.75 €/l`
  final trip = _re('^($_n) ?km(?:,| at| with| bei| mit| à| a| con| x| \\*)? ($_n) ?(?:l|litres?|liters?|liter) ?(?:/|per|pro|auf|aux|a los) ?100 ?km'
          '(?:(?:,| at| x| \\*| zu| bei| à| a)? ([\$€£])? ?($_n) ?([\$€£])? ?(?:/|per|a|pro|par|por) ?(?:l|litre|liter|litro))?\$')
      .firstMatch(s);
  if (trip != null) {
    final sign = trip[3] ?? trip[5];
    if (trip[4] == null) return '${trip[1]}*${trip[2]}/100 L';
    if (sign != null) return '$sign${trip[4]}*${trip[1]}*${trip[2]}/100';
  }
  // `80 km/h for 45 min`, `3 h at 80 km/h`, `100 km in 1 h 10 min`
  const speed = '$_n ?(?:km/h|kmh|kph|mph|m/s|mi/h)';
  const span = '$_n ?(?:h|hours?|min|minutes?|s|seconds?|stunden?|minuten|heures?|horas?)(?: $_n ?(?:min|minutes?|minuten|s))?';
  final drive = _re('^($speed) (?:for|für|pendant|durante|during) ($span)\$').firstMatch(s) ??
      _re('^($span) (?:at|with|mit|bei|à|a) ($speed)\$').firstMatch(s);
  if (drive != null) {
    final unit = drive[0]!.contains(_re('mph|mi/h')) ? 'mi' : drive[0]!.contains('m/s') ? 'm' : 'km';
    return '(${drive[1]!}) * (${drive[2]!}) to $unit';
  }
  final drove = _re('^($_n ?(km|mi|miles?|m)) in ($span)\$').firstMatch(s);
  if (drove != null) {
    final unit = const {'km': 'km/h', 'm': 'm/s'}[drove[2]!.toLowerCase()] ?? 'mph';
    return '(${drove[1]}) / (${drove[3]}) to $unit';
  }
  // `score 45 of 60`
  final score = _re('^(?:percentage|percent|score|grade|result|prozent|ergebnis|pourcentage|porcentaje)(?: of)? ($_n) (?:of|out of|from|von|sur|de) ($_n)(?: (?:points?|punkten?|marks?))?\$').firstMatch(s);
  if (score != null) return '${score[1]}/${score[2]} to %';
  // `250 g flour for 4 servings, for 6`
  const eaters = '(?: ?(?:servings?|people|persons?|portions?|guests|personen|portionen|personnes|personas|porciones|cookies|pieces))';
  final recipe = _re('^($_n) ?([a-z]+)?(?: (?:of )?([a-zà-ÿ]{3,}))? (?:for|serves|für|pour|para) (\\d+)$eaters?'
          '(?:,| to|;| ->| →)* ?(?:(?:how much )?(?:for|scaled? to|to|für|pour|para) )?(\\d+)$eaters?\$')
      .firstMatch(s);
  if (recipe != null) {
    final unit = recipe[2] == null || CalcUnits.byName(recipe[2]!) != null;
    // `3 eggs for 4 people to 10`
    if (unit || recipe[3] == null) {
      return '${recipe[1]}${unit && recipe[2] != null ? ' ${recipe[2]}' : ''}*${recipe[5]}/${recipe[4]}';
    }
  }
  final food = _re('^(?:calories|kcal|kalorien|calorías)(?: (?:of|in|from|von))? (.*\\d.*)\$').firstMatch(s);
  if (food != null) {
    final item = _re('($_n) ?g (?:of )?(?:(fat|fett|lipides|grasa)|(alcohol|alkohol)|(?:carbs?|carbohydrates?|protein|kohlenhydrate|eiweiß|glucides|protéines|proteínas?|sugar|zucker))(?:,|;| and| und)* ?');
    final parts = <String>[];
    var end = 0;
    final text = food[1]!;
    while (end < text.length) {
      final m = item.matchAsPrefix(text, end);
      if (m == null) return null;
      parts.add('${m[1]}*${m[2] != null ? 9 : m[3] != null ? 7 : 4}');
      end = m.end;
    }
    return '(${parts.join(' + ')}) kcal';
  }
  return null;
}

String _clock(double seconds) {
  final t = seconds.round();
  String two(int n) => '$n'.padLeft(2, '0');
  return t >= 3600
      ? '${t ~/ 3600}:${two(t ~/ 60 % 60)}:${two(t % 60)}'
      : '${t ~/ 60}:${two(t % 60)}';
}
