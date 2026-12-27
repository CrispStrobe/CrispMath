import 'dart:math' as math;

import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:crisp_math/engine/graph_tools.dart';
import 'package:flutter_test/flutter_test.dart';

List<double> along(double a, double b, [int n = 600]) =>
    [for (var i = 0; i <= n; i++) a + (b - a) * i / n];

GraphCurve f(String text) => graphFunction(GraphExpression.read(text));

GraphSamples sample(List<String> functions) => sampleGraph({
      'functions': functions,
      'mode': 'cartesian',
      'width': 800.0,
      'scale': 1.0,
      'xMin': -8.0,
      'xMax': 8.0,
      'yMin': -8.0,
      'yMax': 8.0,
      'coarse': false,
      'annotations': true,
    });

void main() {
  test('thirty parallel curves meet nowhere, and that is seen at once', () {
    final watch = Stopwatch()..start();
    final samples = sampleGraph({
      'functions': [for (var i = 0; i < 30; i++) 'x^2 - $i'],
      'xMin': -17.5, 'xMax': 17.5, 'yMin': -14.0, 'yMax': 14.0,
      'width': 800.0, 'scale': 25.0, 'mode': 'cartesian',
      'annotations': true, 'coarse': false,
    });
    expect(samples.markers.expand((m) => m).where((m) => m.kind == 'cross'),
        isEmpty);
    // It was 7 s.
    expect(watch.elapsedMilliseconds, lessThan(2000));
  });

  test('zeros are found where a curve crosses or only touches', () {
    void zeros(String text, List<double> expected) {
      final found = zerosAlong(f(text), along(-8, 8.01));
      expect(found, hasLength(expected.length), reason: text);
      for (final (i, x) in expected.indexed) {
        expect(found[i], closeTo(x, 1e-6), reason: text);
      }
    }

    zeros('x^2 - 2', [-math.sqrt2, math.sqrt2]);
    zeros('(x - 1.234)^2', [1.234]);
    zeros('x^3', [0]);
    zeros('sqrt(x) - 1', [1]);
    // A pole, a step and a curve above the axis have none.
    zeros('1/x', []);
    zeros('tan(x) + 1/(x - 100)', zerosAlong(f('tan(x) + 1/(x - 100)'), along(-8, 8.01, 6000)));
    zeros('floor(x) + 0.5', []);
    zeros('x^2 + 0.001', []);
    zeros('0', []);
    zeros('max(x, 0)', []);
  });

  test('two curves are marked where they meet', () {
    List<(double, double)> crossings(List<String> functions) => [
          for (final m in sample(functions).markers.expand((l) => l))
            if (m.kind == 'cross') (m.x, m.y)
        ];
    void at(List<(double, double)> found, List<(double, double)> expected) {
      expect(found, hasLength(expected.length));
      for (final (i, (x, y)) in expected.indexed) {
        expect(found[i].$1, closeTo(x, 1e-5));
        expect(found[i].$2, closeTo(y, 1e-5));
      }
    }

    at(crossings(['x^2', 'x + 2']), [(-1, 1), (2, 4)]);
    // The tangent only touches.
    at(crossings(['x^2', '2x - 1']), [(1, 1)]);
    // Out of a range there is no curve to meet.
    at(crossings(['x^2 {x > 0}', 'x + 2']), [(2, 4)]);
    at(crossings(['x', 'x^2 + y^2 = 8']), [(-2, -2), (2, 2)]);
    at(crossings(['x^2 - 1', 'x = 2']), [(2, 3)]);
    expect(crossings(['x^2', 'x^2 - 1']), isEmpty);
    expect(crossings(['x^2', 'x*x']), isEmpty, reason: 'the same curve');
    expect(crossings(['1/x', '0']), isEmpty, reason: 'a pole');
  });

  test('the y-axis is marked once', () {
    List<String> kinds(String text) =>
        [for (final m in sample([text]).markers.single) m.kind];
    expect(kinds('x + 2'), ['root', 'axis']);
    expect(kinds('x^2 + 1'), ['min']);
    expect(kinds('ln(x)'), ['root']);
  });

  test('slopes, and none at a corner', () {
    expect(slopeAt(f('x^2'), 1), closeTo(2, 1e-8));
    expect(slopeAt(f('sin(x)'), 0), closeTo(1, 1e-8));
    expect(slopeAt(f('exp(x)'), 2), closeTo(math.exp(2), 1e-6));
    expect(slopeAt(f('5'), 2), 0);
    expect(slopeAt(f('abs(x)'), 0), isNaN);
    expect(slopeAt(f('sqrt(x)'), 0), isNaN);
    expect(slopeAt(f('floor(x)'), 1), isNaN);
    expect(slopeAt(f('1/x'), 0), isNaN);
  });

  test('a line as in a book', () {
    expect(lineText(2, 1, 1), 'y = 2x - 1');
    expect(lineText(-1, 1, 2), 'y = -x + 3');
    expect(lineText(1, 1, 1), 'y = x');
    expect(lineText(0, 3, 4), 'y = 4');
    expect(lineText(0.5, 0, 2), 'y = 0.5x + 2');
  });

  test('areas, below the axis and between curves', () {
    final parabola = areaBetween(f('x^2'), null, 0, 2)!;
    expect(parabola.integral, closeTo(8 / 3, 1e-9));
    expect(parabola.area, closeTo(8 / 3, 1e-9));
    final wave = areaBetween(f('sin(x)'), null, 0, 2 * math.pi)!;
    expect(wave.integral, closeTo(0, 1e-9));
    expect(wave.area, closeTo(4, 1e-8));
    final between = areaBetween(f('x + 2'), f('x^2'), -1, 2)!;
    expect(between.area, closeTo(4.5, 1e-9));
    expect(areaBetween(f('sqrt(x)'), null, 0, 4)!.area, closeTo(16 / 3, 1e-3));
    expect(areaBetween(f('1/x'), null, -1, 1), isNull);
    expect(areaBetween(f('1/x^2'), null, 0, 1), isNull);
    expect(areaBetween(f('ln(x)'), null, -1, 1), isNull);
    expect(areaBetween(f('x'), null, 1, 1)!.area, 0);
  });

  test('coordinates have the digits a pixel can tell apart', () {
    expect(neatCoordinate(1.23456, 0.2), 1.2);
    expect(neatCoordinate(1.23456, 0.02), 1.23);
    expect(neatCoordinate(1234.5, 20), 1230);
    expect(neatCoordinate(-0.01, 0.2), 0);
    expect(neatStep(0.2), 0.1);
    expect(shortNumber(2), '2');
    expect(shortNumber(100), '100');
    expect(shortNumber(1234567), '1234567');
    expect(shortNumber(0.000012345), '0.000012345');
  });

  test('data as it is copied from a table', () {
    void reads(String text, List<(double, double)>? expected) =>
        expect(readDataPoints(text), expected, reason: text);
    reads('1, 2\n3, 4', [(1, 2), (3, 4)]);
    reads('1,2\n3,4', [(1, 2), (3, 4)]);
    reads('1\t2,5\n3\t4,5', [(1, 2.5), (3, 4.5)]);
    reads('1; 2,5\n3; 4', [(1, 2.5), (3, 4)]);
    reads('1 2.5\n3 -4', [(1, 2.5), (3, -4)]);
    reads('1,5 2,5\n3 4', [(1.5, 2.5), (3, 4)]);
    reads('x\ty\n1\t2\n3\t4\n', [(1, 2), (3, 4)]);
    reads('(1, 2)\n(3, 4)', [(1, 2), (3, 4)]);
    reads('(1, 2), (3, 4)', [(1, 2), (3, 4)]);
    reads('5\n7\n8', [(1, 5), (2, 7), (3, 8)]);
    reads('1, 2\n3', null);
    reads('1, a\n3, 4', null);
    reads('1, 2, 3', null);
    reads('', null);
  });

  test('points survive their slot', () {
    const points = [(1.0, 2.5), (-3.0, 0.001), (2000.0, 1e6)];
    expect(pointsOf(pointsText(points)), points);
    expect(pointsOf('x^2'), isNull);
    expect(pointsOf('(a, 2)'), isNull);
  });

  test('the best of the usual curves comes first', () {
    GraphFit best(double Function(double) f, [List<double>? xs]) =>
        fitsFor([for (final x in xs ?? const [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]) (x, f(x))]).first;
    final line = best((x) => 2 * x - 1);
    expect((line.kind, line.formula), (FitKind.linear, '2*x - 1'));
    expect(line.rSquared, closeTo(1, 1e-12));
    final parabola = best((x) => x * x - 3 * x);
    expect(parabola.kind, FitKind.quadratic);
    expect(parabola.formula, 'x^2 - 3*x');
    expect(best((x) => 3 * math.exp(0.5 * x)).kind, FitKind.exponential);
    expect(best((x) => 3 * math.pow(x, 1.5).toDouble()).kind, FitKind.power);
    expect(best((x) => 2 * math.log(x) + 1).kind, FitKind.logarithmic);
    // Noise is no reason for a cubic.
    final noisy = fitsFor(const [(1, 2.1), (2, 3.9), (3, 6.2), (4, 7.8), (5, 10.1)]);
    expect(noisy.first.kind, FitKind.linear);
    expect(noisy.first.rSquared, lessThan(1));
    // Every formula is one the graph can draw, and goes near the points.
    for (final fit in noisy) {
      final y = f(fit.formula)(3);
      expect(y, isNotNull, reason: fit.formula);
      expect(y!, closeTo(6, 1.5), reason: fit.formula);
    }
    expect(fitsFor(const [(1, 2), (1, 3)]), isEmpty);
  });
}
