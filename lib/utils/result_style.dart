// lib/utils/result_style.dart
//
// How results look. [ResultStyle.format] rounds and picks a notation; its text
// still reads back as a number and is what the history stores. [ResultStyle.show]
// adds what is only for the eye: digit groups, a decimal comma, `× 10⁶`.

import '../engine/currency_evaluator.dart';
import '../engine/calc/calc_evaluator.dart';
import 'exact_integer.dart';
import 'time_words.dart';

enum ResultNotation { automatic, scientific, engineering }

/// `1234567.5` as it is, as `1 234 567.5`, or as `1,234,567.5`
/// (`1.234.567,5` with a decimal comma).
enum DigitGrouping { none, space, separator }

/// Another form of each result, shown below it.
enum SecondResult {
  none(''),
  decimal('decimal'),
  fraction('fraction'),
  scientific('sci'),
  engineering('eng'),
  hexadecimal('hex'),
  binary('bin');

  const SecondResult(this.target);

  /// What follows `to`.
  final String target;
}

const String _plain = r'[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?';
final RegExp _number = RegExp('^$_plain\$');

/// `2.5i`, `3 - 1.5i`
final RegExp _complex = RegExp('^(?:($_plain) ([+-]) )?($_plain)i\$');

/// A number with a unit: `27.5 m/s`, `20 °C`. Not `5 ft + 3 in` or `1°30′`.
final RegExp _quantity = RegExp(
    '^($_plain)(°[CF]?|%| (?!.*(?: \\d|[+±]))[\\p{L}\\p{Sc}°%].*)\$',
    unicode: true);

final RegExp _counted = RegExp(r'^(-?\d+(?:\.\d+)?)\*([A-Za-z]{2,})$');
final RegExp _money = RegExp(r'^(-?\d+\.\d+) ([A-Z]{3})$');

class ResultStyle {
  const ResultStyle({
    this.notation = ResultNotation.automatic,
    this.decimalPlaces = -1,
    this.digits = defaultDigits,
    this.exactIntegers = true,
    this.grouping = DigitGrouping.none,
    this.decimalComma = false,
    this.language = 'en',
  });

  /// The engine carries about 15 digits. Hiding three absorbs its rounding
  /// noise: `8.00000000000001` is shown as `8`.
  static const int defaultDigits = 12;
  static const int minDigits = 2, maxDigits = 15;

  final ResultNotation notation;

  /// Digits after the point, or -1 for as many as needed. Only used by
  /// [ResultNotation.automatic].
  final int decimalPlaces;

  /// Significant digits wherever [decimalPlaces] does not decide.
  final int digits;

  /// Whether integers of more than 15 digits are shown in full.
  final bool exactIntegers;
  final DigitGrouping grouping;
  final bool decimalComma;

  /// Of the words for days, weeks, months and years.
  final String language;

  bool get _isDefault =>
      notation == ResultNotation.automatic &&
      decimalPlaces < 0 &&
      digits == defaultDigits;

  /// [text] rounded and in the chosen notation, if it is a number or a number
  /// with a unit. Anything else is returned unchanged.
  String format(String text) {
    final trimmed = text.trim();
    if (_number.hasMatch(trimmed)) return _formatNumber(trimmed);
    // Quantities arrive with the default precision.
    if (_isDefault) {
      return trimmed.endsWith('%') && _number.hasMatch(trimmed.substring(0, trimmed.length - 1))
          ? '${_formatNumber(trimmed.substring(0, trimmed.length - 1))}%'
          : text;
    }
    final m = _quantity.firstMatch(trimmed);
    return m == null ? text : '${_formatNumber(m[1]!)}${m[2]}';
  }

  String _formatNumber(String text) {
    final long = ExactInteger.digitCount(text) > 15;
    if (notation != ResultNotation.automatic) {
      return _withExponent(text, digits, notation == ResultNotation.engineering);
    }
    if (long) return exactIntegers ? text : _withExponent(text, 7, false);
    // More digits than a double has were asked for, `pi to 50 digits`.
    if (_digitsOf(text) > 17) return text;
    final value = double.parse(text);
    if (!value.isFinite) return text;
    if (value.abs() >= 1e15) {
      return _trimZeros(value.toStringAsPrecision(digits));
    }
    if (decimalPlaces == 0) return value.round().toString();
    if (decimalPlaces > 0) {
      final fixed = value.toStringAsFixed(decimalPlaces.clamp(0, 15));
      return RegExp(r'[1-9]').hasMatch(fixed)
          ? fixed
          : fixed.replaceFirst('-', '');
    }
    return value == value.roundToDouble()
        ? value.round().toString()
        : _trimZeros(value.toStringAsPrecision(digits));
  }

  static int _digitsOf(String text) => text
      .split(RegExp('[eE]'))
      .first
      .replaceAll(RegExp('[^0-9]'), '')
      .replaceFirst(RegExp('^0+'), '')
      .length;

  static String _withExponent(String text, int digits, bool engineering) {
    final negative = text.startsWith('-');
    final String mantissa;
    int exponent;
    if (ExactInteger.digitCount(text) > 15) {
      // Beyond 1e308 there is no double to ask.
      final all = BigInt.parse(text).abs().toString();
      final rest = all.length - digits;
      var kept = all;
      exponent = all.length - 1;
      if (rest > 0) {
        final unit = BigInt.from(10).pow(rest);
        kept = ((BigInt.parse(all) + (unit >> 1)) ~/ unit).toString();
        if (kept.length > digits) exponent++;
      }
      mantissa = kept;
    } else {
      final value = double.parse(text);
      if (!value.isFinite) return text;
      if (value == 0) return '0';
      final parts = value.abs().toStringAsExponential(digits - 1).split('e');
      mantissa = parts[0].replaceFirst('.', '');
      exponent = int.parse(parts[1]);
    }
    final whole = engineering ? exponent % 3 + 1 : 1;
    exponent -= whole - 1;
    final padded = mantissa.padRight(whole, '0');
    final number =
        _trimZeros('${padded.substring(0, whole)}.${padded.substring(whole)}');
    return '${negative ? '-' : ''}$number'
        '${exponent == 0 ? '' : exponent < 0 ? 'e$exponent' : 'e+$exponent'}';
  }

  /// `8.00` as `8`, `1.50e-10` as `1.5e-10`.
  static String _trimZeros(String text) {
    final e = text.indexOf('e');
    var number = e < 0 ? text : text.substring(0, e);
    if (number.contains('.')) {
      number =
          number.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return e < 0 ? number : '$number${text.substring(e)}';
  }

  static final RegExp _shownNumber = RegExp(
      r'(?<![\p{L}\d_.])(\d+)(?:\.(\d+))?(?:[eE]([+-]?\d+))?(?!\d)',
      unicode: true);
  static final RegExp _asWritten = RegExp(r'["…′″]|\d{4}-\d\d|\d:\d|\b0[xbo]');

  /// [text] for the eye. Dates, other number bases and quoted text stay.
  /// With [typed] a power of ten stays `1.5e+20`, which can be typed.
  String show(String text, {bool typed = false}) {
    if (_asWritten.hasMatch(text)) return text;
    // `{0 + 1i, 2 - 1i}`, eigenvalues
    if (text.startsWith('{') && text.contains('1i')) {
      text = text
          .replaceAll(RegExp(r'(?<![\d.])1i\b'), 'i')
          .replaceAll(RegExp(r'(?<![\d.])0 \+ (?=i\b)'), '')
          .replaceAll(RegExp(r'(?<![\d.])0 - (?=i\b)'), '-');
    }
    // Rounded here only: stored results are calculated with.
    final z = _complex.firstMatch(text.trim());
    if (z != null) {
      final im = '${_formatNumber(z[3]!)}i';
      text = z[1] == null ? im : '${_formatNumber(z[1]!)} ${z[2]} $im';
    }
    // `5*apples` is for the parser.
    final counted = _counted.firstMatch(text.trim());
    if (counted != null && !const {'pi', 'inf', 'oo'}.contains(counted[2])) {
      return '${show(counted[1]!)} ${counted[2]}';
    }
    // `5*apples/2`, a share of them
    final share = RegExp(r'^(-?\d+)\*([A-Za-z]{3,})/(\d+)$').firstMatch(text.trim());
    if (share != null && !typed && share[3] != '0' && !const {'inf'}.contains(share[2])) {
      final value = format('${int.parse(share[1]!) / int.parse(share[3]!)}');
      return CurrencyEvaluator.knownCodes.contains(share[2])
          ? show('$value ${share[2]}')
          : '${show(value)} ${share[2]}';
    }
    // `60 1/min` is 60 a minute.
    final rate = RegExp(r'^(-?[\d.]+(?:e[-+]?\d+)?) 1/([A-Za-z]+)$').firstMatch(text.trim());
    if (rate != null && !typed) return '${show(rate[1]!)}/${rate[2]}';
    // Money has cents.
    final money = _money.firstMatch(text.trim());
    if (money != null && CurrencyEvaluator.knownCodes.contains(money[2])) {
      final value = double.parse(money[1]!);
      final yen = const {'JPY', 'KRW', 'VND', 'CLP', 'ISK'}.contains(money[2]);
      if (value.abs() >= 0.01) {
        text = '${value.toStringAsFixed(yen ? 0 : 2)} ${money[2]}';
      }
    }
    if (!typed) {
      text = _withCurrencySigns(text);
      // `5 ft + 10.8661417323 in` as people say it: `5 ft 10.87 in`
      final parts = _severalUnits.hasMatch(text.trim()) ? text.trim().split(' + ') : null;
      if (parts != null) {
        text = [
          for (final part in parts)
            part.replaceFirstMapped(RegExp(r'^\d+\.\d{3,}'),
                (m) => _trimZeros(double.parse(m[0]!).toStringAsFixed(2)))
        ].join(' ');
      }
      text = timeInWords(_readable(text), language);
    }
    // `0.1 cm⁻¹`, `6.67e-11 m³/(kg·s²)`
    if (!typed && text.contains('^') && RegExp(r'^\S+ [A-Za-zµμΩ°/·()²³^\d-]+$').hasMatch(text)) {
      text = text.replaceAllMapped(
          RegExp(r'(?<=[A-Za-zµμΩ])\^(-?\d+)(?![\d.])'), (m) => _superscript(m[1]!));
    }
    final powers = !typed && RegExp(r'\d[eE][+-]?\d').hasMatch(text);
    if (!powers && !decimalComma && grouping == DigitGrouping.none) return text;
    // `x = 1.5, x = 2` would be unreadable with commas inside the numbers.
    final source = decimalComma ? text.replaceAll(',', ';') : text;
    return source.replaceAllMapped(_shownNumber, (m) {
      final exponent = m[3];
      final fraction = m[2] == null ? '' : '${decimalComma ? ',' : '.'}${m[2]}';
      return '${_group(m[1]!)}$fraction'
          '${exponent == null ? '' : powers ? ' × 10${_superscript(exponent)}' : 'e$exponent'}';
    });
  }

  static final RegExp _endless = RegExp(
      r'^-?(\d+\.\d{4,})(?:%|°| [\p{L}°Ω]\S*(?: per \p{L}+)?)$',
      unicode: true);

  /// `33.33%` for `33.3333333333%`, `5.9055 ft` for `5.90551181102 ft`: an
  /// amount that fills all the digits there are goes on without end. The
  /// digits that say something stay, and all of them if a setting asks for a
  /// number of them.
  String _readable(String text) {
    if (digits != defaultDigits || decimalPlaces >= 0) return text;
    if (notation != ResultNotation.automatic) return text;
    // `[23.5325 in, 13.2371 in]`
    if (text.startsWith('[') && !text.startsWith('[[') && text.endsWith(']')) {
      return '[${text.substring(1, text.length - 1).split(', ').map(_readable).join(', ')}]';
    }
    final m = _endless.firstMatch(text);
    if (m == null) return text;
    final number = m[1]!;
    final said = number.replaceFirst('.', '').replaceFirst(RegExp(r'^0+'), '');
    // `938.2720894 MeV` is all that is known, `0.66666667 m` was asked for.
    // Conversions stop after ten decimals.
    if (said.length < defaultDigits - 1 && number.split('.')[1].length < 9) {
      return text;
    }
    final value = double.parse(number);
    final short = value < 1
        ? value.toStringAsPrecision(5)
        : value.toStringAsFixed(text.endsWith('%') ? 2 : 4);
    return short.contains('e')
        ? text
        : text.replaceFirst(number, _trimZeros(short));
  }

  /// Whether [show] leaves out digits of [text].
  bool shortens(String text) => _readable(text) != text;

  /// `33.54 €`, `$33.54`, `4333.33 €/month`: money as it was typed. The code
  /// stays in what is stored, copied and calculated with.
  static String _withCurrencySigns(String text) => text.replaceAllMapped(_priced, (m) {
        var number = m[2]!;
        // `0.3245 €/kWh` is a price, `4333.33333333 €/month` a division.
        if (m[4] != null && number.contains(RegExp(r'\.\d{5}'))) {
          final value = double.parse(number);
          if (value >= 0.01) number = _trimZeros(value.toStringAsFixed(value < 1 ? 4 : 2));
          if (value >= 1 && number.contains('.')) number = value.toStringAsFixed(2);
        }
        final rest = switch (m[4]) {
          '/yr' => '/year',
          '/wk' => '/week',
          '/d' => '/day',
          final other => other ?? '',
        };
        return m[3] == 'EUR'
            ? '${m[1]}$number €$rest'
            : '${m[1]}${const {'USD': '\$', 'GBP': '£', 'JPY': '¥'}[m[3]]}$number$rest';
      });

  static final RegExp _priced = RegExp(
      r'(?<![\w.]|\d[eE][+-])(-?)(\d+(?:\.\d+)?) (EUR|USD|GBP|JPY)(?![\w²³^·*])(/[^\s,;]+)?');
  static final RegExp _severalUnits = RegExp(
      '^-?\\d+ (?:$_steps)(?: \\+ \\d+(?:\\.\\d+)? (?:$_steps))+\$');
  static const String _steps = 'yr|years?|months?|wk|weeks?|d|days?|h|hours?|min|minutes?|s|seconds?|'
      'mi|yd|ft|in|km|m|cm|mm|st|stone|lbs?|oz|t|kg|g|cups?|tbsp|tsp';

  /// What a copied result looks like: a comma if one is shown, but no digit
  /// groups, which other programs do not read.
  String copy(String text) => !decimalComma || text.contains(',')
      ? text
      : const ResultStyle(decimalComma: true).show(text, typed: true);

  String _group(String digits) {
    if (grouping == DigitGrouping.none || digits.length < 4) return digits;
    // Narrow and unbreakable, so that a number is never torn apart.
    final gap = grouping == DigitGrouping.space
        ? '\u202F'
        : decimalComma
            ? '.'
            : ',';
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) out.write(gap);
      out.write(digits[i]);
    }
    return out.toString();
  }

  static String _superscript(String exponent) => [
        for (final c in exponent.replaceFirst('+', '').split(''))
          c == '-' ? '⁻' : '⁰¹²³⁴⁵⁶⁷⁸⁹'[int.parse(c)]
      ].join();
}

/// [value] in the [form] of the second result line, with `=` or `≈` in front,
/// or null if that says nothing new. [shown] is the first line, unstyled.
String? secondResult(String value, SecondResult form,
    {ResultStyle style = const ResultStyle(), String shown = ''}) {
  value = value.trim();
  if (form == SecondResult.none ||
      value.length > 400 ||
      value == 'true' ||
      value == 'false') {
    return null;
  }

  // Everything but a plain number or quantity needs evaluating first.
  String? decimal = value;
  if (!_number.hasMatch(value) && !_quantity.hasMatch(value)) {
    final outcome = ExtendedCalculator.tryEvaluate('($value) to decimal');
    decimal = outcome == null || outcome.isError ? null : outcome.text;
  }
  if (decimal == null) return null;
  final isNumber = _number.hasMatch(decimal);

  switch (form) {
    case SecondResult.none:
      return null;
    case SecondResult.fraction:
      if (value.contains('/') || !isNumber) return null;
      return _asFraction(decimal);
    case SecondResult.hexadecimal || SecondResult.binary:
      if (!isNumber) return null;
      final outcome =
          ExtendedCalculator.tryEvaluate('$decimal to ${form.target}');
      // The digits of 0.1 in base 16 never end; the last ones are noise.
      return outcome == null ||
              outcome.isError ||
              outcome.text == shown ||
              outcome.text.split('.').skip(1).any((f) => f.length > 8)
          ? null
          : '= ${outcome.text}';
    case SecondResult.decimal ||
          SecondResult.scientific ||
          SecondResult.engineering:
      if (!isNumber && form != SecondResult.decimal &&
          !_quantity.hasMatch(decimal)) {
        return null;
      }
      final other = ResultStyle(
          notation: switch (form) {
            SecondResult.scientific => ResultNotation.scientific,
            SecondResult.engineering => ResultNotation.engineering,
            _ => ResultNotation.automatic,
          },
          digits: style.digits,
          exactIntegers: style.exactIntegers,
          grouping: style.grouping,
          decimalComma: style.decimalComma);
      final text = other.format(decimal);
      String bare(String s) => s.replaceAll(RegExp(r'[\s*]'), '');
      if (bare(text) == bare(shown) || bare(text) == bare(value)) return null;
      final rounded = _significant(decimal) > 12 ||
          isNumber && double.parse(text) != double.parse(decimal);
      return '${rounded ? '≈' : '='} ${other.show(text)}';
  }
}

/// Digits a rounded number shows; 0 for an integer, which is exact.
int _significant(String number) => !number.contains(RegExp(r'[.e]'))
    ? 0
    : (RegExp(r'\d+\.?\d*').firstMatch(number)?[0] ?? '')
        .replaceFirst('.', '')
        .replaceFirst(RegExp('^0+'), '')
        .length;

/// The fraction behind a decimal: `= 3/4` for 0.75, `≈ 8/3` for
/// 2.66666666666667. Null unless its denominator is small.
String? _asFraction(String decimal) {
  final x = double.parse(decimal).abs();
  if (x == x.roundToDouble() || x > 1e6 || x < 1e-4) return null;
  final close = _significant(decimal) >= 14;
  var a = x;
  var (h0, h1, k0, k1) = (0, 1, 1, 0);
  while (true) {
    final whole = a.floor();
    (h0, h1) = (h1, whole * h1 + h0);
    (k0, k1) = (k1, whole * k1 + k0);
    if (k1 > 9999) return null;
    final error = (h1 / k1 - x).abs();
    if (error == 0 && !close || close && error <= x * 4e-15) {
      return '${close ? '≈' : '='} ${decimal.startsWith('-') ? '-' : ''}$h1/$k1';
    }
    if (a == whole) return null;
    a = 1 / (a - whole);
  }
}
