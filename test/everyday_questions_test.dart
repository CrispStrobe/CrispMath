// Questions as people ask them, and what the calculator language makes of
// them on a fixed day.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/high_precision.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/unit_expression.dart';
import 'package:crisp_math/utils/everyday_questions.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:crisp_math/utils/written_names.dart';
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

  test('probabilities', () {
    String formula(String question) => readQuestion(question, today: day) ?? '';
    // As in the tables of the normal distribution.
    expect(answer('P(Z < 1.96)'), startsWith('0.9750021'));
    expect(answer('P(X > 1.96)'), startsWith('0.0249978'));
    expect(answer('P(-1.96 < Z < 1.96)'), startsWith('0.9500042'));
    expect(answer('P(85 < X < 115), mean 100, sd 15'), startsWith('0.6826894'));
    expect(formula('P(X ≥ 1,5) mit Mittelwert 1 und Standardabweichung 0,5'),
        'normalcdf(1.5, infinity, 1, 0.5)');
    // The probability far out is not rounded away.
    expect(answer('P(Z > 10)'), startsWith('7.61985302416'));
    // Ways among 1024: 120, 968, 176, 627, 330, 176.
    answers({
      'P(X = 3), n = 10, p = 0.5': '0.1171875',
      'P(X >= 3) with n = 10 and p = 0.5': '0.9453125',
      'P(X < 4), n=10, p=50%': '0.171875',
      'P(2 <= X <= 5), n=10, p=0.5': '0.6123046875',
      'P(2 < X < 5) für n=10 und p=0,5': '0.322265625',
      'P(7 <= X), n=10, p=0.5': '0.171875',
    });
    for (final s in [
      'P(X)',
      'P(3)',
      'P*(X-1)',
      'P(1 < X > 3)',
      'P(5 < X < 3), n=10, p=0.5',
      // Whether 15 is the deviation or its square is not said.
      'P(X > 120) for X ~ N(100, 15)',
    ]) {
      expect(formula(s), isEmpty, reason: s);
    }
  });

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

  test('parts, taxes and digits in short', () {
    answers({
      '1/3 of 90': '30',
      '2/3 of 90 + 5': '65',
      '45 of 60 in %': '75%',
      '45 out of 60': '75%',
      '80 + 19% VAT': '95.2',
      '80 - 10% discount': '72',
      '60 + 20% tip': '72',
      '3 pizzas à 9 €': '27 EUR',
      '2 large coffees at 3.50 each': '7',
      '4 tickets 12.50 € each': '50 EUR',
      '9:00-17:30': '8:30',
      '9:00–17:30': '8:30',
      '17:30-9:00': '8:30',
      // A difference of two lengths of time can be negative.
      '0:45 - 1:30': '-0:45',
      'FF hex to dec': '255',
      '1010 bin to dec': '10',
      'round 3.14159 to 2': '3.14',
      'circle area 3': '28.2743338823081',
      'sphere volume 2 cm': '33.5103216383 cm³',
    });
    expect(readQuestion('0.333...'), '3/9');
    expect(readQuestion('0.1666...'), '15/90');
    expect(readQuestion('2.0909…'), '207/99');
    // Shows no period.
    expect(readQuestion('0.123…'), isNull);
    expect(readQuestion('1/3 of x'), isNull);
  });

  test('days of the week, Easter, months and weeks', () {
    // The day is a Tuesday.
    answers({
      'next friday': '2026-03-13',
      'friday': '2026-03-13',
      'nächsten Freitag': '2026-03-13',
      'vendredi prochain': '2026-03-13',
      'tuesday': '2026-03-17',
      'last monday': '2026-03-09',
      'last tuesday': '2026-03-03',
      'last wednesday': '2026-03-04',
      'days until friday': '3 days',
      'days since monday': '1 day',
      'monday + 2 weeks': '2026-03-30',
      'days until easter': '26 days',
      'easter': '2026-04-05',
      'easter 2027': '2027-03-28',
      // The earliest and the latest possible dates are rare.
      'easter 1818': '1818-03-22',
      'Ostern 2038': '2038-04-25',
      'Pâques 2000': '2000-04-23',
      'days in february 2028': '29 d',
      'days in february 2100': '28 d',
      'Tage im Dezember': '31 d',
      'leap year 2028': 'true',
      'is 2100 a leap year': 'false',
      'week number': '11',
      'week number of 2027-01-01': '53',
      '2h30m to min': '150 min',
    });
    expect(readQuestion('monday * 2', today: day, known: {'monday'}), isNull);
  });

  test('units and the world', () {
    answers({
      '10 GB / 5 MB/s': '2000 s',
      '60 m/5 m/s': '12 s',
      '1/2 m/s': '0.5 m/s',
      '60 kg / 1.8 m^2': '33.3333333333 kg/m²',
      '10 N / 2 m/s^2': '5 kg',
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
    for (final typed in ['sum of 3 and 4', 'foo 1 2', 'min 3', 'max 3 foo', 'sqrt 16']) {
      expect(readQuestion(typed), isNull, reason: typed);
    }
  });

  test('bills and taxes', () {
    answers({
      'percent change 40 to 50': '25%',
      'split 86.40 by 4 with 15% tip': '24.84',
      'split 90 between 3 people': '30',
      'net of 119 with 19% vat': '100.00',
      '119 incl 19% vat': '100.00',
      '119 without 19% vat': '100.00',
      'netto 119 mit 19% MwSt': '100.00',
      '100 plus 19% vat': '119',
      'brutto 100 mit 19% mwst': '119',
      '12 eur + 19%': '14.28 EUR',
      '8.5 h * 25 eur/h': '212.5 EUR',
    });
  });

  test('shapes', () {
    answers({
      'area of circle radius 3': '28.2743338823081',
      'area of a circle with diameter 6': '28.2743338823081',
      'circumference of a circle d = 10 cm': '31.4159265359 cm',
      'Volumen einer Kugel mit Radius 2 cm': '33.5103216383 cm³',
      'volume of cylinder r=3 h=5': '141.371669411541',
      'volume of cylinder height 5 radius 3': '141.371669411541',
      'volume of cone radius 3 height 5': '47.1238898038469',
      'area of triangle base 4 height 5': '10',
      'area of triangle 3 4 5': '6',
      'area of rectangle 3 x 4 m': '12 m²',
      'perimeter of rectangle 3 by 4': '14',
      'volume of box 2 x 3 x 4 cm': '24 cm³',
      "aire d'un cercle de rayon 3": '28.2743338823081',
      'hypotenuse of 3 and 4': '5',
    });
    // Too little or too much to know which size is meant
    expect(readQuestion('volume of cylinder radius 3'), isNull);
    expect(readQuestion('area of circle radius 3 height 4'), isNull);
    expect(readQuestion('area of circle height 4'), isNull);
    expect(readQuestion('area of circle radius 3 bananas'), isNull);
  });

  test('rows, spreads and forms', () {
    answers({
      '1+2+...+100': '5050',
      '1+3+5+…+99': '2500',
      '2+4+...+20': '110',
      'std dev 3 5 8': '2.51661147842358',
      'variance of 3, 5, 8': '6.33333333333333',
      '255 in hex': '0xFF',
      'binary of 10': '0b1010',
      '2026 in roman numerals': 'MMXXVI',
      'asin 0.5 in deg': '30°',
      '0.25 in %': '25%',
      '0.125 as a fraction': '1/8',
      '7th prime': '17',
      'min 3 7 5': '3',
      '10th fibonacci number': '55',
      'floor 3.7': '3',
      '12 in in cm': '30.48 cm',
    });
    // Units stay units in a document that calls something `deg`.
    expect(readQuestion('180 deg in rad'), isNull);
    // No even steps from the first to the last
    expect(readQuestion('1+3+...+10'), isNull);
    expect(readQuestion('1+3+6+...+99'), isNull);
    expect(readNumberList('median 3 5 8 100'), 'median(3, 5, 8, 100)');
    expect(readNumberList('foo 3 5 8 100'), isNull);
    expect(readNumberList('1 000 000'), isNull);
  });

  test('units as people write them', () {
    answers({
      '1h 30m + 45m': '2 h 15 min',
      '2m 30s * 4': '10 min',
        '5 m + 30 cm': '5.3 m',
      '1 light year in km': '9460730472580.8 km',
      '1 gib to mb': '1073.741824 MB',
      '60 bpm to hz': '1 Hz',
      '0 K in C': '-273.15 °C',
      'mass of the electron': '9.1093837139e-31 kg',
      'gravity': '9.80665 m/s²',
      'age 1990-03-10': '36 years',
    });
  });

  test('the clock and the calendar', () {
    answers({
      'what time is it': '14:30',
      'wie spät ist es?': '14:30',
      'now': '14:30',
      'today': '2026-03-10',
      'quelle heure est-il': '14:30',
      '1920:1080': '16:9',
      '3:45 + 2:30': '6:15',
    });
    expect(readQuestion('Date', today: day), isNull);
    expect(readQuestion('time flies', today: day), isNull);
  });

  test('halves, heads, weekdays of a month and distances', () {
    answers({
      'half a cup in ml': '118.29411825 mL',
      'half an hour in min': '30 min',
      'a quarter of an hour in min': '15 min',
      'an hour and a half in min': '90 min',
      '2 and a half hours in min': '150 min',
      'two and a half': '2.5',
      'eine halbe Stunde in min': '30 min',
      'anderthalb Stunden in min': '90 min',
      'une demi-heure en min': '30 min',
      '2 heures et demie en min': '150 min',
      'medio litro en ml': '500 mL',
      'half of 30': '15',
      'half life 5 years 100 g after 12 years': '18.9464570814 g',
      '60 € for 4 people': '15 EUR',
      '80 € per person * 3': '240 EUR',
      '80 € per person for 3 people': '240 EUR',
      'from 9:15 to 17:45': '8:30',
      // From a calendar: 1 January 2027 is a Friday, 1 May 2026 too.
      '3rd friday of january 2027': '2027-01-15',
      'last friday of january 2027': '2027-01-29',
      'letzter Freitag im Januar 2027': '2027-01-29',
      '2nd sunday in may': '2026-05-10',
      // 26 November 2026
      'days until thanksgiving': '261 days',
      'speed of sound': '343.2 m/s',
      'how far is the moon': '384400 km',
    });
    // The Sun's light is 499 s old.
    expect(answer('distance to the sun / speed of light in s'), startsWith('499.004'));
    // There is no fifth Monday in February 2027.
    expect(readQuestion('5th monday of february 2027', today: day), isNull);
    // A name somebody uses is not a word.
    expect(readPhrases('half * 2', known: {'half'}), 'half * 2');
  });

  test('parts, dozens, wages, digits, paces and hours', () {
    answers({
      'three quarters of 80': '60',
      '2 thirds of 90': '60',
      'drei Viertel von 80': '60',
      'zwei Drittel': '0.666666666666667',
      'drei viertel Liter in ml': '750 mL',
      'three quarters of an hour in min': '45 min',
      "trois quarts d'heure en min": '45 min',
      'tres cuartos de 80': '60',
      // These are no quarters.
      '5 quarts in L': '4.73176473 L',
      // Was the price of two.
      '2 dozen eggs at 0.30 €': '7.2 EUR',
      '2 dozen eggs at 3 € a dozen': '6 EUR',
      'half a dozen eggs at 0.30 €': '1.8 EUR',
      '40 h/week * 25 €/h': '1000 EUR/wk',
      '8 hours per day at \$20 per hour': '160 USD/d',
      'pace 10 km in 50 min': '5 min/km',
      '119 € inkl. 19% MwSt netto': '100 EUR',
      'number of digits in 2^100': '31',
      'how many digits in 100!': '158',
      'last digit of 7^101': '7',
      'last 3 digits of 2^20': '576',
      'Quersumme von 12345': '15',
      'correlation of 1,2,3 and 2,4,7': '0.993399267798783',
    });
    expect(answer('2 hours from now'), '2026-03-10 16:30');
    expect(answer('in 45 min'), '2026-03-10 15:15');
    expect(answer('vor 2 Stunden'), '2026-03-10 12:30');
    // The price of all of them, or of each? It does not say.
    expect(answer('a dozen roses for 24 €'), startsWith('Error'));
    expect(readQuestion('correlation 1 2 3, 2 4', today: day), isNull);
  });

  test('sums and products with dots go on as they began', () {
    answers({
      '1 + 1/2 + 1/3 + ... + 1/10': '2.92896825396825',
      '1 + 1/3 + 1/5 + ... + 1/99': '2.93777484847491',
      '1 + 2 + 4 + ... + 1024': '2047',
      '1 + 1/2 + 1/4 + ... + 1/1024': '1.9990234375',
      '1 - 1/2 + 1/3 - ... - 1/8': '0.634523809523809',
      '1 + 4 + 9 + ... + 100': '385',
      '100 + 98 + 96 + ... + 2': '2550',
      '1 * 2 * 3 * ... * 10': '3628800',
      '2 * 4 * 6 * ... * 10': '3840',
      'product of 1 to 5': '120',
      'Summe von 1 bis 100': '5050',
    });
    // They never arrive there, or with the other sign.
    for (final s in [
      '1 + 4 + 9 + ... + 101', '1 + 2 + 4 + ... + 1000', '1 + 1/0 + 1/3 + ... + 1/5', //
      '1 - 1/2 + 1/3 - ... + 1/8', '1 + 2 + 4 + 9 + ... + 1024', '2 * 3 * 5 * ... * 11',
    ]) {
      expect(readQuestion(s, today: day), isNull, reason: s);
    }
  });

  test('things per time, among people, and significant figures', () {
    answers({
      // Was `60*beats*min`.
      '60 beats / 1 min': '60 1/min',
      '300 pages / 5 days': '60 1/day',
      '84 / 3 people': '28',
      '100 km / 2 h': '50 km/h',
      '3 significant figures of 1234.5': '1230',
    });
  });

  test('a number is shared by all of what comes after the sign', () {
    const cases = {
      // Was 2500000.
      '1/half a million': '1/(1/2 * 10^6)',
      '3 / a third of 6': '3 / (1/3 * 6)',
      '12 / three quarters': '12 / (3/4)',
      '0.(3)': '(3/9)',
      '2.(142857)': '(2142855/999999)',
    };
    cases.forEach((s, formula) => expect(readPhrases(s), formula, reason: s));
    expect(readPhrases('2.5(3)'), '2.5(3)');
    expect(readPhrases('12345 in words'), startsWith('"twelve'));
  });

  test('taxes after a discount, shared tips and places', () {
    answers({
      '20% off 80 plus 19% tax': '76.16',
      'tip 18% on 64.50 split 3': '25.37',
      '3.14159 rounded to 2 places': '3.14',
      '10 permute 3': '720',
      'binomial n=10 p=0.5 k=3': '0.1171875',
    });
  });

  test('the rule of three, mixed units and the shape of a screen', () {
    answers({
      'if 3 kg cost 12 €, how much is 5 kg': '20 EUR',
      '500 g cost 3 €, 2 kg': '12 EUR',
      '3 apples cost 6 €, how much do 7 cost': '14 EUR',
      '3 Äpfel kosten 6 €, was kosten 7 Äpfel': '14 EUR',
      '1000000 s in days hours minutes': '11 d + 13 h + 46.6666666667 min',
      '1920x1080 aspect ratio': '16:9',
      '19% MwSt auf 250 €': '47.5 EUR',
      '10% Rabatt auf 80': '72',
      '10k parallel 4.7k': '3197.27891156463',
      '40 min for 5 miles': '8 min/mi',
      'marathon in 4 hours pace': '5:41 min/km',
      '2/3 als Dezimalzahl': '0.666666666666667',
      '12 oz in ml': '354.88235475 mL',
      '100 MHz wavelength': '2.99792458 m',
      'square root 16': '4',
      'what is the square root of 144': '12',
      'root 16': '4',
      '10k || 4.7k': '3197.27891156463',
      'interest on 1000 at 3% for 5 years': '159.27',
      'Zinsen auf 1000 € bei 3% für 5 Jahre': '159.27 EUR',
      'Wurzel 16': '4',
      '4th root 81': '3',
    });
  });

  test('sums in words, comparisons and durations', () {
    answers({
      'difference between 20 and 8': '12',
      'difference between 5 km and 300 m': '4.7 km',
      'Differenz von 8 und 20': '12',
      'quotient of 20 and 4': '5',
      '20 less than 50': '30',
      '5 mehr als 12': '17',
      '20% more than 80': '96',
      // With `is` it is a question.
      'is 5 less than 12': 'true',
      'is 5 greater than 12': 'false',
      'is 3 km more than 2 miles': 'false',
      '1000 at 5% for 10 years compounded monthly': '1647.01',
      '1000 at 5% for 10 years compounded annually': '1628.89',
      'fuel 45 l 600 km': '7.5 L/100 km',
      '2h15': '2 h 15 min',
      '2h15 + 1h50': '4 h 5 min',
      '17h15 - 8h30': '8 h 45 min',
      '100 km / 1h20': '75 km/h',
      'speed 100 km in 1 h 20 min': '75 km/h',
      'percent difference between 80 and 100': '25%',
    });
    expect(readQuestion('how old is someone born in 1985', today: DateTime(2026, 12, 26)), '"40–41"');
    expect(readPhrases('2h15', known: {'h'}), '2h15');
  });

  test('values behind a formula', () {
    const cases = {
      '2 pi r with r = 3': '2 pi r where r = 3',
      'x^2 + y with x = 3, y = 2': 'x^2 + y where x = 3 and y = 2',
      'x^2 + y mit x = 3 und y = 2': 'x^2 + y where x = 3 and y = 2',
      // Its own questions
      'x^2 = a for x = 2': null,
      'price 80 with x = 3': null,
      'x^2 with z = 3': null,
    };
    cases.forEach((s, read) => expect(readNotation(s).contains(' where '), read != null, reason: s));
    expect(readNotation('x^2 + y with x = 3, y = 2'), cases['x^2 + y with x = 3, y = 2']);
    expect(readNotation('sum k=1 to 10 of k^2'), 'sum(k^2, k, 1, 10)');
    expect(writtenDefinition('sum k = 1 to 10 of k^2'), isNull);
  });

  test('a fraction belongs to its unit wherever it stands', () {
    String said(String s) => ExtendedCalculator.evaluate(readPhrases(s)).text;
    const cases = {
      'half of 3/4 cup': '0.375 cup', 'double 3/4 cup': '1.5 cup', //
      '2 * 3/4 cup': '1.5 cup', '5 N * 1/2 m': '2.5 J',
      '60 km/h * 3/4 h': '45 km', '3 5/8 in in mm': '92.075 mm',
      '2 1/2 in to cm': '6.35 cm',
      // A rate stays below the line.
      '100 km / 50 km/h': '2 h', '3 / 4 h': '0.75 h',
    };
    cases.forEach((typed, value) => expect(said(typed), value, reason: typed));
    expect(UnitExpressionEvaluator.tryEvaluate('5 kW * 1/2 h'), isNull);
  });

  test('shop, signal and clock', () {
    answers({
      'markup 25% on 80': '100',
      'profit margin cost 60 price 100': '40%',
      'price without vat 119 at 19%': '100.00',
      '100 increased by 10% three times': '133.1',
      '100 reduced by 10% twice': '81',
      '255 in base 7': '513 (base 7)',
      'prime factors 360': '2^3 × 3^2 × 5',
      'compound interest 1000 at 5% for 10 years monthly': '647.01',
      '-20 dB as ratio': '0.1',
      '20 dB as power ratio': '100',
      'unix time 1700000000': '2023-11-14 22:13:20',
      'KW heute': '11',
      'distance earth moon': '384400 km',
      'surface area of cube a = 2': '24',
    });
    expect(writtenDefinition('volume of sphere r = 3'), isNull);
    expect(writtenDefinition('volume tank = 5')?.name, 'volume tank');
  });

  test('prices, bills and pictures in more words', () {
    answers({
      'inflation 100 € 3% 10 years': '134.39 EUR',
      '100 € in 10 years at 3% inflation': '134.39 EUR',
      'inflation of \$1000 at 2.5% over 20 years': '1638.62 USD',
      '45 € split between 4 people': '11.25 EUR',
      '3 people split 90 €': '30 EUR',
      'discount 20% on 80 €': '64 EUR',
      'resize 4000x3000 to width 800': '600',
      '4000x3000 to height 600': '800',
      '27 inch 2560x1440 ppi': '108.8',
      'sum of squares 3 4 5': '50',
      'sum of squares 1 to 10': '385',
    });
    expect(readQuestion('1e3 in words', today: day), '"one thousand"');
  });

  test('sizes of files, feet and inches, times', () {
    answers({
      '500 mb + 1 gb': '1500 MB',
      '3 gb / 50 mbit/s': '480 s',
      // Beside a pressure it is a millibar.
      '1013 mb to hPa': '1013 hPa',
      '6\'2" + 3"': '6 ft + 5 in',
      '6\'2" + 3" to cm': '195.58 cm',
      '0.5" + 1"': '1.5 in',
      'pace 10 km 52:30': '5:15/km',
      'sum 1..100': '5050',
      'summe 1...10': '55',
    });
    expect(answer('now + 3h'), answer('now + 3 h'));
    expect(answer('now - 1h30'), answer('now - 90 min'));
  });

  test('functions by their names in other languages', () {
    answers({
      'kgV(4,6,10)': '60', 'ggT(12,18)': '6', 'pgcd(12, 18)': '6',
      'wurzel(16)': '4', 'betrag(-5)': '5',
    });
  });

  test('another way to write a time, a day or a colour', () {
    String? read(String s) => readQuestion(s, today: day);
    const cases = {
      '3 pm in 24h': '15:00',
      '12:30 PM': '12:30',
      '12 am in 24h': '0:00',
      '15:45 in 12h': '"3:45 pm"',
      '0:15 in 12h': '"12:15 am"',
      '3600 s in h:mm': '"1:00"',
      '9000 s to hms': '"2:30:00"',
      'day 100 of 2027': '2027-04-10 + 0 days',
      'quarter of 2026-12-28': '4',
      // The day of these tests is a Tuesday.
      '5 workdays from today': '2026-03-17 + 0 days',
      'in 3 workdays': '2026-03-13 + 0 days',
      '2 working days before 2026-03-09': '2026-03-05 + 0 days',
      '3 Werktage nach 2026-12-24': '2026-12-29 + 0 days',
      '2^0.5 rounded to 3': '2^0.5 to 3 decimals',
      'mixed 17/5': '17/5 to mixed',
      '4 sur 2': '4 / 2',
      '#ff8800 to rgb': '"rgb(255, 136, 0)"',
      '#f80 to hsl': '"hsl(32, 100%, 50%)"',
      'rgb(255,136,0) to hex': '"#ff8800"',
    };
    cases.forEach((asked, formula) => expect(read(asked), formula, reason: asked));
    for (final s in ['day 366 of 2027', '13:75 in 12h', 'rgb(300,0,0)', '5 workdays']) {
      expect(read(s), isNull, reason: s);
    }
  });

  test('numbers in a row are a list', () {
    const cases = {
      '2,4,4,5': '[2, 4, 4, 5]',
      '2; 4; 4; 5;': '[2, 4, 4, 5]',
      '12.5, 13, -9.75': '[12.5, 13, -9.75]',
      '12 €, 15 €, 9 €': '[12 €, 15 €, 9 €]',
      r'$45, $50, $60': r'[$45, $50, $60]',
      'statistics of 2 4 4 5': '[2, 4, 4, 5]',
      'stats [2,4,4,5]': '[2, 4, 4, 5]',
    };
    cases.forEach((asked, formula) =>
        expect(readQuestion(asked, today: day), formula, reason: asked));
    // A number with separators, a point, mixed units, an incomplete sum
    for (final s in ['1,234,567', '3, 4', '5 ft, 3 in, 2 in', '2 4 4 5', '2,4,4+']) {
      expect(readQuestion(s, today: day), isNull, reason: s);
    }
  });

  test('offers, unit prices and savings', () {
    const cases = {
      '3 for 2 at 4.50 €': '2 * 4.50 €',
      '2.49 € for 400 g per kg': '2.49 € / (400 g) * 1 kg',
      'price per 100g 1.19 € for 125 g': '1.19 € / (125 g) * 100 g',
      '3.60 € für 12 Stück pro Stück': '3.60 € / 12',
      '2.49 € for 400 g': '2.49 € / (400 g) to €/kg',
      'save 50 € per month for 3 years': '50 € * 12 * 3',
      '50 € per week for 6 months': '50 € * 52/12 * 6',
      '5 Liter auf 100 km bei 1.75 €': '5 * 1.75 €',
      '27 inch 16:9 width': '27 in * 16 / sqrt(16^2 + 9^2)',
    };
    cases.forEach((asked, formula) =>
        expect(readQuestion(asked, today: day), formula, reason: asked));
    for (final s in ['4 for 20 min', '2 for 3 at 4 €', '5 for 3']) {
      expect(readQuestion(s, today: day), isNull, reason: s);
    }
  });

  test('more and less by a percentage, twice and half', () {
    final cases = {
      '80 um 20% erhöht': '80 + 20%',
      'um 20% erhöht 80': '80 + 20%',
      '80 € um 15% reduziert': '80 € - 15%',
      '200 decreased by 10%': '200 - 10%',
      '15 ist 20% von': '15 / 20%',
      '15 is 20% of what': '15 / 20%',
      'doppelt so viel wie 45': '2 * 45',
      'halb so viel wie 45 €': '45 € / 2',
      'Quadrat von 12': '(12)^2',
      '72 kg bei 180 cm BMI': 'bmi(72 kg, 180 cm)',
      'wie alt 1990-05-12': '(today - 1990-05-12) to years',
      'Satz des Pythagoras 3 4': readQuestion('hypotenuse 3 4', today: day)!,
    };
    cases.forEach((asked, formula) =>
        expect(readQuestion(asked, today: day), formula, reason: asked));
    expect(readQuestion('Münzwurf'), readQuestion('flip a coin'));
  });
}
