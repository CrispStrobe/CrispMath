import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:crisp_math/utils/math_display_utils.dart';

void main() {
  group('toLatexFormat', () {
    test('passes through expressions that already have LaTeX commands', () {
      const input = r'\frac{1}{x}';
      expect(MathDisplayUtils.toLatexFormat(input), equals(input));
    });

    test('converts sqrt(x) to \\sqrt{x}', () {
      expect(
        MathDisplayUtils.toLatexFormat('sqrt(x+1)'),
        equals(r'\sqrt{x+1}'),
      );
    });

    test('converts pi to \\pi', () {
      expect(MathDisplayUtils.toLatexFormat('2pi'), contains(r'\pi'));
    });

    test('marks standard functions as upright', () {
      expect(MathDisplayUtils.toLatexFormat('sin(x)'), contains(r'\sin'));
      expect(MathDisplayUtils.toLatexFormat('log(x)'), contains(r'\log'));
    });

    test('converts * to \\cdot ', () {
      expect(MathDisplayUtils.toLatexFormat('2*x'), contains(r'\cdot'));
    });

    test('converts integrate(expr, x) to \\int', () {
      expect(
        MathDisplayUtils.toLatexFormat('integrate(x, x)'),
        contains(r'\int'),
      );
    });

    test('converts limit(expr, x, 0) to \\lim_{x \\to 0}', () {
      expect(
        MathDisplayUtils.toLatexFormat('limit(sin(x)/x, x, 0)'),
        contains(r'\lim_{x \to 0}'),
      );
    });
  });

  group('toHistoryDisplayLatex', () {
    test('passes empty strings through', () {
      expect(MathDisplayUtils.toHistoryDisplayLatex(''), equals(''));
    });

    test('strips cursor artifacts from LaTeX content', () {
      expect(
        MathDisplayUtils.toHistoryDisplayLatex(r'\frac{1}{2}\|'),
        equals(r'\frac{1}{2}'),
      );
    });

    test('names of functions, units and words are upright, variables not', () {
      for (final (source, latex) in const [
        ('nCr(10,3)', r'\mathrm{nCr}(10,\,3)'),
        (r'\frac{nCr(3,2)}{4}', r'\frac{\mathrm{nCr}(3,2)}{4}'),
        ('log2(8)', r'\mathrm{log2}(8)'),
        ('Ans+3', r'\mathrm{Ans}+3'),
        ('5 km/h to m/s', r'\frac{5~\mathrm{km}}{\mathrm{h}}~\mathrm{to}~'
            r'\frac{\mathrm{m}}{\mathrm{s}}'),
        // Not a second time.
        (r'\mathrm{nCr}(3,2)', r'\mathrm{nCr}(3,2)'),
        (r'\text{abc}(3)', r'\text{abc}(3)'),
        (r'\sin(x)', r'\sin(x)'),
        ('f(x)', 'f(x)'),
        ('ab(2)', 'ab(2)'),
        ('3 x + 2', '3~x+2'),
      ]) {
        final drawn = MathDisplayUtils.toHistoryDisplayLatex(source);
        expect(drawn, latex, reason: source);
        expect(Math.tex(drawn).parseError, isNull, reason: source);
      }
    });
  });

  group('formatMathResult', () {
    test('returns Error and empty unchanged', () {
      expect(MathDisplayUtils.formatMathResult(''), equals(''));
      expect(MathDisplayUtils.formatMathResult('Error'), equals('Error'));
    });

    test('formats results containing sqrt as LaTeX', () {
      expect(
        MathDisplayUtils.formatMathResult('sqrt(2)'),
        contains(r'\sqrt'),
      );
    });
  });

  group('createDisplayFormats', () {
    test('returns both raw and latex keys', () {
      final formats = MathDisplayUtils.createDisplayFormats('x^2');
      expect(formats.keys, containsAll(['raw', 'latex']));
      expect(formats['raw'], equals('x^2'));
    });
  });

  group('matrix results', () {
    test('are split into cells', () {
      expect(matrixResultCells('Matrix([[1, 2], [3, x + 4]])'), [
        ['1', '2'],
        ['3', 'x + 4']
      ]);
      expect(matrixResultCells('Matrix([[f(1, 2)]])'), [
        ['f(1, 2)']
      ]);
      // As the calculator language writes it
      expect(matrixResultCells('[[1, 2], [3, 4]]'), [
        ['1', '2'],
        ['3', '4']
      ]);
      expect(matrixInLine('Stored A = Matrix([[1, 2], [3, 4]])'),
          'Stored A = [[1, 2], [3, 4]]');
      for (final no in [
        '[[1, 2], [3]]',
        'Matrix([[1, 2], [3]])',
        'Matrix([[1]]) + Matrix([[2]])',
        'Matrix([])',
        'Matrix([1, 2])',
        '[1, 2]',
        '5'
      ]) {
        expect(matrixResultCells(no), isNull, reason: no);
      }
    });

    test('are drawn with rows below each other', () {
      expect(
          matrixLatex([
            ['1', '1/2'],
            ['-3', 'x']
          ]),
          r'\begin{bmatrix}1 & \frac{1}{2} \\[0.7em] -3 & x\end{bmatrix}');
      expect(
          matrixLatex([
            ['1.5', '2']
          ], show: (c) => c.replaceAll('.', ',')),
          r'\begin{bmatrix}1{,}5 & 2\end{bmatrix}');
    });
  });
}
