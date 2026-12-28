// lib/utils/everyday_german.dart
//
// German as it is typed into a calculator: `100 durch 8`, `3 EL in ml`,
// `850 €/Monat`, `ggT 12 18`, `BMI 72 kg 1,80 m`. Each is put into the words
// that the other readers know.

import '../engine/calc/calc_units.dart';

RegExp _re(String p) => RegExp(p, caseSensitive: false);

const _n = r'\d+(?:[.,]\d+)?';
const _people = '(?:personen|person|leute|freunde|kinder|gäste|teile|köpfe)';

final _worthALook = _re(r'\b(?:durch|auf|el|tl|grad|degrees?|bis|monat|monate?n?|jahr|jahre?n?|tag|woche|ggt|kgv|gcd|lcm|'
    r'mittelwert|durchschnitt|notendurchschnitt|notenschnitt|schnitt|kubikwurzel|prozent|für|for|pour|por|pfund|pfd)\b|\d,\d|für');

/// `6,5 l`, `1,80 m`, `4,5 %`: with a unit behind it a comma is a decimal one.
final _commaAmount = RegExp(r'(?<![\d.,])(\d+),(\d{1,2})(?=\s?(€|%|[A-Za-zµ°]+)(?![\d,]))');
final _commaMoney = RegExp(r'(?<=[€$£]\s?\d+),(?=\d\d(?![\d,]))');

String readEverydayGerman(String source, {Set<String> known = const {}}) {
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
  // `Notendurchschnitt 1,3 2,0 2,7`, `Mittelwert 3, 5, 10`
  final mean = _re('^\\s*(?:(?:der|mein)\\s+)?(?:noten(?:durch)?schnitt|schnitt|mittelwert|durchschnitt)(?:\\s+(?:von|aus))?:?\\s+(\\d.*)\$').firstMatch(s);
  if (mean != null) {
    final list = mean[1]!.trim();
    final parts = RegExp(r'^\d+,\d+(?:\s+\d+,\d+)+$').hasMatch(list)
        ? list.replaceAll(',', '.').split(RegExp(r'\s+'))
        : list.split(_re(r'\s*;\s*|\s*,\s+|\s+und\s+|\s+'));
    if (parts.length > 1 && parts.every((p) => RegExp(r'^\d+(?:\.\d+)?$').hasMatch(p))) {
      return 'mean(${parts.join(', ')})';
    }
  }
  // `ggT 12 18`, `gcd 12, 18`
  final common = _re(r'^\s*(?:(ggt|gcd|gcf|hcf|pgcd)|(?:kgv|lcm|ppcm))\s+(?:(?:of|von|de)\s+)?(\d+(?:(?:\s*[,;]\s*|\s+(?:und\s+|and\s+|et\s+)?)\d+)+)\s*$').firstMatch(s);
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
  // `45 von 60 sind wie viel Prozent`
  final share = _re('^\\s*($_n)\\s+von\\s+($_n)\\s+(?:sind|ist|entspricht)\\s+(?:wie\\s?viel\\s+)?(?:prozent|%)\\s*\\??\$').firstMatch(s);
  if (share != null) return '${share[1]}/${share[2]} to %';
  // `12.5.1987 bis heute`
  final since = _re(r'^\s*(?:tage\s+)?(?:von\s+|seit\s+)?(\d{1,2}\.\s?\d{1,2}\.\s?\d{4}|\d{4}-\d\d-\d\d)\s+(?:bis\s+heute|until\s+today|to\s+today|till\s+today)\s*$').firstMatch(s);
  if (since != null) return 'today - ${since[1]!.replaceAll(' ', '')}';
  return s
      // `30 Grad in Fahrenheit`: only a temperature can be that.
      .replaceFirstMapped(
          _re('^(\\s*-?$_n)\\s*(?:grad|degrees?|°)\\s+(?:in|to|nach)\\s+(?:°?\\s?f|(?:grad\\s+)?fahrenheit)\\s*\$'),
          (m) => '${m[1]} °C to °F')
      .replaceFirstMapped(
          _re('^(\\s*-?$_n)\\s*(?:grad|degrees?|°)\\s+(?:in|to|nach)\\s+(?:°?\\s?c|(?:grad\\s+)?celsius)\\s*\$'),
          (m) => '${m[1]} °F to °C')
      .replaceFirstMapped(_re('kubikwurzel\\s+(?:(?:aus|von)\\s+)?($_n)'), (m) => 'cbrt(${m[1]})')
      // A spoon, no exalitre
      .replaceAllMapped(RegExp(r'(\d)\s?(EL|TL)(?![\w/^])'),
          (m) => '${m[1]}*${m[2] == 'EL' ? 15 : 5} mL')
      .replaceFirstMapped(_re(r'(trinkgeld)\s+(durch|auf)\s+(?=\d+(?:\s|$))(?!\d+[^\n]*[€$£])'),
          (m) => '${m[1]} geteilt durch ')
      // `100 durch 8`, `87.50 € auf 4 Personen`
      .replaceAllMapped(
          _re('(?<=[\\d)€%\$£a-zß²³])\\s+(?:(?:geteilt\\s+)?durch|auf(?=\\s+\\d+\\s+$_people))\\s+(\\d+(?:[.,]\\d+)?|\\()(?:\\s+$_people)?'),
          (m) => m[0]!.contains('geteilt') ? m[0]! : ' / ${m[1]}')
      // `850 €/Monat`, `12 € pro Jahr`
      .replaceAllMapped(_re(r'(€|\$|£|kwh|stunden|h|km|l)(\s*/\s*|\s+(?:pro|je|im|am)\s+)(monat|jahr|tag|woche|stunde)(?!\w)'),
          (m) => '${m[1]}/${const {'monat': 'month', 'jahr': 'year', 'tag': 'day', 'woche': 'week', 'stunde': 'h'}[m[3]!.toLowerCase()]}');
}
