// Sums and products up to a letter have a formula or say that none is known.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/utils/everyday_questions.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/spelling.dart';
import 'package:flutter_test/flutter_test.dart';

String ask(String input) =>
    ExtendedCalculator.tryEvaluate(readNotation(input))?.text ?? 'nothing';

void main() {
  test('known formulas', () {
    const cases = {
      'sum k from 1 to n': 'n*(n + 1)/2',
      'sum(k^2, k, 1, n)': 'n*(n + 1)*(2n + 1)/6',
      'sum k^3 from k=1 to n': 'n^2*(n + 1)^2/4',
      'sum(2k - 1, k, 1, n)': 'n^2',
      'sum(5, k, 1, n)': '5*n',
      'sum k from k=1 to n-1': 'n*(n - 1)/2',
      'sum k from 1 to n^2': 'n^2*(n^2 + 1)/2',
      'sum 2^k from k=0 to n': '2^(n + 1) - 1',
      'sum 1/2^k from k=1 to n': '1 - 1/2^n',
      'product k from 1 to n': 'n!',
      'product(2, k, 1, n)': '2^n',
      '1 + 2 + 3 + ... + n': 'n*(n + 1)/2',
    };
    cases.forEach((input, formula) => expect(ask(input), formula, reason: input));
  });

  test('a formula has the value of the sum', () {
    for (final (term, low) in [
      ('k', 1), ('k', 0), ('k', 3), ('k^2', 1), ('k^4', 1), ('k^2+k+1', 0),
      ('k*(k+1)*(k+2)', 1), ('(k-7)^3', 2), ('1/2 - k/3', 1), ('-k^2', 1), //
      ('2^k', 0), ('2^k', 3), ('3*2^k', 2), ('1/3^k', 0), ('5*(1/2)^k', 1),
      ('4^k/7', 1), ('-3^k', 1), ('2^(k+1)', 0), ('7*3^(2k)', 0), //
    ]) {
      for (final (high, more) in [('n', 0), ('n-1', -1), ('n+2', 2), ('2n', null)]) {
        final formula = ask('sum($term, k, $low, $high)');
        expect(formula, isNot(startsWith('Error')), reason: '$term to $high');
        for (var n = low + 1; n < low + 7; n++) {
          final last = more == null ? 2 * n : n + more;
          final direct = ExtendedCalculator.evaluate('sum($term, k, $low, $last)').text;
          final put = ExtendedCalculator.evaluate(
              formula.replaceAllMapped(RegExp(r'(\d?)n'),
                  (m) => m[1]!.isEmpty ? '($n)' : '(${m[1]}*$n)')).text;
          expect(put, direct, reason: '$term from $low to $high, n = $n: $formula');
        }
      }
    }
  });

  test('no formula is made up', () {
    for (final term in [
      '1/k', 'k^k', '(-1)^k', 'x^k', 'a*k', '1/(k*(k+1))',
      // The first terms of these look like a constant or a polynomial.
      'floor(k/20)', 'min(k, 50)', 'mod(k, 30)', '|k - 40|', //
    ]) {
      expect(ask('sum($term, k, 1, n)'), 'Error: no formula for this sum',
          reason: term);
    }
    expect(ask('sum(k, k, m, n)'), 'Error: no formula for this sum');
    // With numbers there is no question.
    expect(ask('sum(min(k, 3), k, 1, 5)'), '12');
    expect(ask('sum(1, 2, 3)'), '6');
  });

  test('a falling series goes on as it began', () {
    String whole(String input) =>
        ExtendedCalculator.evaluate(readNotation(input)).text;
    expect(whole('1 + 1/2 + 1/4 + ...'), '2');
    expect(whole('9 + 3 + 1 + 1/3 + …'), '13.5');
    // No constant ratio, or one that does not fall
    expect(readQuestion('1 + 1/2 + 1/3 + ...'), isNull);
    expect(readQuestion('1 + 2 + 4 + ...'), isNull);
  });

  test('remainders and lists', () {
    expect(readNotation('17 divided by 5 with remainder'), '"3 R 2"');
    expect(readNotation('17 / 5 mit Rest'), '"3 R 2"');
    expect(readNotation('17 / 5'), '17 / 5');
    expect(ask('remainder of 17 / 5'), '2');
    expect(readNotation('{1, 2, 3}'), '[1, 2, 3]');
    expect(readNotation('x = {1, 2}'), 'x = {1, 2}');
    expect(ask('mean {1, 2, 6}'), '3');
    expect(ask('1 mile to feet and inches'), '5280 ft');
  });

  test('the real root of a negative number is offered', () {
    expect(realRootMeant('(-8)^(1/3)', '1 + 1.732i'), 'cbrt(-8)');
    expect(realRootMeant('(-32)^(1/5)', '1.6 + 1.17i'), 'root(-32, 5)');
    expect(realRootMeant('(-4)^(1/2)', '2i'), isNull);
    expect(realRootMeant('(-8)^(1/3)', '-2'), isNull);
  });
}
