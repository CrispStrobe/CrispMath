// Names that are units as well: `m = 5 kg` beside `h = 3 m` and `9.81 m/s^2`.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'stored_names_test.dart' show page;

void main() {
  test('a page of mechanics', () async {
    expect(
        await page([
          'h = 3 m', 'g = 9.81 m/s^2', 'm = 5 kg', 'E = m g h', 'v = 12 m/s', //
          'E = 1/2 m v^2', 'E', 'm g', '2m', '3 m', '50 km/h * 2 h',
          '50 km/h * 90 min', '2 m * 3 m',
        ]),
        [
          '3 m', '9.81 m/s^2', '5 kg', '147.15 J', '12 m/s', //
          '360 J', '360 J', '49.05 N', '10 kg', '3 m', '100 km',
          '75 km', '6 m²',
        ]);
  });
  test('a page of electricity', () async {
    expect(
        await page(['R = 4 Ω', 'I = 3 A', 'U = R I', 'P = U I', 't = 2 h', 'P t in kWh']),
        ['4 Ω', '3 A', '12 V', '36 W', '2 h', '0.072 kWh']);
  });
  test('a distance s does not take the seconds away', () async {
    expect(await page(['s = 100 m', 't = 10 s', 's/t', 's / t^2', '5 m/s * 3 s']),
        ['100 m', '10 s', '10 m/s', '1 m/s²', '15 m']);
  });
  test('a plain number stays a factor', () async {
    expect(await page(['m = 4', '2 m', 'k = 4', '3 k', '100 km / k']),
        ['4', '8', '4', '12', '25 km']);
  });
  test('the calculator language', () {
    const scope = CalcScope(variables: {
      'm': '5 kg', 'h': '3 m', 's': '100 m', 'v': '12 m/s', 'k': '4', //
    });
    String ask(String s) => ExtendedCalculator.evaluate(s, scope: scope).text;
    expect(ask('3 m/s^2'), '3 m/s²');
    expect(ask('50 km/h * 2 h'), '100 km');
    expect(ask('1/2 m v^2'), '360 J');
    expect(ask('m * 9.81 m/s^2 * h'), '147.15 J');
    // With room around the sign it is the name.
    expect(ask('100 km / s'), '1000');
    expect(ask('100 km / k'), '25 km');
  });
}
