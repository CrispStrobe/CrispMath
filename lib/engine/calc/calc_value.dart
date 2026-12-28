// lib/engine/calc/calc_value.dart
//
// Runtime values of the extended calculator language and their arithmetic.

import 'calc_number.dart';
import 'calc_units.dart';

sealed class CalcValue {
  const CalcValue();

  /// The operand behind a display wrapper: `hex(255) + 1` is 256.
  CalcValue get plain => this;
}

/// A number with an optional unit; [n] is expressed in [unit].
class Quantity extends CalcValue {
  const Quantity(this.n, [this.unit = UnitExpr.empty, this.bare = false]);
  factory Quantity.int(int v) => Quantity(Num.int(v));
  factory Quantity.real(double v) => Quantity(Num.real(v));

  final Num n;
  final UnitExpr unit;

  /// A unit on its own (`°C` in `J/(kg·°C)`), not a measured amount.
  final bool bare;

  bool get isPlain => unit.isEmpty;
  bool get isAbsolute => unit.single?.isAbsolute == true;
  Num get base => unit.toBase(n);
  Dim get dim => unit.dim;
}

class BoolValue extends CalcValue {
  const BoolValue(this.value);
  final bool value;
}

class TextValue extends CalcValue {
  const TextValue(this.text);
  final String text;
}

/// A calendar date, optionally with a wall-clock time. Held in UTC so that
/// differences never pick up a daylight-saving hour.
class DateValue extends CalcValue {
  const DateValue(this.time, {this.hasTime = false});
  final DateTime time;
  final bool hasTime;
}

class ListValue extends CalcValue {
  const ListValue(this.items);
  final List<CalcValue> items;

  bool get isMatrix =>
      items.isNotEmpty &&
      items.every((r) => r is ListValue) &&
      items.every((r) =>
          (r as ListValue).items.length ==
              (items.first as ListValue).items.length &&
          r.items.isNotEmpty &&
          r.items.every((v) => v is! ListValue));
}

/// A value with a chosen notation. The notation is only kept while it is the
/// final result.
class ShownValue extends CalcValue {
  const ShownValue(this.value, this.text);
  final CalcValue value;
  final String text;
  @override
  CalcValue get plain => value.plain;
}

/// Angle units keep their name through arithmetic although they are
/// dimensionless; counting units (`dozen`, `ppm`) turn into plain numbers.
bool isAngleUnit(CalcUnit u) => const {
      'radian', 'degree', 'gradian', 'turn', 'arcminute', 'arcsecond', //
      'milliarcsecond', 'steradian',
    }.contains((u.baseUnit ?? u).name);

Quantity fromUnit(CalcUnit u) =>
    u.dim.isNone && !isAngleUnit(u)
        ? Quantity(u.scale)
        : Quantity(Num.one, UnitExpr.of(u), true);

String _describe(Quantity q) =>
    q.unit.isEmpty ? 'a plain number' : q.unit.toString();

const _temperatureHint =
    'temperature arithmetic is ambiguous with offset units (°C, °F); use K';

const _levelHint =
    'levels such as dBm are logarithmic; convert them first, or use levelsum';

CalcError _absolute(Quantity a, Quantity b) => CalcError(
    a.unit.single?.decibels != null || b.unit.single?.decibels != null
        ? _levelHint
        : _temperatureHint);

/// [q] expressed in [target], which must measure the same thing.
Quantity convertTo(Quantity q, UnitExpr target) {
  if (q.dim != target.dim) {
    if (q.isPlain && target.dim == levelDim) {
      throw const CalcError('use powerlevel(x) or fieldlevel(x) for the level '
          'of a ratio of powers or of amplitudes');
    }
    throw CalcError('cannot convert ${_describe(q)} to '
        '${target.isEmpty ? 'a plain number' : target}');
  }
  if (q.unit.toString() == target.toString()) return Quantity(q.n, target);
  return Quantity(target.fromBase(q.base), target);
}

/// The dimension of dB and Np.
final Dim levelDim = Dim.base(9);
final UnitExpr _decibel = UnitExpr.of(CalcUnits.byName('dB')!);

/// `85 °C - 20 °C` is a difference of 65 K, `20 °C + 5 K` is 25 °C. Null for
/// other units, and for `20 °C + 5 °C`, which could be 25 °C or 298 K more.
Quantity? _temperatures(Quantity a, Quantity b, bool subtract) {
  final from = a.unit.single, by = b.unit.single;
  if (from?.offset == null || by == null) return null;
  // The unit of a step in the scale
  final step = UnitExpr.of(CalcUnits.byName(from!.name.contains('Celsius') ? 'K' : '°R')!);
  if (subtract && by.offset != null) return Quantity(step.fromBase(a.base - b.base), step);
  if (by.offset != null || a.dim != b.dim) return null;
  final size = convertTo(b, step).n;
  return Quantity(subtract ? a.n - size : a.n + size, a.unit);
}

Quantity addQuantities(Quantity a, Quantity b, {bool subtract = false}) {
  // `30 dBm + 3 dB` is amplified, `30 dBm - 20 dBm` is a difference in dB.
  final k = a.unit.single?.decibels, k2 = b.unit.single?.decibels;
  if (k != null && b.dim == levelDim) {
    final by = convertTo(b, _decibel).n;
    return Quantity(subtract ? a.n - by : a.n + by, a.unit);
  }
  if (k2 != null && a.dim == levelDim && !subtract) return addQuantities(b, a);
  if (subtract && k != null && k2 != null && a.dim == b.dim) {
    return Quantity(a.n - convertTo(b, a.unit).n, _decibel);
  }
  if (a.dim != b.dim) {
    throw CalcError('cannot ${subtract ? 'subtract' : 'add'} '
        '${_describe(a)} and ${_describe(b)}');
  }
  if (_temperatures(a, b, subtract) case final sum?) return sum;
  if (a.isAbsolute || b.isAbsolute) throw _absolute(a, b);
  // A plain number next to an angle counts as radians.
  final unit = a.unit;
  final right = b.unit.toString() == unit.toString()
      ? b.n
      : b.base / (unit.isEmpty ? Num.one : unit.scale);
  final sum = Quantity(subtract ? a.n - right : a.n + right, unit);
  // `3 weeks + 2 days` is 23 days and not 3.2857 weeks.
  final smaller = switch ((unit.single?.name, b.unit.single?.name)) {
    ('week', 'day') || ('Julian year', 'mean month') => !sum.n.isInteger,
    _ => false,
  };
  return smaller ? convertTo(sum, b.unit) : sum;
}

Quantity multiplyQuantities(Quantity a, Quantity b, {bool divide = false}) {
  if (a.unit.isEmpty && b.unit.isEmpty) {
    return Quantity(divide ? a.n / b.n : a.n * b.n);
  }
  if (a.isAbsolute && !a.bare || b.isAbsolute && !b.bare) {
    throw _absolute(a, b);
  }
  final unit = a.unit.combine(b.unit, divide ? -1 : 1);
  final n = divide ? a.n / b.n : a.n * b.n;
  final bare = a.bare && b.bare;
  // Merged units (`km · m` → `km²`) need a conversion factor. Skipping it
  // otherwise keeps `3 * 5 km` and `9 °/s` free of rounding.
  final kept = unit.factors.length + 1 >
          a.unit.factors.length + b.unit.factors.length ||
      a.unit.isEmpty ||
      b.unit.isEmpty;
  if (kept) return Quantity(n, unit, bare);
  final scales = divide ? a.unit.scale / b.unit.scale : a.unit.scale * b.unit.scale;
  return Quantity(n * (scales / unit.scale), unit, bare);
}

Quantity powQuantity(Quantity a, Quantity e) {
  if (!e.unit.isEmpty && !e.dim.isNone) {
    throw const CalcError('an exponent cannot have a unit');
  }
  final exponent = e.unit.isEmpty ? e.n : e.base;
  if (a.unit.isEmpty) return Quantity(a.n.pow(exponent));
  if (a.isAbsolute && !a.bare) throw _absolute(a, a);
  final sixtieths = exponent * Num.int(Dim.one60);
  if (!exponent.isReal || !sixtieths.isInteger) {
    if (a.dim.isNone) return Quantity(a.base.pow(exponent));
    throw const CalcError('unit exponent cannot be represented');
  }
  final e60 = sixtieths.toInt(max: 6000);
  if (a.unit.factors.any((f) => f.$2 * e60 % Dim.one60 != 0)) {
    return Quantity(a.base.pow(exponent),
        simplestUnit(a.dim.pow60(e60)));
  }
  return Quantity(a.n.pow(exponent), a.unit.pow60(e60), a.bare);
}

/// Base-unit expression for [dim], e.g. `m²·kg/s³`.
UnitExpr baseUnits(Dim dim) => UnitExpr([
      // kg first reads naturally (kg·m/s²).
      for (final i in const [1, 0, 2, 3, 4, 5, 6, 7, 8, 9])
        if (dim[i] != 0) (CalcUnits.byName(Dim.baseSymbols[i])!, dim[i]),
    ]);

UnitExpr simplestUnit(Dim dim) {
  final named = CalcUnits.preferredFor(dim);
  return named != null ? UnitExpr.of(named) : baseUnits(dim);
}

/// The unit a result is shown in: compounds collapse to a named SI unit when
/// one exists (`kg·m/s²` → `N`) or to fewer base units when that is shorter.
Quantity tidyUnit(Quantity q) {
  final unit = q.unit;
  if (unit.isEmpty) return q;
  final dim = unit.dim;
  final angular = unit.factors.where((f) => isAngleUnit(f.$1)).length;
  if (dim.isNone) {
    if (unit.factors.length == 1 && angular == 1 && unit.single != null) {
      return q;
    }
    return Quantity(q.base);
  }
  if (unit.single != null) return q;
  // `sqrt(100 J / (2 kg))` is a speed.
  if (unit.factors.length > 1 &&
      unit.factors.any((f) => f.$2 % Dim.one60 != 0) &&
      baseUnits(dim).factors.every((f) => f.$2 % Dim.one60 == 0)) {
    return tidyUnit(convertTo(q, baseUnits(dim)));
  }
  if (unit.factors.length == 1) {
    final (u, e) = unit.factors.single;
    if (e == -Dim.one60 && u.dim == Dim.base(2)) {
      return convertTo(q, UnitExpr.of(CalcUnits.byName('Hz')!));
    }
    // `1/(2 Hz)` is half a second.
    if (e == -Dim.one60 && u.dim == CalcUnits.byName('Hz')!.dim) {
      return convertTo(q, UnitExpr.of(CalcUnits.byName('s')!));
    }
    return q;
  }
  if (angular > 0) return q;
  final named = CalcUnits.preferredFor(dim);
  if (named != null) return convertTo(q, UnitExpr.of(named));
  // `60 mph * 2.5 h` is in miles, `50 km/h * 90 min` in kilometres.
  if (dim == Dim.base(0)) {
    final own = unit.factors.where((f) => f.$1.dim == dim).firstOrNull;
    final fast = {
      for (final (u, _) in unit.factors)
        const {'mph': 'mi', 'kn': 'nmi'}[u.symbol]
    }.whereType<String>().firstOrNull;
    if (own != null) return convertTo(q, UnitExpr.of(own.$1));
    if (fast != null) return convertTo(q, UnitExpr.of(CalcUnits.byName(fast)!));
  }
  // `1500 W * 2 h * 0.30 €/kWh` is in euros and not in US dollars.
  final money = unit.factors
      .where((f) => f.$1.dim == CalcUnits.byName('USD')!.dim)
      .firstOrNull;
  final base = money == null
      ? baseUnits(dim)
      : UnitExpr([
          for (final (u, e) in baseUnits(dim).factors)
            (u.symbol == 'USD' ? money.$1 : u, e),
        ]);
  if (base.factors.length < unit.factors.length) return convertTo(q, base);
  return q;
}

/// Order two values; they must be of the same kind.
int compareValues(CalcValue a, CalcValue b) {
  a = a.plain;
  b = b.plain;
  if (a is DateValue && b is DateValue) return a.time.compareTo(b.time);
  if (a is TextValue && b is TextValue) return a.text.compareTo(b.text);
  final x = asQuantity(a), y = asQuantity(b);
  if (x.dim != y.dim) {
    throw CalcError('cannot compare ${_describe(x)} with ${_describe(y)}');
  }
  return x.unit.toString() == y.unit.toString()
      ? x.n.compareTo(y.n)
      : x.base.sameAs(y.base)
          ? 0
          : x.base.compareTo(y.base);
}

bool equalValues(CalcValue a, CalcValue b) {
  a = a.plain;
  b = b.plain;
  if (a is ListValue && b is ListValue) {
    if (a.items.length != b.items.length) return false;
    for (var i = 0; i < a.items.length; i++) {
      if (!equalValues(a.items[i], b.items[i])) return false;
    }
    return true;
  }
  if (a is DateValue && b is DateValue) return a.time == b.time;
  if (a is TextValue || b is TextValue) {
    return a is TextValue && b is TextValue && a.text == b.text;
  }
  if (a is ListValue || b is ListValue || a is DateValue || b is DateValue) {
    return false;
  }
  final x = asQuantity(a), y = asQuantity(b);
  return x.dim == y.dim && x.base.sameAs(y.base);
}

Quantity asQuantity(CalcValue v) {
  switch (v.plain) {
    case final Quantity q:
      return q;
    case BoolValue(:final value):
      return Quantity.int(value ? 1 : 0);
    case DateValue():
      throw const CalcError('a number is required, not a date');
    case TextValue(:final text):
      throw CalcError('a number is required, not "$text"');
    case ListValue():
      throw const CalcError('a number is required, not a list');
    case ShownValue():
      throw StateError('unreachable');
  }
}

/// A unitless number. Angles count as their value in radians.
Num asNum(CalcValue v) {
  final q = asQuantity(v);
  if (q.unit.isEmpty) return q.n;
  if (!q.dim.isNone) {
    throw CalcError('a plain number is required, not ${q.unit}');
  }
  return q.base;
}

double asReal(CalcValue v) => asNum(v).real;
int asInt(CalcValue v, {int max = 1000000000}) => asNum(v).toInt(max: max);

bool asBool(CalcValue v) {
  final p = v.plain;
  return p is BoolValue ? p.value : !asNum(p).isZero;
}
