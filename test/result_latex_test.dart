import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
import 'package:crisp_math/utils/result_latex.dart';
import 'package:crisp_math/utils/result_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String tidy(String s) =>
      ExpressionPreprocessingUtils.normalizeComplexResult(s);

  test('solutions in order and in lowest form', () {
    expect(tidy('x = {3, 2}'), 'x = {2, 3}');
    expect(tidy('x = {5/4 + 1/4*sqrt(17), 5/4 - 1/4*sqrt(17)}'),
        'x = {(5 - sqrt(17))/4, (5 + sqrt(17))/4}');
    expect(tidy('x = {-1 + 1/2*I*sqrt(12), 2, -1 - 1/2*I*sqrt(12)}'),
        'x = {2, -1 + i*sqrt(3), -1 - i*sqrt(3)}');
    expect(tidy('x = pi/6 + 2*pi*n'), 'x = pi/6 + 2*pi*n');
  });

  test('a natural logarithm says so', () {
    // `log` alone could be either base.
    expect(tidy('1/2*log(x - 1) + C'), 'ln(x - 1)/2 + C');
  });

  test('algebra is drawn', () {
    expect(resultLatex('x³*ln(x)/3 - x³/9 + C'),
        r'\frac{x^{3}\,\ln(x)}{3}-\frac{x^{3}}{9}+C');
    expect(resultLatex('x = {-sqrt(2), sqrt(2)}'),
        r'x_{1}=-\sqrt{2},\quad x_{2}=\sqrt{2}');
    expect(resultLatex('x = pi/2 + pi*n'),
        contains(r'(n\in\mathbb{Z})'));
    expect(resultLatex('x ≈ {-5.2, 5.2, …}'),
        r'x\approx -5.2,\quad x\approx 5.2,\quad \ldots');
    expect(resultLatex('x < -2 ∨ x > 2'), r'x<-2\;\lor\;x>2');
    expect(resultLatex('ln(abs(x)) + C'), r'\ln\left|x\right|+C');
    expect(resultLatex('2^3*3^2*5'), isNotNull);
  });

  test('systems and eigenvectors', () {
    expect(resultLatex('(x, y) = {(3, 4), (4, 3)}'),
        r'\left(x_{1},y_{1}\right)=\left(3,\,4\right),\quad \left(x_{2},y_{2}\right)=\left(4,\,3\right)');
    expect(resultLatex('λ_1 = 3, v_1 = [1, 1]; λ_2 = 1, v_2 = [-1, 1]'),
        allOf(contains(r'\lambda_{2}=1'), contains(r'\begin{pmatrix}-1 \\ 1\end{pmatrix}')));
  });

  test('a decimal comma is one number, not two', () {
    const style = ResultStyle(decimalComma: true);
    expect(resultLatex('x ≈ 0.739', show: (s) => style.show(style.format(s))),
        r'x\approx 0{,}739');
  });

  test('quantities, dates and words stay text', () {
    for (final text in [
      '5 km', '9.81 m/s²', '2.5 kW*h', '2026-12-24', 'Thursday', '0xFF', //
      '3.14', '1/2', '-5', 'true', '10 USD', 'speed*time', '5 ft + 3 in',
      '1.5e-7'
    ]) {
      expect(resultLatex(text), isNull, reason: text);
    }
  });

  test('exact irrational solutions get their decimals', () {
    const style = ResultStyle();
    expect(approximateLine('x = {-sqrt(2), sqrt(2)}', style),
        '≈ -1.4142136, 1.4142136');
    expect(approximateLine('x = ln(3)', style), '≈ 1.0986123');
    expect(approximateLine('x = {2, 3}', style), isNull);
    expect(approximateLine('sin(x)/2', style), isNull);
    expect(approximateLine('x = pi*n', style), isNull);
  });

  test('a long sum breaks before a sign, never inside a group', () {
    const sum = r'x^{4}+4x^{3}y-\left(a+b+c\right)+y^{4}+8x^{3}-24';
    final lines = latexLines(sum, 12);
    expect(lines.length, greaterThan(2));
    expect(lines.skip(1), everyElement(matches(r'^\{\}[+-]')));
    expect(lines.map((l) => l.replaceFirst('{}', '')).join(), sum);
    expect(lines.any((l) => l.contains(r'\left(a+b+c\right)')), isTrue);
    expect(latexLines(sum, 500), [sum]);
    const pair = r'\lambda_{1}=1,\;\;v_{1}=\begin{pmatrix}-1 \\ 1\end{pmatrix}';
    expect(latexLines('$pair\\quad $pair', 5), [pair, pair]);
    // The sign of a value is no place to break.
    expect(latexLines(r'x\approx -5,\quad x\approx -7', 8),
        [r'x\approx -5,', r'x\approx -7']);
  });

  test('points are drawn, and say what they are', () {
    expect(resultLatex('max (-1, 2), min (1, -2)'),
        r'\text{max }\left(-1,\,2\right),\quad \text{min }\left(1,\,-2\right)');
    expect(resultLatex('max (pi/2, 1), …'), endsWith(r'\ldots'));
    expect(resultLatex('(0, 0), (2, 4)'),
        r'\left(0,\,0\right),\quad \left(2,\,4\right)');
    for (final s in const ['x = 2', 'min (2, -3)', '(0, 0), (2, 4)', '1 < x ≤ 2']) {
      expect(speaksForItself(s), isTrue, reason: s);
    }
    for (final s in const ['(x - 2)^2 - 5', '(1 + x)*(2 - x)', '3', 'max(1, 2)*3']) {
      expect(speaksForItself(s), isFalse, reason: s);
    }
  });

  test('words, times and lengths are no formulas', () {
    for (final s in ['forty-five', 'twelve thousand', 'zwölf', '5:41 min/km', '5 ft + 8.9 in', 'sunrise']) {
      expect(isPlainText(s), isTrue, reason: s);
    }
    for (final s in ['x + y', 'x', 'pi', 'theta', '2 - x', 'sin(x)', '5:4', 'x = 3', 'a b']) {
      expect(isPlainText(s), isFalse, reason: s);
    }
  });
}
