// Questions that need a table or a formula, and words that must stay words.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/utils/everyday_questions.dart';
import 'package:crisp_math/utils/worded_questions.dart';
import 'package:flutter_test/flutter_test.dart';

String? ask(String question) {
  final read = readQuestion(question);
  return read == null ? null : ExtendedCalculator.evaluate(read).text;
}

void check(Map<String, String> cases) =>
    cases.forEach((q, a) => expect(ask(q), a, reason: '$q as ${readQuestion(q)}'));

void main() {
  test('molar mass', () {
    check({
      'molar mass of H2O': '18.015 g/mol',
      'molar mass H₂O': '18.015 g/mol',
      'molar mass of water': '18.015 g/mol',
      'Molmasse von Ca(OH)2': '74.092 g/mol',
      'masse molaire de NaCl': '58.440 g/mol',
      'molecular weight of glucose': '180.156 g/mol',
      // 63.546 + 32.06 + 9*15.999 + 10*1.008
      'molar mass of CuSO4·5H2O': '249.677 g/mol',
    });
    for (final no in ['Xy2', 'h2o', 'Ca(OH', 'OH)2', 'my car']) {
      expect(readWordedQuestion('molar mass of $no'), isNull, reason: no);
    }
  });

  test('points and lines', () {
    check({
      'distance between (1,2) and (4,6)': '5',
      'Abstand zwischen (1,2) und (4,6)': '5',
      'distance between (-1,-2) and (2,2)': '5',
      'distance from (1,2,3) to (4,6,3)': '5',
      'slope between (1,2) and (3,8)': '3',
      'midpoint of (1,2) and (-4,6)': '[-1.5, 4]',
      'line through (1,2) and (3,8)': 'y = 3x - 1',
      'equation of the line through (1,2) and (3,3)': 'y = x/2 + 3/2',
      'Gerade durch (0,0) und (3,-2)': 'y = -2x/3',
      'line through (0,1) and (2,-1)': 'y = -x + 1',
      'line through (0.5,1) and (1.5,1)': 'y = 1',
      'line through (1,2) and (1,5)': 'x = 1',
    });
    // One point has no line; two and three coordinates have no distance.
    expect(readWordedQuestion('line through (1,2) and (1,2)'), isNull);
    expect(readWordedQuestion('distance between (1,2) and (1,2,3)'), isNull);
  });

  test('amounts in the kitchen', () {
    check({
      '1 cup flour in grams': '125 g',
      '2 cups of sugar': '400 g',
      '1 1/2 cups butter in g': '341 g',
      '100 ml honey to g': '143 g',
      '200 g flour to cups': '1.60 cup',
      '250 ml Milch in g': '258 g',
      '100 g butter in oz': '3.52739619496 oz',
    });
    for (final no in ['1 cup gravel in grams', '2 metres of rice', '1 cup flour in metres']) {
      expect(readWordedQuestion(no), isNull, reason: no);
    }
  });

  test('one unit in another', () {
    check({
      'seconds in a day': '86400 s',
      'how many hours in a week': '168 h',
      'inches in a foot': '12 in',
      'minutes in a year': '525600 min',
      'Sekunden in einem Tag': '86400 s',
      'segundos en un día': '86400 s',
    });
    expect(readWordedQuestion('milk in a fridge'), isNull);
    expect(readWordedQuestion('days in a day'), isNull);
  });

  test('money', () {
    check({
      'compound interest 1000 5% 10 years': '628.89',
      'simple interest on 1000 at 5% for 2 years': '100.00',
      'double 1000 at 7%': '10.24 yr',
    });
    expect(ask('monthly payment 20000 at 4% over 5 years'),
        ask('loan 20000 at 4% for 5 years'));
  });

  test('counting and chance', () {
    check({
      'square of 12': '144',
      'cube of 3': '27',
      'permutations of 5': '120',
      'permutations of 3 from 10': '720',
      'combinations of 10 taken 3 at a time': '120',
      // C(5, k)/32
      'probability of 3 heads in 5 flips': '0.3125',
      'at least 2 heads in 5 tosses': '0.8125',
      'at most 1 heads in 5 tosses': '0.1875',
      'at least 0 heads in 5 tosses': '1',
    });
  });

  test('motion and the sky', () {
    check({
      'speed 150 km in 2 h': '75 km/h',
      '6.5 l/100km for 450 km': '29.25 L',
      'weight of 70 kg on the moon': '113.4 N',
      'angle of slope 100%': '45°',
      'pythagoras 3 4': '5',
    });
    expect(ask('gravity on mars'), startsWith('3.73 m'));
    expect(readWordedQuestion('gravity on friday'), isNull);
  });

  test('a time on a day reads as it is written', () {
    String run(String s) => ExtendedCalculator.evaluate(s).text;
    expect(run('2026-12-26T23:30 + 1 h'), '2026-12-27 00:30');
    expect(run('2026-12-26 23:30:15 + 1 h'), '2026-12-27 00:30:15');
    expect(run('2026-12-26 - 10'), '2026-12-16');
    // What was shown can be typed again.
    expect(ExtendedCalculator.tryEvaluate('2026-12-27 00:30')?.text, '2026-12-27 00:30');
  });

  test('a unit and a number of digits', () {
    expect(ExtendedCalculator.evaluate('5 km to mi to 2 decimals').text, '3.11 mi');
    expect(ExtendedCalculator.evaluate('5 km to mi 3 digits').text, '3.11 mi');
  });
}
