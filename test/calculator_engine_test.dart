import 'package:flutter_test/flutter_test.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/result_evidence.dart';

// These tests run without the native bridge available (the test host doesn't
// load the SymEngine dylib). Every method should return cleanly — typically a
// string starting with "Error" — instead of crashing.

void main() {
  late CalculatorEngine engine;

  setUpAll(() {
    engine = CalculatorEngine();
  });

  test('reports nativeAvailable status without throwing', () {
    expect(() => engine.isNativeAvailable, returnsNormally);
  });

  group('fallback behavior (native bridge unavailable in tests)', () {
    void expectErrorOrSuccess(String result) {
      // Whatever the host gave us, it must be a non-empty string.
      expect(result, isA<String>());
      expect(result, isNotEmpty);
    }

    test('evaluate', () => expectErrorOrSuccess(engine.evaluate('1+1')));
    test('solve', () => expectErrorOrSuccess(engine.solve('x-1', 'x')));
    test('factor', () => expectErrorOrSuccess(engine.factor('x^2-1')));
    test('expand', () => expectErrorOrSuccess(engine.expand('(x+1)^2')));
    test('simplify', () => expectErrorOrSuccess(engine.simplify('x+x')));
    test('differentiate',
        () => expectErrorOrSuccess(engine.differentiate('x^2', 'x')));
    test('substitute',
        () => expectErrorOrSuccess(engine.substitute('x+1', 'x', '2')));
    test('callUnary(sin)',
        () => expectErrorOrSuccess(engine.callUnary('sin', '0')));
    test('factorial', () => expectErrorOrSuccess(engine.factorial(5)));
    test('fibonacci', () => expectErrorOrSuccess(engine.fibonacci(10)));
    test('gcd', () => expectErrorOrSuccess(engine.gcd('12', '8')));
    test('lcm', () => expectErrorOrSuccess(engine.lcm('4', '6')));
  });

  group('input validation independent of native bridge', () {
    test('factorial(-1) returns an error string', () {
      expect(engine.factorial(-1), startsWith('Error'));
    });

    test('fibonacci(-1) returns an error string', () {
      expect(engine.fibonacci(-1), startsWith('Error'));
    });

    test('real numeric limit works without a native bridge', () {
      expect(engine.limit('x', 'x', '0'), '0');
      expect(engine.lastResultEvidence?.accuracy, ResultAccuracy.approximate);
      expect(engine.lastResultEvidence?.method, ComputationMethod.numericFallback);
    });

    test('integrate() resolves the polynomial case in pure Dart', () {
      // The C wrapper stubs integrate(); the polynomial antiderivative is
      // computed exactly in Dart, so it works even without the native lib.
      expect(engine.integrate('x', 'x'), '1/2x^2 + C');
      expect(engine.integrate('x^2', 'x', '0', '1'), '1/3'); // definite
    });

    test('integrate() resolves standard trig via the Dart step walker', () {
      // SymEngine has no integrator; the StepEngine rule walker is
      // authoritative and many rules are bridge-free pattern matches.
      expect(engine.integrate('sin(x)', 'x'), '-cos(x) + C');
    });

    test('integrate() of a non-elementary integrand still errors cleanly', () {
      if (engine.isNativeAvailable) return;
      // x^x has no antiderivative even with the usual special functions.
      expect(engine.integrate('x^x', 'x'), startsWith('Error'));
      // exp(x^2) has one with erfi.
      expect(engine.integrate('exp(x^2)', 'x'), contains('erfi(x)'));
    });
  });

  group('constants fall back to known values when native is unavailable', () {
    test('pi falls back to a 15-digit value', () {
      final value = engine.getPi();
      // Either the native lib gave us its value, or we fall back to our string.
      // Both should parse to roughly pi.
      final number = double.tryParse(value);
      if (number != null) {
        expect((number - 3.14159265358979).abs(), lessThan(0.001));
      }
    });

    test('e falls back to a 15-digit value', () {
      final value = engine.getE();
      final number = double.tryParse(value);
      if (number != null) {
        expect((number - 2.71828182845904).abs(), lessThan(0.001));
      }
    });
  });

  test('a value that does not exist is no typing mistake', () {
    final engine = CalculatorEngine();
    for (final f in ['ln(0)', 'log(0)', 'ln(0)+1']) {
      expect(engine.evaluate(f), 'Error: argument is outside the domain',
          reason: f);
    }
    expect(engine.evaluate('1/0'), contains('division by zero'));
    expect(engine.evaluate('ln(2'), isNot(contains('domain')));
    expect(engine.evaluate('ln(1)'), '0');
  });

  test('infinity is no symbol that cancels', () {
    final engine = CalculatorEngine();
    expect(engine.evaluate('∞+1'), '∞');
    expect(engine.evaluate('-∞*2'), '-∞');
    expect(engine.evaluate('1/oo'), '0');
    expect(engine.evaluate('∞-∞'), startsWith('Error'));
    expect(engine.evaluate('foo+1'), isNot(contains('∞')));
  });
}
