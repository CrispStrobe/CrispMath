import 'dart:math' as math;

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/engine/step_diagnostics.dart';
import 'package:crisp_math/engine/step_engine.dart';
import 'package:flutter_test/flutter_test.dart';

/// Derivatives read `2x`. The native library knows `2*(3)` but no `2(3)`, and
/// the steps of an equation put numbers into them.
void main() {
  final engine = CalculatorEngine();

  test('a value goes into a product that was written without its sign', () {
    expect(engine.substitute('2x', 'x', '3'), '2*(3)');
    expect(engine.substitute('2x^2 - 5x', 'x', '0'), '2*(0)^2 - 5*(0)');
    expect(engine.substitute('2e-3 + log10(x)', 'x', '3'), '2e-3 + log10((3))');
  });

  test('no step of a quadratic equation shows an error', () {
    final steps = StepEngine.solve('2*x^2 - 5*x + 1 = 0', 'x', engine);
    if (!engine.isNativeAvailable) return;
    expect(steps.map((s) => s.after).join('\n'),
        allOf(contains('b = -5'), contains('Δ = 17'), isNot(contains('Error'))));
  });

  test('the steps of an integral end in an antiderivative or in none', () {
    var found = 0;
    for (final source in [
      '1/(x^2-5*x+6)',
      '1/((x-1)*(x-2)*(x-3))',
      '(2*x+3)/(x^2-4)',
      '(x+1)/(2*x^2+3*x+1)',
      '1/(x*(x^2+1))',
      'x^3/(x^2-1)',
      '(x^2-1)/(x^2+x-2)',
    ]) {
      final result = StepEngine.antiderivative(source, 'x', engine);
      if (result == null) continue;
      found++;
      final f = NumericFallbackEvaluator.compile(result
          .replaceAll('·', '*')
          .replaceAllMapped(RegExp(r'ln\|([^|]*)\|'), (m) => 'ln(abs(${m[1]}))'))!;
      final integrand = NumericFallbackEvaluator.compile(source)!;
      for (final x in [0.4, 4.3, 7.7]) {
        final slope = (f.evaluate({'x': x + 1e-5})! -
                f.evaluate({'x': x - 1e-5})!) /
            2e-5;
        final value = integrand.evaluate({'x': x})!;
        expect((slope - value).abs(), lessThan(1e-4 * math.max(1, value.abs())),
            reason: '$source: $result at $x');
      }
    }
    expect(found, greaterThan(engine.isNativeAvailable ? 2 : 0));
  });

  test('every self-test of the steps passes with the native library', () {
    if (!engine.isNativeAvailable) return;
    expect([
      for (final r in StepDiagnostics.run(engine))
        if (!r.passed) '${r.name}: ${r.actual}'
    ], isEmpty);
  });
}
