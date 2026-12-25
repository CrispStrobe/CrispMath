import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/comparison_evaluator.dart';
import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
import 'package:crisp_math/utils/latex_conversion_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  bool? check(String source) => ComparisonEvaluator.evaluate(
      ExpressionPreprocessingUtils.preprocessLogicalOperators(source));

  test('comparisons of numbers', () {
    const cases = {
      '5 < 3': false,
      '3 < 5': true,
      '5 <= 5': true,
      '5 > 5': false,
      '5 != 5': false,
      '1/3 == 2/6': true,
      '1/3 == 0.3333333333': false,
      // Not so with binary fractions
      '0.1 + 0.2 == 0.3': true,
      'sqrt(2)^2 == 2': true,
      'pi > 3.14159265358': true,
      'pi == 3.14159265358': false,
      '10^30 + 1 > 10^30': true,
      'not 2 < 1': true,
      '1 < 2 and 3 < 2': false,
      '1 < 2 or 3 < 2': true,
      '1 < 2 xor 2 < 3': false,
      '(1 < 2 and 2 < 3) and 1 == 1': true,
    };
    cases.forEach((s, value) => expect(check(s), value, reason: s));
  });

  test('what depends on a variable stays open', () {
    for (final s in ['x < 3', '1 < 2 and x == 2', 'sin(2)', '5', 'x']) {
      expect(check(s), isNull, reason: s);
    }
  });

  test('`==` survives the way from the input field', () {
    expect(LatexConversionUtils.fromLatex('q==5'), 'q== 5');
    expect(LatexConversionUtils.fromLatex('q = 5'), 'q= 5');
    expect(check(LatexConversionUtils.fromLatex('2 == 5')), isFalse);
  });

  test('the engine answers without a bridge', () {
    expect(CalculatorEngine().evaluate('Lt(5, 3)'), 'false');
  });
}
