// lib/engine/calc/calc_convert.dart
//
// The `to …` operator: unit conversion and output notations.

import '../polynomial.dart' show Rational;
import '../symbolic_expr.dart' show kKnownConstants, kKnownFunctions;
import 'calc_constants.dart';
import 'calc_dates.dart';
import 'calc_evaluator.dart';
import 'calc_float.dart';
import 'calc_format.dart';
import 'calc_functions.dart';
import 'calc_integers.dart';
import 'calc_number.dart';
import 'calc_parser.dart';
import 'calc_units.dart';
import 'calc_value.dart';
import 'high_precision.dart';

CalcValue convertValue(
    CalcEnv env, CalcValue value, String target, CalcNode source) {
  final v = value.plain;
  final text = target.trim();
  final key = text.toLowerCase();
  ShownValue show(String s) => ShownValue(v, s);

  if (v is DateValue) return _convertDate(env, v, key);
  if (v is ListValue) {
    return ListValue(
        [for (final i in v.items) convertValue(env, i, target, source)]);
  }
  if (v is TextValue) {
    if (key == 'unicode') {
      return ListValue([for (final r in v.text.runes) Quantity.int(r)]);
    }
    throw CalcError('cannot convert text to $text');
  }
  // `5 km to mi to 2 decimals`
  final rounded = RegExp(r'^(.+?) (?:to )?(\d{1,4} (?:decimals|digits))$').firstMatch(text);
  if (rounded != null) {
    return convertValue(
        env, convertValue(env, value, rounded[1]!, source), rounded[2]!, source);
  }
  final q = asQuantity(v);

  final based = RegExp(
          r'^(bin|binary|oct|octal|hex|hexadecimal|duo|duodecimal|dec|decimal)\s*(\d+)?$')
      .firstMatch(key);
  if (based != null) {
    final radix = switch (based[1]![0]) {
      'b' => 2,
      'o' => 8,
      'h' => 16,
      _ => based[1]!.startsWith('duo') ? 12 : 10,
    };
    if (radix == 10) return q;
    final bits = based[2] == null ? null : int.parse(based[2]!);
    if (bits != null && (bits < 1 || bits > 4096)) {
      throw const CalcError('the width must be 1 to 4096 bits');
    }
    return show(formatRadix(asNum(q), radix, bits: bits));
  }
  final base = RegExp(r'^base\s*(\d+)$').firstMatch(key);
  if (base != null) return show(formatRadix(asNum(q), int.parse(base[1]!)));
  final float = RegExp(r'^(?:fp|binary)(16|32|64|128)$')
      .firstMatch(const {'float': 'fp32', 'double': 'fp64'}[key] ?? key);
  if (float != null) {
    final format = FloatFormat.ofBits(int.parse(float[1]!));
    return show(formatRadix(Num.big(format.encode(asNum(q))), 2,
        bits: format.bits));
  }
  final fraction = RegExp(r'^(-?)\s*1/(\d+)$').firstMatch(key);
  if (fraction != null && q.isPlain) {
    final d = BigInt.parse(fraction[2]!);
    if (d == BigInt.zero) throw const CalcError('division by zero');
    return show(formatFraction(q.n, mixed: fraction[1]!.isEmpty, denominator: d));
  }

  // Consumption is the inverse of mileage.
  final per = RegExp(r'^l(?:itres?|iters?)?\s*(?:/|per)\s*\(?100\s*km\)?$').hasMatch(key);
  if (per) {
    final mileage = unitFromText('km/L');
    final q100 = q.dim == mileage.dim
        ? Num.int(100) / convertTo(q, mileage).n
        : convertTo(q, unitFromText('L/km')).n * Num.int(100);
    return show('${formatNum(q100, digits: 12)} L/100 km');
  }

  switch (key) {
    case 'bases':
      return show([2, 8, 10, 16].map((r) => formatRadix(asNum(q), r)).join(' = '));
    case 'base' || 'base units' || 'si':
      if (q.isPlain) return q;
      return convertTo(q, baseUnits(q.dim));
    case 'optimal':
      if (q.isPlain) return q;
      return _best(convertTo(q, simplestUnit(q.dim)));
    case 'prefix' || '?':
      return _best(q);
    case 'mixed' when !q.isPlain:
      return show(_mixed(q));
    case 'mixed' || 'fraction' || 'frac' || 'rational' || 'rat':
      return _withUnit(q, v, (n) => formatFraction(n));
    case '-fraction' || 'simple fraction' || 'improper':
      return _withUnit(q, v, (n) => formatFraction(n, mixed: false));
    case 'sci' || 'scientific':
      return _withUnit(q, v, formatScientific);
    case 'eng' || 'engineering':
      return _withUnit(q, v, (n) => formatScientific(n, engineering: true));
    case 'simple':
      return _withUnit(q, v, _positional);
    case 'percent' || '%':
      return show('${formatNum(asNum(q) * Num.int(100))}%');
    case 'permille' || '‰':
      return show('${formatNum(asNum(q) * Num.int(1000))}‰');
    case 'roman':
      return show(toRoman(asInt(q)));
    case 'bijective':
      return show(toBijective(asNum(q).toBigInt()));
    case 'unicode':
      final code = asInt(q);
      if (code < 0 || code > 0x10FFFF || code >= 0xD800 && code < 0xE000) {
        throw const CalcError('not a Unicode code point');
      }
      return show('"${String.fromCharCode(code)}"');
    case 'time':
      return show(_time(q));
    case 'sexa' || 'sexagesimal' || 'dms':
      return show(formatSexagesimal(_degrees(env, q)));
    case 'sexa2' || 'sexagesimal2':
      return show(formatSexagesimal(_degrees(env, q), secondDigits: null));
    case 'sexa3' || 'sexagesimal3':
      return show(formatSexagesimal(_degrees(env, q), secondDigits: 0));
    case 'latitude' || 'latitude2':
      return show(_position(env, q, 'N', 'S', key.endsWith('2')));
    case 'longitude' || 'longitude2':
      return show(_position(env, q, 'E', 'W', key.endsWith('2')));
    case 'factors' || 'factor':
      return show(formatFactors(asNum(q).toBigInt()));
    case 'rectangular' || 'complex' || 'rect':
      return q;
    case 'polar' || 'cis' || 'angle' || 'phasor' || 'exponential' || 'exp':
      return show(formatPolar(asNum(q), key, env.angleMode));
    case 'unix' || 'timestamp':
      throw const CalcError('only a date converts to a timestamp');
    case 'date':
      if (!asReal(q).isFinite) {
        throw const CalcError('a finite number is required');
      }
      return DateValue(
          DateTime.fromMillisecondsSinceEpoch(
              (asReal(q) * 1000).round().clamp(-62135596800000, 253402300799000),
              isUtc: true),
          hasTime: true);
  }

  // `to 3 decimals`, `to 4 digits`
  final places = RegExp(r'^(\d{1,4}) (decimals|digits)$').firstMatch(key);
  if (places != null) {
    final count = int.parse(places[1]!);
    final decimals = places[2] == 'decimals';
    if (count > 1000) throw const CalcError('at most 1000 digits');
    // A double is not enough for more.
    if (count > 13 && !q.n.isExact && q.isPlain) {
      final text = HighPrecision.evaluate(source, count,
          decimals: decimals, angles: env.angleMode);
      if (text != null) return show(text);
    }
    return _withUnit(q, v,
        (n) => decimals ? formatDecimals(n, count) : formatDigits(n, count));
  }
  // `(2027-12-24 - today) to weeks` is read by people.
  final span = const {
    'days': 'd', 'weeks': 'wk', 'months': 'month', 'years': 'yr', //
  }[key];
  if (span != null && _subtractsDates(source, env) && !q.isPlain) {
    final n = convertTo(q, UnitExpr.of(CalcUnits.byName(span)!));
    final text = formatNum(n.n, digits: 4);
    return ShownValue(
        n, '$text ${text == '1' ? key.substring(0, key.length - 1) : key}');
  }

  // `ft + in`, `h + min + s`.
  final parts = text.split('+').map((p) => p.trim()).toList();
  if (parts.length > 1 && parts.every((p) => p.isNotEmpty)) {
    return show(_split(q, [for (final p in parts) _unit(env, p).unit]));
  }
  // `? W` asks for the best prefix on that unit.
  if (text.startsWith('?')) {
    return _best(convertTo(q, _unit(env, text.substring(1).trim()).unit));
  }
  // `80 to 100` asks for nothing.
  if (RegExp(r'^\d+(?:\.\d+)?$').hasMatch(text)) {
    throw CalcError('unknown unit or format "$text"');
  }
  final unit = _unit(env, text);
  if (const {'mpg', 'km/l'}.contains(key) &&
      q.dim == unitFromText('L/km').dim) {
    return convertTo(Quantity(Num.one / q.n, q.unit.pow60(-Dim.one60)), unit.unit);
  }
  if (unit.bare || unit.unit.isEmpty) {
    if (unit.unit.isEmpty) {
      // Counting units (`to dozen`, `to ppm`) and pure constants (`to pi`).
      return show('${formatNum(asNum(q) / unit.n)} $text');
    }
    final asked = convertTo(q, unit.unit);
    // `to N/cm^2` and `to W*h` ask for these units and not for Pa and J.
    return unit.unit.factors.length < 2 ||
            '${tidyUnit(asked).unit}' == '${asked.unit}'
        ? asked
        : show(formatQuantity(asked));
  }
  final ratio = multiplyQuantities(q, unit, divide: true);
  if (!ratio.dim.isNone) {
    throw CalcError('cannot convert ${q.isPlain ? 'a plain number' : q.unit} to $text');
  }
  return show('${formatNum(ratio.base)} $text');
}

Quantity _unit(CalcEnv env, String text) {
  if (text.isEmpty) throw const CalcError('a unit is missing after "to"');
  try {
    final program = CalcParser(text,
            isVariable: (_) => false, isFunction: (n) => calcFunctions.containsKey(n))
        .parse();
    if (program.target == null) {
      // Units shadow the user's variables here.
      final inner = CalcEnv(CalcScope(
          angleMode: env.scope.angleMode, now: env.now, random: env.random))
        ..unitsInPlay = true;
      final q = inner.eval(program.expression).plain;
      if (q is Quantity) return q;
    }
  } on CalcDecline {
    // Reported below.
  }
  throw CalcError('unknown unit or format "$text"');
}

ShownValue _withUnit(Quantity q, CalcValue v, String Function(Num) format) {
  final shown = tidyUnit(q);
  final number = format(shown.n);
  if (shown.isPlain) return ShownValue(v, number);
  return ShownValue(
      v, attachUnit(number.contains(' ') ? '($number)' : number, shown.unit));
}

String _positional(Num n) {
  final q = n.q;
  if (q != null && q.isInteger) return '${q.numerator}';
  final x = n.real;
  final parts = x.toStringAsExponential(14).split('e');
  final e = int.parse(parts[1]);
  if (e.abs() > 300) throw const CalcError('too many digits to write out');
  final digits = parts[0].replaceAll('-', '').replaceAll('.', '');
  String out;
  if (e < 0) {
    out = '0.${'0' * (-e - 1)}$digits';
  } else if (e >= digits.length - 1) {
    out = digits + '0' * (e - digits.length + 1);
  } else {
    out = '${digits.substring(0, e + 1)}.${digits.substring(e + 1)}';
  }
  return '${x < 0 ? '-' : ''}${out.contains('.') ? trimZeros(out) : out}';
}

Quantity _best(Quantity q) {
  final unit = q.unit.single ??
      (q.unit.factors.isEmpty || q.unit.factors.first.$2 != Dim.one60
          ? null
          : q.unit.factors.first.$1);
  if (unit == null || !q.n.isReal) return q;
  final rest = UnitExpr(q.unit.factors.skip(1).toList());
  final best = CalcUnits.bestPrefix(unit, q.n.re * unit.scale.re);
  return convertTo(
      q, UnitExpr([(best, Dim.one60), ...rest.factors]));
}

String _mixed(Quantity q) {
  final unit = q.unit.single;
  List<String>? names;
  if (q.dim == Dim.base(2)) {
    names = const ['yr', 'd', 'h', 'min', 's'];
  } else if (unit != null && isAngleUnit(unit)) {
    names = const ['°', '′', '″'];
  } else if (q.dim == Dim.base(0) &&
      const {'inch', 'foot', 'yard', 'mile'}.contains(unit?.name)) {
    names = const ['mi', 'yd', 'ft', 'in'];
  } else if (q.dim == Dim.base(0)) {
    names = const ['km', 'm', 'cm', 'mm'];
  } else if (q.dim == Dim.base(1)) {
    names = const {'pound', 'ounce', 'stone'}.contains(unit?.name)
        ? const ['lb', 'oz']
        : const ['t', 'kg', 'g', 'mg'];
  }
  if (names == null) return formatQuantity(tidyUnit(q));
  return _split(q, [for (final n in names) UnitExpr.of(CalcUnits.byName(n)!)],
      skipZero: true);
}

String _split(Quantity q, List<UnitExpr> units, {bool skipZero = false}) {
  for (final u in units) {
    if (u.dim != q.dim) throw CalcError('cannot convert ${q.unit} to $u');
  }
  final negative = q.n.real < 0;
  var rest = Quantity(negative ? -q.n : q.n, q.unit);
  final out = <String>[];
  for (var i = 0; i < units.length; i++) {
    final here = convertTo(rest, units[i]);
    if (i == units.length - 1) {
      // Rounding dust from an inexact factor is not a remainder.
      final n = here.n.re.abs() < 1e-9 ? Num.zero : here.n;
      // `5280 ft + 0 in` says no more than `5280 ft`.
      if (!n.isZero || out.isEmpty) {
        out.add(attachUnit(formatNum(n, digits: 12), units[i]));
      }
      break;
    }
    var whole = floorNum(here.n);
    if (!here.n.isExact && here.n.re - whole.re > 1 - 1e-12) {
      whole = whole + Num.one;
    }
    rest = Quantity(here.n - whole, units[i]);
    if (rest.n.re < 0) rest = Quantity(Num.zero, units[i]);
    if ((skipZero || out.isEmpty) && whole.isZero) continue;
    out.add(attachUnit(formatNum(whole), units[i]));
  }
  final text = out.join(' + ');
  return negative ? (out.length > 1 ? '-($text)' : '-$text') : text;
}

final _timeWord = RegExp(
    r'(?<=[\d)])\s*(h|hrs?|hours?|mins?|minutes?|s|secs?|seconds?)(?![A-Za-z/^\d])');

/// Whether [text] adds up different units of time, `1 h 20 min + 50 min`,
/// and leaves open which one it wants.
bool mixesTimes(String text) =>
    !RegExp(r'\s(?:to|in|as)\s|->|→').hasMatch(text) &&
    {for (final m in _timeWord.allMatches(text)) m[1]![0]}.length > 1;

bool _subtractsDates(CalcNode n, CalcEnv env) =>
    n is BinaryNode && n.op == '-' && _isDate(n.left, env) && _isDate(n.right, env);
bool _isDate(CalcNode n, CalcEnv env) =>
    n is DateNode ||
    n is NameNode &&
        (const {'today', 'now', 'tomorrow', 'yesterday'}.contains(n.name) ||
            RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(env.scope.variables[n.name] ?? ''));

const _weekdays = {
  'weekday': ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
  'wochentag': ['Montag', 'Dienstag', 'Mittwoch', 'Donnerstag', 'Freitag', 'Samstag', 'Sonntag'],
  'jour': ['lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'],
  'día': ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'],
};

/// Whether [word] is a name, unit or keyword of the app.
bool hasMeaning(String word) =>
    const {
      'to', 'in', 'as', 'of', 'per', 'and', 'or', 'not', 'xor', 'mod', 'if', //
      'for', 'where', 'then', 'else', 'from', 'times', 'plus', 'minus', 'div',
      'Ans', 'ans', 'today', 'now', 'tomorrow', 'yesterday', 'true', 'false',
      'True', 'False', 'infinity', 'choose',
    }.contains(word) ||
    calcFunctions.containsKey(word) ||
    CalcUnits.byName(word) != null ||
    isExtendedConstant(word) ||
    mathConstants.containsKey(word) ||
    kKnownFunctions.containsKey(word) ||
    kKnownConstants.contains(word);

/// A time as `10:15`, or in words, `2 h 10 min`. Null if [q] is none.
String? formatDuration(Quantity q, {required bool clock}) {
  final h = UnitExpr.of(CalcUnits.byName('h')!);
  if (q.isPlain || q.dim != h.dim || !q.n.isReal || !q.n.re.isFinite) {
    return null;
  }
  if (clock) return _time(q);
  final seconds = convertTo(q, h).n.re * 3600;
  var rest = (seconds.abs() * 1000).round();
  if (rest == 0 || rest > 1e15) return null;
  final hours = rest ~/ 3600000;
  rest %= 3600000;
  final minutes = rest ~/ 60000;
  rest %= 60000;
  final s = (rest / 1000).toString().replaceFirst(RegExp(r'\.0$'), '');
  final text = [
    if (hours > 0) '$hours h',
    if (minutes > 0) '$minutes min',
    if (rest > 0) '$s s',
  ].join(' ');
  // One sign for all of it
  return seconds < 0 ? '-($text)' : text;
}

String _time(Quantity q) {
  final hours = q.isPlain
      ? q.n
      : convertTo(q, UnitExpr.of(CalcUnits.byName('h')!)).n;
  return formatSexagesimal(hours,
      first: ':',
      second: ':',
      third: '',
      // `19:49:05`: nobody arrives at a thousandth of a second.
      secondDigits: hours.isReal && hours.real.abs() >= 1 ? 0 : 3,
      pad: true);
}

/// Sexagesimal output reads plain numbers as degrees, like Qalculate; in
/// gradian mode they are gradians.
Num _degrees(CalcEnv env, Quantity q) {
  if (q.isPlain) {
    return env.angleMode == CalcAngleMode.gradians
        ? q.n * Num.rational(Rational(BigInt.from(9), BigInt.from(10)))
        : q.n;
  }
  return convertTo(q, UnitExpr.of(CalcUnits.byName('°')!)).n;
}

String _position(CalcEnv env, Quantity q, String plus, String minus, bool short) {
  final d = _degrees(env, q);
  final negative = d.real < 0;
  final size = negative ? -d : d;
  final side = negative ? minus : plus;
  if (!short) return '${formatSexagesimal(size)}$side';
  final whole = floorNum(size);
  final minutes = (size - whole) * Num.int(60);
  return '${formatNum(whole)}°${formatNum(minutes, digits: 8)}′$side';
}

CalcValue _convertDate(CalcEnv env, DateValue d, String key) {
  if (key == 'unix' || key == 'timestamp') {
    return Quantity.int(d.time.millisecondsSinceEpoch ~/ 1000);
  }
  final offset =
      RegExp(r'^(?:utc|gmt)\s*(?:([+-])\s*(\d{1,2})(?::?(\d{2}))?)?$')
          .firstMatch(key);
  if (offset != null) {
    // The wall clock of the input is taken as UTC.
    final minutes = int.parse(offset[2] ?? '0') * 60 + int.parse(offset[3] ?? '0');
    return DateValue(
        d.time.add(Duration(minutes: offset[1] == '-' ? -minutes : minutes)),
        hasTime: true);
  }
  final names = _weekdays[key];
  if (names != null) return ShownValue(d, names[d.time.weekday - 1]);
  final calendar = formatInCalendar(d.time, key);
  if (calendar != null) return ShownValue(d, calendar);
  throw CalcError('cannot convert a date to "$key"');
}
