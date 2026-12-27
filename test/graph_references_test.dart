import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/graph_figures.dart';
import 'package:crisp_math/engine/graph_references.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  GraphReferences lines(List<String> functions,
          [Map<int, Map<String, double>> sliders = const {}]) =>
      GraphReferences(functions, sliders);

  /// The value at [x] of [text] beside [functions]
  double? at(String text, double x, List<String> functions,
      [Map<int, Map<String, double>> sliders = const {}]) {
    final read = GraphExpression.read(lines(functions, sliders).expand(text));
    expect(read.problem, isNull, reason: text);
    expect(read.parameters, isEmpty, reason: text);
    return graphFunction(read)(x);
  }

  test('functions in functions', () {
    const f = ['f(x) = x^2/4', 'sin(x)', 'g(t) = 2t + 1'];
    expect(at('f(x - 3) + 1', 7, f), 5);
    expect(at("f'(x)", 6, f), closeTo(3, 1e-12));
    expect(at("f''(x)", 6, f), closeTo(0.5, 1e-12));
    expect(at('f(g(x))', 1, f), 2.25);
    expect(at('2f(x)', 4, f), 8);
    expect(at('Y1 + Y3', 2, f), 6);
    expect(at('Y1(2x)', 2, f), 4);
    expect(at('g(f(x)) - f(2)', 4, f), 8);
    // In any order, and through others
    expect(at('h(x)', 2, ['h(x) = f(x) + 1', 'f(x) = x^3']), 9);
  });

  test('the slider of a function stays with it', () {
    expect(at('f(x) + 1', 2, ['f(x) = a*x'], {0: {'a': 5}}), 11);
    final own = GraphExpression.read(
        lines(['f(x) = a*x'], {0: {'a': 5}}).expand('b*f(x)'));
    expect(own.parameters, ['b']);
  });

  test('a point on a curve, and an area below it', () {
    final written = lines(['f(x) = x^2', 'P = (a, f(a))']);
    expect(pointValues(['f(x) = x^2', written.expand('P = (a, f(a))')], {1: {'a': 3}}),
        {'P_x': 3, 'P_y': 9});
    expect(GraphExpression.read(written.expand('y < f(x)')).kind, GraphKind.area);
    // The point is moved by its letter.
    expect(movePoint('P = (a, f(a))', 0, 2, 0)!.sliders, {'a': 2});
  });

  test('what is not there is named, and circles come to an end', () {
    final none = lines(['x^2']);
    expect(GraphReferences.missing(none.expand('f(x) + 1')), ['f']);
    expect(GraphReferences.missing(none.expand("g'(2)")), ['g']);
    expect(GraphReferences.missing(none.expand('Y7 + 1')), ['Y7']);
    expect(GraphReferences.missing(none.expand('f(x) = x + 1')), isEmpty);
    expect(GraphReferences.missing(none.expand('x^2 + sin(x) + a*x')), isEmpty);
    final circle = lines(['f(x) = g(x)', 'g(x) = f(x)']);
    expect(GraphReferences.missing(circle.expand('f(x)', slot: 2)), isNotEmpty);
    expect(lines(['f(x) = x']).expand('f(x) = f(x) + 1', slot: 0),
        'f(x) = f(x) + 1');
  });

  test('without references nothing changes', () {
    for (final s in ['x^2 + 1', 'a*x + b', 'x^2 + y^2 = 9', '(1, 2)', 'r = 2cos(t)', 'e^x', 'f(x) = x^2']) {
      expect(lines(['f(x) = x^3', 'x']).expand(s), s);
    }
    expect(GraphReferences.nameOf('sin(x) = 1/2'), isNull);
    expect(GraphReferences.nameOf('y(x) = 2x'), isNull);
    expect(GraphReferences.nameOf('f(x) == 2'), isNull);
    expect(GraphReferences.nameOf('f(2) = 4'), isNull);
  });

  test('a function keeps its name where it is asked to', () {
    expect(GraphExpression.stored('f(x)=x^2', named: 'f'), 'f(x) = x^2');
    expect(GraphExpression.stored('g(t) = t^2 for t < 1', named: 'g'), startsWith('g(x) = x^2 {'));
    expect(GraphExpression.stored('f(x)=x^2'), 'x^2');
  });

  test('tangents', () {
    final l = lines(['f(x) = x^2']);
    expect(l.readTangent('tangent to x^2 at x=1'), 'y = 2x - 1');
    expect(l.readTangent('Tangente an x^2 bei 1'), 'y = 2x - 1');
    expect(l.readTangent('normal to x^2 at 1'), 'y = -0.5x + 1.5');
    expect(l.readTangent('tangent to f at 1'), "f(1) + f'(1)*(x - 1)");
    expect(at(l.readTangent('tangent to f(x) at 3'), 0, ['f(x) = x^2']), closeTo(-9, 1e-9));
    // Its place on a slider
    expect(GraphExpression.read(l.expand(l.readTangent('tangent to f at a'))).parameters, ['a']);
    expect(l.readTangent('tan(x)'), 'tan(x)');
  });
}
