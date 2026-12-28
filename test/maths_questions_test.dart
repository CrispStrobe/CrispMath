// Maths as it is said or written by hand becomes input of the calculator.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/utils/brackets.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/maths_questions.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the answers', () {
    const cases = {
      'mean of 1 2 3 4': '2.5',
      'C(5,2)': '10', 'P(5, 2)': '20', 'C(4,2) * 0.5^4': '0.375', //
      'sum of first 10 primes': '129', 'Summe der ersten 3 Primzahlen': '10',
      'primes up to 11': '[2, 3, 5, 7, 11]', 'primes below 11': '[2, 3, 5, 7]',
      'how many primes below 100': '25', 'number of divisors of 36': '9',
      'conjugate of 2+3i': '2 - 3i', 'real part of 2+3i': '2',
      'modulus of 3+4i': '5', 'Betrag von -5': '5',
      'circumference diameter 1 cm': '3.14159265359 cm',
      'electricity 2000 W 3 h': '6 kWh', 'Strom 60 W 5 h': '0.3 kWh',
      'distance 80 km/h 2.5 h': '200 km', 'Strecke 80 km/h 1h 30min': '120 km',
      'speed 100 km 1h 15min': '80 km/h',
      'fuel for 350 km at 6.5 l/100km at 1.75 €/l': '39.8125 EUR',
      'fuel 350 km at 6.5 l/100km': '22.75 L',
      '5 nautical miles in km': '9.26 km',
      '1.1.2027 - 24.12.2026': '8 d', '24.12.2026 - 1.1.2027': '-8 d',
      '20 € + 30': '50 EUR', '20 + 30 €': '50 EUR', r'$20 + 5 - 3': '22 USD',
      'x=5; x^2': '25', 'f(x)=x^2; f(f(3)) + 1': '82', 'c=2; h(x)=c*x; h(4)': '8',
      'g(x,y)=x*y; g(2,3)': '6', 'f(x)=2x+1; f(3)': '7', 'price = 20 €; price * 3': '60 EUR', //
      'sort 3 1 2': '[1, 2, 3]', 'sort(3, 1, 2)': '[1, 2, 3]',
      '100 mbit/s in MB/s': '12.5 MB/s', '1 gbit in mbit': '1000 Mbit',
      '12 : 4': '3', '10 over 4': '2.5', '5 über 2': '10', '1 + 5 über 2': '11',
      '1101 in binary to decimal': '13', '1101 in binary to hex': '0xD', 'ff in hex to decimal': '255', '3 × 4': '12', '12 ÷ 4': '3', '(1+2) × (3+4)': '21',
      '[1,0,0] × [0,1,0]': '[0, 0, 1]',
      '0.1 + 0.2 = 0.3': 'true', '2 + 2 = 5': 'false',
    };
    cases.forEach((typed, result) => expect(
        ExtendedCalculator.evaluate(readNotation(typed)).text, result, reason: '$typed: ${readNotation(typed)}'));
  });

  test('what means something else stays', () {
    // Percentages, two currencies, names, other units
    for (final s in ['20 € + 5%', r'20 € + 30 $', '20 € * 3 + 5', '20 € + rate', '5 km + 3', '3 over', '12 in binary to decimal', '16:30', 'x + 3 = 10', '3 + 4 = ?', '2 <= 3', '2 == 2']) {
      expect(readMathsQuestion(s), s);
    }
    expect(readMathsQuestion('C(5, 2)', known: {'C'}), 'C(5, 2)');
    expect(readMathsQuestion('f.C(5, 2)'), 'f.C(5, 2)');
    expect(readMathsQuestion('? + 3 = 10'), 'x + 3 = 10');
    // A name with a value would be no unknown.
    expect(readMathsQuestion('? + 3 = 10', known: {'x'}), 'y + 3 = 10');
    expect(readMathsQuestion('matrix [[1,2],[3,4]]'), '[[1,2],[3,4]]');
  });

  test('definitions and what is asked', () {
    expect(definitionsThenQuestion('x = 5; f(x) = x^2; f(x)'),
        ['x = 5', 'f(x) = x^2', 'f(x)']);
    // Values, equations, lists, arguments and text
    for (final s in ['a = 5; b = 6', 'x + y = 3; x - y = 1', 'x + y = 3; x',
        'x = 5', 'max(2; 3)', '[1; 2]', '"a = 5; b"', 'x == 5; x', 'x = 5;']) {
      expect(definitionsThenQuestion(s), isNull, reason: s);
    }
  });

  test('brackets at the end of a line without Enter', () {
    const cases = {
      '12 * (3 + 4': '12 * (3 + 4)', '((2+3)*4': '((2+3)*4)',
      '2*sqrt((3+1': '2*sqrt((3+1))', 'sin(30°': 'sin(30°)',
    };
    cases.forEach((typed, read) =>
        expect(closePlainBrackets(typed), read, reason: typed));
    // It may go on, or is no bracket that is missing.
    for (final s in ['max(3', 'solve(x^2', '(3 +', '(', '[1, 2', '3 + 4)', '"(a']) {
      expect(closePlainBrackets(s), s);
    }
  });

  test('the length of a vector', () {
    expect(readNumbers('|(3,4)| + 1').text, 'norm([3, 4]) + 1');
    expect(readNumbers('|x-2| + |3|').text, '|x-2| + |3|');
    commaIsDecimal = true;
    addTearDown(() => commaIsDecimal = false);
    expect(readLengths('|(3,4)|'), '|(3,4)|');
    expect(readLengths('|(3; 4)|'), 'norm([3, 4])');
  });
}
