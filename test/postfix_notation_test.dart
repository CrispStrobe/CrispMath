import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/postfix_notation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('operators after their numbers', () {
    const cases = {
      '3 4 +': '3 + 4',
      '3 4 + 5 *': '(3 + 4) * 5',
      '5 1 2 + 4 * + 3 -': '5 + (1 + 2) * 4 - 3',
      '10 2 3 - -': '10 - (2 - 3)',
      '12 2 3 * /': '12 / (2 * 3)',
      '2 3 ^ 2 ^': '(2^3)^2',
      '2 3 2 ^ ^': '2^(3^2)',
      '-2 2 ^': '(-2)^2',
      '4 -3 -': '4 - (-3)',
      '30 sin': 'sin(30)',
      '3 2 ^ 4 2 ^ + sqrt': 'sqrt(3^2 + 4^2)',
      '5 ! 2 /': '5! / 2',
      '1 2 + !': '(1 + 2)!',
      '2 pi *': '2 * pi',
      '3 4 ×': '3 * 4',
    };
    cases.forEach((typed, infix) {
      expect(readPostfix(typed), infix, reason: typed);
      expect(readNotation(typed), infix, reason: typed);
    });
    expect(readPostfix('a 2 *', names: {'a'}), 'a * 2');
  });

  test('the results are those of an HP', () {
    num value(String typed) => num.parse(ExtendedCalculator.evaluate(
            readNotation(typed),
            scope: const CalcScope())
        .text);
    expect(value('5 1 2 + 4 * + 3 -'), 14);
    expect(value('10 2 3 - -'), 11);
    expect(value('2 3 2 ^ ^'), 512);
    expect(value('-2 2 ^'), 4);
  });

  test('everything else is left alone', () {
    for (final typed in [
      '3 + 4', '3 +', '3 4', '3 + 4 -', '+ 3 4', '3 4 + 5', '5!', '-5', //
      'x^2 + 1', '3 4 + +', 'solve x -', 'a 2 *', '5 km *', '1 2 3 +',
      '3, 4 +', 'sin sqrt', '20 % +',
    ]) {
      expect(readPostfix(typed), isNull, reason: typed);
    }
  });
}
