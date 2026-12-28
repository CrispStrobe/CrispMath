// lib/utils/local_questions.dart
//
// German, French and Spanish as they are typed into a calculator: `100 durch
// 8`, `3 EL in ml`, `850 €/mois en €/an`, `mcd 12 18`, `BMI 72 kg 1,80 m`.
// Each is put into the words that the other readers know.

import '../engine/calc/calc_units.dart';

RegExp _re(String p) => RegExp(p, caseSensitive: false);

const _n = r'\d+(?:[.,]\d+)?';
const _people = '(?:personen|person|leute|freunde|kinder|gäste|teile|köpfe)';

final _worthALook = _re(r'/ ?(?:day|tag|jour|día|week|month|hour)\b|^\s*(?:an?|one|eine?|une?)\s+(?:third|quarter|half|tenth|drittel|viertel|tiers|quart|tercio|cuarto|hälfte)\s*$|night|nächte|nuit|noche|odds|to \d+(?::\d\d)? ?[ap]m|^\s*(?:(?:a|one|eine?)\s+)?\d+ in \d|imc|welche[rs]?|premier|primo|primzahl|\d (?:en|in|dans) \d+\s?h|half past|quarter (?:past|to)|\bhour|stunde|\d (?:in|en|as) (?:%|p)|\d\.\d+ ?x ?\d|what time|time until|zeit bis|lange bis|temps jusqu|tiempo hasta|heure (?:sera|dans)|wie spät|(?:per|pro|par|al) (?:month|monat|mois|mes) |^split|\d of \d|\d (?:von|sur) \d|% off|ttc|\bht\b|brutto|gross|\d\s?\.\s?\d{1,2}\.|\d/\d|elevad[oa]|raised|(?:divided|geteilt|divisé|dividido) |entre|quel|quelle|what|how|was|(?:at|@|à|a|zu|al) [€$£\d]|share|teilen|partagent|interest|zinsen|intérêts|weniger|less|mwst|ust|mehrwertsteuer|tva|iva|vat|tax|\b(?:in in|mois|mes(?:es)?|an|año|jours?|día|semaine|semana|heure|hora|partagé|repartid[oa]|dividid[oa]|degrés?|grados?|moyenne|media|promedio|pgcd|ppcm|mcd|mcm|c|durch|auf|el|tl|grad|degrees?|ttc|ht|iva|hors|to|a|à|uhr|esslöffel|teelöffel|cucharad(?:it)?as?|cuill[eè]res?|bis|monat|monate?n?|jahr|jahre?n?|tag|woche|ggt|kgv|gcd|lcm|'
    r'mittelwert|durchschnitt|notendurchschnitt|notenschnitt|schnitt|kubikwurzel|prozent|für|for|pour|por|pfund|pfd)\b|\d,\d|für|\dh\d|[^\W\d]{3,} (?:in|to|en|nach) |\d ?h? à \d');

const _spans = {
  'monat': 'month', 'mois': 'month', 'mes': 'month', //
  'jahr': 'year', 'an': 'year', 'año': 'year',
  'tag': 'day', 'jour': 'day', 'día': 'day',
  'woche': 'week', 'semaine': 'week', 'semana': 'week',
  'stunde': 'h', 'heure': 'h', 'hora': 'h',
};

const _clock = r'(halb|viertel\s+(?:vor|nach)|half\s+past)?\s*([01]?\d|2[0-4])(?::([0-5]\d))?\s*';
final _shift = _re('^\\s*(?:(?:von|de|from)\\s+)?$_clock(uhr|h)?\\s*(bis|to|à|a|-|–)\\s*$_clock(uhr|h)?(\\s*(?:-|–|,|minus|moins|menos)\\s*\\d.*)?\$');

/// `halb 8 bis 17 uhr`, `de 9 a 17:30`: hours, if anything says that they are.
String? _hoursBetween(String s) {
  final m = _shift.firstMatch(s);
  if (m == null) return null;
  final word = m[5]!.toLowerCase();
  final french = word == 'à' || word == 'a';
  final uhr = [m[4], m[9]].any((u) => u?.toLowerCase() == 'uhr');
  final said = uhr || m[1] != null || m[6] != null || (m[3] == null) != (m[8] == null) || french && (m[4] ?? m[9]) != null;
  // `8 - 17`, `8:30 - 17` and `8 h - 2 h` are differences.
  if (!said || !uhr && (word == '-' || word == '–' || !french && (m[4] ?? m[9]) != null)) return null;
  int time(String? words, String hour, String? minutes) {
    var at = int.parse(hour) * 60 + int.parse(minutes ?? '0');
    if (words != null) {
      final w = words.toLowerCase();
      at += w == 'halb' ? -30 : w.startsWith('half') ? 30 : w.endsWith('nach') ? 15 : -15;
    }
    return at;
  }
  String shown(int at) => '${at ~/ 60}:${(at % 60).toString().padLeft(2, '0')}';
  final start = time(m[1], m[2]!, m[3]);
  var end = time(m[6], m[7]!, m[8]);
  // `halb 8 bis 5`: five in the afternoon, no night of 21 hours
  if (end < start && start <= 12 * 60 && m[8] == null) end += 12 * 60;
  return '${shown(start)} to ${shown(end)}${m[10] ?? ''}';
}

/// `6,5 l`, `1,80 m`, `4,5 %`: with a unit behind it a comma is a decimal one.
final _commaAmount = RegExp(r'(?<![\d.,])(\d+),(\d{1,2})(?=\s?(€|%|[A-Za-zµ°]+)(?![\d,]))');
final _commaMoney = RegExp(r'(?<=[€$£]\s?\d+),(?=\d\d(?![\d,]))');

const _months = [
  'january', 'february', 'march', 'april', 'may', 'june', 'july', //
  'august', 'september', 'october', 'november', 'december',
];

/// `24 december` for the 24th of the 12th, or null if there is no such day.
String? _dayOf(String day, String month) {
  final d = int.parse(day), m = int.parse(month);
  return d < 1 || m < 1 || m > 12 || DateTime.utc(2028, m, d).month != m
      ? null
      : '$d ${_months[m - 1]}';
}

// `1.2. Miete 500` is a numbered line.
final _shortDay = _re(r'(?<![\w.,/])(\d{1,2})\.\s?(\d{1,2})\.(?=\s*(?:$|[-+−–)?]|(?:bis|und|until|to|and|in|als|minus|plus)\b))');
final _slashDay = _re(r"(?<=\b(?:until|till|since|bis|seit|depuis|hasta|desde|jusqu'au|before)\s+(?:zum\s+|the\s+|el\s+|le\s+)?)(\d{1,2})/(\d{1,2})(?![\d/])");
final _throughToday = _re(r"^\s*(?:(?:von|from|de|du)\s+)?(?:heute|today|now|aujourd'hui|hoy)\s+(?:bis(?:\s+(?:zum|zu))?|until|till|to|jusqu'(?:au|à)|hasta(?:\s+el)?)\s+(?=\d|(?:the\s+)?end\b|ende\b|monatsende|jahresende)");
final _raised = _re(r'(?<=[\w)])\s+(?:elevad[oa]\s+a(?:\s+la)?(?:\s+potencia(?:\s+de)?)?|raised\s+to(?:\s+the)?(?:\s+power(?:\s+of)?)?)\s+(?=[-\d(a-z])');
final _raisedTo = _re(r'(?<=[\w)])\s+elevad[oa]\s+al\s+(cubo|cuadrado)\b');
final _sharedMoney = _re(r'(?<=[€$£%]\s*|[€$£]\s?[\d.,]+)\s+(?:divided\s+(?:by|between|among)|geteilt\s+durch|divisée?s?\s+par|dividid[oa]s?\s+(?:por|entre)|entre)\s+(?=\d)');
final _sharing = _re(r'^\s*(?:partager?|partagez|dividir|divide|repartir|split|teile)\b');
final _asks = _re(r"^\s*(?:what\s+are|what's|how\s+much\s+(?:is|are)|was\s+sind|quel(?:le)?s?\s+(?:est|sont)|combien\s+(?:est|sont))\s+(?=[\d€$£])");
const _sum = '((?:[\$€£]\\s?)?$_n(?:\\s?(?:[€£\$]|EUR|USD|GBP|CHF|euros?|dollars?))?)';
final _unitPrice = _re('^\\s*($_n)\\s*(?:([^\\W\\d]+)\\s+)?(?:at|@|à|a|zu(?:\\s+je)?)\\s+((?:[\$€£]\\s?$_n)|(?:$_n\\s?(?:[€£\$]|EUR|USD|GBP|CHF)))\\s*\$');
final _friendsShare = _re('^\\s*(\\d+)\\s+(?:$_people|people|friends|persons|amis|personnes|amigos|personas)\\s+(?:teilen(?:\\s+sich)?|share|split|partagent|se\\s+partagent|comparten|reparten)\\s+$_sum\\s*\$');
const _vat = '(?:vat|(?:sales\\s+)?tax|gst|mwst\\.?|ust\\.?|mehrwertsteuer|tva|iva)';
final _taxOf = _re('^\\s*$_vat\\s+(?:of|on|von|auf|für|de|sur|sobre)\\s+$_sum,?\\s+(?:at|with|bei|mit|zu|à|al|con|avec)\\s+(?:el\\s+)?($_n)\\s?%\\s*\$');
final _rateOf = _re('^\\s*($_n)\\s?%\\s+$_vat\\s+(?:von|de|für|for|para|pour)\\s+$_sum\\s*\$');
final _interest = _re('^\\s*($_n)\\s?%\\s+(?:interest|zinsen|(?:d\'|de\\s+)?intérêts?|de\\s+interés|interés)\\s+(?:on|auf|sur|sobre)\\s+$_sum\\s+(?:for|over|für|über|pour|sur|pendant|durante|por|en)\\s+(\\d+)\\s+(?:years?|jahre?|ans?|años?)\\s*\$');

final _yearly = _re('^\\s*((?:[\$€£]\\s?)?$_n\\s?(?:[€£\$]|EUR|USD|GBP|CHF)?)\\s*(?:per|pro|par|al|im|/)\\s*(month|monat|mois|mes|week|woche|semaine|semana)\\s+(?:per|a|pro|im|par|al|por)\\s+(?:year|jahr|an|año)\\s*\$');
final _part = _re('^\\s*($_n)\\s+(?:(?:of|von|sur)\\s+($_n)\\s?(?:€|EUR|\\\$|£)|von\\s+($_n))\\s*\$');
final _change = _re('^\\s*($_n)\\s+(?:to|auf|à|a)\\s+($_n)\\s+(?:in|en|as)\\s+(?:%|percent|prozent|pourcentage|porcentaje)\\s*\$');
final _sides = _re('^\\s*(\\d+[.,]\\d+)\\s?[x×]\\s?($_n)(?:\\s?[x×]\\s?($_n))?\\s?(m|cm|mm|ft|in)\\s*\$');
final _until = _re("^\\s*(?:time|how\\s+long|zeit|wie\\s+lange|combien\\s+de\\s+temps|temps|tiempo|cuánto)(?:\\s+(?:is\\s+it|noch|falta|left))?\\s+(?:until|till|bis(?:\\s+um)?|jusqu'?à|hasta(?:\\s+las?)?)\\s+([01]?\\d|2[0-3])(?::([0-5]\\d))?\\s*(am|pm|uhr|h)?\\s*\\??\$");
final _later = _re("^\\s*(?:what\\s+time\\s+(?:is\\s+it|will\\s+it\\s+be)|wie\\s+spät\\s+ist\\s+es|quelle\\s+heure\\s+(?:sera-t-il|est-il)|qué\\s+hora\\s+(?:será|es))\\s+(?:in|dans|en)\\s+(\\d.*?)\\s*\\??\$");
final _splitWays = _re('^\\s*split\\s+$_sum\\s+(\\d+)\\s+ways?(?:\\s+(?:with|plus|and)\\s+($_n)\\s?%(?:\\s+tip)?)?\\s*\$');
final _untaxed = _re('^\\s*$_sum\\s+(?:(ttc|brutto|gross)\\s+(?:en|in|to)\\s+(?:ht|netto|net)|(?:ht|netto|net)\\s+(?:en|in|to)\\s+(?:ttc|brutto|gross)),?\\s+(?:(?:at|à|bei|mit)\\s+)?($_n)\\s?%(?:\\s+$_vat)?\\s*\$');
final _offNamed = _re('^(\\s*$_n\\s?%\\s+off\\s+(?:[\$€£]\\s?$_n|$_n\\s?[€£\$]))\\s+(?!and|plus|minus|with|to|in|per|then|x)[a-z]+\\s*\$');
final _spokenClock = _re(r'\b(half|quarter)\s+(past|to)\s+(1[0-2]|[1-9])(?=\s*(?:am|pm|$|to|until|till|-|\+))');

/// `8:30` for `half past 8`, `4:45` for `quarter to 5`
String _clocks(String s) => s.replaceAllMapped(_spokenClock, (m) {
      final hour = int.parse(m[3]!);
      if (m[2]!.toLowerCase() == 'past') {
        return '$hour:${m[1]!.toLowerCase() == 'half' ? 30 : 15}';
      }
      return m[1]!.toLowerCase() == 'half' ? m[0]! : '${hour == 1 ? 12 : hour - 1}:45';
    });

final _chance = _re('^\\s*(?:(?:a|one|eine?)\\s+)?(\\d+)\\s+in\\s+(\\d+)(?:\\s+(?:chance|odds|probability|people|times|cases))?\\s*\$');
final _odds = _re('^\\s*(?:odds\\s+(?:of\\s+)?(\\d+)\\s*(?:to|:)\\s*(\\d+)(?:\\s+(against))?|(\\d+)\\s*(?:to|:)\\s*(\\d+)\\s+(?:odds|(against)))(?:\\s+(?:in|as|to)\\s+%)?\\s*\$');
final _fromTo = _re('^\\s*(?:from|von|de)\\s+($_n)\\s+(?:to|auf|à|a)\\s+($_n)\\s*\$');
final _nthPower = _re(r'(?<=^[^a-z]*[a-z]?[\w)])\s+(?:raised\s+)?to\s+the\s+(?:power\s+(?:of\s+)?(\d+)|(\d+)(?:st|nd|rd|th)(?:\s+power)?)(?![\w.])');
final _half = _re(r'^\s*(?:from\s+)?(1[0-2]|[1-9]|1[0-2]:[0-5]\d|[1-9]:[0-5]\d)\s+(?:to|until|till)\s+((?:1[0-2]|[1-9])(?::[0-5]\d)?)\s?([ap]m)\s*$');
final _oneOf = _re(r'^\s*(?:an?|one|eine?|une?)\s+(third|quarter|half|tenth|drittel|viertel|tiers|quart|tercio|cuarto|hälfte)\s*$');
final _nightly = _re('^(?:[a-zà-ÿ]{3,}:?\\s+)?(\\d+)\\s+(night|day|week|month|hour|nächte|tage|nuit|noche|jour|día)s?\\s+((?:[\$€£]\\s?$_n|$_n\\s?[€£\$]))\\s*(?:/|per\\s+|pro\\s+|par\\s+|por\\s+)(night|day|week|month|hour|nacht|tag|nuit|noche|jour|día)\\s*\$');

/// Dates without a year, questions about money and powers in words.
String? _asked(String s) {
  if (_yearly.firstMatch(s) case final m?) {
    return '${m[1]} * ${m[2]!.toLowerCase().startsWith('m') ? 12 : 52}';
  }
  if (_part.firstMatch(s) case final m?) return '${m[1]}/${m[2] ?? m[3]} to %';
  if (_oneOf.firstMatch(s) case final m?) {
    return switch (m[1]!.toLowerCase()) {
      'half' || 'hälfte' => '1/2',
      'third' || 'drittel' || 'tiers' || 'tercio' => '1/3',
      'tenth' => '1/10',
      _ => '1/4',
    };
  }
  // `1 in 6` is a chance and no inch.
  if (_chance.firstMatch(s) case final m?) return '${m[1]}/${m[2]} to %';
  // `odds 3 to 1`: three times out of four
  if (_odds.firstMatch(s) case final m?) {
    final a = m[1] ?? m[4], b = m[2] ?? m[5];
    return '${m[3] == null && m[6] == null ? a : b}/($a + $b) to %';
  }
  // `from 2 to 4 pm`
  if (_half.firstMatch(s) case final m?) {
    int hour(String t) => int.parse(t.split(':').first) % 12;
    final same = hour(m[1]!) < hour(m[2]!);
    return '${m[1]}${same == (m[3]!.toLowerCase() == 'pm') ? 'pm' : 'am'} to ${m[2]}${m[3]}';
  }
  if (_fromTo.firstMatch(s) case final m?) return '(${m[2]}/${m[1]} - 1) to %';
  if (_nightly.firstMatch(s) case final m?
      when m[2]!.toLowerCase().replaceAll('ä', 'a').startsWith(m[4]!.toLowerCase())) {
    return '${m[1]} * ${m[3]}';
  }
  if (_change.firstMatch(s) case final m?) return '(${m[2]}/${m[1]} - 1) to %';
  // `3 x 1.8 m` may be three boards, `2.5 x 1.8 m` is an area.
  if (_sides.firstMatch(s) case final m?) {
    return [m[1], m[2], if (m[3] != null) m[3]].map((n) => '$n ${m[4]}').join(' * ');
  }
  if (_until.firstMatch(s) case final m?
      when m[2] != null || m[3] != null) {
    final now = DateTime.now(), half = m[3]?.toLowerCase();
    final hour = int.parse(m[1]!) % (half == 'am' || half == 'pm' ? 12 : 24) + (half == 'pm' ? 12 : 0);
    final left = (hour * 60 + int.parse(m[2] ?? '0') - now.hour * 60 - now.minute) % 1440;
    return left < 60 ? '$left min' : '${left ~/ 60} h ${left % 60} min';
  }
  if (_later.firstMatch(s) case final m?) {
    final now = DateTime.now();
    return '${now.hour}:${'${now.minute}'.padLeft(2, '0')} + ${m[1]}';
  }
  if (_splitWays.firstMatch(s) case final m?) {
    return m[3] == null ? '${m[1]} / ${m[2]}' : '(${m[1]} + ${m[3]}%) / ${m[2]}';
  }
  if (_untaxed.firstMatch(s) case final m?) {
    return m[2] != null ? '${m[1]} / (1 + ${m[3]}%)' : '${m[1]} + ${m[3]}%';
  }
  if (_offNamed.firstMatch(s) case final m?) return m[1]!;
  if (_friendsShare.firstMatch(s) case final m?) return '${m[2]} / ${m[1]}';
  if (_taxOf.firstMatch(s) case final m?) return '${m[2]}% of ${m[1]}';
  if (_rateOf.firstMatch(s) case final m?) return '${m[1]}% of ${m[2]}';
  if (_interest.firstMatch(s) case final m?) {
    return 'interest on ${m[2]} at ${m[1]}% for ${m[3]} years';
  }
  // `45 l à 1.759 €`, `3 Äpfel à 0.50 €`
  // Nobody pays 3.20 € for one gram.
  if (_unitPrice.firstMatch(s) case final m?
      when !_re(r'^(?:m?g|gr|gramm?s?|[mc]l)$').hasMatch(m[2] ?? '')) {
    return '${m[1]} * ${m[3]}';
  }
  return null;
}

String _shortDays(String s) => s
    .replaceAllMapped(_shortDay, (m) => _dayOf(m[1]!, m[2]!) ?? m[0]!)
    // `12/24` in the USA, `24/12` elsewhere; `5/6` could be either.
    .replaceAllMapped(_slashDay, (m) {
      final a = int.parse(m[1]!), b = int.parse(m[2]!);
      return (a > 12 ? _dayOf(m[1]!, m[2]!) : b > 12 ? _dayOf(m[2]!, m[1]!) : null) ?? m[0]!;
    })
    .replaceFirst(_throughToday, 'days until ');

String readLocalQuestions(String source, {Set<String> known = const {}}) {
  if (source.length > 200 || !_worthALook.hasMatch(source)) return source;
  if (known.isNotEmpty &&
      RegExp(r'[^\W\d]\w*').allMatches(source).any((m) => known.contains(m[0]))) {
    return source;
  }
  // Arguments are kept apart by commas.
  var s = source;
  if (!s.contains(RegExp(r'[()\[\]{};]'))) {
    s = s
        .replaceAllMapped(
            _commaAmount,
            (m) => m[3] == '€' || m[3] == '%' || CalcUnits.byName(m[3]!) != null || m[3]!.length > 3 && _re('^(?:kilo|gramm|liter|meter|zentimeter|stunden|minuten|euro|pfund|prozent|jahre)').hasMatch(m[3]!)
                ? '${m[1]}.${m[2]}'
                : m[0]!)
        .replaceAll(_commaMoney, '.');
  }
  s = _shortDays(_clocks(s))
      .replaceFirst(_asks, '')
      .replaceAll(_raised, '^')
      .replaceAllMapped(_nthPower, (m) => '^${m[1] ?? m[2]}')
      .replaceAllMapped(_raisedTo, (m) => m[1]!.toLowerCase() == 'cubo' ? '^3' : '^2')
      // `partager 80 € entre 5 personnes` has a rule of its own.
      .replaceAll(_sharing.hasMatch(s) ? RegExp(r'(?!)') : _sharedMoney, ' / ')
      .replaceFirst(_re(r'^\s*imc\b'), 'BMI')
      .replaceFirst(_re(r'^\s*(?:welcher|was\s+für\s+ein)\s+(?:wochen)?tag\s+(?:war|ist|wird)\s+(?:der|am)\s+(?=\d)'), 'wochentag ')
      .replaceFirstMapped(_re(r'^\s*(?:nombre\s+premier|número\s+primo|primzahl)\s+(\d+)\s*\??$'), (m) => 'is ${m[1]} prime')
      .replaceFirstMapped(_re(r'^(\s*\d+(?:[.,]\d+)?\s*(?:km|m|miles?|mi))\s+(?:en|in|dans)\s+(\d+)\s?h\s?([0-5]\d)\s*$'),
          (m) => '${m[1]} / (${m[2]} h + ${m[3]} min)')
      .replaceAll(_re(r'(?<=\d\s?)miles?\s+(?:per|an)\s+hour\b'), 'mph')
      .replaceAll(_re(r'(?<=\d\s?)(?:km|kilomet(?:er|re)s?|kilómetros?|kilomètres?)\s+(?:per\s+hour|pro\s+stunde|par\s+heure|à\s+l.heure|por\s+hora)\b'), 'km/h')
      .replaceAll(_re(r'(?<=\d)\s+(?:weniger|less)\s+(?=\d)'), ' - ');
  if (_asked(s) case final asked?) return asked;
  // `Notendurchschnitt 1,3 2,0 2,7`, `Mittelwert 3, 5, 10`
  final mean = _re('^\\s*(?:(?:der|mein)\\s+)?(?:noten(?:durch)?schnitt|schnitt|mittelwert|durchschnitt|moyenne|media|promedio)(?:\\s+(?:von|aus|de))?:?\\s+(\\d.*)\$').firstMatch(s);
  if (mean != null) {
    final list = mean[1]!.trim();
    final parts = RegExp(r'^\d+,\d+(?:\s+\d+,\d+)+$').hasMatch(list)
        ? list.replaceAll(',', '.').split(RegExp(r'\s+'))
        : list
            // `12,5 und 14`
            .replaceAllMapped(RegExp(r'(\d),(\d)'),
                (m) => list.contains(_re(r'\s(?:und|et|y)\s|;')) && !list.contains(', ') ? '${m[1]}.${m[2]}' : m[0]!)
            .split(_re(r'\s*;\s*|\s*,\s+|\s+(?:und|et|y)\s+|\s+'));
    if (parts.length > 1 && parts.every((p) => RegExp(r'^\d+(?:\.\d+)?$').hasMatch(p))) {
      return 'mean(${parts.join(', ')})';
    }
  }
  // `ggT 12 18`, `gcd 12, 18`
  final common = _re(r'^\s*(?:(ggt|gcd|gcf|hcf|pgcd|mcd)|(?:kgv|lcm|ppcm|mcm))\s+(?:(?:of|von|de)\s+)?(\d+(?:(?:\s*[,;]\s*|\s+(?:und\s+|and\s+|et\s+|y\s+)?)\d+)+)\s*$').firstMatch(s);
  if (common != null) {
    return '${common[1] != null ? 'gcd' : 'lcm'}(${RegExp(r'\d+').allMatches(common[2]!).map((m) => m[0]).join(', ')})';
  }
  // `12 Eier für 3.49 €`: the price of one
  final each = _re('^\\s*(\\d+)\\s+([^\\W\\d]{3,}|[a-zäöüß]{3,})\\s+(?:für|for|pour|por)\\s+((?:[\$€£]\\s?)?$_n(?:\\s?[€£\$])?)\\s*\$').firstMatch(s);
  if (each != null &&
      each[3]!.contains(RegExp(r'[€$£]')) &&
      CalcUnits.byName(each[2]!) == null &&
      !_re('^(?:$_people|people|persons?|friends|guests|kids|days?|weeks?|months?|years?|hours?|tagen?|wochen?|monaten?|jahren?|stunden?|jours|mois|noches|nights|nächte)\$').hasMatch(each[2]!)) {
    return '${each[3]} / ${each[1]}';
  }
  // `120 € TTC TVA 20%`, `100 € HT 20% TVA`, `121 € con IVA 21%`
  const tax = '(?:tva|iva)';
  final taxed = _re('^\\s*((?:€\\s?)?$_n(?:\\s?(?:€|EUR))?),?\\s+(?:(ttc|(?:con|incl\\.?|incluido)\\s+iva|iva\\s+incl(?:uido|\\.)?)|ht|hors\\s+taxes?|(?:sin|más|\\+)\\s+iva)(?:\\s+(?:$tax|à|avec|con|al|del|de))*\\s+($_n)\\s?%(?:\\s+(?:de\\s+)?$tax)?\\s*\$').firstMatch(s);
  if (taxed != null) {
    return taxed[2] != null
        ? '${taxed[1]} / (1 + ${taxed[3]}%)'
        : '${taxed[1]} + ${taxed[3]}%';
  }
  if (_hoursBetween(s) case final hours?) return hours;
  // `45 von 60 sind wie viel Prozent`
  final share = _re('^\\s*($_n)\\s+von\\s+($_n)\\s+(?:sind|ist|entspricht)\\s+(?:wie\\s?viel\\s+)?(?:prozent|%)\\s*\\??\$').firstMatch(s);
  if (share != null) return '${share[1]}/${share[2]} to %';
  // `12.5.1987 bis heute`
  final since = _re(r'^\s*(?:tage\s+)?(?:von\s+|seit\s+)?(\d{1,2}\.\s?\d{1,2}\.\s?\d{4}|\d{4}-\d\d-\d\d)\s+(?:bis\s+heute|until\s+today|to\s+today|till\s+today)\s*$').firstMatch(s);
  if (since != null) return 'today - ${since[1]!.replaceAll(' ', '')}';
  return s
      // `5 ft 3 in in ft`
      .replaceFirst(_re(r'(?<=\d\s?)in in(?=\s+[a-z])'), 'in to')
      // `9h30`
      .replaceAllMapped(RegExp(r'(?<![\w.,:])([01]?\d|2[0-4])h([0-5]\d)(?=\s+(?:à|a)\s)|(?<=\s(?:à|a)\s+)([01]?\d|2[0-4])h([0-5]\d)(?!\w)'),
          (m) => '${m[1] ?? m[3]}:${m[2] ?? m[4]}')
      // `2 Pfund Kartoffeln in kg`: what it is does not matter for that.
      .replaceFirstMapped(_re(r'^(\s*\d+(?:[.,]\d+)?\s*([a-zµ]+))\s+(?:de\s+|of\s+)?([^\W\d]{3,}|[a-zäöüßà-ÿ]{3,})\s+(in|to|en|nach)\s+([a-zµ]+)\s*$'), (m) {
        final from = CalcUnits.byName(m[2]!), to = CalcUnits.byName(m[5]!);
        return from != null && to != null && from.dim == to.dim &&
                CalcUnits.byName(m[3]!) == null && !_re('^(?:and|und|plus|minus|mal|times|square|cubic)\$').hasMatch(m[3]!)
            ? '${m[1]} ${m[4]} ${m[5]}'
            : m[0]!;
      })
      // `30 Grad in Fahrenheit`: only a temperature can be that.
      .replaceFirstMapped(
          _re('^(\\s*-?$_n)\\s*(?:grad|degrees?|degrés?|grados?|°)\\s+(?:in|to|nach|en|a)\\s+(?:°?\\s?f|(?:grad\\s+)?fahrenheit)\\s*\$'),
          (m) => '${m[1]} °C to °F')
      .replaceFirstMapped(
          _re('^(\\s*-?$_n)\\s*(?:grad|degrees?|degrés?|grados?|°)\\s+(?:in|to|nach|en|a)\\s+(?:°?\\s?c|(?:grad\\s+)?celsius)\\s*\$'),
          (m) => '${m[1]} °F to °C')
      .replaceFirstMapped(_re('kubikwurzel\\s+(?:(?:aus|von)\\s+)?($_n)'), (m) => 'cbrt(${m[1]})')
      // A spoon, no exalitre
      .replaceAllMapped(RegExp(r'(\d)\s?(EL|TL)(?![\w/^])'),
          (m) => '${m[1]}*${m[2] == 'EL' ? 15 : 5} mL')
      .replaceAllMapped(
          _re(r'(\d)\s?(?:(esslöffel|cucharadas?|c(?:uill[eè]res?|\.)?\s*à\s*s(?:oupe|\.)?)|teelöffel|cucharaditas?|c(?:uill[eè]res?|\.)?\s*à\s*c(?:afé|\.)?)(?![\w/^à-ÿ])'),
          (m) => '${m[1]}*${m[2] != null ? 15 : 5} mL')
      .replaceFirstMapped(_re(r'(trinkgeld)\s+(durch|auf)\s+(?=\d+(?:\s|$))(?!\d+[^\n]*[€$£])'),
          (m) => '${m[1]} geteilt durch ')
      // `87.50 € partagé en 3`
      .replaceFirstMapped(_re(r'(?<=[\d€$£%])\s+(?:partagé|réparti|repartid[oa]|dividid[oa])\s+(?:en|entre|par|pour)\s+(\d+)(?:\s+(?:personnes?|personas?|parts?|partes))?\s*$'),
          (m) => ' / ${m[1]}')
      // `100 durch 8`, `87.50 € auf 4 Personen`
      .replaceAllMapped(
          _re('(?<=[\\d)€%\$£a-zß²³])\\s+(?:(?:geteilt\\s+)?durch|auf(?=\\s+\\d+\\s+$_people))\\s+(\\d+(?:[.,]\\d+)?|\\()(?:\\s+$_people)?'),
          (m) => m[0]!.contains('geteilt') ? m[0]! : ' / ${m[1]}')
      // `850 €/Monat`, `12 € pro Jahr`
      .replaceAllMapped(_re(r'(€|\$|£|kwh|stunden|h|km|l)(\s*/\s*|\s+(?:pro|je|im|am|par|por|al)\s+)(monat|jahr|tag|woche|stunde|mois|an|jour|semaine|heure|mes|año|día|semana|hora)(?![\wà-ÿ])'),
          (m) => '${m[1]}/${_spans[m[3]!.toLowerCase()]}')
      .replaceFirstMapped(_re(r'(/(?:month|year|day|week|h)(?:\s.*)?)\sen(?=\s+(?:€|\$|£|kwh|h|km|l)/)'), (m) => '${m[1]} to');
}
