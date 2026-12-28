// Areas between curves, lengths, implicit slopes, and the school questions
// that become calls of functions the calculator has.

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/curve_questions.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:crisp_math/utils/result_latex.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final engine = CalculatorEngine();
  String answer(String call) {
    final asked = readCurveCall(call, (_) => 'x')!;
    return curveAnswer(engine, asked.function, asked.what, asked.variable, asked.at);
  }

  test('area between curves counts each piece', () {
    expect(answer('areabetween(x^2, x)'), '1/6');
    expect(answer('areabetween(x, x^2)'), '1/6');
    expect(answer('areabetween(x^2, 4)'), '32/3');
    // The part below is no negative area: the integral would be -3.
    expect(answer('areabetween(x^2 - 4, 0, 0, 3)'), '23/3');
    expect(answer('areabetween(x^3, x)'), '1/2');
    expect(answer('areabetween(x^2 + 1, x - 3)'), startsWith('Error'));
    expect(answer('areabetween(x^2, x, 2, 1)'), startsWith('Error'));
    expect(readCurveCall('areabetween(x^2)', (_) => 'x'), isNull);
    expect(readCurveCall('areabetween(x^2, x, 1)', (_) => 'x'), isNull);
  });

  test('length of a line', () {
    expect(NumericFallbackEvaluator.evalNumeric(answer('arclength(3x + 1, 0, 2)')),
        closeTo(6.324555320336759, 1e-9));
  });

  test('implicit slopes agree with the curve', () {
    double slope(String call, double x, double y) =>
        NumericFallbackEvaluator.compile(
                answer(call).replaceFirst('dy/dx = ', '').replaceAll('**', '^'))!
            .evaluate({'x': x, 'y': y})!;
    expect(slope('implicitdiff(x^2 + y^2 = 25)', 3, 4), closeTo(-0.75, 1e-12));
    // The folium of Descartes at (3, 3); without its xy it would be the same,
    // so another place as well.
    expect(slope('implicitdiff(x^3 + y^3 = 6xy)', 3, 3), closeTo(-1, 1e-12));
    expect(slope('implicitdiff(x^3 + y^3 = 6xy)', 1, 2), closeTo((12 - 3) / (12 - 6), 1e-12));
    expect(answer('implicitdiff(x^2 = 4)'), startsWith('Error'));
    expect(answer('gradient(x^2 + y^2)').replaceAll('*', ''), '[2x, 2y]');
  });

  test('slopes and lists of terms are drawn', () {
    expect(resultLatex('dy/dx = -x/y'), startsWith(r'\frac{dy}{dx} = '));
    expect(resultLatex('[2*x*y, x^2, 1]'), allOf(contains(r'\left['), isNot(contains('*'))));
    // Numbers stay text, and so do units.
    expect(resultLatex('[1, 2, 3]'), isNull);
  });

  test('polynomials keep their x on a page that has one', () async {
    final doc = NotepadDocument.fresh(name: 'n');
    doc.lines
      ..clear()
      ..addAll([
        for (final s in ['x = 5', 'long division (x^3 - 1) / (x - 1)', 'area between x^2 and x', 'moles in 18 g H2O'])
          NotepadLine.fresh(source: s)
      ]);
    await NotepadEvaluator(
            dispatcher: NotepadDispatcher(
                yieldLocalWork: false,
                formatNumber: (v) => v,
                evaluateExpression: (e) async => engine.evaluate(e)).evaluate)
        .evaluateAll(doc);
    expect([for (final l in doc.lines) l.cachedResult], ['5', 'x^2 + x + 1', '1/6', startsWith('0.99916736')]);
    expect(doc.lines.last.cachedFreeVars, isEmpty);
  });

  test('questions become calls', () {
    const cases = {
      'area between x^2 and x': 'areabetween(x^2, x)',
      'area between y = x^2 and y = 4 from 0 to 1': 'areabetween(x^2, 4, 0, 1)',
      'Fläche zwischen x^2 und x': 'areabetween(x^2, x)',
      'arc length of x^2 from 0 to 1': 'arclength(x^2, 0, 1)',
      'Bogenlänge von x^2 von 0 bis 1': 'arclength(x^2, 0, 1)',
      'implicit derivative of x^2 + y^2 = 25': 'implicitdiff(x^2 + y^2 = 25)',
      'dy/dx x^2 + y^2 = 25': 'implicitdiff(x^2 + y^2 = 25)',
      "y' = 2x": "dsolve(y' = 2x)",
      'gradient of x^2 + y^2': 'gradient(x^2 + y^2)',
      'gradient of xyz': 'gradient(x*y*z)',
      'gradient of x^2 at x = 3': 'subst(diff(x^2, x), x, 3)',
      'average rate of change of x^2 from 1 to 3': '(((3)^2) - ((1)^2))/((3) - (1))',
      'cross product (1,2,3) and (4,5,6)': 'cross([1, 2, 3], [4, 5, 6])',
      'Skalarprodukt (1,2) (3,4)': 'dot([1, 2], [3, 4])',
      'long division (x^3 - 1) / (x - 1)': 'polydiv(x^3 - 1, x - 1)',
      'Polynomdivision (x^3-1):(x-1)': 'polydiv(x^3-1, x-1)',
      'rationalize 1/sqrt(2)': 'simplify(1/sqrt(2))',
      'poisson lambda 3 k 2': 'poissonpdf(3, 2)',
      'correlation (1,2) (2,4) (3,5)': 'cor([1, 2, 3], [2, 4, 5])',
      'linear regression (1,2) (2,4) (3,5)': '"y = 1.5x + 0.666667, r² = 0.964286"',
      'line of best fit (1,5) (2,3) (3,1)': '"y = -2x + 7, r² = 1"',
      'f(3) if f(x) = x^2 + 1': '(3)^2 + 1',
      'f(2) when f(x) = 2x + 1': '2*(2) + 1',
    };
    cases.forEach((typed, call) => expect(readNotation(typed), call, reason: typed));
    expect(readNotation('100 g in cups flour'), readNotation('100 g flour in cups'));
  });

  test('the commas between coordinates are no decimal commas', () {
    for (final s in [
      'linear regression (1,2) (2,4) (3,5)', 'dot product (1,2,3) (4,5,6)', //
      'distance (1,2) (4,6)',
    ]) {
      expect(readNumbers(s), (text: s, problem: null));
    }
    // Still one number each
    expect(readNumbers('(1,5) + (2,5)').text, '(1.5) + (2.5)');
  });
}
