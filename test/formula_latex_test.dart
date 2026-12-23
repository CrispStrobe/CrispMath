import 'package:crisp_math/utils/formula_latex.dart';
import 'package:crisp_math/utils/math_display_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';

const drawn = {
  // Powers bind before the fraction bar, and numbers stay whole.
  'x^3/4': r'\frac{x^{3}}{4}',
  'x/2^3': r'\frac{x}{2^{3}}',
  'x^(3/4)': r'x^{\frac{3}{4}}',
  '1.5/2': r'\frac{1.5}{2}',
  '1/2.5': r'\frac{1}{2.5}',
  'x^2.5': r'x^{2.5}',
  'x^-2': r'x^{-2}',
  '2^3^2': r'2^{3^{2}}',
  '2^3!': r'2^{3!}',
  '-2^2': r'-2^{2}',
  '(-2)^2': r'(-2)^{2}',
  '1/2/4': r'\frac{\frac{1}{2}}{4}',
  'a*b/c': r'a\cdot \frac{b}{c}',
  'a/b*c': r'\frac{a}{b}\cdot c',
  'a-b/c': r'a-\frac{b}{c}',
  '2x/3': r'\frac{2x}{3}',
  '(a+b)/(c*(d+1))': r'\frac{a+b}{c\cdot (d+1)}',
  '(x+1)^2/3': r'\frac{(x+1)^{2}}{3}',
  'sin(x)/x': r'\frac{\sin(x)}{x}',
  'sin(x/2)': r'\sin\left(\frac{x}{2}\right)',
  'sqrt((x+1)/2)': r'\sqrt{\frac{x+1}{2}}',
  '(1/2)^2': r'\left(\frac{1}{2}\right)^{2}',
  // Two readings: as typed.
  '1/2x': '1/2x',
  '6/2(1+2)': '6/2(1+2)',
  '100 km/h to m/s': r'\frac{100~km}{h}~to~\frac{m}{s}',
  // Words, units and names.
  'foot': 'foot',
  '7 mod 3': r'7 \bmod 3',
  '20% of 150': r'20\%~of~150',
  '5 in': '5~in',
  'x_1+speed_of_light': r'x_{1}+\mathrm{speed\_of\_light}',
  '0xFF to bin': r'\mathrm{0xFF}~to~bin',
  '1.5e-3*2': r'1.5\mathrm{e}-3\cdot 2',
  '2exp(x)': r'2\exp(x)',
  'integrate(x^2,(x,0,1))': r'\int_{0}^{1} x^{2}\,dx',
  'integrate(x+1,x)': r'\int (x+1)\,dx',
  'solve(x^2=4, x)': r'solve(x^{2}=4,\,x)',
  'x<=2': r'x\le 2',
};

void main() {
  for (final MapEntry(:key, :value) in drawn.entries) {
    test('draws $key', () => expect(formulaLatex(key), value));
  }

  test('what it cannot read is left alone', () {
    for (final source in ['', '2+', '(1', '1)', r'\sin(x)', 'a "b"', '*2']) {
      expect(formulaLatex(source), isNull, reason: source);
    }
    // No half of a number becomes a fraction then either.
    expect(MathDisplayUtils.toHistoryDisplayLatex('1.5/2 + "a"'),
        isNot(contains(r'\frac')));
    expect(MathDisplayUtils.toHistoryDisplayLatex('foot"'), isNot(contains('infty')));
    expect(formulaLatex('${'(' * 500}1${')' * 500}'), isNull);
  });

  testWidgets('the renderer accepts every formula', (tester) async {
    final failed = <String>[];
    await tester.pumpWidget(MaterialApp(
        home: FittedBox(
            child: Column(children: [
      for (final latex in drawn.values)
        Math.tex(latex, onErrorFallback: (error) {
          failed.add('$latex: ${error.message}');
          return const SizedBox();
        }),
    ]))));
    expect(failed, isEmpty);
  });
}
