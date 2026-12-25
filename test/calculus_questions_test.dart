import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/improper_integral.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/engine/ode_question.dart';
import 'package:crisp_math/engine/ode_steps.dart';
import 'package:crisp_math/engine/rational_integrator.dart';
import 'package:crisp_math/engine/step_engine.dart';
import 'package:crisp_math/engine/symbolic_integral.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final engine = CalculatorEngine();
  double at(String f, double x) => NumericFallbackEvaluator.evalNumeric(
      f.replaceFirst(RegExp(r' \+ C$'), ''), {'x': x})!;

  group('antiderivatives', () {
    // The slope of every answer is compared with the integrand here as well,
    // at places the integrator does not try.
    for (final f in [
      '1/(1+x^4)', '1/(x^4+3x^2+4)', '(x^3+2x^2+x-1)/(x^4+1)', //
      '1/(2+cos(x))', '1/(1+sin(x))', 'sqrt(x)/(1+x)', '1/(1+sqrt(x))',
      'x*sqrt(x+1)', '1/cos(x)^3', 'sec(x)^2', 'csc(x)', 'sec(x)*tan(x)',
      'exp(-x^2)', 'exp(-x^2+2x)', 'x^2*exp(-x^2)', 'sin(x)/x', 'exp(x)/x',
      '1/ln(x)', 'sin(x^2)', 'cos(3x^2)', '1/(x*(x+1))',
    ]) {
      test(f, () {
        final found = engine.integrate(f, 'x');
        expect(found, isNot(startsWith('Error')));
        final source = f.replaceAllMapped(
            RegExp(r'(\d)(?=x)'), (m) => '${m[1]}*');
        for (final x in [0.37, 1.23, 2.9]) {
          const h = 1e-5;
          final slope = (at(found, x + h) - at(found, x - h)) / (2 * h);
          final wanted = at(source, x);
          expect(slope, closeTo(wanted, 1e-5 * (1 + wanted.abs())),
              reason: '$found at $x');
        }
      });
    }

    test('what has none stays without', () {
      for (final f in ['x^x', 'exp(-x^3)', 'sin(sin(x))', 'sin(x)/(1+x^5)']) {
        expect(SymbolicIntegral.integrate(f, 'x'), isNull, reason: f);
      }
    });
  });

  group('integrals up to infinity', () {
    const known = {
      ('exp(-x^2)', '-oo', 'oo'): 1.7724538509055159,
      ('exp(-x^2)', '0', 'oo'): 0.886226925452758,
      ('exp(-(x-1000)^2)', '-oo', 'oo'): 1.7724538509055159,
      ('sin(x)/x', '0', 'oo'): 1.5707963267948966,
      ('1/(1+x^2)', '-oo', 'oo'): 3.141592653589793,
      ('1/(1+x^4)', '-oo', 'oo'): 2.221441469079183,
      ('1/x^2', '1', 'oo'): 1.0,
      ('1/x^4', '-oo', '-1'): 1 / 3,
      ('x^3/(exp(x)-1)', '0', 'oo'): 6.493939402266829,
      ('x*exp(-x^2)', '-oo', 'oo'): 0.0,
      ('1/(x^2-1)', '2', 'oo'): 0.5493061443340549,
      ('exp(-x)', 'oo', '0'): -1.0,
    };
    known.forEach((question, value) {
      test('$question', () {
        final (f, a, b) = question;
        final found = engine.integrate(f, 'x', a, b);
        expect(double.tryParse(found), closeTo(value, 1e-9), reason: found);
      });
    });

    test('without a finite value there is no number', () {
      for (final (f, a, b) in [
        ('1/x', '1', 'oo'),
        ('1/sqrt(x)', '1', 'oo'),
        ('x', '-oo', 'oo'),
        ('sin(x)', '0', 'oo'),
        ('1/(exp(x)-1)', '0', 'oo'),
      ]) {
        expect(engine.integrate(f, 'x', a, b), ImproperIntegral.diverges,
            reason: f);
      }
      expect(engine.integrate('1/(x^2-1)', 'x', '0', 'oo'),
          contains('divergent pole'));
      // 1/ln(2) and infinity look alike for a very long way.
      for (final f in ['1/(x*ln(x)^2)', '1/(x*ln(x))']) {
        expect(engine.integrate(f, 'x', '2', 'oo'), ImproperIntegral.undecided,
            reason: f);
      }
    });

    test('an antiderivative that jumps at a pole is not trusted', () {
      final found = ImproperIntegral.evaluate('1/(x*ln(x)^2)', 'x', '0.5', 'oo',
          antiderivative: '-1/ln(x)');
      expect(found!.value, isNull);
      expect(ImproperIntegral.evaluate('x', 'x', '0', '1'), isNull);
    });
  });

  group('partial fractions', () {
    const known = {
      '1/(x^2-1)': '1/(2*(x - 1)) - 1/(2*(x + 1))',
      '(3*x+5)/((x-1)^2*(2*x+1))':
          '-7/(9*(x - 1)) + 8/(3*(x - 1)^2) + 14/(9*(2*x + 1))',
      'x^3/(x^2+x-2)': 'x - 1 + 1/(3*(x - 1)) + 8/(3*(x + 2))',
      '(x^2+1)/(x^3+x)': '1/x',
      '1/(x^3+x)': '1/x - x/(x^2 + 1)',
      '1/x + 1/(x+1)': '1/x + 1/(x + 1)',
      '1/(x^4+1)': '1/(x^4 + 1)',
    };
    known.forEach((f, expected) {
      test(f, () {
        final found = RationalIntegrator.partialFractions(engine, f, 'x')!;
        for (final x in [0.3, 2.7, -4.1]) {
          expect(at(found, x), closeTo(at(f, x), 1e-10), reason: found);
        }
        expect(found.split(RegExp(' [+-] ')).length,
            expected.split(RegExp(' [+-] ')).length);
        expect(found, expected);
      });
    });

    test('only of polynomials', () {
      expect(engine.partialFractions('sin(x)', 'x'), startsWith('Error'));
      expect(engine.partialFractions('1/(x-x)', 'x'), startsWith('Error'));
    });

    test('in words', () {
      for (final asked in [
        'partial fractions of 1/(x^2-1)',
        'partial fraction decomposition of 1/(x^2-1)',
        'Partialbruchzerlegung von 1/(x^2-1)',
        'décomposition en éléments simples de 1/(x^2-1)',
        'fracciones parciales de 1/(x^2-1)',
      ]) {
        expect(readNotation(asked), 'apart(1/(x^2-1))', reason: asked);
      }
    });
  });

  group('differential equations', () {
    const known = {
      "y' = 2y": 'y = C1*exp(2x)',
      "dy/dx = 2y, y(0) = 3": 'y = 3*exp(2x)',
      "y'' + y = 0, y(0) = 1, y'(0) = 2": 'y = 2*sin(x) + cos(x)',
      "x'' = -9x": 'x = C1*cos(3t) + C2*sin(3t)',
      "x'' = -9x, x(0) = 1, x'(0) = 0": 'x = cos(3t)',
      'dy/dt = -k*y': 'y = C1*exp(-k*t)',
      'dT/dt = -k*(T-A), T(0) = B': 'T = (B - A)*exp(-k*t) + A',
      'dN/dt = r*N*(1-N/K)': 'N = 1/(C1*exp(-r*t) + 1/K)',
      "y'' + w^2*y = 0": 'y = C1*cos(w*x) + C2*sin(w*x)',
      "x*y' = y": 'y = C1*x',
      "y' = -x/y, y(0) = 5": 'y = sqrt(25 - x^2)',
      "y' = 1+y^2": 'y = tan(C1 + x)',
      "y'' = -g": 'y = -g*x^2/2 + C2*x + C1',
      "y'' + 4y = sin(2x)": 'y = -x*cos(2x)/4 + C1*cos(2x) + C2*sin(2x)',
      "y' = -0.5y, y(0) = 100": 'y = 100*exp(-0.5*x)',
    };
    known.forEach((equation, expected) {
      test(equation, () {
        expect(readNotation(equation), 'dsolve($equation)');
        final found = OdeQuestion.tidy(engine.solveOde(equation));
        Set<String> parts(String s) =>
            s.split(' = ').last.split(RegExp(r' (?=[+-] )')).map((p) =>
                p.replaceFirst('+ ', '')).toSet();
        expect(found.split(' = ').first, expected.split(' = ').first);
        expect(parts(found), parts(expected), reason: found);
      });
    });

    test('what is asked in words and with other ticks', () {
      expect(readNotation("solve y' = 2y"), "dsolve(y' = 2y)");
      expect(readNotation("löse y' = 2y"), "dsolve(y' = 2y)");
      expect(readNotation('y’ = 2y'), 'dsolve(y’ = 2y)');
      expect(engine.solveOde('y’ = 2y'), 'y = C1*exp(2*x)');
      expect(readNotation("dsolve(y' = 2y)"), "dsolve(y' = 2y)");
    });

    test('what is none', () {
      for (final other in ["y'(0) = 2", 'y = 2x', "f'(2)", 'a = 3']) {
        expect(readNotation(other), other);
      }
    });

    test('starting values have to fit', () {
      for (final wrong in [
        "y' = 2y, y(0) = 3, y(1) = 4",
        "y'' + y = 0, y(0) = 1",
        "y'' + y = 0, y(0) = 1, y(pi) = 1",
        "y' = 2y, y = 3",
        "y''' = y",
      ]) {
        expect(engine.solveOde(wrong), startsWith('Error'), reason: wrong);
      }
    });

    test('the steps end with the starting values', () {
      final steps =
          OdeStepEngine.steps(engine, "y'' + y = 0, y(0) = 1, y'(0) = 2")!;
      expect(steps.last.rule, 'Starting values');
      expect(steps.last.after, 'y = 2*sin(x) + cos(x)');
      expect(OdeStepEngine.steps(engine, "y' = 2y, y(0) = 1, y(1) = 1"), isNull);
    });
  });

  group('worked integrals reach the end', () {
    const rules = {
      'x^2*ln(x)': ['Integration by parts', 'Constant multiple', 'Table of integrals'],
      '1/(x*ln(x))': ['u-substitution (u = ln(x))', 'Table of integrals', 'Substitute back'],
      '1/(2+cos(x))': ['u-substitution (t = tan(x/2))', 'Integrate the fraction', 'Substitute back'],
      'x^3/(x^2+1)': ['Partial fraction decomposition', 'Integrate the fraction'],
      'sin(x)^3': ['Products of sines and cosines as a sum'],
      'exp(-x^2)': ['Special function'],
      'atan(x)': ['Integration by parts', 'Integrate the fraction'],
    };
    rules.forEach((f, names) {
      test(f, () {
        final steps = StepEngine.integrate(f, 'x', engine);
        expect([for (final s in steps) s.rule], [...names, 'Result']);
        expect(steps.last.after, endsWith(' + C'));
      });
    });

    test('dropped attempts leave no steps', () {
      final steps = StepEngine.integrate('sin(x)/(1+x^5)', 'x', engine);
      expect([for (final s in steps) s.rule], ['Unevaluated', 'Result']);
    });
  });
}
