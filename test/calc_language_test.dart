// Syntax, units, routing and errors of the extended calculator language.

import 'package:crisp_math/engine/calc/calc_constants.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/calc_units.dart';
import 'package:crisp_math/engine/date_time_evaluator.dart';
import 'package:crisp_math/engine/unit_expression.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime.utc(2026, 6, 1, 12);

String? run(String input,
        {Map<String, String> variables = const {},
        Map<String, CalcUserFunction> functions = const {},
        CalcAngleMode mode = CalcAngleMode.radians}) =>
    ExtendedCalculator.tryEvaluate(input,
            scope: CalcScope(
                variables: variables,
                functions: functions,
                angleMode: mode,
                now: _now))
        ?.text;

void cases(String name, Map<String, String> table) => test(name, () {
      expect({for (final k in table.keys) k: run(k)}, table);
    });

void main() {
  cases('number bases and bits', {
    '0xFF + 1': '256',
    '0b1010 + 0o17': '25',
    '-1 to bin 16': '0b1111111111111111',
    '623 to hex': '0x26F',
    '152 to duo': '108 (base 12)',
    '523 to base 20': '163 (base 20)',
    '52 to bases': '0b110100 = 0o64 = 52 = 0x34',
    '1024 >> 3': '128',
    '0xFF xor 0x0F to hex': '0xF0',
    '~5': '-6',
    '2^64 - 1 to hex': '0xFFFFFFFFFFFFFFFF',
    '1984 to roman': 'MCMLXXXIV',
    '731 to bijective': 'ABC',
    '0.1 to float': '0b00111101110011001100110011001101',
  });

  // The right-hand sides are printed in the Qalculate! manual.
  cases('manual examples', {
    '5 ft + 2 in to meter': '1.5748 m',
    '1 lux to base': '1 cd/m²',
    '(10 J)/(2 s) to optimal': '5 W',
    '3 weeks + 2 days': '23 d',
    '2 weeks - 14 days': '0 wk',
    '1 year + 2 months': '14 month',
    '1 week + 12 h': '1.07142857143 wk',
    '90 s to mixed': '1 min + 30 s',
    '7.33 to sexagesimal': '7°19′48″',
    '-7.33 to latitude': '7°19′48″S',
    '7.25 to time': '7:15',
    '0x178 to unicode': '"Ÿ"',
    '1.25 to fraction': '1 + 1/4',
    '123456 to sci': '1.23456 × 10⁵',
    '10^11 to eng': '100 × 10⁹',
    '5!!': '15',
    '18!!!!': '30240',
  });

  cases('units', {
    '5 ft 3 in to cm': '160.02 cm',
    '1/2 in to mm': '12.7 mm',
    '180 cm to mixed': '1 m + 80 cm',
    '3661 s to h + min + s': '1 h + 1 min + 1 s',
    '2 kW * 3 h to kWh': '6 kWh',
    '5 V / 10 Ω to mA': '500 mA',
    '10 Ω ∥ 15 Ω': '6 Ω',
    '1500 W to ?': '1.5 kW',
    'sqrt(16 m^2)': '4 m',
    '5 km > 3 mi': 'true',
    '10 L / (100 km) to mpg': '23.5214583333 mpg',
    '40 mpg to L/100km': '5.88036458333 L/100 km',
    '100 km * 6 L/(100 km) * 1.8 EUR/L': '10.8 EUR',
    '1 GiB to MB': '1073.741824 MB',
    '72 °F to °C': '22.2222222222 °C',
    r'$50 + 20%': '60 USD',
    '[3 km, 2 mi] to m': '[3000 m, 3218.688 m]',
  });

  cases('constants carry their units', {
    'speed_of_light': '299792458 m/s',
    'electron_mass * c^2 to MeV': '0.510998950692 MeV',
    'planck * speed_of_light / (500 nm) to eV': '2.47968396866 eV',
    'R_inf': '10973731.568157 m^-1',
  });

  cases('uncertainty is first order and correlated', {
    '5 ± 0.2': '5.00 ± 0.20',
    '(5 ± 0.2) * (3 ± 0.1)': '15.00 ± 0.78',
    'x - x where x = 5 ± 0.2': '0',
    'x * x where x = 5 ± 0.2': '25.0 ± 2.0',
    '(12 ± 0.3) m / (3 ± 0.1) s': '(4.00 ± 0.17) m/s',
  });

  cases('dates', {
    '2026-01-01 + 90 days': '2026-04-01',
    '2026-12-25 - 2026-01-01': '358 d',
    'today + 3 weeks': '2026-06-22',
    '2026-06-01 to unix': '1780272000',
    '10:31 + 8:30 to time': '19:01',
  });

  cases('grammar', {
    'x^2 + y where x = 3 and y = 4': '13',
    'sin^2(30°)': '0.25',
    'sin 30°': '0.5',
    '3²': '9',
    '√16': '4',
    '|[3 m, 4 m]|': '5 m',
    '|-5 km|': '5 km',
    '-7 mod 5': '3',
    '-7 rem 5': '-2',
    '7 // 2': '3',
    '[1...4]': '[1, 2, 3, 4]',
    '[5, 6, 7][2]': '6',
    '5 km # the way home': '5 km',
    'average(1;2;3;4)': '2.5',
    '0.5! * 2': '1.77245385090552',
    'nintegrate(1/sqrt(x), 0, 1)': '2',
    r'\frac{0xFF}{5}': '51',
  });

  cases('polynomials, systems and extrema', {
    'degree(x^3/2 - x)': '3',
    'degree((x - 1)^2 - x^2)': '1',
    'coeff(2x^2*y + 3x, 1, x) where y = 5': '3',
    'pcontent(3/4 * x^2 + 1/2 * x)': '0.25',
    'degree(sin(x))': 'Error: not a polynomial in x',
    'degree(x - x)': 'Error: the zero polynomial has no degree',
    'multisolve([2x + 3y = 1, x - y = 1/3], [x, y])': '[0.4, 0.0666666666666667]',
    'multisolve([x^2 + y^2 = 25, x - y = 1], [x, y], [5, 5])': '[4, 3]',
    'multisolve([x + y = 1, x + y = 2], [x, y])':
        'Error: no solution found; try another starting point',
    'multisolve([x^2 + y^2 = -1, x = y], [x, y])':
        'Error: no solution found; try another starting point',
    'multisolve([x + y = 5, x*y = 6], [x, y])': '[3, 2]',
    'extremum(sin(x), 0, 7)': '[1.57079633, 4.71238898]',
    'extremum(1/x, -1, 2)': 'Error: no extremum in that interval',
    'extremum(x^2, -5, 5)': '[0]',
    'eng(12341)': '12.341 × 10³',
    'eng(123456789, 1e6)': '123.456789 × 10⁶',
    'eng(1, 4)': 'Error: the exponent must be a multiple of 3',
    'sci(12341) + 1': '12342',
  });

  test('typed errors say what is wrong', () {
    for (final (input, part) in [
      ('5 km + 300 kg', 'cannot add km and kg'),
      ('5 km to s', 'cannot convert km to s'),
      ('5 km to blah', 'unknown unit or format "blah"'),
      ('5 km / 0', 'division by zero'),
      ('sin(5 km)', 'angle is required'),
      ('2026-13-01 + 1 day', 'not a valid date'),
      ('1,500 km to mi', 'ambiguous'),
      ('normdist(1, 2)', ''),
      ('chisqdist(1)', 'usage: chisqdist('),
      ('percentile([1, 2], 120)', 'quantile'),
      ('linearfit([1, 1], [1, 2])', 'different x'),
    ]) {
      final got = run(input);
      if (part.isEmpty) continue;
      expect(got, startsWith('Error: '), reason: input);
      expect(got, contains(part), reason: input);
    }
  });

  test('a comma that can only be decimal or thousands is accepted', () {
    expect(run('1,5 km to m'), '1500 m');
    expect(run('1,234,567 m to km'), '1234.567 km');
  });

  // The established routes must keep these; a claim here is a regression.
  test('symbolic and plain input is left to the CAS', () {
    for (final input in [
      '2 + 3', '1/3', 'x + 1', '2x', 'sin(x)', 'sin(pi/4)', 'erfc(x)', //
      'sqrt(2)', 'pi', 'e^2', 'm', 'c', 'h', '5m', 'a*b', 'km', 'n!', //
      'x mod 5', 'x = 5', '2x + 3 = 7', 'x > 3', 'x^2 - 1 to factors', //
      'solve(x^2 - 4, x)', 'diff(x^3, x)', 'integrate(x^2, x)', //
      'factor(x^2 - 1)', 'limit(sin(x)/x, x, 0)', 'taylor(exp(x), x, 0, 5)', //
      'gcd(12, 18)', 'det([1, 2; 3, 4])', //
      '[1, 2, 3] * 2', 'max(sqrt(2), 1)', '2026-06-01', 'x + 15%', '2i + x', //
      '10 cB', 'true and false', 'piecewise((1, x > 0))', 'dsolve(y\' = y)', //
      'x km', 'mean(x)', '', '   ', ')(', '5 +', '0xZZ', '"abc"', //
    ]) {
      expect(run(input), isNull, reason: input);
    }
  });

  test('percentages and complex numbers are read here', () {
    const cases = {
      '80 + 15%': '92', '50% * 3': '1.5', '10% of 45': '4.5', //
      '(3+4i)*(1-2i)': '11 - 2i', 'i^2': '-1', 'e^(i*pi)': '-1',
      '17:15 - 8:30': '8:45', '1 h 20 min + 50 min': '2 h 10 min',
      '5 min + 30 s': '5 min 30 s', '30 min - 1 h 10 min': '-(40 min)',
      '90 min + 15 min': '105 min', '1 h 20 min to min': '80 min',
    };
    cases.forEach((input, text) => expect(run(input), text, reason: input));
  });

  test('host variables and functions come first', () {
    expect(run('d / (2 h)', variables: {'d': '150 km'}), '75 km/h');
    expect(run('-d', variables: {'d': '-5 km'}), '5 km');
    expect(run('c + 0x1', variables: {'c': '4'}), '5');
    // `km` is a variable here, not a unit.
    expect(run('0x2 * km', variables: {'km': '7'}), '14');
    const hides = CalcUserFunction(['x'], 'x + 1');
    expect(run('0x1 + rms(3)', functions: {'rms': hides}), '5');
    const speed = CalcUserFunction(['t'], '(100 km) / t');
    expect(run('v(2 h)', functions: {'v': speed}), '50 km/h');
    const loop = CalcUserFunction(['x'], 'f(x) + 0x1');
    expect(run('f(1)', functions: {'f': loop}), startsWith('Error'));
    expect(run('0x1 + a', variables: {'a': 'b', 'b': 'a'}),
        startsWith('Error'));
  });

  test('angle modes', () {
    const degrees = CalcAngleMode.degrees, grads = CalcAngleMode.gradians;
    expect(run('sin(30)', mode: degrees), '0.5');
    expect(run('atan(1)', mode: degrees), '45°');
    expect(run('atan(1)', mode: grads), '50 grad');
    expect(run('cos(200)', mode: grads), '-1');
    expect(run('sin(pi/2 rad)', mode: degrees), '1');
    expect(run('sin(x)', mode: degrees), isNull);
    // Hyperbolic functions take no angle.
    expect(run('0x0 + cosh(0)', mode: degrees), '1');
  });

  test('runaway input stops', () {
    for (final input in [
      'while(1 > 0, 1, x + 1)',
      'sum(1/k, 1, 10^9)',
      '0x1 + 9^9^9^9',
      '10^10^10 to hex',
      'factorial(10^9)',
      '${'(' * 500}0x1${')' * 500}',
      'nintegrate(1/x, 0, 1)',
      'nintegrate(1/(x - 0.3)^2, 0, 1)',
      'identity(10^6)',
    ]) {
      final clock = Stopwatch()..start();
      final got = run(input);
      expect(got == null || got.startsWith('Error') || got.contains('∞'),
          isTrue, reason: '$input = $got');
      expect(clock.elapsedMilliseconds, lessThan(5000), reason: input);
    }
  });

  test('agrees with the established evaluators', () {
    for (final input in [
      '5 km + 3 m', '100 km/h in mph', '3 kg * 9.81 m/s^2', //
      '72 °F in °C', '1 atm in Pa', '2 h + 30 min', '10 N * 2 m in J', //
    ]) {
      final old = UnitExpressionEvaluator.tryEvaluate(input);
      expect(old, isNotNull, reason: input);
      // `2 h 30 min` is `2.5 h` to calculate with.
      final outcome = ExtendedCalculator.evaluate(input);
      final own = outcome.raw ?? outcome.text;
      double number(String s) =>
          double.parse(RegExp(r'-?[\d.]+(?:e[+-]?\d+)?').firstMatch(s)![0]!);
      expect(number(own), closeTo(number(old!), number(old).abs() * 1e-5),
          reason: '$input: $old / $own');
    }
    for (final input in [
      '2026-01-15 + 3 months', '2026-01-31 + 1 month', //
      '2024-02-29 + 1 year', '2026-03-31 - 1 month', '2026-06-01 + 10 days',
    ]) {
      expect(ExtendedCalculator.evaluate(input).text,
          DateTimeEvaluator.tryEvaluate(input), reason: input);
    }
  });

  test('every constant and unit resolves', () {
    for (final (spellings, _, value, _, unit, _) in physicalConstants) {
      for (final s in spellings.split('|')) {
        final got = ExtendedCalculator.evaluate('0x1 * $s').text;
        expect(got, isNot(startsWith('Error')), reason: '$s $value $unit');
      }
    }
    for (final (u, _) in CalcUnits.all) {
      expect(u.scale.re, isNot(0), reason: u.symbol);
      expect(u.scale.re.isFinite, isTrue, reason: u.symbol);
    }
  });
}
