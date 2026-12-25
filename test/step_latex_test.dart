import 'dart:io';

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/ode_steps.dart';
import 'package:crisp_math/engine/step_engine.dart';
import 'package:crisp_math/localization/step_rules.dart';
import 'package:crisp_math/utils/step_latex.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the notation of the step engine is drawn', () {
    for (final (source, latex) in [
      ('d/dx[x*sin(x)]', r'\frac{d}{dx}\left[x\cdot \sin(x)\right]'),
      (
        'd/dx[x]·(sin(x)) + x·d/dx[sin(x)]',
        r'\frac{d}{dx}\left[x\right]\cdot \sin(x)+x\cdot '
            r'\frac{d}{dx}\left[\sin(x)\right]'
      ),
      ('+d/dx[x^2] +d/dx[1]',
          r'\frac{d}{dx}\left[x^{2}\right]+\frac{d}{dx}\left[1\right]'),
      ('∫ x^2 dx', r'\int x^{2}\,dx'),
      ('∫ (x+1)*2 + 3 dx', r'\int \left((x+1)\cdot 2+3\right)\,dx'),
      ('-∫ cos(x) dx', r'-\int \cos(x)\,dx'),
      ('(x)^(3)/(3) + C', r'\frac{x^{3}}{3}+C'),
      ('2·x + (-4) = 0', r'2\,x-4=0'),
      ('x·(-cos(x)) - (-(sin(x))) + C', r'x\cdot (-\cos(x))+\sin(x)+C'),
      ('x = {2, 3}', r'x=2,\,x=3'),
      ('x = 2  or  x = 3', r'x=2,\,x=3'),
      ("y'' + y = 0", "y''+y=0"),
    ]) {
      expect(stepLatex(source)?.replaceAll(RegExp(r' +'), ' '), latex,
          reason: source);
    }
  });

  test('brackets that mean something stay', () {
    expect(stepLatex('2·(x + 1)'), contains('(x+1)'));
    expect(stepLatex('x - (-1)^2'), contains('(-1)'));
    expect(stepLatex('(-1)^2'), contains('(-1)'));
    expect(stepLatex('sin(x)^2'), contains(r'\sin(x)'));
    expect(stepLatex('(sin(x))^2'), contains(r'(\sin(x))'));
    expect(stepLatex('f(2)·(3)'), contains('f(2)'));
    expect(stepLatex('2 - (x - 1)'), contains('(x-1)'));
    expect(stepLatex('2·(-3)'), contains('(-3)'));
    expect(stepLatex('5 + (-x)^2'), contains('(-x)'));
    expect(stepLatex('(x)(3)'), contains('(x)'));
  });

  test('a sentence is no formula', () {
    expect(stepLatex('Divide leading terms at each step'), isNull);
    expect(stepLatex('Error: differentiate requires native library'), isNull);
    expect(stepLatex(''), isNull);
  });

  test('every step of the engine is drawn, and so is its rule', () {
    final engine = CalculatorEngine();
    final steps = <MathStep>[
      for (final f in ['x*sin(x)', 'x^2/(x+1)', 'exp(2*x)', 'sqrt(x^2+1)'])
        ...StepEngine.differentiate(f, 'x', engine),
      for (final f in [
        'x^2', 'x*sin(x)', '1/(x^2-1)', 'sin(x)+2*x', 'ln(x)', '1/x' //
      ])
        ...StepEngine.integrate(f, 'x', engine),
      for (final f in ['2*x+3=7', 'x^2-5*x+6=0', '2*x^2=8'])
        ...StepEngine.solve(f, 'x', engine),
      for (final f in ["y' = 2*y", "y'' + y = 0"])
        ...?OdeStepEngine.steps(engine, f),
    ];
    expect(steps.length, greaterThan(50));
    final missed = <String>{
      for (final s in steps) ...[
        // What needs the native library is not there in this test.
        for (final side in [s.before, s.after])
          if (!side.contains('Error') &&
              (stepLatex(side) == null || !_parses(stepLatex(side)!)))
            side,
        if (s.formula.isNotEmpty &&
            (s.formula.contains(r'$') || !_parses(s.formula)))
          s.formula,
      ]
    };
    expect(missed, isEmpty);
  });

  test('every rule has a name in every language', () {
    // The rules as they stand in the source, so that a new one is noticed.
    final source = File('lib/engine/step_engine.dart').readAsStringSync() +
        File('lib/engine/ode_steps.dart').readAsStringSync();
    final rules = {
      for (final m in RegExp("(?:rule|impleRuleName|ruleName): '([^'\$]+)'")
          .allMatches(source))
        m[1]!
    }..remove('Result');
    expect(rules.length, greaterThan(50));
    for (final language in ['de', 'fr', 'es']) {
      expect({
        for (final r in rules)
          if (stepRuleName(r, language) == r) r
      }, isEmpty, reason: language);
    }
    expect(stepRuleName('Chain rule (Derivative of exp)', 'de'),
        'Kettenregel (Ableitung von exp)');
    expect(stepRuleName('Linear u-substitution (antiderivative of sin)', 'fr'),
        'Substitution linéaire (Primitive de sin)');
    expect(stepRuleName('Product rule', 'en'), 'Product rule');
    expect(stepRuleName('Something new', 'de'), 'Something new');
  });
}

bool _parses(String latex) => Math.tex(latex).parseError == null;
