import 'package:crisp_math/utils/number_separators.dart';
import 'package:crisp_math/utils/spelling.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a name of your own with a slip', () {
    const own = ['rent', 'x11', 'ab', 'price'];
    expect(ownNameMeant('rnet * 12', ['rnet'], own), 'rent * 12');
    expect(ownNameMeant('rnet + prcie', ['rnet', 'prcie'], own), 'rent + price');
    for (final (text, word) in [
      ('x12 + 1', 'x12'), ('ac * 2', 'ac'), ('tax * 2', 'tax'), ('rent * 2', 'rent'),
    ]) {
      expect(ownNameMeant(text, [word], own), isNull, reason: text);
    }
  });

  test('what was probably meant', () {
    const functions = {
      'sqt(9)': 'sqrt(9)', 'sqrtt(9)': 'sqrt(9)', 'sine(30)': 'sin(30)', //
      'cosinus(0)': 'cos(0)', 'facotrial(5)': 'factorial(5)',
      'integrat(x^2, x)': 'integrate(x^2, x)', 'medain(3,5,8)': 'median(3,5,8)',
      'solv(x^2=4, x)': 'solve(x^2=4, x)', 'aks(-3)': 'abs(-3)', 'foo(3)': null,
      'zz(1)': null, 'population(3)': null, 'halfe(2)': 'half(2)',
    };
    functions.forEach((typed, meant) {
      final name = typed.split('(').first;
      expect(correctedInput(typed, 'Error: unknown function $name', own: ['half']),
          meant,
          reason: typed);
    });
    const words = {
      ('5 kilomters to miles', 'kilomters'): '5 kilometers to miles',
      ('10 dolars in euro', 'dolars'): '10 dollars in euro',
      ('averge of 3 and 5', 'averge'): 'average of 3 and 5',
      ('3 inchs in cm', 'inchs'): '3 inch in cm',
      ('hello wrld', 'hello, wrld'): null,
      ('population of france', 'population, france'): null,
    };
    words.forEach((typed, meant) => expect(
        correctedInput(typed.$1, 'Error: unknown words: ${typed.$2}'), meant,
        reason: typed.$1));
    expect(correctedInput('1/0', 'Error: division by zero'), isNull);
  });

  test('a number with an unclear comma', () {
    const error = 'Error: 1,000 is ambiguous: write 1000 or 1.000';
    expect(correctedInput('1,000 + 2,500*3', error), '1000 + 2500*3');
    expect(correctedInput('1,000 + 2,500*3', error, decimalComma: true),
        '1.000 + 2.500*3');
  });

  test('thousands that were read as unknowns', () {
    const inputs = {
      ('10k * 3', '30k'): '10000 * 3',
      ('2.5M / 4', '5M/8'): '2500000 / 4',
      ('0.05k + 12.25K', '49*K/4 + k/20'): '50 + 12250',
      ('2k + 1', '2k + 1'): null,
      ('10k = 20', 'k = 2'): null,
      ('10k + x', '10k + x'): null,
      ('10k^2', '10k²'): null,
      ('10 km', '10 km'): null,
      // k has a value.
      ('10k * 3', '60'): null,
    };
    inputs.forEach((typed, meant) => expect(
        thousandsMeant(typed.$1, typed.$2), meant, reason: typed.$1));
  });

  test('thousands with a point, where the comma is decimal', () {
    addTearDown(() => commaIsDecimal = false);
    const inputs = {
      '1.000 + 2.500': '1000 + 2500',
      'Miete: 1.250 * 12': 'Miete: 1250 * 12',
      '3 * 1.234 + 2.000': '3 * 1234 + 2000',
      // A decimal number, a result put in, a day
      '3.142 * 2': null, '1.125 + 1': null, '0.500 * 2': null,
      '24.12.2027 - 10': null, '1000 + 2500': null,
    };
    expect(pointedThousandsMeant('1.000 + 2.500'), isNull);
    commaIsDecimal = true;
    inputs.forEach((typed, meant) =>
        expect(pointedThousandsMeant(typed), meant, reason: typed));
  });

  test('degrees that were calculated as radians', () {
    const inputs = {
      'sin(30)': 'sin(30°)', '2*cos(60) + tan( 45 )': '2*cos(60°) + tan(45°)', //
      'sin 30': 'sin(30°)', 'cos 60 + 1': 'cos(60°) + 1', 'a = sin -45': 'a = sin(-45°)',
      'sin 30°': null, 'sin 30 deg': null, 'sin 30 x': null, 'sin 1': null,
      'sin(-90)': 'sin(-90°)', 'sin(1)': null, 'sin(10)': null,
      'sin(30°)': null, 'sin(33)': null, 'sin(pi/6)': null, 'asin(45)': null,
      'sinh(30)': null, 'sin(30)+cos(1)': null, 'sin(2.5)': null, '30': null,
    };
    inputs.forEach((typed, meant) =>
        expect(degreesMeant(typed), meant, reason: typed));
  });
}
