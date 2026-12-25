// Questions as people ask them, and what the calculator language makes of
// them on a fixed day.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/high_precision.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/utils/everyday_questions.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:flutter_test/flutter_test.dart';

final day = DateTime(2026, 3, 10, 14, 30);

String answer(String question) {
  final read = readQuestion(question, today: day);
  return ExtendedCalculator.evaluate(readNotation(read ?? question),
          scope: CalcScope(now: day))
      .text;
}

void main() {
  void answers(Map<String, String> cases) =>
      cases.forEach((q, a) => expect(answer(q), a, reason: q));

  test('dates', () {
    answers({
      'days until 24 december 2027': '654 days',
      'days until 24 december': '289 days',
      // This year's has passed.
      'days until 1 march': '356 days',
      'days until tomorrow': '1 day',
      'how many weeks until 24 march?': '2 weeks',
      'days since 1 jan 2026': '68 days',
      'days until christmas': '290 days',
      'Tage bis Weihnachten': '290 days',
      'wie viele Tage bis zum 24.12.2026': '289 days',
      "jours jusqu'à Noël": '290 days',
      'días hasta navidad': '290 days',
      'days between 1 march 2026 and 5 may 2026': '65 days',
      'Tage zwischen 1. März 2026 und 5. Mai 2026': '65 days',
      '2 weeks ago': '2026-02-24',
      'vor 3 Wochen': '2026-02-17',
      'il y a 2 mois': '2026-01-10',
      'hace 10 días': '2026-02-28',
      'in 3 weeks': '2026-03-31',
      'a year from now': '2027-03-10',
      '90 days from today': '2026-06-08',
      '2 weeks after 2026-01-05': '2026-01-19',
      '3 days before Jan 2, 2026': '2025-12-30',
      'what day is 24 december 2027?': 'Friday',
      'Wochentag 24.12.2027': 'Freitag',
      'quel jour est 24 décembre 2027': 'vendredi',
      'qué día es 24 de diciembre de 2027': 'viernes',
      '24.12.2026 - today': '289 days',
      // No such day
      'days until 31 february': 'Error: the expression has names without a value',
    });
  });

  test('times of day', () {
    answers({
      '3 pm + 5 hours': '8:00 pm',
      '11:30 pm + 45 min': '12:15 am',
      '9 am - 2 h 30 min': '6:30 am',
      '15 Uhr + 3 Stunden': '18:00',
      '2 hours before noon': '10:00',
      '9 am to 5:30 pm': '8:30',
      '10 pm to 6 am': '8:00',
      '5 pm - 9 am': '8:00',
      '9 am - 5 pm': '8:00',
      'hours between 9:00 and 17:30': '8:30',
      // A sum as it stands
      '17:00 - 9:00': '8:00',
    });
  });

  test('percentages', () {
    answers({
      '80 is what percent of 200': '40%',
      'what percent of 200 is 80': '40%',
      'what percent is 80 of 200': '40%',
      '80 as a % of 200': '40%',
      '80 sind wie viel Prozent von 200': '40%',
      'percent change from 80 to 100': '25%',
      '100 to 80 in percent': '-20%',
      '50 is 20% of what': '250',
      '20% of what is 50': '250',
      'increase 80 by 10%': '88',
      'decrease 80 by 10%': '72',
      '15% tip on 80': '12',
    });
  });

  test('loans and savings', () {
    answers({
      'mortgage 200000 at 4% for 30 years': '954.83 per month',
      r'monthly payment on a loan of $200000 at 4% over 360 months':
          '954.83 USD per month',
      'Kredit 200000 zu 4% über 30 Jahre': '954.83 per month',
      'loan of 1200 at 0% for 1 year': '100.00 per month',
      '1000 at 5% for 10 years': '1628.89',
    });
  });

  test('numbers', () {
    answers({
      'prime factors of 360': '2^3 × 3^2 × 5',
      'Primfaktoren von 360': '2^3 × 3^2 × 5',
      'divisors of 12': '[1, 2, 3, 4, 6, 12]',
      'factorial of 5': '120',
      'sum of 1 to 100': '5050',
      '1010 binary to decimal': '10',
      '1010b to decimal': '10',
      'ff1 hex to decimal': '4081',
      'greatest common divisor of 12 and 18': '6',
      'kgV von 4 und 6': '12',
      '180/7 to 3 decimals': '25.714',
      '2.5 to 3 decimals': '2.500',
      '-2.5 to 0 decimals': '-3',
      '12345 to 3 significant figures': '12300',
      'round 0.0012345 to 2 significant digits': '0.0012',
      'pi to 30 digits': '3.14159265358979323846264338328',
      'sqrt(2) auf 20 Stellen': '1.41421356237309504880',
    });
    for (var i = 0; i < 30; i++) {
      expect(int.parse(answer('random number between 1 and 6')),
          inInclusiveRange(1, 6));
      expect(int.parse(answer('roll a dice')), inInclusiveRange(1, 6));
    }
  });

  test('units and the world', () {
    answers({
      '''5'11" to cm''': '180.34 cm',
      'how many cm in 5 inches': '12.7 cm',
      'wie viele cm sind 5 inches': '12.7 cm',
      'how many feet are in a mile': '5280 ft',
      'convert 255 to hex': '0xFF',
      '20 kg to lbs and oz': '44 lb + 1.47923899161 oz',
      'speed of light': '299792458 m/s',
      'speed of light in km/h': '1079252848.8 km/h',
      'Lichtgeschwindigkeit': '299792458 m/s',
      'mass of earth': '5.9722e+24 kg',
      'radius of the earth in miles': '3963.19059194 mi',
      'gravity on mars': '3.73 m/s²',
      'density of gold': '19.3 g/cm³',
      '60 mph * 2.5 h': '150 mi',
      '50 km/h * 90 min': '75 km',
    });
  });

  test('ordinary input is not taken for a question', () {
    for (final s in [
      '2 + 3', 'x^2 - 5x + 6 = 0', '5 km to mi', 'today + 3 days', //
      '2026-12-24 - today', 'max(3, 4)', 'solve x^2 = 4', 'a - 5', '5 am',
      '10 min to s', 'mass', 'speed', 'planck', 'x in 3', '20% of 50',
      '1 cup to ml', '0xff to decimal', 'f(x) = x^2', 'days(2026-01-01, now)',
      '12:30 + 1:45', 'dec', 'may + 5', 'dice + 1', '3/4 to fraction',
    ]) {
      expect(readQuestion(s, today: day), isNull, reason: s);
    }
    // A name with a value is no word.
    expect(readQuestion('days until 24 december', known: {'days'}), isNull);
  });

  test('mixed numbers and number words', () {
    const cases = {
      '3 1/2 + 1 1/4': '(3 + 1/2) + (1 + 1/4)',
      '2 1/2 cups': '(2 + 1/2) cups',
      '2 * 3 1/2': '2 * (3 + 1/2)',
      'two plus two': '2 + 2',
      'twenty five times four': '25 * 4',
      'fünf plus drei': '5 + 3',
      'dix fois deux': '10 * 2',
      'one third of 90': '1/3 * 90',
      // Not mixed numbers
      '3 7/2': '3 7/2', 'x^2 1/2': 'x^2 1/2', '1/2 1/2': '1/2 1/2', //
      '3 1/2/5': '3 1/2/5', 'null': 'null',
    };
    cases.forEach((typed, read) => expect(readPhrases(typed), read));
  });

  test('powers of functions as in books', () {
    const cases = {
      'sin^2(x) + cos^2(x)': 'sin(x)^2 + cos(x)^2',
      'sin²(x)': 'sin(x)^2',
      'sin^2 x': 'sin(x)^2',
      'sin^2 2x + 1': 'sin(2x)^2 + 1',
      'sin^-1(0.5)': 'asin(0.5)',
      'tan⁻¹(1)': 'atan(1)',
      'sin^{2}(sin^2(x))': 'sin(sin(x)^2)^2',
      'ln^2(x)': 'ln(x)^2',
      'x^2(3)': 'x^2(3)', 'sin(x)^2': 'sin(x)^2', 'asin(1)': 'asin(1)',
    };
    cases.forEach(
        (typed, read) => expect(readNotation(typed), read, reason: typed));
    expect(readNotation('sin^2(x)', functions: {'sin'}), 'sin^2(x)');
  });

  test('words without a meaning are named, not multiplied', () {
    bool known(String w) => const {'of', 'to', 'in', 'cm', 'g'}.contains(w);
    expect(unknownWords('population of france', known), ['population', 'france']);
    expect(unknownWords('200 g flour in cups', known), ['flour', 'cups']);
    expect(unknownWords('bmi 70', known), ['bmi']);
    expect(unknownWords('rate * 5 + foo', known), isEmpty);
    expect(numbersSideBySide('3 4'), ('3', '4'));
    for (final s in ['3 + 4', '3 x', '[1 2; 3 4]', 'x1 2', '3.5']) {
      expect(numbersSideBySide(s), isNull, reason: s);
    }
  });

  test('a tangent has no value at its poles', () {
    final engine = CalculatorEngine();
    for (final s in ['tan(pi/2)', '1 + tan(3*pi/2)', 'cot(0)', 'sec(-pi/2)', 'csc(pi)']) {
      expect(engine.evaluate(s), startsWith('Error'), reason: s);
    }
    for (final s in ['tan(pi/4)', 'tan(1.5707)', 'cot(1)', 'csc(1)']) {
      expect(engine.evaluate(s), isNot(startsWith('Error')), reason: s);
    }
  });

  test('digits beyond a double', () {
    // Digits from mpmath
    const cases = {
      'pi': '3.1415926535897932384626433832795028841971693993751',
      'e': '2.7182818284590452353602874713526624977572470937',
      'sin(1)': '0.84147098480789650665250232163029899962256306079837',
      'ln(0.5)': '-0.69314718055994530941723212145817656807550013436026',
      'exp(-100)': '3.7200759760208359629596958038631183373588922923768e-44',
      '1/7': '0.14285714285714285714285714285714285714285714285714',
      'sin(pi)': '0',
    };
    cases.forEach((source, digits) =>
        expect(HighPrecision.evaluateText(source, 50), digits, reason: source));
    for (final s in ['x + 1', 'sqrt(-1)', 'ln(0)', '1/0', 'erf(1)', 'asin(2)']) {
      expect(HighPrecision.evaluateText(s, 30), isNull, reason: s);
    }
  });

  test('a function and its values without brackets', () {
    const cases = {
      'bmi 70 kg 1.75 m': 'bmi(70 kg, 1.75 m)',
      'bmi 127 lb 5 ft 4 in': 'bmi(127 lb, 5 ft 4 in)',
      'gcd 12 and 18': 'gcd(12, 18)',
      'mean 1 2 3': 'mean(1, 2, 3)',
      'round 3.14159, 2': 'round(3.14159, 2)',
    };
    cases.forEach((typed, formula) =>
        expect(readQuestion(typed), formula, reason: typed));
    for (final typed in ['sum of 3 and 4', 'foo 1 2', 'mean 3', 'max 3 foo', 'min 3 5', 'sqrt 16']) {
      expect(readQuestion(typed), isNull, reason: typed);
    }
  });
}
