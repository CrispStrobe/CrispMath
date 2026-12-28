import 'dart:math' as math;

import 'package:crisp_math/engine/analysis_engine.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/curve_questions.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:flutter_test/flutter_test.dart';

final _analysis = AnalysisEngine(CalculatorEngine());

double? y(String f, double x) => NumericFallbackEvaluator.evalNumeric(f, {'x': x});

String read(String s) => readNotation(readNumbers(s).text).trim();

String ask(String s) {
  final call =
      readCurveCall(read(s), ExpressionPreprocessingUtils.detectVariable);
  if (call == null) return 'not read: ${read(s)}';
  return curveAnswer(CalculatorEngine(), call.function, call.what,
      call.variable, call.at);
}

void main() {
  test('range of a function', () {
    const ranges = {
      'x^2': 'y ≥ 0',
      'x^3 - 3*x': 'y ∈ ℝ',
      '1/x': 'y ≠ 0',
      '(x^2-1)/(x-1)': 'y ≠ 2',
      '1/(x^2-4)': 'y ≤ -1/4 ∨ y > 0',
      'sin(x)': '-1 ≤ y ≤ 1',
      '3*sin(x)+2': '-1 ≤ y ≤ 5',
      '1/sin(x)': 'y ≤ -1 ∨ y ≥ 1',
      'tan(x)': 'y ∈ ℝ',
      'e^x': 'y > 0',
      'e^(-x^2)': '0 < y ≤ 1',
      'sqrt(4-x^2)': '0 ≤ y ≤ 2',
      'abs(x-1)+2': 'y ≥ 2',
      'atan(x)': '-pi/2 < y < pi/2',
      'x*ln(x)': 'y ≥ -exp(-1)',
      'x/(x^2+1)': '-1/2 ≤ y ≤ 1/2',
    };
    ranges.forEach((f, r) => expect(_analysis.shape(f).range, r, reason: f));
    // What cannot be told is not said.
    for (final f in const ['x^2*sin(x)', 'floor(x)', 'sin(x)/x']) {
      expect(_analysis.shape(f).range, isNull, reason: f);
    }
  });

  test('asymptotes are what the curve comes close to', () {
    const lines = {
      '1/(x-2)': ['x = 2', 'y = 0'],
      '(x^2+1)/(x-1)': ['x = 1', 'y = x + 1'],
      'sqrt(x^2+1)': ['y = -x', 'y = x'],
      'atan(x)': ['y = -pi/2', 'y = pi/2'],
      'ln(x)': ['x = 0'],
      'e^(-x^2)': ['y = 0'],
      '2^x+3': ['y = 3'],
      'tan(x)': ['x = pi/2 + pi*n'],
      // A gap is no pole, and a line not its own asymptote.
      '(x^2-1)/(x-1)': <String>[],
      '2*x+1': <String>[],
      'abs(x)': <String>[],
      'x^2': <String>[],
      'x*ln(x)': <String>[],
      'sin(x)': <String>[],
    };
    lines.forEach((f, l) {
      expect(_analysis.shape(f).asymptotes, l, reason: f);
      for (final line in l.where((l) => l.startsWith('y = '))) {
        final g = line.substring(4);
        final gaps = [
          for (final x in const [-3000.0, 3000.0])
            if (y(f, x) case final v?) (v - y(g, x)!).abs()
        ];
        expect(gaps.any((d) => d < 1e-2), isTrue, reason: '$f $line');
      }
    });
    expect(_analysis.shape('x+sin(x)').asymptotes, isNull);
  });

  test('symmetry and period', () {
    const kinds = {
      'x^2': (CurveSymmetry.even, null),
      'x^3 - x': (CurveSymmetry.odd, null),
      'x^2 + x': (CurveSymmetry.none, null),
      'cos(x)': (CurveSymmetry.even, '2*pi'),
      'sin(2*x)': (CurveSymmetry.odd, 'pi'),
      'sin(x)^2': (CurveSymmetry.even, 'pi'),
      'sin(x)+cos(2*x)': (CurveSymmetry.none, '2*pi'),
      'sin(pi*x)': (CurveSymmetry.odd, '2'),
      'sin(x/2)+sin(x/3)': (CurveSymmetry.odd, '12*pi'),
      'x+sin(x)': (CurveSymmetry.odd, null),
      // Never quite the same again
      'sin(x)+sin(sqrt(2)*x)': (CurveSymmetry.odd, null),
    };
    kinds.forEach((f, k) {
      final s = _analysis.shape(f);
      expect((s.symmetry, s.period), k, reason: f);
    });
  });

  test('questions in words', () {
    const answers = {
      'range of x^2 - 4x': 'y ≥ -4',
      'Wertebereich von x^2 - 4x': 'y ≥ -4',
      'ensemble image de x^2 - 4x': 'y ≥ -4',
      'recorrido de x^2 - 4x': 'y ≥ -4',
      'Asymptoten von 1/(x-2)': 'x = 2, y = 0',
      'asíntotas de 1/(x - 2)': 'x = 2, y = 0',
      'asymptotes of x^2': 'Error: there are no asymptotes',
      'période de sin(2x)': 'pi',
      'period of x^2': 'Error: nothing repeats',
      'is x^3 even or odd': 'f(-x) = -f(x)',
      'is x^2 + x even or odd': 'f(-x) ≠ ±f(x)',
      'is x^3 odd': 'true',
      'is x^3 even': 'false',
      'domain of tan(x)': 'x ≠ pi/2 + pi*n',
      'domain of 1/sin(x)': 'x ≠ pi*n',
      'range of a*x^2': 'Error: could not be determined',
    };
    answers.forEach((q, a) => expect(ask(q), a, reason: q));
    expect(read('limit of sin(x)/x at 0'), 'limit(sin(x)/x, x, 0)');
  });

  test('equations within limits', () {
    const answers = {
      'sin(x) = 1/2 between 0 and 2pi': 'x = {pi/6, 5*pi/6}',
      'löse cos(2x) = 0 zwischen 0 und pi': 'x = {pi/4, 3*pi/4}',
      'sin(x) = 0 on [0, 2pi)': 'x = {0, pi}',
      'sin(x) = 0 on [0, 2pi]': 'x = {0, pi, 2*pi}',
      'sin(x) = 0, 0 < x < 2pi': 'x = pi',
      'x^2 = 4, x > 0': 'x = 2',
      'x^2 = 4, x > 2': 'x = (no solutions)',
      'x^2 = 4, x >= 2': 'x = 2',
      'solve t^2 - 5t + 6 = 0 for t > 2.5': 't = 3',
      'sin(x) = 1/2, x > 0': 'Error: there is no end of solutions',
    };
    answers.forEach((q, a) => expect(ask(q), a, reason: q));

    // Found by a search: as many as there are, and each of them one
    final found = _analysis.zerosBetween('cos(x) - x/10', 0, 10)!;
    expect(found, hasLength(3));
    for (final z in found) {
      expect(math.cos(z.value) - z.value / 10, closeTo(0, 1e-9));
    }
    for (final s in const [
      'f(x) = x^2 for 0<x<3',
      'x^2 = 4',
      'x + y = 3, x - y = 1',
      'a = 5 in cm',
    ]) {
      expect(read(s), isNot(contains('solvewithin')), reason: s);
    }
  });

  test('highest and lowest on a part of the curve', () {
    const answers = {
      'maximum of sin(x) between 0 and 2': 'x = pi/2, y = 1',
      'maximum of x^3 - 3x on [-3, 3]': 'x = 3, y = 18',
      'Maximum von x^3 - 3x auf [-3, 3]': 'x = 3, y = 18',
      // The end does not belong to it, and nothing comes close to be highest.
      'maximum of x^3 - 3x on [-3, 3)': 'Error: there is no such point',
      'minimum of x^2 for 1 <= x <= 3': 'x = 1, y = 1',
      'minimum of abs(x) on [-1, 2]': 'x = 0, y = 0',
      'extrema of x^3 - 3x on [0, 2]': 'min (1, -2), max (2, 2)',
      'range of x^2 for 0 < x < 3': '0 < y < 9',
      'range of x^2 from -1 to 2': '0 ≤ y ≤ 4',
      // A pole within
      'maximum of 1/x on [-1, 1]': 'Error: could not be determined',
      'roots of x^2 - 2 between 0 and 5': 'x = sqrt(2)',
      'Nullstellen von sin(x) zwischen 0 und 7': 'x = {0, pi, 2*pi}',
    };
    answers.forEach((q, a) => expect(ask(q), a, reason: q));

    // Against all the values in between
    for (final f in const ['x*sin(x)', 'x^3 - 2*x', 'e^(-x)*x^2', 'abs(x-1)*x']) {
      final all = _analysis.candidates(f, '-2', '7')!;
      final heights = [for (final p in all) p.yValue!];
      final seen = [for (var i = 0; i <= 9000; i++) y(f, -2 + i / 1000)!];
      expect(heights.reduce(math.max), closeTo(seen.reduce(math.max), 1e-2));
      expect(heights.reduce(math.min), closeTo(seen.reduce(math.min), 1e-2));
    }
  });

  test('sequences and other short questions', () {
    const read_ = {
      '1, 3, 5, 7, ...': '[9, 11, 13]',
      'next number in 2,4,8,16': '[32, 64, 128]',
      '2, 6, 12, 20, ...': '[30, 42, 56]',
      '1, 1, 2, 3, 5, ...': '[8, 13, 21]',
      '10th term of 3, 7, 11': '3 + (10 - 1)*(4)',
      '8th term of 2,6,18': '(2)*(3)^(8 - 1)',
      '45 with 18% tip': '45 + 18%',
      'is 7 odd': 'mod(7, 2) == 1',
      'range of 3, 5, 8': 'max(3, 5, 8) - min(3, 5, 8)',
      'quadratic formula 1, -3, 2':
          'solve((1)*x^2 + (-3)*x + (2) = 0, x)',
      'hex ff to dec': '0xff to dec',
      '5 miles km': '5 miles to km',
      '12/18 in lowest terms': '12/18',
      "150 lb 5'10 bmi": 'bmi(150 lb, 5 ft 10 in)',
      'distance (1,2) (4,6)': 'sqrt((4 - 1)^2 + (6 - 2)^2)',
      '70 f c': '(70) °F to °C',
    };
    read_.forEach((from, to) => expect(read(from), to, reason: from));
    expect(readNumbers('(1,5) * (2,5)').text, '(1.5) * (2.5)');
    // No plain rule, no answer; and products of units stay.
    for (final s in const ['1, 2, 4, 9, ...', '5 ft lb', '5 kg m']) {
      expect(read(s), s);
    }
    // Nor does one go on that did not ask to: it is a list.
    expect(read('1, 2, 3'), '[1, 2, 3]');
  });
}
