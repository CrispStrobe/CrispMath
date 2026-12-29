// lib/utils/typed_units.dart
//
// `3 KM in M`, `120 mmhg`, `2 kw * 3 h`: units with capitals and small letters
// as they come from a phone, and the rate that was meant in `5 h * 12 €`.

import '../engine/calc/calc_units.dart';

/// Units that no other one is confused with when the size of the letters is
/// wrong.
const _usual = 'km cm mm dm dL cL kg mg lb lbs oz ft yd mi ha mph '
    'kW kWh Wh MWh GWh TWh GW kV mV mA Ah mAh VA kVA kJ kcal cal GJ kN Nm '
    'Hz kHz MHz GHz Pa kPa hPa MPa mmHg inHg bar mbar psi atm dB '
    'kbps Mbps Gbps min mol';
final _bySmall = {for (final u in _usual.split(' ')) u.toLowerCase(): u};

String? _known(String word) => switch (word) {
      'mw' => 'mW',
      'Mw' => 'MW',
      'NM' => 'nmi',
      'Ml' => 'mL',
      _ => _bySmall[word.toLowerCase()],
    };

/// The unit that [word] is with other capitals, null if it is one already or
/// is none.
String? unitWithCapitals(String word) {
  // Nobody means a megalitre or a nanometre by these.
  if (word != 'Ml' && word != 'NM' && CalcUnits.byName(word) != null) return null;
  final usual = _known(word);
  return usual != null && CalcUnits.byName(usual) != null ? usual : null;
}

final _conversion = RegExp(
    r'^(.*?\d\s*)([A-Za-z]{1,5})(\s+(?:to|in|as)\s+)([A-Za-z]{1,5})\s*$');
final _electric = RegExp(
    r'^\s*\d[\d.]*\s*(?:[vw]\s*[*/]\s*\d[\d.]*\s*[vwah]|a\s*\*\s*\d[\d.]*\s*v)(?![\w^(])',
    caseSensitive: false);

final _speed = RegExp(r'(?<=\d\s?|\b(?:to|in|as)\s)(?:km|m|mi)/[hs](?![\w^²³])',
    caseSensitive: false);

/// [source] with the capitals that make sense of its units.
String readUnitCapitals(String source) {
  // `230 v * 16 a`
  if (_electric.hasMatch(source)) {
    source = source.replaceAllMapped(
        RegExp(r'(?<=\d\s?)[vwa](?![\w^(])'), (m) => m[0]!.toUpperCase());
  }
  // `5 kw + 300 w`
  for (final unit in const ['v', 'w', 'a']) {
    if (RegExp('\\d\\s?[km]$unit(?![\\w^(])', caseSensitive: false).hasMatch(source)) {
      source = source.replaceAllMapped(RegExp('(?<=\\d\\s?)$unit(?![\\w^(])'),
          (m) => m[0]!.toUpperCase());
    }
  }
  // `100 KM/H`
  source = source.replaceAllMapped(_speed, (m) => m[0]!.toLowerCase());
  // `3 KM in M`, `3 T to kg`: the two have to be of one kind.
  final m = _conversion.firstMatch(source);
  if (m == null) return source;
  List<String> readings(String unit) => [
        for (final u in {
          if (unit == 'NM' || unit == 'Ml') _known(unit)!,
          unit,
          _known(unit) ?? unit,
          unit.toLowerCase(),
          if (unit.length < 3) unit.toUpperCase(),
        })
          if (CalcUnits.byName(u) != null) u
      ];
  for (final to in readings(m[4]!)) {
    for (final from in readings(m[2]!)) {
      if (CalcUnits.byName(from)!.dim == CalcUnits.byName(to)!.dim) {
        return '${m[1]}$from${m[3]}$to';
      }
    }
  }
  return source;
}

/// `5 GB in MB` for `5 Gb in MB`, which was calculated in bits.
String? bytesMeant(String source) {
  if (RegExp(r'/\s*s|bps|\bper\b').hasMatch(source)) return null;
  final meant = source.replaceAllMapped(
      RegExp(r'(?<=\d\s?)([KMGT])b(?!\w)'), (m) => '${m[1]}B');
  return meant == source ? null : meant;
}

/// `5 h * 12 €/h` for `5 h * 12 €`, `3 h * 60 km/h`, `3 days * 8 h/day`: what
/// one is by the other is missing where the [result] is in hours times euros.
String? rateMeant(String source, String result) {
  // Neither an error nor names that have a value
  if (!RegExp(r'\d [^\s\d]*·|\d (?:s|min|h|d|wk)(?:\^2|²)$').hasMatch(result)) return null;
  final m = RegExp(r'^\s*(\d[\d.,]*) ?([A-Za-z]+|[€$£]) ?[*×·] ?(\d[\d.,]*) ?([A-Za-z]+|[€$£])\s*$')
      .firstMatch(source);
  final a = CalcUnits.byName(m?[2] ?? ''), b = CalcUnits.byName(m?[4] ?? '');
  if (a == null || b == null) return null;
  Dim of(String unit) => CalcUnits.byName(unit)!.dim;
  final time = of('s'), money = of('USD');
  final bool secondIsRate;
  if (a.dim == time && b.dim == time) {
    if (a.scale.re == b.scale.re) return null;
    secondIsRate = a.scale.re > b.scale.re;
  } else if (a.dim == money && b.dim == money) {
    return null;
  } else if (a.dim == money || b.dim == money) {
    secondIsRate = b.dim == money;
  } else if (a.dim == time && (b.dim == of('m') || b.dim == of('L') || b.dim == of('bit'))) {
    secondIsRate = true;
  } else if (b.dim == time && (a.dim == of('m') || a.dim == of('L') || a.dim == of('bit'))) {
    secondIsRate = false;
  } else {
    return null;
  }
  String one(String unit) => unit.length > 3 && unit.endsWith('s')
      ? unit.substring(0, unit.length - 1)
      : unit;
  final first = '${m![1]} ${m[2]}', second = '${m[3]} ${m[4]}';
  return secondIsRate
      ? '$first * $second/${one(m[2]!)}'
      : '$first/${one(m[4]!)} * $second';
}
