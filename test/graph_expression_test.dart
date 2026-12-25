import 'dart:math' as math;

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/graph_inspection.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:crisp_math/engine/graph_shapes.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
import 'package:flutter_test/flutter_test.dart';

GraphSamples sample(List<String> functions,
        {List<Map<String, double>>? parameters, bool coarse = false}) =>
    GraphSamples.fromJson(sampleGraph({
      'functions': functions,
      'parameters': parameters,
      'width': 600,
      'scale': 1.0,
      'xMin': -10,
      'xMax': 10,
      'yMin': -8,
      'yMax': 8,
      'coarse': coarse,
      'annotations': false,
    }).toJson());

GraphShape shape(String text, [Map<String, double> parameters = const {}]) =>
    sample([text], parameters: [parameters]).shapes.single;

double area(GraphShape shape) => shape.areas.fold(0, (sum, polygon) {
      var twice = 0.0;
      for (var i = 0; i < polygon.length; i++) {
        final a = polygon[i], b = polygon[(i + 1) % polygon.length];
        twice += a.x * b.y - b.x * a.y;
      }
      return sum + twice.abs() / 2;
    });

double length(GraphShape shape) => shape.lines.fold(0, (sum, line) {
      for (var i = 1; i < line.length; i++) {
        sum += math.sqrt(math.pow(line[i].x - line[i - 1].x, 2) +
            math.pow(line[i].y - line[i - 1].y, 2));
      }
      return sum;
    });

void main() {
  group('functions of x', () {
    void same(String typed, double Function(double) f, {double at = 1.7}) =>
        test(typed, () {
          final read = GraphExpression.read(typed);
          expect(read.problem, isNull);
          expect(read.kind, GraphKind.function);
          expect(read.parameters, isEmpty);
          expect(
              NumericFallbackEvaluator.compile(read.parts.single)!
                  .evaluate({'x': at}),
              closeTo(f(at), 1e-12));
        });

    same('y = 2x + 1', (x) => 2 * x + 1);
    same('y=2x+1', (x) => 2 * x + 1);
    same('f(x) = x^3 - 3x', (x) => x * x * x - 3 * x);
    same("f'(x) = 2x", (x) => 2 * x);
    same('f(t) = t^2', (x) => x * x);
    same('t^2', (x) => x * x);
    same('x²', (x) => x * x);
    same('3x²+2x-1', (x) => 3 * x * x + 2 * x - 1);
    same('y=e^x', math.exp);
    same('x^-2', (x) => 1 / x / x);
    same('√x', math.sqrt);
    same('√(x+1)', (x) => math.sqrt(x + 1));
    same('sin x', math.sin);
    same('sinx', math.sin);
    same('sin 2x', (x) => math.sin(2 * x));
    same('3 sin x + 1', (x) => 3 * math.sin(x) + 1);
    same('sin²(x)', (x) => math.pow(math.sin(x), 2).toDouble());
    same('sin^2(x)', (x) => math.pow(math.sin(x), 2).toDouble());
    same('sin^-1(x)', math.asin, at: 0.4);
    same('sin(sin x)', (x) => math.sin(math.sin(x)));
    same('x(x-1)', (x) => x * (x - 1));
    same('2x(x+1)', (x) => 2 * x * (x + 1));
    same('xe^x', (x) => x * math.exp(x));
    same('|x-2|', (x) => (x - 2).abs());
    same('half of x', (x) => x / 2);
    same('square root of x', math.sqrt);
    same('d/dx x^2', (x) => 2 * x);
    same('2,5x', (x) => 2.5 * x);
    same('max(x, 2)', (x) => math.max(x, 2));
    same('mod(x, 3)', (x) => 2, at: -1);
    same('cot x', (x) => 1 / math.tan(x));
  });

  test('a single remainder is not rounded', () {
    expect(NumericFallbackEvaluator.evalNumeric('mod(10^20 + 1, 7)'), isNull);
    expect(NumericFallbackEvaluator.evalNumeric('max(2, 3)'), isNull);
  });

  test('letters without a value get a slider, names of the plot do not', () {
    List<String> of(String s) => GraphExpression.read(s).parameters;
    expect(of('ax^2+bx+c'), ['a', 'b', 'c']);
    expect(of('y = mx + b'), ['b', 'm']);
    expect(of('a(x-1)^2'), ['a']);
    expect(of('speed*x'), ['speed']);
    expect(of('x^2 + y^2 = r^2'), ['r']);
    expect(of('r = a*cos(t)'), ['a']);
    expect(of('y > m x'), ['m']);
    expect(of('(a, 2)'), ['a']);
    expect(of('x^2 {x < a}'), ['a']);
    for (final s in ['y = 2x', 'x^2 + y^2 = 4', 'r = t', '(cos(t), sin(t))']) {
      expect(of(s), isEmpty, reason: s);
    }
  });

  test('says what it does not understand', () {
    GraphProblem? of(String s) => GraphExpression.read(s).problem;
    expect(of('hello world'), GraphProblem.unknownWords);
    expect(GraphExpression.read('hello world').words, ['hello', 'world']);
    expect(of('hello'), GraphProblem.unknownWords);
    expect(of('a = 3'), GraphProblem.noVariable);
    expect(of('2 < 3'), GraphProblem.noVariable);
    for (final s in ['x =', 'f(x) = ', 'x = 1 = y', 'x^2 {x>0', '1/(x-', '(x, 2)']) {
      expect(of(s), GraphProblem.unreadable, reason: s);
    }
    // Something is missing in between. These were empty plots.
    for (final s in ['*x', 'y = *x', 'x*/2', 'sin()', '()', '(1,)', 'x,', 'x..2', '<x']) {
      expect(of(s), GraphProblem.unreadable, reason: s);
    }
    for (final s in ['-x', '+x', 'x*-2', 'x^-2', '.5x', '2.*x', '(-1,-2)', 'x**2', 'x => 2']) {
      expect(of(s), isNull, reason: s);
    }
    for (final s in ['5', 'a', 'x']) {
      expect(of(s), isNull, reason: s);
    }
  });

  test('a slot keeps the formula of a function and the rest as an equation', () {
    for (final (typed, kept) in [
      ('x^2 - 2', 'x^2 - 2'),
      ('y = 2x + 1', '2x + 1'),
      ('f(x)=x^2', 'x^2'),
      ('sin x', 'sin(x)'),
      ('x^2+y^2=25', 'x^2+y^2 = 25'),
      ('y>x', 'y > x'),
      ('x^2 for 0<x<3', 'x^2 {0 < x < 3}'),
      ('(3, 4)', '(3, 4)'),
      ('hello world', 'hello world'),
    ]) {
      expect(GraphExpression.stored(typed), kept);
      // Kept once more it is the same.
      expect(GraphExpression.stored(kept), kept);
    }
    expect(GraphExpression.bodyOf('y = 2x + 1'), '2x + 1');
    expect(GraphExpression.bodyOf('x^2 {x > 0}'), 'x^2');
    for (final s in ['', 'x^2 + y^2 = 25', 'y > x', '(3, 4)', 'hello world']) {
      expect(GraphExpression.bodyOf(s), isNull, reason: s);
    }
  });

  group('shapes', () {
    test('a circle has its radius everywhere and its length', () {
      final circle = shape('x^2 + y^2 = 25');
      expect(circle.lines, hasLength(1));
      for (final p in circle.lines.single) {
        expect(math.sqrt(p.x * p.x + p.y * p.y), closeTo(5, 0.002));
      }
      expect(length(circle), closeTo(10 * math.pi, 0.02));
      expect(circle.areas, isEmpty);
    });

    test('a slider changes it', () {
      expect(length(shape('x^2 + y^2 = r^2', {'r': 3})),
          closeTo(6 * math.pi, 0.02));
      expect(length(shape('x^2 + y^2 = r^2')), closeTo(2 * math.pi, 0.02));
    });

    test('a vertical line', () {
      final line = shape('x = 3').lines.single;
      expect(line.every((p) => (p.x - 3).abs() < 1e-9), isTrue);
      expect(length(shape('x = 3')), closeTo(16, 1e-6));
    });

    test('a pole is no line', () {
      for (final s in ['x*y = 1', 'y^3 = 1/x']) {
        for (final line in shape(s).lines) {
          expect(line.every((p) => p.x.abs() > 1e-3), isTrue, reason: s);
        }
      }
    });

    test('a half plane, a disc and a band have their area', () {
      expect(area(shape('y > x')), closeTo(160, 0.2));
      expect(area(shape('x² + y² ≤ 9')), closeTo(9 * math.pi, 0.02));
      expect(area(shape('1 < y < 3')), closeTo(40, 0.01));
      expect(area(shape('y < 2 {x > 4}')), closeTo(60, 0.01));
      // Not the other side
      expect(area(shape('x^2 + y^2 >= 9')), closeTo(320 - 9 * math.pi, 0.02));
      for (final polygon in shape('y > x').areas) {
        expect(polygon.every((p) => p.y >= p.x - 1e-9), isTrue);
      }
    });

    test('an edge that does not belong to the area is dashed', () {
      expect(shape('y > x').dashed, isTrue);
      expect(shape('y >= x').dashed, isFalse);
    });

    test('points', () {
      final points = shape('(3, 4)').points;
      expect(points, [(x: 3.0, y: 4.0)]);
      expect(shape('A = (1, 2)').points, [(x: 1.0, y: 2.0)]);
      expect(shape('(1,2), (3,4)').points, hasLength(2));
      expect(shape('(a, 2)', {'a': 7}).points, [(x: 7.0, y: 2.0)]);
    });

    test('curves with a parameter', () {
      expect(length(shape('(cos(t), sin(t))')), closeTo(2 * math.pi, 1e-3));
      expect(length(shape('(cos(t), sin(t)) {0<t<pi}')), closeTo(math.pi, 1e-3));
      final circle = shape('r = 2cos(t)');
      for (final p in circle.lines.expand((l) => l)) {
        expect(math.pow(p.x - 1, 2) + p.y * p.y, closeTo(1, 1e-9));
      }
      for (final p in shape('θ = π/4').lines.single) {
        expect(p.y, closeTo(p.x, 1e-9));
      }
    });

    test('a function has none, and what is out of view neither', () {
      expect(shape('x^2').isEmpty, isTrue);
      expect(sample(['x^2']).isBlank(0), isFalse);
      expect(shape('x^2 + y^2 = 1000000').isEmpty, isTrue);
      expect(shape('(30, 40)').isEmpty, isTrue);
      expect(shape('(30 + cos(t), 40 + sin(t))').isEmpty, isTrue);
      expect(shape('x^2 + y^2 = -1').isEmpty, isTrue);
      expect(sample(['x^2 + y^2 = -1']).isBlank(0), isTrue);
    });

    test('a quick view while the plot moves is close', () {
      final quick = sample(['x^2 + y^2 = 25'], coarse: true).shapes.single;
      expect(length(quick), closeTo(10 * math.pi, 0.2));
    });
  });

  test('a range limits a function', () {
    final curve = sample(['x^2 {0 < x < 2}']).curves.single;
    final seen = [for (final p in curve) if (p.ok) p];
    expect(seen, isNotEmpty);
    expect(seen.every((p) => p.x >= 0 && p.x <= 2), isTrue);
    expect(seen.last.x, greaterThan(1.9));
    // It may name y as well.
    final low = sample(['x^2 {y < 4}']).curves.single.where((p) => p.ok);
    expect(low.every((p) => p.x.abs() <= 2.0001), isTrue);
    expect(low.length, greaterThan(50));
  });

  test('slots of every kind keep their place', () {
    final all = sample(['x', 'x = 3', 'y = 2x', '(1, 1)']);
    expect(all.curves.map((c) => c.isNotEmpty), [true, false, true, false]);
    expect(all.shapes.map((s) => s.isEmpty), [true, false, true, false]);
  });

  test('a table and Y1 read the function out of an equation', () {
    final rows = sampleGraphValues({
      'expression': 'y = x^2 {x > 0}',
      'xs': [-1, 2],
    });
    expect(rows, [
      [-1.0, null],
      [2.0, 4.0]
    ]);
    final state = AppState();
    state.graphFunctions[0] = 'y = 2x + 1';
    state.graphFunctions[1] = 'x^2 + y^2 = 25';
    addTearDown(() {
      state.graphFunctions[0] = 'sin(x)';
      state.graphFunctions[1] = 'x^2 - 2';
    });
    String expand(String s) =>
        ExpressionPreprocessingUtils.preprocessExpression(s, state);
    expect(expand('Y1(3)'), '(2(3) + 1)');
    expect(expand('Y2(3)'), 'Y2(3)');
  });
}
