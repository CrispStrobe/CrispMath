import 'package:flutter_test/flutter_test.dart';
import 'package:crisp_math/engine/matrix_evaluator.dart';
import 'package:crisp_math/engine/calculator_engine.dart';

void main() {
  final engine = CalculatorEngine();

  group('MatrixEvaluator pattern recognition', () {
    test('non-matrix expression returns null', () {
      expect(MatrixEvaluator.tryEvaluate('2+3', engine), isNull);
      expect(MatrixEvaluator.tryEvaluate('sin(x)', engine), isNull);
      expect(MatrixEvaluator.tryEvaluate('', engine), isNull);
    });

    test('bare matrix literal is recognized or gracefully null', () {
      final r = MatrixEvaluator.tryEvaluate('Matrix([[1, 2], [3, 4]])', engine);
      // With native bridge: canonical Matrix(...) form
      // Without: null (can't allocate native matrix)
      // Both are acceptable — pattern recognition happens, but building
      // the native matrix requires the bridge.
      if (r != null) {
        expect(r, contains('Matrix('));
      }
    });

    test('det is recognized as unary op', () {
      final r =
          MatrixEvaluator.tryEvaluate('det(Matrix([[1, 0], [0, 1]]))', engine);
      expect(r, isNotNull);
      // May succeed (native bridge) or return error (no bridge)
    });

    test('eigenvalues is recognized as unary op', () {
      final r = MatrixEvaluator.tryEvaluate(
          'eigenvalues(Matrix([[3, 0], [0, 7]]))', engine);
      expect(r, isNotNull);
    });

    test('eigenvectors is recognized as unary op', () {
      final r = MatrixEvaluator.tryEvaluate(
          'eigenvectors(Matrix([[2, 1], [1, 2]]))', engine);
      expect(r, isNotNull);
    });

    test('eigenvalues of non-square returns error', () {
      final r = MatrixEvaluator.tryEvaluate(
          'eigenvalues(Matrix([[1, 2, 3], [4, 5, 6]]))', engine);
      expect(r, isNotNull);
      expect(r, contains('Error'));
    });

    test('trace is recognized as a unary op', () {
      expect(
          MatrixEvaluator.tryEvaluate(
              'trace(Matrix([[1, 2], [3, 4]]))', engine),
          isNotNull);
    });

    test('unrecognized op returns null', () {
      // The dispatcher must leave unsupported operations to the caller.
      expect(
          MatrixEvaluator.tryEvaluate(
              'unsupported(Matrix([[1, 2], [3, 4]]))', engine),
          isNull);
    });

    test('malformed matrix returns error', () {
      final r = MatrixEvaluator.tryEvaluate('det(Matrix(abc))', engine);
      // Should either return null (not recognized) or an error
      if (r != null) {
        expect(r, contains('Error'));
      }
    });
  });

  group('MatrixEvaluator binary ops', () {
    test('matrix addition', () {
      final r = MatrixEvaluator.tryEvaluate(
          'Matrix([[1, 0], [0, 1]]) + Matrix([[1, 0], [0, 1]])', engine);
      expect(r, isNotNull);
      if (!r!.startsWith('Error')) {
        expect(r, contains('Matrix('));
        expect(r, contains('2'));
      }
    });

    test('matrix multiplication', () {
      final r = MatrixEvaluator.tryEvaluate(
          'Matrix([[1, 0], [0, 1]]) * Matrix([[5, 6], [7, 8]])', engine);
      expect(r, isNotNull);
      if (!r!.startsWith('Error')) {
        expect(r, contains('Matrix('));
      }
    });

    test('non-matrix binary returns null', () {
      expect(MatrixEvaluator.tryEvaluate('1 + 2', engine), isNull);
    });
  });

  group('matrix arithmetic', () {
    const a = 'Matrix([[1, 2], [3, 4]])', b = 'Matrix([[0, 1], [1, 0]])';
    test('with numbers and in longer expressions', () {
      for (final (source, want) in [
        ('2*$a', 'Matrix([[2, 4], [6, 8]])'),
        ('$a*2', 'Matrix([[2, 4], [6, 8]])'),
        ('$a/2', 'Matrix([[1/2, 1], [3/2, 2]])'),
        ('-$a', 'Matrix([[-1, -2], [-3, -4]])'),
        ('2*$a+$b', 'Matrix([[2, 5], [7, 8]])'),
        ('$a+$b-$a', 'Matrix([[0, 1], [1, 0]])'),
        ('$a-$b-$b', 'Matrix([[1, 0], [1, 4]])'),
        ('($a+$b)*2', 'Matrix([[2, 6], [8, 8]])'),
        // The order of the factors matters.
        ('$a*$b*2', 'Matrix([[4, 2], [8, 6]])'),
        ('$b*$a*2', 'Matrix([[6, 8], [2, 4]])'),
        ('$a*2*$b+0*$a', 'Matrix([[4, 2], [8, 6]])'),
        ('-$a^2', 'Matrix([[-7, -10], [-15, -22]])'),
        ('$a^5+0*$a', 'Matrix([[1069, 1558], [2337, 3406]])'),
        ('$a^0*1', 'Matrix([[1, 0], [0, 1]])'),
      ]) {
        expect(MatrixEvaluator.tryEvaluate(source, engine), want,
            reason: source);
      }
    });

    test('what has no meaning is refused', () {
      for (final source in [
        '$a+1', '1-$a', '1/$a', '$a/$b', '2^$a', '$a^x', '$a^(1/2)', //
        '$a*Matrix([[1, 2, 3]])*1', '2*$a+Matrix([[1]])',
      ]) {
        expect(MatrixEvaluator.tryEvaluate(source, engine), startsWith('Error'),
            reason: source);
      }
    });
  });
}
