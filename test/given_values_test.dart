import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:crisp_math/engine/graph_shapes.dart';
import 'package:crisp_math/utils/formula_latex.dart';
import 'package:crisp_math/utils/given_values.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/result_latex.dart';
import 'package:crisp_math/utils/result_style.dart';
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:crisp_math/utils/written_names.dart';
import 'package:flutter_test/flutter_test.dart';

String ask(String s) => ExtendedCalculator.evaluate(readNotation(s)).text;

void main() {
  test('a divisor in brackets keeps its unit below the line', () {
    // Was `0.1 cm`: the brackets were not looked at.
    expect(ask('1/(10 cm)'), '0.1 cm^-1');
    expect(ask('2/(10 cm)*(5 cm)'), '1');
    expect(ask('1/(1/(10 cm) + 1/(20 cm))'), startsWith('6.66666666667 cm'));
    expect(ask('1/(1/(10 cm) + 1/(20 cm))'), isNot(contains('^')));
    expect(ask('1/(2 Hz)'), '0.5 s');
    // Without them it is a fraction with a unit, as on a ruler.
    expect(ask('1/2 in'), '0.5 in');
    expect(ask('1/2 cup + 1/4 cup'), '0.75 cup');
    expect(ask('100 km / 2 h'), '50 km/h');
  });

  group('a formula with its values', () {
    const answers = {
      'F = m a, m = 5 kg, a = 2 m/s^2': '10 N',
      'F = ma, m = 5 kg, a = 2 m/s^2': '10 N',
      'V = I R, V = 12 V, R = 4 Ω': '3 A',
      'V = IR; V = 12 V; I = 3 A': '4 Ω',
      'E = mc^2 with m = 1 g': '8.98755178737e+13 J',
      'E = 1/2 m v^2, E = 100 J, m = 2 kg': '10 m/s',
      'T = 2 pi sqrt(L/g), T = 2 s': '0.993621385566 m',
      's = v t where v = 50 km/h and t = 30 min': '25 km',
      'A = pi r^2, A = 50 cm^2': '3.98942280401 cm',
      '1/f = 1/a + 1/b, a = 10 cm, b = 20 cm': '6.66666666667 cm',
    };
    answers.forEach((question, answer) =>
        test(question, () => expect(ask(question), answer)));
    test('others are left alone', () {
      for (final s in [
        'x + y = 10, x - y = 2', // a system
        'V = 4/3 pi r^3, r = 5', // stays exact
        'F = m a, m = 5 kg', // a is missing
        'a = 5 kg, b = 3 kg',
        'F = m a, m = 5 kg, a = 2 m/s^2, b = 1 m, q = r',
        'price = 80 €',
      ]) {
        expect(readGivenValues(s), isNull, reason: s);
      }
    });
    test('units that do not fit give no answer', () {
      expect(readGivenValues('s = v + t, v = 50 km/h, t = 30 min'), isNull);
    });
  });

  group('quantities by name', () {
    const answers = {
      'kinetic energy 5 kg 10 m/s': '250 J',
      'kinetic energy of a 5 kg car at 10 m/s': '250 J',
      'potential energy 5 kg 10 m': '490.3325 J',
      'density 500 g / 200 cm^3': '2.5 g/cm³',
      'Dichte von 500 g und 200 cm^3': '2.5 g/cm³',
      'power 230 V 10 A': '2300 W',
      'force 5 kg 3 m/s^2': '15 N',
      'time 100 km at 50 km/h': '2 h',
      'pressure 100 N 2 m^2': '50 Pa',
      'half life 5 years 100 g after 12 years': '18.9464570814 g',
      'first 10 primes': '[2, 3, 5, 7, 11, 13, 17, 19, 23, 29]',
      'primes between 10 and 20': '[11, 13, 17, 19]',
      'arithmetic sequence 3, 7, 11': '[15, 19, 23]',
      'is 144 a perfect square': 'true',
      'is 145 a perfect square': 'false',
      'is 28 perfect': 'true',
      'roman numeral 2024': 'MMXXIV',
    };
    answers.forEach((question, answer) =>
        test(question, () => expect(ask(question), answer)));
    test('normal cdf 1.96',
        () => expect(ask('normal cdf 1.96'), startsWith('0.97500210485')));
    test('the wrong units are no answer', () {
      expect(readNotation('kinetic energy 5 kg 10 s'), contains('kinetic'));
      expect(readNotation('3 square'), '3 square');
    });
  });

  group('trigonometry in degrees', () {
    String solve(String s) {
      final m = RegExp(r'^(?:solve\()?(.*?)(?:, (\w+)\))?$').firstMatch(readNotation(s))!;
      return CalculatorEngine().solve(m[1]!, m[2] ?? 'x');
    }

    test('solutions are degrees', () {
      expect(solve('sin(x) = 1/2 in degrees'), 'x = {30 + 360*n, 150 + 360*n}');
      expect(solve('tan(x°) = 1'), 'x = 45 + 180*n');
      expect(solve('cos(θ) = 1/2 in degrees'), 'theta = {-60 + 360*n, 60 + 360*n}');
      expect(solve('sin(x) = 0.3 in degrees'),
          'x ≈ {17.45760312 + 360*n, 162.5423969 + 360*n}');
      expect(solve('sin(x) = 1/2'), contains('pi/6'));
    });
    test('a calculator set to degrees', () {
      expect(trigInDegrees('sin(x) = 1/2', always: true), 'sin((x)*pi/180) = 1/2');
      expect(trigInDegrees('f(x) = sin(x)', always: true), isNull);
      expect(trigInDegrees('y = sin(x)', always: true), isNull);
      expect(trigInDegrees('sin(x) = 1/2'), isNull);
    });
    test('Greek and solve for', () {
      expect(readNotation('sin theta = 0.5'), 'solve(sin(theta) = 0.5, theta)');
      expect(readNotation('solve for r: A = pi r^2'), 'solve(A = pi r^2, r)');
      expect(asksToSolve('Rent: 12 = x'), isFalse);
      expect(readNotation('sin(30°) = x'), 'sin(30°)');
    });
  });

  test('values of names in sentences', () {
    const values = {'price': '80 EUR', 'start': '2027-03-01'};
    String say(String s) => ask(withValues(s, values));
    expect(say('price with 19% tax'), '95.2 EUR');
    expect(say('triple price'), '240 EUR');
    expect(say('half price'), '40 EUR');
    expect(ask('tripleProduct([1,0,0],[0,1,0],[0,0,1])'), '1');
  });

  test('amounts with words before them, and savings', () {
    bool known(String w) => const {'price', 'sin'}.contains(w);
    expect(withoutAmountLabel('gas 45 L * 1.75 €/L', known), '45 L * 1.75 €/L');
    expect(withoutAmountLabel('lunch 12.50 €', known), '12.50 €');
    // Nothing says that these are amounts, and those words mean something.
    for (final s in ['foo 3', 'price 3 €', 'sin 3 cm', 'half 80 €']) {
      expect(withoutAmountLabel(s, known), isNull, reason: s);
    }
    expect(ask('45 L at 1.75 €/L'), '78.75 EUR');
    expect(ask('save 100 monthly for 10 years at 5%'), '15528.23');
    expect(ask('how much is 15% of 80'), '12');
    expect(writtenDefinition('volume of a cylinder r=3 h=5'), isNull);
    expect(writtenDefinition('monthly rent = 950'), isNotNull);
  });

  test('graphs with a range and several conditions in words', () {
    String stored(String s) => GraphExpression.stored(s);
    expect(stored('sin x from 0 to pi'), 'sin(x) {0 <= x <= pi}');
    expect(stored('x^2 von -1 bis 2'), 'x^2 {-1 <= x <= 2}');
    expect(stored('(cos t, sin t) from 0 to pi'), '(cos t, sin t) {0 <= t <= pi}');
    expect(stored('y < x^2 and y < 4'), 'y < x^2, y < 4');
    expect(GraphExpression.read('y < x^2 and y < 4').conditions, hasLength(2));
    // `2 or x` is no product, and hell no place on the axis.
    for (final s in ['2 or x', 'x > 1 or 2', 'r = 2 {t < 1 or t > 2}', 'x^2 from hell']) {
      expect(GraphExpression.read(s).problem, GraphProblem.unknownWords, reason: s);
    }
  });

  test('one condition or another in the graph', () {
    GraphShape area(String s) => graphShape(GraphExpression.read(s),
        xMin: -10, xMax: 10, yMin: -10, yMax: 10);
    // The share of the picture that is filled.
    double share(String s) => area(s).areas.fold(0.0, (sum, polygon) {
          var twice = 0.0;
          for (var i = 0; i < polygon.length; i++) {
            final a = polygon[i], b = polygon[(i + 1) % polygon.length];
            twice += a.x * b.y - b.x * a.y;
          }
          return sum + twice.abs() / 2 / 400;
        });
    expect(share('x < 2 or x > 3'), closeTo(0.95, 0.005));
    expect(share('x < 2 and x > 3'), 0);
    expect(share('x > 0 or y > 0'), closeTo(0.75, 0.005));
    // `and` binds tighter, a comma is for all.
    expect(share('y < -5 or y > 5 and x > 0'), closeTo(0.375, 0.005));
    expect(share('y < -5 or y > 5, x > 0'), closeTo(0.25, 0.005));
    // Left of zero the root has no value, and the other half is still there.
    expect(share('y < sqrt(x) - 100 or y > 0'), closeTo(0.5, 0.005));
    expect(GraphExpression.stored('x<2 || x>3'), 'x < 2 or x > 3');
    expect(GraphExpression.stored('y > x oder y < -x'), 'y > x or y < -x');

    final f = graphFunction(GraphExpression.read('x^2 for x < 1 or x > 2'));
    expect([for (final x in [0.5, 1.5, 3.0]) f(x)], [0.25, null, 9]);
    // Was kept with t in its range, which became a slider.
    final named = GraphExpression.stored('f(t) = t^2 for t < 1');
    expect(named, 'x^2 {x < 1}');
    expect(GraphExpression.read(named).parameters, isEmpty);
    expect(GraphExpression.read('x < a or x > 3').parameters, ['a']);
    expect(
        GraphExpression.read('x < a or x > 3').withValues({'a': 2}).conditions.single.text,
        'x < (2.0) or 3 < x');
  });

  test('Greek letters and exponents of units for the eye', () {
    expect(formulaLatex('r = 2 cos(3 theta)'), contains(r'\theta'));
    expect(formulaLatex('gamma(5)'), r'\Gamma(5)');
    expect(resultLatex('theta = {30 + 360n, 150 + 360n}'),
        allOf(contains(r'{\theta}=30'), contains(r'\mathbb{Z}')));
    expect(resultLatex('x = 2m'), isNot(contains(r'\mathbb{Z}')));
    const style = ResultStyle();
    expect(style.show('0.1 cm^-1'), '0.1 cm⁻¹');
    expect(style.show('x^2 + 1'), 'x^2 + 1');
  });
}
