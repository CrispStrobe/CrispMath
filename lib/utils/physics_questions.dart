// lib/utils/physics_questions.dart
//
// `kinetic energy 5 kg 10 m/s`, `density of 500 g and 200 cm^3`, `power 230 V
// 10 A`: the units tell which value is which.

import '../engine/calc/calc_evaluator.dart';

RegExp _re(String p) => RegExp(p, caseSensitive: false);

const _g = '9.80665 m/s^2';

/// What is asked for, its formulas with the units of what they need, and the
/// unit of the result.
const _formulas = <(String, List<String>, String?)>[
  ('free fall|freier fall|fallzeit|falltiefe|fall time|fall distance|chute libre|caída libre',
      ['1/2*($_g)*{s}^2', 'sqrt(2*{m}/($_g))'], null),
  (r"ohm(?:'?s law)?|ohmsches gesetz|loi d'ohm|ley de ohm", ['{V}/{A}', '{A}*{ohm}', '{V}/{ohm}'], null),
  ('(?:energy of (?:a )?)?photon(?: energy)?|photonenenergie', ['planck*speed_of_light/{m}', 'planck*{Hz}'], 'eV'),
  ('kinetic energy|kinetische energie|énergie cinétique|energía cinética', ['1/2*{kg}*{m/s}^2'], null),
  ('potential energy|potentielle energie|lageenergie|énergie potentielle|energía potencial',
      ['{kg}*($_g)*{m}'], null),
  ('momentum|impuls|quantité de mouvement|momento lineal', ['{kg}*{m/s}'], null),
  ('force|kraft|fuerza', ['{kg}*{m/s^2}', '{Pa}*{m^2}'], 'N'),
  ('weight|gewichtskraft|poids|peso', ['{kg}*($_g)'], 'N'),
  ('work|arbeit|travail|trabajo', ['{N}*{m}', '{W}*{s}'], null),
  ('power|leistung|puissance|potencia',
      ['{V}*{A}', '{J}/{s}', '{V}^2/{ohm}', '{A}^2*{ohm}', '{N}*{m/s}'], 'W'),
  ('voltage|spannung|tension|voltaje', ['{A}*{ohm}', '{W}/{A}'], 'V'),
  ('current|stromstärke|strom|courant|corriente', ['{V}/{ohm}', '{W}/{V}', '{C}/{s}'], 'A'),
  ('resistance|widerstand|résistance|resistencia', ['{V}/{A}', '{V}^2/{W}'], 'ohm'),
  ('density|dichte|densité|masse volumique|densidad', ['{kg}/{m^3}'], null),
  ('pressure|druck|pression|presión', ['{N}/{m^2}'], 'Pa'),
  ('acceleration|beschleunigung|accélération|aceleración', ['{m/s}/{s}', '{N}/{kg}'], null),
  ('wavelength|wellenlänge|longueur d.onde|longitud de onda', ['speed_of_light/{Hz}'], null),
  ('frequency|frequenz|fréquence|frecuencia', ['1/{s}', 'speed_of_light/{m}'], 'Hz'),
  ('period|periodendauer|période|periodo', ['1/{Hz}'], 's'),
  ('charge|ladung|carga', ['{A}*{s}'], 'C'),
  ('energy|energie|énergie|energía', ['{W}*{s}', '{kg}*speed_of_light^2'], null),
  ('mass|masse|masa', ['{kg/m^3}*{m^3}', '{N}/{m/s^2}'], 'kg'),
  ('time|duration|dauer|zeit|durée|tiempo', ['{m}/{m/s}', '{J}/{W}'], null),
];

final _quantity = RegExp(
    r'(\d+(?:\.\d+)?(?:e[-+]?\d+)?)\s*((?:[A-Za-zµμΩ°]+(?:\^-?\d|[²³])?)(?:\s*[/*·]\s*[A-Za-zµμΩ°]+(?:\^-?\d|[²³])?)*)');
final _joining = RegExp(
    r'^(?:\s|,|;|:|=|\b(?:of|for|from|with|at|and|in|by|on|over|per|a|an|the|mass|moving|speed|high|height|'
    r'von|für|bei|mit|und|auf|in|aus|de|pour|avec|et|à|sur|en|con|y|para|por|object|car|body)\b)*$',
    caseSensitive: false);

/// `resistors in series 100, 220, 330`, `voltage divider 12 V 1k 2k`,
/// `projectile range 20 m/s 45 degrees`
String? _circuit(String s) {
  const r = r'\d+(?:\.\d+)?(?: ?(?:[kM](?:Ω|ohm)?|Ω|ohms?))?(?![A-Za-z])';
  String ohms(String t) {
    final m = RegExp(r'^([\d.]+) ?([kM]?)').firstMatch(t)!;
    return '${m[1]}${m[2] == 'k' ? '*1000' : m[2] == 'M' ? '*10^6' : ''}';
  }

  const list = '($r(?:(?:, ?| and | und | \\+ | )$r)+)';
  final m = _re('^(?:(?:resistors?|resistance|widerstände|résistances|resistencias) )?(?:in |of )?(?:(series|reihe|série|serie)|parallel|parallèle|paralelo):? (?:(?:resistors?|widerstände) )?$list\$').firstMatch(s) ??
      _re('^(?:resistors?|widerstände|résistances|resistencias) (?=.* (?:in )?(?:(series|reihe)|parallel)\$)$list (?:in )?(?:series|reihe|parallel)\$').firstMatch(s);
  if (m != null) {
    final all = [for (final v in RegExp(r).allMatches(m[2]!)) ohms(v[0]!)];
    return m[1] != null
        ? '(${all.join(' + ')}) ohm'
        : '(1/(${all.map((v) => '1/($v)').join(' + ')})) ohm';
  }
  final split = _re('^(?:voltage divider|spannungsteiler|diviseur de tension|divisor de (?:tensión|voltaje)) ([\\d.]+) ?v,? ($r)(?:,| and| und)? ($r)\$').firstMatch(s);
  if (split != null) {
    final (a, b) = (ohms(split[2]!), ohms(split[3]!));
    return '${split[1]} V * ($b)/($a + $b)';
  }
  final range = _re(r'^(?:projectile (?:range|distance)|range of (?:a )?projectile|wurfweite|portée|alcance)(?: (?:at|with|bei|mit))? ([\d.]+ ?(?:m/s|km/h|mph))(?:,| at| and| bei| und)? ([\d.]+) ?(?:°|deg(?:rees?)?|grad)$').firstMatch(s);
  return range == null ? null : '(${range[1]})^2*sin((2*${range[2]})°)/($_g) to m';
}

/// [s] as a calculation, or null if it names no such quantity.
String? readPhysics(String s) {
  if (_circuit(s) case final read?) return read;
  // `100 MHz wavelength`
  s = s.replaceFirstMapped(
      _re(r'^(\d[\d.]* ?(?:[kMGT]?Hz|[mnµ]?m|cm|km)) (wavelength|frequency|wellenlänge|frequenz|fréquence|frecuencia)$'),
      (m) => '${m[2]} ${m[1]}');
  for (final (names, formulas, unit) in _formulas) {
    final m = _re('^(?:calculate |find |what is )?(?:the |die |der |das |la |le |el )?(?:$names)(?=[\\s:=])(.*\\d.*)\$')
        .firstMatch(s);
    if (m == null) continue;
    final rest = m[1]!.replaceFirst(_re(r'^\s*(?:[:=]|of|von|de)\s*'), '').trim();
    final found = _quantity.allMatches(rest).map((q) => '${q[1]} ${q[2]}').toList();
    if (!_joining.hasMatch(rest.replaceAll(_quantity, ' '))) {
      // `density 500 g / 200 cm^3`
      return RegExp(r'\d\s*[A-Za-z][^/*]*[/*]\s*\(?\d').hasMatch(rest) &&
              !ExtendedCalculator.evaluate(rest).isError
          ? rest.replaceFirstMapped(RegExp(r'([/*])\s*(\d.*)$'), (m) => '${m[1]} (${m[2]})')
          : null;
    }
    // `weight = 72 kg`, `weight: 72 kg`: a name for it, not the force
    if (found.length == 1 &&
        RegExp('^[^\\d]*[=:]').hasMatch(s) &&
        !_re('^(?:$names) (?:of|von|de) ').hasMatch(s)) {
      return null;
    }
    for (final formula in formulas) {
      final read = _fill(formula, found);
      if (read == null) continue;
      return unit == null ? read : '($read) to $unit';
    }
    return null;
  }
  return null;
}

/// [formula] with each of [found] at the place of its unit, null if they do
/// not fit.
String? _fill(String formula, List<String> found) {
  final places = RegExp(r'\{([^}]+)\}').allMatches(formula).map((m) => m[1]!).toList();
  if (places.length != found.length) return null;
  final left = [...found];
  for (final place in places) {
    final at = left.indexWhere(
        (q) => !ExtendedCalculator.evaluate('($q) to $place').isError);
    if (at < 0) return null;
    formula = formula.replaceFirst('{$place}', '(${left.removeAt(at)})');
  }
  return formula;
}
