import 'package:crisp_math/engine/analysis_engine.dart';
import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/graph_inspection.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
import 'package:crisp_math/utils/logarithms.dart';
import 'package:crisp_math/utils/result_latex.dart';
import 'package:crisp_math/widgets/module_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final engine = CalculatorEngine();

  test('log without a base is that of base 10', () {
    const cases = {
      'log(100)': 'log10(100)',
      'log(log(x))': 'log10(log10(x))',
      // It names its base.
      'log(8, 2)': 'log(8, 2)',
      'log(log(x), 2)': 'log(log10(x), 2)',
      'log(max(1, 2))': 'log10(max(1, 2))',
      // Other names
      'ln(x)': 'ln(x)',
      'log10(x)': 'log10(x)',
      'log2(x)': 'log2(x)',
      'mylog(x)': 'mylog(x)',
      'a2log(x)': 'a2log(x)',
      'log': 'log',
      'log(': 'log10(',
    };
    cases.forEach((typed, read) {
      expect(readLogarithms(typed), read);
      expect(readLogarithms(read), read, reason: 'twice');
    });
    expect(readLogarithms('2*log(x)'), '2*log10(x)');
    expect(readLogarithms('2log(x)'), '2log10(x)');
  });

  test('as quotients of ln', () {
    expect(naturalLogarithms('log10(x)^2'), '(ln(x)/ln(10))^2');
    expect(naturalLogarithms('3log10(x)'), '3(ln(x)/ln(10))');
    expect(naturalLogarithms('log(8, 2)'), '(ln(8)/ln(2))');
    expect(naturalLogarithms('log2(log10(x))'),
        '(ln((ln(x)/ln(10)))/ln(2))');
    expect(naturalLogarithms('ln(x) + log(x)'), 'ln(x) + log(x)');
  });

  test('without a multiplication sign', () {
    expect(
        engine.evaluate(ExpressionPreprocessingUtils.preprocessNativeExpression(
            readLogarithms('2log(100)'))),
        '4');
  });

  test('the engine calculates with it', () {
    expect(engine.evaluate('log10(100)'), '2');
    expect(engine.differentiate('log10(x)', 'x'), '1/(x*ln(10))');
    expect(engine.solve('log10(x)=2', 'x'), 'x = 100');
    expect(engine.solve('log10(x)^2=4', 'x'), 'x = {1/100, 100}');
    expect(engine.solve('log10(x)=log10(-x)', 'x'), 'x = (no solutions)');
    expect(engine.solve('log10(x-2)=log10(7-x)', 'x'), 'x = 9/2');
    // -2 solves x(x - 3) = 10 and has no logarithm.
    expect(engine.solve('log10(x)+log10(x-3)=1', 'x'), 'x = 5');
    expect(engine.solve('ln(x)+ln(x-3)=ln(10)', 'x'), 'x = 5');
    expect(engine.solve('2ln(x)=ln(x+2)', 'x'), 'x = 2');
    expect(engine.solve('ln(x)-ln(x-1)=1', 'x'), isNot(contains('Error')));
  });

  test('a Taylor polynomial', () {
    final text = engine.series('log10(x)', 'x', point: '1', order: 4);
    final f = NumericFallbackEvaluator.compile(text)!;
    // (x-1) - (x-1)^2/2 + (x-1)^3/3, over ln(10)
    for (final x in [0.5, 1.0, 1.7]) {
      final h = x - 1;
      expect(f.evaluate({'x': x}),
          closeTo((h - h * h / 2 + h * h * h / 3) / 2.302585092994046, 1e-12),
          reason: text);
    }
    // It has no value at 0.
    expect(engine.series('log10(x)', 'x'), startsWith('Error'));
    expect(resultLatex('2*log10(x)'), r'2\,\log(x)');
  });

  test('functions, graphs and fields read it alike', () {
    final state = AppState();
    state.setUserFunction(UserFunction(name: 'f', params: ['x'], body: 'log(x)'));
    addTearDown(() => state.removeUserFunction('f'));
    expect(
        engine.evaluate(
            ExpressionPreprocessingUtils.preprocessExpression('f(1000)', state)),
        '3');

    expect(sampleGraphValues({'expression': 'log(x)', 'xs': [100.0]}), [
      [100.0, closeTo(2, 1e-12)]
    ]);
    final curve = sampleGraph({
      'functions': ['log(x)'],
      'mode': 'cartesian',
      'xMin': 0,
      'xMax': 10,
      'yMin': -5,
      'yMax': 5,
      'width': 100
    }).curves.single;
    expect(curve.last.y, closeTo(1, 1e-12));
    final zero = AnalysisEngine(engine).analyze('log(x) - 1/2');
    expect(zero.isValid, isTrue);
    expect(readModuleNumber('log(1000)'), closeTo(3, 1e-12));
    expect(ExtendedCalculator.evaluate('log(100)').text, '2');
  });

  test('the notepad too', () {
    final line = classifyNotepadLine('a = log(1000)',
        lineIndex: 0, firstCodeLineIndex: 0);
    expect(line.body, 'log10(1000)');
    expect(classifyNotepadLine('ln(5)', lineIndex: 0, firstCodeLineIndex: 0).body,
        'ln(5)');
  });

  test('the engine itself keeps its own meaning', () {
    expect(NumericFallbackEvaluator.evalNumeric('log(100)'),
        closeTo(4.605170186, 1e-9));
  });
}
