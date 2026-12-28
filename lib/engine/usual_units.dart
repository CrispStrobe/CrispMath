// lib/engine/usual_units.dart
//
// `60 km / 45 min` is 22.2 m/s in SI units, and 80 km/h to anyone who drives.
// Where the units that were typed show which one is meant, the result is given
// in that one.

import 'calc/calc_evaluator.dart';
import 'unit_expression.dart';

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

/// `100 g / 2 day` or `8 L / 100 km`, perhaps times a number
final _rate = RegExp(r'^\s*\(?\s*[\d.]+\s*([A-Za-z]+)\s*\)?\s*/\s*\(?\s*(?:[\d.]+\s*)?([A-Za-z]+(?:\^?[23²³])?)\s*\)?'
    r'(?:\s*[*/]\s*[\d.]+)?\s*$');

/// `50 g/day` for `0.0000005787 kg/s`
String? rateAsTyped(String source, String result) {
  final typed = source;
  source = source.replaceFirst(RegExp(r'\sper\s(?=(?:\d+\s?)?[A-Za-z]+\s*$)'), '/');
  // `6 L per 100 km`: how much a car takes
  if (typed != source && RegExp(r'^\s*[\d.]+\s*[lL]\s*/\s*100\s?km\s*$').hasMatch(source)) {
    final taken = ExtendedCalculator.evaluate('($source) to L/100km');
    if (!taken.isError) return taken.text;
  }
  final m = _rate.firstMatch(source);
  // `12 V / 3 A` has a unit of its own.
  if (m == null ||
      m[1] == m[2] ||
      !RegExp(r' \S*[/²³^]').hasMatch(result) &&
          // `0.1 L/m^2` of paint is no length.
          !(RegExp(r'^m?[lL]$').hasMatch(m[1]!) && RegExp('[2²]').hasMatch(m[2]!))) {
    return null;
  }
  final unit = '${m[1]}/${m[2]}';
  if (result.endsWith(' $unit')) return null;
  final own = UnitExpressionEvaluator.tryEvaluate('$source in $unit');
  if (own != null && !own.startsWith('Error')) return own;
  final other = ExtendedCalculator.evaluate('($source) to $unit');
  return other.isError ? null : other.text;
}

/// `48 cm²` for the `0.0048 m²` of `6 cm * 8 cm`: one unit of length was typed,
/// and no other. Null if there are more, or it is the result's.
String? _areaAsTyped(String source, String result) {
  final power = RegExp(r'^-?[\d.]+(?:e[+-]?\d+)? m(?:\^?([23])|([²³]))$').firstMatch(result);
  if (power == null || RegExp(r'\s(?:in|to|as)\s+[A-Za-z]|->|→|%').hasMatch(source)) return null;
  final words = {for (final w in RegExp(r'(?<=[\d\s)])[A-Za-zµ]+').allMatches(source)) w[0]!};
  if (words.length != 1 || !const {'mm', 'cm', 'dm', 'km', 'in', 'ft', 'yd', 'mi'}.contains(words.single)) return null;
  final n = power[1] ?? (power[2] == '²' ? '2' : '3');
  final own = ExtendedCalculator.evaluate('($source) to ${words.single}^$n');
  return own.isError ? null : own.text;
}

/// [result] of [source] in the unit that people use for it.
String inUsualUnit(String source, String result) {
  // `5 km / 25 min` is a speed in km/h.
  final slow = RegExp(r'^-?[\d.]+ (km|mi)/min$').firstMatch(result);
  if (slow != null && !RegExp(r'[A-Za-z]\s*/\s*min|\s(?:in|to|as|per)\s').hasMatch(source)) {
    final speed = ExtendedCalculator.evaluate('($source) to ${slow[1] == 'km' ? 'km/h' : 'mph'}');
    if (!speed.isError) return speed.text;
  }
  final unit = usualUnit(source, result);
  if (unit == null) {
    return _areaAsTyped(source, result) ?? rateAsTyped(source, result) ?? result;
  }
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
