// lib/engine/usual_units.dart
//
// `60 km / 45 min` is 22.2 m/s in SI units, and 80 km/h to anyone who drives.
// Where the units that were typed show which one is meant, the result is given
// in that one.

import 'calc/calc_evaluator.dart';

bool _has(String source, String units) =>
    RegExp('(?<![A-Za-z_])(?:$units)(?![A-Za-z_])').hasMatch(source);

/// The unit for [result], `22.2222222222 m/s`, of [source]. Null if the one it
/// has is right.
String? usualUnit(String source, String result) {
  final m = RegExp(r'^-?([\d.]+(?:e[+-]?\d+)?) (m/s|s|J)$').firstMatch(result);
  if (m == null || RegExp(r'\s(?:in|to|as)\s|->|→').hasMatch(source)) return null;
  final value = double.tryParse(m[1]!);
  if (value == null) return null;
  final hours = _has(source, 'h|min|hours?|hr|minutes?|kWh|mph');
  switch (m[2]) {
    case 'm/s' when hours && !_has(source, 'm|s'):
      if (_has(source, 'mi|miles?|mph')) return 'mph';
      return _has(source, 'km') ? 'km/h' : null;
    case 's' when hours && value >= 60:
      return value >= 3600 ? 'h + min' : 'min';
    case 'J' when hours && _has(source, '[kMG]?W'):
      return value >= 3.6e6 ? 'kWh' : value >= 3600 ? 'Wh' : null;
  }
  return null;
}

const _factors = {'km/h': 3.6, 'mph': 3600 / 1609.344, 'kWh': 1 / 3.6e6, 'Wh': 1 / 3600};

/// [result] of [source] in the unit that people use for it.
String inUsualUnit(String source, String result) {
  final unit = usualUnit(source, result);
  if (unit == null) return result;
  final factor = _factors[unit];
  if (factor == null) {
    final time = ExtendedCalculator.evaluate('$result to $unit');
    return time.isError ? result : time.text.replaceAll(' + ', ' ');
  }
  // From the source, since the digits of the result are cut off.
  final own = ExtendedCalculator.evaluate('($source) to $unit');
  double? number(String s) => double.tryParse(s.split(' ').first);
  final value = number(own.text), expected = number(result)! * factor;
  return own.isError ||
          value == null ||
          (value - expected).abs() > expected.abs() * 1e-9
      ? result
      : own.text;
}
