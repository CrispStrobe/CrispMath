// Units, currencies, functions and tasks in German, French and Spanish, and
// what must stay as it was typed.

import 'package:crisp_math/engine/usual_units.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/local_words.dart';
import 'package:crisp_math/utils/number_separators.dart' show gradIsDegree;
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void reads(Map<String, String> cases) =>
      cases.forEach((typed, read) => expect(readNotation(typed), read, reason: typed));

  test('units and money', () {
    reads({
      '100 € in Dollar': '100 € to USD',
      '1000 Franken in Euro': '1000 CHF to EUR',
      '100 euros en dollars': '100 euros to dollars',
      '50 km in Meilen': '50 km to mi',
      '180 cm in Fuß': '180 cm to ft',
      '5 Liter in Gallonen': '5 liter to gal',
      '10 pieds en mètres': '10 ft to m',
      '3 libras a kilos': '3 lb to kg',
      '5 Miles to Km': '5 miles to km',
      '20 Grad Celsius in Fahrenheit': '20 °C to °F',
    });
  });

  test('functions and tasks', () {
    reads({
      'Sinus von 30 Grad': 'sin(30°)',
      'sine of 30 degrees': 'sin(30°)',
      '10 Fakultät': '10!',
      'löse x^2 = 4': 'solve(x^2 = 4)',
      'Ableitung von x^3': 'diff(x^3, x)',
      'dérivée de x^3': 'diff(x^3, x)',
      'Integral von x^2': 'integrate(x^2, x)',
      'Integral x^2 von 0 bis 3': 'integrate(x^2, x, 0, 3)',
      'integral de x^2 de 0 a 3': 'integrate(x^2, x, 0, 3)',
      'Grenzwert von 1/x für x gegen unendlich': 'limit(1/x, x, oo)',
      'vereinfache 2x + 3x': 'simplify(2x + 3x)',
      '3:4 = x:12': '3/4 = x/12',
      '[1 2; 3 4]': '[1, 2; 3, 4]',
      'det [1 2; 3 4]': 'det([1, 2; 3, 4])',
      '5 + 3 =': '5 + 3',
      '=5+3': '5+3',
      'y =': 'y =',
      'f(x) = ': 'f(x) = ',
    });
  });

  test('names, units and capitals of the app stay', () {
    for (final typed in const [
      '5 km to mi', '3 MB in kB', '5 Mm in m', 'x = 3', 'f(x) = x^2', //
      'pies + 1', '3 a + 2 b', '12 in in cm', '100 USD in EUR', '2 pi',
      '30 grad in deg',
    ]) {
      expect(readLocalWords(typed), typed, reason: typed);
    }
    expect(readLocalWords('3 pies', known: {'pies'}), '3 pies');
    expect(readLocalWords('2027-12-24 to jour'), '2027-12-24 to jour');
  });

  test('signs without a number between or behind them', () {
    const problems = {
      '5 +* 3': 'nothing between + and *',
      '2 * * 3': 'nothing between * and *',
      '2 +': 'nothing after +',
      '1..2': '1..2 is not a number: check its separators',
    };
    problems.forEach((typed, problem) =>
        expect(operatorProblem(typed), problem, reason: typed));
    for (final typed in const [
      '2 ++ 3', '2 - -3', '2*-3', '2^-1', '2**3', '7//2', '5!', '50%', '3-2',
      '"a * / b"', '1.5', '2 / -4',
    ]) {
      expect(operatorProblem(typed), isNull, reason: typed);
    }
  });

  test('the unit that the typed ones suggest', () {
    const cases = {
      ('60 km / 45 min', '22.2222222222 m/s'): '80 km/h',
      ('100 km / 80 km/h', '4500 s'): '1 h 15 min',
      ('70 W * 8 h', '2016000 J'): '560 Wh',
      ('2 kW * 3 h', '21600000 J'): '6 kWh',
      // Asked for, or typed in SI units
      ('60 km / 45 min in m/s', '22.2222222222 m/s'): '22.2222222222 m/s',
      ('100 m / 9.58 s', '10.4384133612 m/s'): '10.4384133612 m/s',
      ('5 N * 3 m', '15 J'): '15 J',
    };
    cases.forEach((c, shown) =>
        expect(inUsualUnit(c.$1, c.$2), shown, reason: c.$1));
  });

  test('Grad is a degree in German, however it is written', () {
    expect(readLocalWords('sin(30 grad)'), 'sin(30 grad)');
    gradIsDegree = true;
    addTearDown(() => gradIsDegree = false);
    for (final typed in ['30 grad', '30 Grad', '30 GRAD']) {
      expect(readLocalWords('sin($typed)'), contains('30°'), reason: typed);
    }
    expect(readLocalWords('100 gon to Grad'), '100 gon to °');
    expect(readLocalWords('50 gon'), '50 gon');
  });
}
