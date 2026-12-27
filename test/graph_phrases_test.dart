import 'dart:math' as math;

import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/graph_figures.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:crisp_math/engine/graph_shapes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  GraphSamples draw(List<String> functions,
          {Map<String, double> letters = const {}}) =>
      sampleGraph({
        'functions': functions,
        'parameters': [for (final _ in functions) letters],
        'xMin': -10.0, 'xMax': 10.0, 'yMin': -10.0, 'yMax': 10.0,
        'width': 800.0, 'scale': 1.6, 'mode': 'cartesian',
        'annotations': true, 'coarse': false,
      });

  /// The value of [typed] at [x], as the graph calculates it
  double? at(String typed, double x, {Map<String, double> letters = const {}}) {
    final read = GraphExpression.read(typed);
    expect(read.problem, isNull, reason: typed);
    expect(read.isFunction, isTrue, reason: typed);
    return graphFunction(read.withValues(letters))(x);
  }

  void values(String typed, Map<double, double?> expected) {
    for (final MapEntry(:key, :value) in expected.entries) {
      final y = at(typed, key);
      value == null
          ? expect(y == null || y.isNaN, isTrue, reason: '$typed at $key: $y')
          : expect(y, closeTo(value, 1e-9), reason: '$typed at $key');
    }
    // What is kept means the same.
    final kept = GraphExpression.stored(typed);
    expect(GraphExpression.stored(kept), kept, reason: typed);
    for (final x in expected.keys) {
      final a = at(typed, x), b = at(kept, x);
      expect('$a', '$b', reason: '$typed kept as $kept');
    }
  }

  test('functions in pieces', () {
    for (final typed in [
      '{x < 0: -x, x >= 0: x^2}',
      '{x < 0: -x, x^2}',
      'y = {x<0:-x; x≥0:x²}',
      'if(x < 0, -x, x^2)',
      'wenn(x < 0; -x; x^2)',
      '-x if x < 0 else x^2',
      '-x for x < 0, x^2 for x >= 0',
      '-x für x < 0, sonst x^2',
    ]) {
      values(typed, {-3: 3, 0: 0, 3: 9});
    }
    // The edge belongs to the piece that says so.
    values('{x <= 1: 5, x > 1: 7}', {1: 5, 1.001: 7});
    values('{x < 1: 5, x >= 1: 7}', {1: 7, 0.999: 5});
    values('{0 < x < 3: 2x}', {-1: null, 0: null, 1: 2, 3: null});
    values('{x < 0 or x > 3: 1, 0}', {-1: 1, 2: 0, 4: 1});
    values('{x > 0 and x < 3: 1, 0}', {-1: 0, 2: 1, 4: 0});
    values('{x = 2: 1, 0}', {2: 1, 3: 0});
    // Only the piece that counts needs a value.
    values('{x > 0: sqrt(x), 0}', {4: 2, -4: 0});
    expect(GraphExpression.stored('{x<0:-x,x>=0:x^2}'),
        '{x < 0: -x, x >= 0: x^2}');
    expect(GraphExpression.read('{x < 0: a x, b}').parameters, ['a', 'b']);
    // A range is still a range.
    expect(GraphExpression.stored('x^2 {0 < x < 3}'), 'x^2 {0 < x < 3}');
    expect(GraphExpression.read('{x < 0: }').problem, isNotNull);
    expect(GraphExpression.read('if(x, 1, 2)').problem, isNotNull);
  });

  test('sums, products and integrals', () {
    values('sum(x^n/n!, n, 0, 5)', {0: 1, 1: 163 / 60, 2: 7.266666666666667});
    values('sum n=0 to 5 of x^n/n!', {1: 163 / 60});
    values('∑_(k=1)^3 k x', {2: 12});
    values('product(x - k, k, 1, 3)', {0: -6, 2: 0, 5: 24});
    values('integral of sin(t) from 0 to x', {0: 0, math.pi: 2, -math.pi: 2});
    values('∫_0^x t^2 dt', {3: 9, -3: -9});
    values('integral of e^(-t^2) from 0 to x', {1: 0.746824132812427});
    values('antiderivative of x^2', {3: 9});
    values('integral of 1/x', {math.e: 1, -math.e: 1});
    expect(GraphExpression.read('sum(a x^n, n, 0, 5)').parameters, ['a']);
    // The upper end can be a letter.
    expect(at('sum(x^n, n, 0, k)', 2, letters: {'k': 3}), 15);
    // Too long is nothing, not a frozen screen.
    expect(at('sum(x, n, 0, 10^9)', 1), isNaN);
  });

  test('signs and words', () {
    values('x!', {0: 1, 4: 24, 0.5: 0.886226925452758});
    values('(x + 1)!', {2: 6});
    values('∛x', {8: 2, -8: -2});
    values('⌊x⌋', {1.5: 1, -1.5: -2});
    values('⌈x/2⌉', {1: 1});
    values('x mod 3', {5: 2, -1: 2});
    values('x^2 mod 3', {2: 1});
    values('absolute value of x', {-2: 2});
    values('Betrag von x', {-2: 2});
    values('sinus x', {math.pi / 2: 1});
    values('Wurzel x', {9: 3});
    values('normal(0, 1)', {0: 0.3989422804014327, 1: 0.24197072451914337});
    values('normal distribution with mean 100 and sd 15', {100: 0.02659615202676218});
    values('Glockenkurve', {0: 0.3989422804014327});
    expect(GraphExpression.read('normal(m, s)').parameters, ['m', 's']);
  });

  test('lines and parabolas by what they go through', () {
    final kept = {
      'line through (1, 2) with slope 3': '3x - 1',
      'slope 2 through (1, 1)': '2x - 1',
      'Gerade durch (1, 2) mit Steigung 3': '3x - 1',
      'droite passant par (1, 2) de pente 3': '3x - 1',
      'recta que pasa por (1, 2) con pendiente 3': '3x - 1',
      'parabola through (0, 0), (1, 1), (2, 4)': 'x^2',
      'parabola through (0, 1), (1, 0) and (2, 1)': 'x^2 - 2x + 1',
      'Parabel durch (0,0), (1,-2), (2,-8)': '-2x^2',
    };
    kept.forEach((typed, text) =>
        expect(GraphExpression.stored(typed), text, reason: typed));
    final read = GraphExpression.read('slope m through A');
    expect(read.parameters, ['m']);
    expect(read.coordinates, {'A_x', 'A_y'});
    // Two points are a line as before, and one place cannot have two heights.
    expect(GraphExpression.read('line through (0,0) and (2,3)').kind, GraphKind.figure);
    expect(GraphExpression.read('parabola through (0,0), (0,1), (2,4)').problem, isNotNull);
  });

  test('a slope field, and the curve from a start', () {
    final shape = draw(["y' = x - y, y(0) = 1"]).shapes.single;
    expect(shape.ticks.length, greaterThan(300));
    for (final [a, b] in shape.ticks) {
      final x = (a.x + b.x) / 2, y = (a.y + b.y) / 2;
      expect((b.y - a.y) / (b.x - a.x), closeTo(x - y, 1e-6 * (1 + (x - y).abs())));
    }
    // y = x - 1 + 2 e^(-x)
    for (final p in shape.lines.single.where((p) => p.x > -2)) {
      expect(p.y, closeTo(p.x - 1 + 2 * math.exp(-p.x), 1e-7));
    }
    expect(shape.lines.single.last.x, closeTo(10, 1e-6));
    // Quick waves are no end: y = sin(50x)
    final wave = draw(["y' = 50 cos(50x), y(0) = 0"]).shapes.single.lines.single;
    expect(wave.first.x, closeTo(-10, 1e-6));
    expect(wave.last.x, closeTo(10, 1e-6));
    // The circle ends where it is upright.
    final circle = draw(["dy/dx = -x/y through (0, 5)"]).shapes.single.lines.single;
    expect(circle.every((p) => p.x.abs() < 5.05), isTrue);
    for (final p in circle.where((p) => p.x.abs() < 4.5)) {
      expect(p.x * p.x + p.y * p.y, closeTo(25, 1e-5));
    }
    expect(GraphExpression.stored("dy/dx = x*y"), "y' = x*y");
    expect(GraphExpression.read("y' = a y through A").parameters, ['a']);
    expect(GraphExpression.read("y' = a y through A").coordinates, {'A_x', 'A_y'});
    expect(draw(["y' = -y"]).shapes.single.lines, isEmpty);
    // It survives the way to the worker and back.
    expect(GraphShape.fromJson(shape.toJson()).ticks.length, shape.ticks.length);
    for (final wrong in ["y' =", "y' = hello", "y' = x +", "y' = x, y(0)"]) {
      expect(GraphExpression.read(wrong).problem, isNotNull, reason: wrong);
    }
  });

  test('histogram and box plot', () {
    List<int> counts(List<double> v) => [for (final b in histogramBars(v)) b.count];
    expect(counts([1, 2, 2, 3, 3, 3]), [1, 2, 3]);
    expect(histogramBars([1, 2, 2]).first, (from: 0.5, to: 1.5, count: 1));
    expect(counts([1, 1, 4]), [2, 0, 0, 1]);
    // Nothing is lost at the edges.
    final many = [for (var i = 0; i < 100; i++) i * i / 100.0];
    expect(counts(many).reduce((a, b) => a + b), 100);
    expect(GraphExpression.stored('Histogramm 3, 4, 4, 5'), 'histogram(3, 4, 4, 5)');
    expect(GraphExpression.stored('boxplot -3 -4 5'), 'boxplot(-3, -4, 5)');
    expect(draw(['histogram(1, 2, 2)']).shapes.single.areas.length, 2);

    // Median 4, quarters 3 and 5, and 20 alone
    final box = draw(['boxplot(2, 3, 4, 5, 20)']).shapes.single;
    expect(box.areas.single.map((p) => p.x), [3, 3, 5, 5]);
    expect(box.lines[1].first.x, 4);
    expect(box.lines[3].first.x, 5);
    expect(GraphExpression.read('histogram(1, x)').problem, isNotNull);
  });

  test('several curves in one line', () {
    final many = {
      'sin(x), cos(x)': ['sin(x)', 'cos(x)'],
      'y = 2x + 1 and y = x^2': ['y = 2x + 1', 'y = x^2'],
      '2x + 1; x^2': ['2x + 1', 'x^2'],
      'y = 2x und y = x^2; x = 3': ['y = 2x', 'y = x^2', 'x = 3'],
      'max(x, 2), x^2': ['max(x, 2)', 'x^2'],
    };
    many.forEach((typed, parts) =>
        expect(severalGraphs(typed), parts, reason: typed));
    for (final one in [
      'x^2', '(1, 2), (3, 4)', 'x^2, x > 0', 'x > 0 and y > 0', 'max(x, 2)', //
      '{x < 0: -x, x^2}', "y' = x, y(0) = 1", 'histogram(1, 2)', 'hello, x',
      'segment((1, 2), (3, 4))', 'normal(0, 1)'
    ]) {
      expect(severalGraphs(one), isNull, reason: one);
    }
  });

  test('a leap has a gap, a steep part has none', () {
    int gaps(String typed) =>
        draw([typed]).curves.single.where((p) => !p.ok).length;
    expect(gaps('floor(x)'), greaterThanOrEqualTo(19));
    expect(gaps('sign(x)'), greaterThanOrEqualTo(1));
    expect(gaps('{x < 1: 0, 5}'), 1);
    for (final whole in ['x^3', '100x', 'tanh(50x)', 'abs(x)', 'e^x', 'sin(9x)']) {
      expect(gaps(whole), 0, reason: whole);
    }
  });

  test('a stretch along the axis is no string of roots', () {
    List<double> roots(String typed) => [
          for (final m in draw([typed]).markers.single)
            if (m.kind == 'root') m.x
        ];
    expect(roots('floor(x)').length, lessThan(3));
    expect(roots('{x < 1: 0, 5}').length, lessThan(3));
    expect(roots('x^2 - 4'), [closeTo(-2, 1e-6), closeTo(2, 1e-6)]);
    expect(roots('x'), [closeTo(0, 1e-9)]);
  });

  test('where curves lie on each other there is no string of points', () {
    final marks = draw(['floor(x)', '{x < 3: 2, 9.5}']).markers.expand((m) => m);
    expect(marks.where((m) => m.kind == 'cross').length, lessThan(3));
  });
}
