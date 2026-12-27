import 'dart:math' as math;

import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/graph_figures.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:crisp_math/engine/graph_shapes.dart';
import 'package:crisp_math/engine/plot_request.dart';
import 'package:flutter_test/flutter_test.dart';

GraphShape draw(String text, [Map<String, double> values = const {}]) =>
    figureShape(GraphExpression.read(text).withValues(values),
        xMin: -10, xMax: 10, yMin: -10, yMax: 10);

double? size(String text) {
  final e = GraphExpression.read(text);
  return figureMeasure(e.figure!, figureValues(e)!);
}

void main() {
  test('a figure is read however it is written', () {
    const forms = {
      'segment(A, B)': 'segment(A, B)',
      'segment from A to B': 'segment(A, B)',
      'Strecke von A nach B': 'Strecke(A, B)',
      'triangle ABC': 'triangle(A, B, C)',
      'circle around (1,2) with radius 3': 'circle((1, 2), 3)',
      'Kreis um A mit Radius r = 3': 'Kreis(A, 3)',
      'circle radius 3': 'circle((0, 0), 3)',
      'line through (1,2) and (3,5)': 'line((1, 2), (3, 5))',
      'vector(3, 4)': 'vector((0, 0), (3, 4))',
      'M = midpoint(A, B)': 'M = midpoint(A, B)',
      'c = circle(A, B)': 'circle(A, B)',
    };
    forms.forEach((from, to) {
      expect(GraphExpression.read(from).problem, isNull, reason: from);
      expect(GraphExpression.stored(from), to, reason: from);
      // What is stored is read the same way again.
      expect(GraphExpression.stored(to), to, reason: to);
    });
  });

  test('too few points, and words that are no figure', () {
    for (final wrong in ['segment(A)', 'polygon(A, B)', 'circle(1, 2)', 'segment((1,2),(x,3))']) {
      expect(GraphExpression.read(wrong).problem, isNotNull, reason: wrong);
    }
    expect(GraphExpression.read('line y = 2x').problem, isNotNull);
    expect(GraphExpression.read('r = 2cos(t)').kind, GraphKind.polar);
    expect(GraphExpression.read('a*x + b').parameters, ['a', 'b']);
  });

  test('coordinates are no sliders', () {
    final e = GraphExpression.read('circle(A, a)');
    expect(e.parameters, ['a']);
    expect(e.coordinates, {'A_x', 'A_y'});
    expect(GraphExpression.read('y = A.x * x').coordinates, {'A_x'});
    expect(GraphExpression.read('y = A.x * x').parameters, isEmpty);
  });

  test('points depend on points, in any order, and not on themselves', () {
    final values = pointValues(
        ['M = midpoint(A, B)', 'A = (1, 2)', 'B = (a, 4)', 'P = (P.x, 1)', 'Q = (Z.x, 1)'],
        {
          2: {'a': 3}
        });
    expect(values, {
      'A_x': 1, 'A_y': 2, 'B_x': 3, 'B_y': 4, 'M_x': 2, 'M_y': 3, //
    });
  });

  test('lengths and areas', () {
    expect(size('segment((0,0),(3,4))'), 5);
    expect(size('polygon((0,0),(3,0),(0,4))'), 6);
    // The other way round it is as large.
    expect(size('polygon((0,4),(3,0),(0,0))'), 6);
    expect(size('circle((1,1),(4,5))'), 5);
    // Through three corners of a square with side 2
    expect(size('circle((0,0),(2,0),(0,2))'), closeTo(math.sqrt2, 1e-12));
    expect(circleOf([0, 0, 1, 1, 2, 2]), isNull);
  });

  test('a line goes from edge to edge, a ray only one way', () {
    expect(draw('line((0,0),(1,1))').lines.single,
        [(x: -10.0, y: -10.0), (x: 10.0, y: 10.0)]);
    expect(draw('ray((0,0),(1,1))').lines.single,
        [(x: 0.0, y: 0.0), (x: 10.0, y: 10.0)]);
    expect(draw('line((3,0),(3,1))').lines.single.map((p) => p.x), [3, 3]);
    expect(draw('line((0,20),(1,20))').isEmpty, isTrue);
    expect(draw('ray((0,20),(0,21))').isEmpty, isTrue);
    expect(draw('segment((20,20),(30,30))').isEmpty, isTrue);
    expect(draw('segment(A, B)').isEmpty, isTrue, reason: 'no such points');
    // From inside of a large one there is still its area.
    expect(draw('polygon((-99,-99),(99,-99),(0,99))').areas, hasLength(1));
    expect(draw('vector(3, 4)').arrow, isTrue);
  });

  test('a figure with its points, and where a curve meets it', () {
    final samples = sampleGraph({
      'functions': ['circle(A, 5)', 'x + 1'],
      'parameters': [
        {'A_x': 0.0, 'A_y': 0.0},
        <String, double>{}
      ],
      'mode': 'cartesian', 'annotations': true, 'width': 800, 'scale': 1,
      'xMin': -10, 'xMax': 10, 'yMin': -10, 'yMax': 10, 'coarse': false,
    });
    final crossings = [
      for (final m in samples.markers[1])
        if (m.kind == 'cross') m.x.round()
    ];
    expect(crossings, [-4, 3]);
    final back = GraphSamples.fromJson(samples.toJson());
    expect(back.shapes.first.lines.single, hasLength(361));
  });

  test('a point moves, what is calculated stays', () {
    expect(movePoint('A = (1,2)', 0, 2.5, -1)!.text, 'A = (2.5, -1)');
    expect(movePoint('(1, 2), (3, 4)', 1, 5, 6)!.text, '(1, 2), (5, 6)');
    final sliders = movePoint('P = (a, 2)', 0, 5, 6)!;
    expect(sliders.sliders, {'a': 5});
    expect(sliders.text, 'P = (a, 6)');
    // On its parabola only the letter moves.
    expect(movePoint('(a, a^2)', 0, 3, 1)!.sliders, {'a': 3});
    expect(movePoint('M = midpoint(A, B)', 0, 5, 6), isNull);
    expect(movePoint('x^2', 0, 5, 6), isNull);
    final far = movePoint('(1, 2)', 0, 1.5e-9, 2e15)!.text;
    expect(figureValues(GraphExpression.read(far)), [closeTo(1.5e-9, 1e-20), 2e15]);
  });

  test('plot segment(…) in the calculator', () {
    expect(readPlotRequest('plot polygon((0,0),(3,0),(0,4))')!.plots,
        ['polygon((0,0),(3,0),(0,4))']);
    expect(readPlotRequest('plot segment((0,0),(3,4))')!.plots, hasLength(1));
  });
}
