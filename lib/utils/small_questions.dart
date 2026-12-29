// lib/utils/small_questions.dart
//
// Short requests for another way to write something: `3 pm in 24h`,
// `9000 s in h:mm`, `day 100 of 2027`, `5 workdays from today`,
// `#ff8800 to rgb`.

import 'everyday_questions.dart' show readQuestion;

final _patterns = <String, RegExp>{};
RegExp _re(String pattern) =>
    _patterns[pattern] ??= RegExp(pattern, caseSensitive: false);

const _into = r'(?:in|to|as|nach|als|en|a|à)';
const _date = r'(\d{4}-\d\d-\d\d|today|heute|aujourd.hui|hoy)';
const _workdays = r'(?:work(?:ing|)\s?days?|business\s?days?|arbeitstagen?|werktagen?|jours\s+ouvrés|días\s+(?:laborables|hábiles))';

/// What [s] asks for in the language of the calculator, or null
String? readSmallQuestion(String s, DateTime now) {
  // `12:30 PM`, `3 pm in 24h`
  final half = _re('^(\\d{1,2})(?::(\\d\\d))?\\s*([ap])\\.?m\\.?(?:\\s+$_into\\s+(?:24\\s?-?h(?:ours?|rs?)?|military)(?:\\s+(?:time|format))?)?\$')
      .firstMatch(s);
  if (half != null && (half[2] != null || s.contains('24') || s.contains('mil'))) {
    final hour = int.parse(half[1]!), minute = half[2] ?? '00';
    if (hour >= 1 && hour <= 12 && int.parse(minute) < 60) {
      return '${hour % 12 + (half[3]!.toLowerCase() == 'p' ? 12 : 0)}:$minute';
    }
  }
  // `15:45 in 12h`
  final day = _re('^(\\d{1,2}):(\\d\\d)\\s+$_into\\s+(?:12\\s?-?h(?:ours?|rs?)?|am\\s?/?\\s?pm)(?:\\s+(?:time|format))?\$').firstMatch(s);
  if (day != null && int.parse(day[1]!) < 24 && int.parse(day[2]!) < 60) {
    final hour = int.parse(day[1]!);
    return '"${(hour + 11) % 12 + 1}:${day[2]} ${hour < 12 ? 'am' : 'pm'}"';
  }
  // `9000 s in h:mm`
  final clock = _re('^(\\d+(?:\\.\\d+)?)\\s*(s|sec|seconds?|min|minutes?|h|hours?)\\s+$_into\\s+(h+:mm(?::ss)?|hms)\$').firstMatch(s);
  if (clock != null) {
    final per = switch (clock[2]!.toLowerCase()[0]) { 's' => 1, 'm' => 60, _ => 3600 };
    final seconds = (double.parse(clock[1]!) * per).round();
    String two(int n) => '$n'.padLeft(2, '0');
    final fine = clock[3]!.toLowerCase() != 'h:mm' && clock[3]!.toLowerCase() != 'hh:mm';
    final minutes = fine ? seconds ~/ 60 : (seconds / 60).round();
    return '"${minutes ~/ 60}:${two(minutes % 60)}${fine ? ':${two(seconds % 60)}' : ''}"';
  }
  // `day 100 of 2027`
  final nth = _re(r'^(?:day|tag)\s+(\d{1,3})\s+(?:of|in|von|im\s+jahr)\s+(\d{4})$').firstMatch(s);
  if (nth != null) {
    final date = DateTime.utc(int.parse(nth[2]!), 1, int.parse(nth[1]!));
    if (nth[1] != '0' && date.year == int.parse(nth[2]!)) return _written(date);
  }
  // `quarter of 2026-12-28`
  final quarter = _re('^(?:quarter|quartal|trimestre)\\s+(?:of\\s+|von\\s+|de\\s+|du\\s+)?$_date\$').firstMatch(s);
  if (quarter != null) return '${(_dateOf(quarter[1]!, now).month + 2) ~/ 3}';
  // `5 workdays from today`, `10 working days before 2026-12-28`
  final days = _re('^(?:in\\s+)?(\\d{1,4})\\s+$_workdays(?:\\s+(from|after|before|ago|ab|nach|vor|après|avant|después\\s+de|antes\\s+de)\\s*(?:$_date|now)?)?\$').firstMatch(s);
  if (days != null && (days[2] != null || _re(r'^in\s').hasMatch(s))) {
    final back = _re('^(?:before|ago|vor|avant|antes)').hasMatch(days[2] ?? '');
    var date = _dateOf(days[3] ?? 'today', now);
    for (var left = int.parse(days[1]!); left > 0;) {
      date = DateTime.utc(date.year, date.month, date.day + (back ? -1 : 1));
      if (date.weekday < 6) left--;
    }
    return _written(date);
  }
  // `2^0.5 rounded to 3`
  final rounded = _re(r'^(\S*\d.*?),?\s+(?:rounded|round|gerundet|arrondi|redondeado)\s+(?:(?:to|auf|à|a)\s+)?(\d{1,2})$').firstMatch(s);
  if (rounded != null) return '${rounded[1]} to ${rounded[2]} decimals';
  // `mixed 17/5`
  final mixed = _re(r'^mixed(?:\s+number)?\s+(-?\d+/\d+)$').firstMatch(s);
  if (mixed != null) return '${mixed[1]} to mixed';
  // `doppelt so viel wie 45`, `Quadrat von 12`
  const n = r'(\d+(?:\.\d+)?(?: ?(?!(?:um|by|is|are|ist|est|es)\b)(?:€|\$|£|[a-zµ]{1,3}\b))?)';
  final many = _re('^(?:(doppelt|zweimal|dreimal|halb) so (?:viel|groß|hoch|lang|schwer|teuer) wie|(quadrat) von|(kubik) von|carré de|cuadrado de) $n\$').firstMatch(s);
  if (many != null) {
    return switch (many[1]?.toLowerCase()) {
      'doppelt' || 'zweimal' => '2 * ${many[4]}',
      'dreimal' => '3 * ${many[4]}',
      'halb' => '${many[4]} / 2',
      _ => '(${many[4]})^${many[3] == null ? 2 : 3}',
    };
  }
  // `80 um 20% erhöht`, `um 20% erhöht 80`, `80 increased by 20%`
  const more = r'(erhöht|gestiegen|teurer|vermehrt|increased|raised|gesenkt|reduziert|gefallen|günstiger|vermindert|verringert|decreased|reduced|lowered)';
  final changed = _re('^(?:$n (?:um |by )?(\\d+(?:\\.\\d+)?) ?% $more|$n $more (?:um|by) (\\d+(?:\\.\\d+)?) ?%|um (\\d+(?:\\.\\d+)?) ?% $more:? $n)\$').firstMatch(s);
  if (changed != null) {
    final what = changed[1] ?? changed[4] ?? changed[9]!;
    final by = changed[2] ?? changed[6] ?? changed[7]!;
    final word = (changed[3] ?? changed[5] ?? changed[8]!).toLowerCase();
    final up = _re('^(?:erh|gest|teu|verm?eh|incr|rais)').hasMatch(word);
    return '$what ${up ? '+' : '-'} $by%';
  }
  // `augmenter 80 de 20%`, `aumentar 80 un 20%`, `reduziere 80 um 20%`
  final verb = _re('^(?:(augmente[rz]?|majore[rz]?|aumentar?|incrementar?|erhöhe|erhöhen)|réduire|réduis|diminue[rz]?|baisse[rz]?|reducir|reduce|disminuir|rebajar|senken?|reduziere|verringere) $n (?:de|un|en|um|by|par|del) (\\d+(?:\\.\\d+)?) ?%\$').firstMatch(s);
  if (verb != null) return '${verb[2]} ${verb[1] != null ? '+' : '-'} ${verb[3]}%';
  // `100 km en 1 h 15 min`
  final drive = _re(r'^(\d+(?:\.\d+)? ?(?:km|mi|m)) en (\d.*(?:h|min|s))$').firstMatch(s);
  if (drive != null) return readQuestion('${drive[1]} in ${drive[2]}', today: now);
  // `15 ist 20% von`, `15 is 20% of what`
  final whole = _re('^$n (?:ist|sind|is|are|est|es) (\\d+(?:\\.\\d+)?) ?% (?:von|of|de)(?: (?:was|wie ?viel|what|quoi|qué|\\?|x))?\$').firstMatch(s);
  if (whole != null) return '${whole[1]} / ${whole[2]}%';
  // `72 kg bei 180 cm BMI`, `72 kg 1.80 m bmi`
  final body = _re(r'^(?:bmi )?(\d+(?:\.\d+)? ?kg),? (?:bei|und|and|at|et|y|con|avec|auf) (\d+(?:\.\d+)? ?c?m)(?: bmi)?$').firstMatch(s);
  if (body != null && _re('bmi').hasMatch(s)) return 'bmi(${body[1]}, ${body[2]})';
  // `5 Liter auf 100 km bei 1.75 €`
  final trip = _re(r'^(\d+(?:\.\d+)?) ?(?:l|liters?|litres?|litros?) ?(?:auf|per|pro|/|pour|por|a) ?100 ?km,? (?:bei|zu|at|à|mit|with|for) ([€$£]? ?\d+(?:\.\d+)? ?[€$£]?)(?: ?(?:/|pro|per|je|par) ?(?:l|liter|litre|litro))?$').firstMatch(s);
  if (trip != null) return '${trip[1]} * ${trip[2]}';
  // `4 sur 2` is spoken for 4/2.
  final over = _re(r'^(\d+(?:\.\d+)?)\s+sur\s+(\d+(?:\.\d+)?)$').firstMatch(s);
  if (over != null) return '${over[1]} / ${over[2]}';
  // `500 MB at 50 Mb/s`: how long it takes
  const data = r'(?:[kmgt]i?b(?:its?|ytes?)?)';
  final load = _re('^(?:download |herunterladen )?(\\d+(?:\\.\\d+)? ?$data)(?: download)? '
          '(?:at|with|bei|mit|à|a|con|avec|over|über) '
          '(\\d+(?:\\.\\d+)? ?(?:$data ?/ ?s|[kmg]bps|[kmg]bits?/s))\$')
      .firstMatch(s);
  if (load != null) return '${load[1]} / (${load[2]}) to h + min + s';
  return _shopping(s) ?? _screen(s) ?? _colour(s);
}

const _price = r'([€$£]? ?\d+(?:\.\d+)? ?(?:€|\$|£|eur|euros?|usd|dollars?|chf|gbp)?)';

/// `3 for 2 at 4.50 €`, `2.49 € for 400 g per kg`, `save 50 € per month for 3 years`
String? _shopping(String s) {
  // Three, of which two are paid for
  final offer = _re('^(\\d{1,2}) (?:for|für|pour|por) (\\d{1,2})(?: (?:at|zu|à|a|je|for|für|of))? $_price(?: each)?\$').firstMatch(s);
  if (offer != null && int.parse(offer[1]!) > int.parse(offer[2]!)) {
    return '${offer[2]} * ${offer[3]}';
  }
  const amount = r'(\d+(?:\.\d+)?) ?(kg|g|mg|l|ml|cl|dl|lbs?|oz|m|cm|m²|m2|kwh|pcs|pieces|stück|pièces|piezas)';
  const per = r'(?:per|pro|je|par|por|/) ?(?:1 )?(kg|100 ?g|g|l|lit(?:er|re)|litro|100 ?ml|ml|lb|oz|m|m²|m2|kwh|piece|stück|pièce|pieza)';
  final worth = _re('^$_price (?:for|für|pour|por) $amount,? $per\$').firstMatch(s);
  final asked = worth ?? _re('^(?:unit )?(?:price|preis|prix|precio) $per,? (?:of |for |bei |von |für )?$_price (?:for|für|pour|por|/) $amount\$').firstMatch(s);
  if (asked != null) {
    final [money, count, unit, target] = worth != null
        ? [for (var i = 1; i < 5; i++) asked[i]!]
        : [asked[2]!, asked[3]!, asked[4]!, asked[1]!];
    if (_re(r'^(?:pcs|pieces|stück|pièces|piezas)$').hasMatch(unit)) return '$money / $count';
    final small = _re(r'^100 ?(g|ml)$').firstMatch(target);
    final one = _re('^lit').hasMatch(target) ? 'l' : target;
    return '$money / ($count $unit) * ${small == null ? '1 $one' : '100 ${small[1]}'}';
  }
  // `2.49 € for 400 g` is compared by the kilo.
  final plain = _re('^$_price (?:for|für|pour|por) $amount\$').firstMatch(s);
  final big = const {
    'g': 'kg', 'mg': 'kg', 'ml': 'l', 'cl': 'l', 'dl': 'l', 'kg': 'kg', //
    'l': 'l', 'oz': 'lb', 'lb': 'lb', 'lbs': 'lb', 'm': 'm', 'kwh': 'kWh',
  }[plain?[3]!.toLowerCase()];
  if (plain != null && big != null && plain[1]!.contains(RegExp(r'[^\d. ]'))) {
    final sign = RegExp(r'[€\$£]|[a-z]+', caseSensitive: false).firstMatch(plain[1]!)![0]!;
    return '${plain[1]} / (${plain[2]} ${big == 'kWh' ? big : plain[3]}) to $sign/$big';
  }
  // Without interest
  final saved = _re('^(?:save|sav(?:e|ing)|spare|sparen|épargner|ahorrar)? ?$_price ?(?:/|(?:a|per|pro|each|every|im|par|al) )(day|week|month|year|tag|woche|monat|jahr|jour|semaine|mois|an|día|semana|mes|año)'
          r' (?:for|over|für|über|pendant|durante) (\d+) (days?|weeks?|months?|years?|tagen?|wochen?|monaten?|jahren?|jours?|semaines?|mois|ans?|días?|semanas?|mes(?:es)?|años?)$')
      .firstMatch(s);
  if (saved != null) {
    final often = _period(saved[2]!), long = _period(saved[4]!);
    final times = _timesIn['$often in $long'];
    if (times != null) return '${saved[1]} * ${times == '1' ? '' : '$times * '}${saved[3]}';
  }
  return null;
}

String _period(String word) => switch (word.toLowerCase()) {
      final w when w.startsWith(RegExp('mo|mes')) => 'month',
      final w when w.startsWith(RegExp('we|wo|se')) => 'week',
      final w when w.startsWith(RegExp('y|ja|an|añ')) => 'year',
      _ => 'day',
    };
const _timesIn = {
  'day in day': '1', 'week in week': '1', 'month in month': '1', //
  'year in year': '1', 'day in week': '7', 'day in year': '365',
  'day in month': '365/12', 'week in month': '52/12', 'week in year': '52',
  'month in year': '12',
};

/// `27 inch 16:9`, a screen by its diagonal
String? _screen(String s) {
  final m = _re('^(\\d+(?:\\.\\d+)?)\\s?-?(inch|in|"|zoll|pouces|pulgadas|cm) (?:(?:monitor|screen|tv|bildschirm|display) )?(\\d{1,2}):(\\d{1,2})(?: (?:monitor|screen|tv|bildschirm|display))?(?: (width|breite|largeur|ancho|height|höhe|hauteur|alto))?\$').firstMatch(s);
  if (m == null) return null;
  final unit = m[2]!.toLowerCase() == 'cm' ? 'cm' : 'in';
  final across = 'sqrt(${m[3]}^2 + ${m[4]}^2)';
  final wide = '${m[1]} $unit * ${m[3]} / $across', high = '${m[1]} $unit * ${m[4]} / $across';
  final side = m[5]?.toLowerCase();
  if (side == null) return '[$wide, $high]';
  return _re('^(?:w|b|l|an)').hasMatch(side) ? wide : high;
}

DateTime _dateOf(String text, DateTime now) =>
    DateTime.tryParse('${text}T00:00:00Z') ??
    DateTime.utc(now.year, now.month, now.day);

/// A bare `2027-04-10` could be two subtractions.
String _written(DateTime date) =>
    '${date.toIso8601String().substring(0, 10)} + 0 days';

/// `#ff8800 to rgb`, `rgb(255, 136, 0) to hex`, `#ff8800 to hsl`
String? _colour(String s) {
  final hex = _re('^(?:colou?r\\s+|farbe\\s+)?#([0-9a-f]{6}|[0-9a-f]{3})(?:\\s+$_into\\s+(rgb|hsl))?\$').firstMatch(s);
  if (hex != null) {
    var digits = hex[1]!;
    if (digits.length == 3) digits = digits.split('').map((d) => '$d$d').join();
    final rgb = [
      for (var i = 0; i < 6; i += 2) int.parse(digits.substring(i, i + 2), radix: 16),
    ];
    return hex[2]?.toLowerCase() == 'hsl'
        ? '"${_hsl(rgb)}"'
        : '"rgb(${rgb.join(', ')})"';
  }
  final rgb = _re('^rgb\\s*\\(?\\s*(\\d{1,3})\\s*[,;\\s]\\s*(\\d{1,3})\\s*[,;\\s]\\s*(\\d{1,3})\\s*\\)?(?:\\s+$_into\\s+(hex|hsl))?\$').firstMatch(s);
  if (rgb != null) {
    final parts = [for (var i = 1; i < 4; i++) int.parse(rgb[i]!)];
    if (parts.any((p) => p > 255)) return null;
    return rgb[4]?.toLowerCase() == 'hsl'
        ? '"${_hsl(parts)}"'
        : '"#${parts.map((p) => p.toRadixString(16).padLeft(2, '0')).join()}"';
  }
  return null;
}

String _hsl(List<int> rgb) {
  final [r, g, b] = [for (final c in rgb) c / 255];
  final high = [r, g, b].reduce((a, b) => a > b ? a : b);
  final low = [r, g, b].reduce((a, b) => a < b ? a : b);
  final light = (high + low) / 2, span = high - low;
  if (span == 0) return 'hsl(0, 0%, ${(light * 100).round()}%)';
  final strong = span / (1 - (2 * light - 1).abs());
  final turn = high == r
      ? (g - b) / span % 6
      : high == g
          ? (b - r) / span + 2
          : (r - g) / span + 4;
  return 'hsl(${(turn * 60).round() % 360}, ${(strong * 100).round()}%, ${(light * 100).round()}%)';
}
