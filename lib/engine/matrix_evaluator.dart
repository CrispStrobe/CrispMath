// lib/engine/matrix_evaluator.dart
//
// Matrix expressions ride a different code path from scalar ones. SymEngine's
// string parser doesn't recognize `Matrix([[1,2],[3,4]])` literals — feed one
// to `flutter_symengine_evaluate` and it returns "parse failed". The
// dedicated `flutter_symengine_matrix_*` FFI entry points are the only way
// in. This module routes the common matrix forms (det/inv/transpose plus the
// `+`, `-`, `*` binary ops) through those entry points and returns a
// formatted result string compatible with the rest of the engine.
//
// Scope is intentionally narrow: matrix literals on both sides, no nested
// matrix expressions inside operands. Discovered the gap during HISTORY
// round 16's end-to-end self-test (every check failed at the parse step).
// Wider support — chained matrix expressions, scalar * matrix, matrix
// substitution — can come later.

import 'package:symbolic_math_bridge/symbolic_math_bridge.dart';

import 'calculator_engine.dart';
import 'eigen.dart';
import 'matrix_operation_names.dart';
import 'exact_constant.dart';
import 'result_evidence.dart';
import 'numeric_fallback.dart';

class MatrixEvaluator {
  /// Try to evaluate [expression] as a matrix operation. Returns the
  /// formatted result string on success, or null if [expression] doesn't
  /// look like one of the supported matrix patterns (caller should fall
  /// back to the regular scalar evaluator).
  static String? tryEvaluate(String expression, CalculatorEngine engine) {
    if (!expression.contains('Matrix(')) return null;
    // `2 A` and `(1+1)A`, with the matrix behind the name
    final s = expression.trim().replaceAllMapped(
        RegExp(r'(?<=[\d)\]])\s*(?=\(?Matrix\()'), (_) => '*');

    // 1. Unary calls: det / inv / transpose / rref of Matrix(...)
    for (final op in kMatrixUnaryOperationNames) {
      if (s.startsWith('$op(') && s.endsWith(')')) {
        final inner = s.substring(op.length + 1, s.length - 1).trim();
        if (_looksLikeMatrix(inner)) {
          return _applyUnary(op, inner, engine);
        }
      }
    }

    // 2. Binary ops at top level: Matrix(...) + Matrix(...) etc.
    final power = _splitPower(s);
    if (power != null) {
      return _applyBinary(power.lhs, power.op, power.rhs, engine);
    }

    final binary = _splitBinary(s);
    if (binary != null) {
      return _applyBinary(binary.lhs, binary.op, binary.rhs, engine);
    }

    // 3. Bare matrix literal — return its canonical string form.
    if (_looksLikeMatrix(s)) {
      final m = _buildMatrix(s, engine);
      if (m != null) return _format(m);
    }

    // 4. Anything longer, such as `2*A + B` or `det(A*B)`.
    try {
      final value = _reduce(s, engine, 0);
      if (value == null ||
          _looksLikeMatrix(value) ||
          _isVector(value) ||
          // Eigenvalues and eigenvectors are finished.
          RegExp(r'^(?:\{|λ_)').hasMatch(value)) {
        return value;
      }
      return engine.evaluate(value);
    } on FormatException catch (e) {
      return 'Error: ${e.message}';
    }
  }

  // === Longer expressions ==================================================

  /// [source] with its matrix operations carried out: a matrix literal, or an
  /// expression without matrices. Null for what is not understood here.
  static String? _reduce(String source, CalculatorEngine engine, int depth) {
    var s = source.trim();
    if (s.isEmpty || depth > 40) return null;
    if (s.startsWith('(') && s.endsWith(')') && _isVector(s.substring(1, s.length - 1).trim())) {
      s = s.substring(1, s.length - 1).trim();
    }
    if (!s.contains('Matrix(') || _looksLikeMatrix(s)) return s;
    String? part(String text) => _reduce(text, engine, depth + 1);

    // The operator that is carried out last, outside all brackets.
    var level = 0, at = -1, rank = 9;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(' || c == '[') level++;
      if (c == ')' || c == ']') level--;
      if (level != 0 || !'+-*/^'.contains(c)) continue;
      final before = s.substring(0, i).trimRight();
      // A sign, as in `2*-A`.
      if (before.isEmpty || '+-*/^'.contains(before[before.length - 1])) {
        continue;
      }
      final own = '+-'.contains(c) ? 1 : (c == '^' ? 3 : 2);
      // `^` groups from the right, the others from the left.
      if (own < rank || own == rank && own != 3) {
        rank = own;
        at = i;
      }
    }
    if (at < 0 || rank == 3 && s.startsWith('-')) {
      if (s.startsWith('+')) return part(s.substring(1));
      if (s.startsWith('-')) {
        final value = part(s.substring(1));
        if (value == null) return null;
        return _looksLikeMatrix(value)
            ? _each(value, engine, (x) => '-($x)')
            : '-($value)';
      }
    }
    if (at < 0) {
      final open = s.indexOf('(');
      if (open < 0 || _closing(s, open) != s.length - 1) return null;
      final name = s.substring(0, open).trim();
      final value = part(s.substring(open + 1, s.length - 1));
      if (value == null || name.isEmpty) return value;
      if (!_looksLikeMatrix(value)) return '$name($value)';
      if (!kMatrixUnaryOperationNames.contains(name)) return null;
      final result = _applyUnary(name, value, engine);
      if (result.startsWith('Error: ')) {
        throw FormatException(result.substring(7));
      }
      return result;
    }

    final left = part(s.substring(0, at)), right = part(s.substring(at + 1));
    if (left == null || right == null) return null;
    final op = s[at];
    // `A * [5, 6]`: a vector is a column on the right and a row on the left.
    if (_looksLikeMatrix(left) && _isVector(right) ||
        _isVector(left) && _looksLikeMatrix(right)) {
      if (op != '*') {
        throw const FormatException('a matrix and a vector can only be multiplied');
      }
      final column = _isVector(right);
      final items = _topLevel(column ? right : left);
      final product = _cells(column
          ? _times(left, _literal([for (final x in items) [x]]), engine)
          : _times(_literal([items]), right, engine));
      return '[${column ? product.map((r) => r.single).join(', ') : product.single.join(', ')}]';
    }
    switch ((_looksLikeMatrix(left), _looksLikeMatrix(right))) {
      case (false, false):
        return '($left)$op($right)';
      case (true, true):
        if (op == '/' || op == '^') {
          throw FormatException('matrix $op matrix is not defined');
        }
        return op == '*'
            ? _times(left, right, engine)
            : _sum(left, op, right, engine);
      case (true, false):
        return switch (op) {
          '*' || '/' => _each(left, engine, (x) => '($x)$op($right)'),
          '^' => _power(left, right, engine),
          _ => throw const FormatException(
              'a matrix and a number cannot be added'),
        };
      case (false, true):
        if (op == '*') return _each(right, engine, (x) => '($left)*($x)');
        throw FormatException(op == '/' || op == '^'
            ? 'number $op matrix is not defined'
            : 'a matrix and a number cannot be added');
    }
  }

  /// `[5, 6]`, not `[[1, 2], [3, 4]]`
  static bool _isVector(String s) =>
      s.startsWith('[') &&
      s.endsWith(']') &&
      s.indexOf('[', 1) < 0 &&
      s.indexOf(']') == s.length - 1 &&
      s.length > 2;

  static List<String> _topLevel(String vector) {
    final out = <String>[];
    var level = 0, from = 1;
    for (var i = 1; i < vector.length - 1; i++) {
      if (vector[i] == '(') level++;
      if (vector[i] == ')') level--;
      if (vector[i] != ',' || level != 0) continue;
      out.add(vector.substring(from, i).trim());
      from = i + 1;
    }
    return out..add(vector.substring(from, vector.length - 1).trim());
  }

  static List<List<String>> _cells(String literal) {
    final rows = _parseRows(
        literal.substring('Matrix('.length, literal.length - 1).trim());
    if (rows == null || rows.any((r) => r.length != rows.first.length)) {
      throw const FormatException('invalid matrix literal');
    }
    return rows;
  }

  static String _literal(List<List<String>> rows) =>
      'Matrix([${rows.map((r) => '[${r.join(', ')}]').join(', ')}])';

  /// A cell as an exact number where it is one.
  static String _cell(String expression, CalculatorEngine engine) {
    final exact = ExactConstantEvaluator.evaluate(expression);
    if (exact != null) return exact;
    final result = engine.simplify(expression);
    if (result.startsWith('Error: ')) {
      throw FormatException(result.substring(7));
    }
    return result;
  }

  static String _each(String matrix, CalculatorEngine engine,
          String Function(String cell) change) =>
      _literal([
        for (final row in _cells(matrix))
          [for (final x in row) _cell(change(x), engine)]
      ]);

  static String _sum(
      String left, String op, String right, CalculatorEngine engine) {
    final a = _cells(left), b = _cells(right);
    if (a.length != b.length || a.first.length != b.first.length) {
      throw const FormatException('the matrices differ in size');
    }
    return _literal([
      for (var r = 0; r < a.length; r++)
        [
          for (var c = 0; c < a.first.length; c++)
            _cell('(${a[r][c]})$op(${b[r][c]})', engine)
        ]
    ]);
  }

  static String _times(String left, String right, CalculatorEngine engine) {
    final a = _cells(left), b = _cells(right);
    if (a.first.length != b.length) {
      throw const FormatException(
          'the first matrix needs as many columns as the second has rows');
    }
    return _literal([
      for (final row in a)
        [
          for (var c = 0; c < b.first.length; c++)
            _cell(
                [
                  for (var k = 0; k < b.length; k++) '(${row[k]})*(${b[k][c]})'
                ].join('+'),
                engine)
        ]
    ]);
  }

  static String _power(
      String matrix, String exponent, CalculatorEngine engine) {
    final n = int.tryParse(ExactConstantEvaluator.evaluate(exponent) ?? '');
    if (n == null) {
      throw const FormatException('matrix power must be an integer');
    }
    if (n.abs() > 100) {
      throw FormatException('unsupported matrix power $n');
    }
    final size = _cells(matrix).length;
    if (_cells(matrix).first.length != size) {
      throw const FormatException('a power needs a square matrix');
    }
    var base = matrix;
    if (n < 0) {
      base = _applyUnary('inv', matrix, engine);
      if (base.startsWith('Error: ')) throw FormatException(base.substring(7));
    }
    var result = _literal([
      for (var r = 0; r < size; r++)
        [for (var c = 0; c < size; c++) r == c ? '1' : '0']
    ]);
    for (var left = n.abs(); left > 0; left ~/= 2) {
      if (left.isOdd) result = _times(result, base, engine);
      if (left > 1) base = _times(base, base, engine);
    }
    return result;
  }

  /// The bracket that closes the one at [open], or -1.
  static int _closing(String s, int open) {
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      if (s[i] == '(' || s[i] == '[') depth++;
      if ((s[i] == ')' || s[i] == ']') && --depth == 0) return i;
    }
    return -1;
  }

  // === Pattern recognition =================================================

  /// One literal, not `Matrix(…) + Matrix(…)`.
  static bool _looksLikeMatrix(String s) =>
      s.startsWith('Matrix(') &&
      s.endsWith(')') &&
      _closing(s, 'Matrix'.length) == s.length - 1;

  /// Find a top-level `+`, `-`, or `*` between two `Matrix(...)` literals.
  /// Returns null if no such split exists. Respects nested parens/brackets
  /// so `Matrix([[1,-2],...])` doesn't get sliced on the inner minus.
  static _Binary? _splitPower(String s) {
    if (!s.contains('^')) return null;
    final idx = s.lastIndexOf('^');
    final lhs = s.substring(0, idx).trim();
    final rhs = s.substring(idx + 1).trim();
    if (_looksLikeMatrix(lhs) && RegExp(r'^\(?-?\d+\)?$').hasMatch(rhs)) {
      return _Binary(lhs, '^', rhs);
    }
    return null;
  }

  static _Binary? _splitBinary(String s) {
    var depth = 0;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      if (depth != 0) continue;
      if (i == 0) continue;
      if (c == '+' || c == '-' || c == '*') {
        final lhs = s.substring(0, i).trim();
        final rhs = s.substring(i + 1).trim();
        if (_looksLikeMatrix(lhs) && _looksLikeMatrix(rhs)) {
          return _Binary(lhs, c, rhs);
        }
      }
    }
    return null;
  }

  // === Matrix literal parsing ==============================================

  /// Parses `Matrix([[a,b,...],[c,d,...]])` into a fresh native matrix.
  /// Returns null on any parse failure.
  static SymEngineMatrix? _buildMatrix(
      String literal, CalculatorEngine engine) {
    if (!_looksLikeMatrix(literal)) return null;
    final body = literal.substring('Matrix('.length, literal.length - 1).trim();
    final rows = _parseRows(body);
    if (rows == null || rows.isEmpty) return null;
    final cols = rows.first.length;
    if (rows.any((r) => r.length != cols)) return null;

    final m = engine.createMatrix(rows.length, cols);
    if (m == null) return null;
    try {
      for (var r = 0; r < rows.length; r++) {
        for (var c = 0; c < cols; c++) {
          // Feed decimal/scientific constants to the CAS as exact rationals.
          // A tiny decimal perturbation must survive before determinant and
          // inverse operations, rather than becoming a binary float cell.
          m.set(r, c, canonicalCell(rows[r][c]));
        }
      }
    } catch (_) {
      return null;
    }
    return m;
  }

  /// Splits the outer `[ ... ]` of a matrix body into per-row cell lists.
  /// `body` is expected to look like `[[1,2],[3,4]]`.
  static List<List<String>>? _parseRows(String body) {
    if (!body.startsWith('[') || !body.endsWith(']')) return null;
    final inner = body.substring(1, body.length - 1).trim();
    final rows = <List<String>>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < inner.length; i++) {
      final c = inner[i];
      if (c == '[' || c == '(') depth++;
      if (c == ']' || c == ')') depth--;
      final atEnd = i == inner.length - 1;
      final atSeparator = c == ',' && depth == 0;
      if (atSeparator || atEnd) {
        final chunk = inner.substring(start, atEnd ? i + 1 : i).trim();
        if (chunk.startsWith('[') && chunk.endsWith(']')) {
          rows.add(_parseCells(chunk));
        } else if (chunk.isNotEmpty) {
          // The body wasn't `[[...],[...]]` after all.
          return null;
        }
        start = i + 1;
      }
    }
    return rows.isEmpty ? null : rows;
  }

  /// Splits `[a, b, c]` into `['a', 'b', 'c']` respecting nested parens.
  static List<String> _parseCells(String row) {
    final out = <String>[];
    final inner = row.substring(1, row.length - 1);
    var depth = 0;
    var start = 0;
    for (var i = 0; i < inner.length; i++) {
      final c = inner[i];
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      final atEnd = i == inner.length - 1;
      if ((c == ',' && depth == 0) || atEnd) {
        final cell = inner.substring(start, atEnd ? i + 1 : i).trim();
        if (cell.isNotEmpty) out.add(cell);
        start = i + 1;
      }
    }
    return out;
  }

  /// Preserve the exact numeric grammar before crossing the matrix FFI.
  /// Symbolic/complex/unsupported cells retain their existing CAS routing.
  static String canonicalCell(String source) =>
      ExactConstantEvaluator.evaluate(source.trim()) ?? source.trim();

  static bool _rationalCells(String literal) {
    if (literal.length > 8192 || !_looksLikeMatrix(literal)) return false;
    final rows = _parseRows(
        literal.substring('Matrix('.length, literal.length - 1).trim());
    if (rows == null || rows.isEmpty || rows.first.isEmpty ||
        rows.any((row) => row.length != rows.first.length) ||
        rows.fold<int>(0, (count, row) => count + row.length) > 64) {
      return false;
    }
    return rows.expand((row) => row).every(
        (cell) => ExactConstantEvaluator.evaluate(cell.trim()) != null);
  }

  static bool _rationalResult(String result) {
    final scalar = RegExp(r'^[+-]?\d+(?:/\d+)?$');
    if (scalar.hasMatch(result.trim())) return true;
    if (!_looksLikeMatrix(result)) return false;
    final rows = _parseRows(
        result.substring('Matrix('.length, result.length - 1).trim());
    return rows != null && rows.isNotEmpty &&
        rows.expand((row) => row).every((cell) => scalar.hasMatch(cell.trim()));
  }

  // === Operation routing ===================================================

  static String _applyUnary(
      String op, String matrixLit, CalculatorEngine engine) {
    final m = _buildMatrix(matrixLit, engine);
    if (m == null) return 'Error: $op invalid matrix literal';
    try {
      if (op == 'inv') {
        if (m.rows != m.cols) {
          return 'Error: inv failed: Matrix inversion failed: '
              'matrix must be square';
        }
        // Exact rational inputs permit a determinant certificate. Do not let
        // a singular inverse cross the WASM boundary and leak JS objects.
        if (_rationalCells(matrixLit) &&
            ExactConstantEvaluator.evaluate(m.getDeterminant()) == '0') {
          return 'Error: inv failed: Matrix inversion failed: singular matrix';
        }
      }
      final result = switch (op) {
        'det' => m.getDeterminant(),
        'inv' => _format(m.inverse()),
        'trace' => _trace(m, engine),
        'transpose' => _format(_transpose(m, engine)),
        'rref' => _format(_rref(m, engine)),
        'eigenvalues' || 'eigenvectors' => _eigenOp(op, m, engine),
        _ => 'Error: $op not implemented',
      };
      // These operations are closed over exact rational cells. Numeric eigen
      // algorithms are excluded; an integer-looking floating approximation
      // never receives exact evidence from this proof.
      if (op != 'eigenvalues' && op != 'eigenvectors' &&
          _rationalCells(matrixLit) && _rationalResult(result)) {
        engine.lastResultEvidence = const ResultEvidence(
            ResultAccuracy.exact, ComputationMethod.symbolicEvaluation);
      }
      return result;
    } catch (e) {
      final message = '$e';
      if (message.contains('[object Object]') ||
          message.contains('JSObject') || message.contains('JSAny')) {
        return op == 'inv'
            ? 'Error: inv failed: Matrix inversion failed'
            : 'Error: $op failed';
      }
      return 'Error: $op failed: $e';
    }
  }

  static String _trace(SymEngineMatrix m, CalculatorEngine engine) {
    if (m.rows != m.cols) return 'Error: trace requires a square matrix';
    if (m.rows == 0) return '0';
    String sum = m.get(0, 0);
    for (var i = 1; i < m.rows; i++) {
      sum = '$sum + ${m.get(i, i)}';
    }
    return engine.evaluate(sum);
  }

  static String _applyBinary(
      String lhsLit, String op, String rhsLit, CalculatorEngine engine) {
    final a = _buildMatrix(lhsLit, engine);
    if (op == '^') {
      final pStr = rhsLit.replaceAll('(', '').replaceAll(')', '').trim();
      final power = int.tryParse(pStr);
      if (power == null) return 'Error: matrix power must be an integer';
      try {
        if (a == null) return _power(lhsLit, '$power', engine);
        if (power == -1) return _format(a.inverse());
        if (power == 2) return _format(a * a);
        if (power == 3) return _format(a * a * a);
        return _power(lhsLit, '$power', engine);
      } on FormatException catch (e) {
        return 'Error: ${e.message}';
      } catch (e) {
        return 'Error: matrix ^ failed: $e';
      }
    }
    final b = _buildMatrix(rhsLit, engine);
    try {
      if (a == null || b == null) {
        return op == '*'
            ? _times(lhsLit, rhsLit, engine)
            : _sum(lhsLit, op, rhsLit, engine);
      }
      switch (op) {
        case '+':
          return _format(a + b);
        case '-':
          return _format(a + _negate(b, engine));
        case '*':
          return _format(a * b);
      }
    } on FormatException catch (e) {
      return 'Error: ${e.message}';
    } catch (e) {
      return 'Error: matrix $op failed: $e';
    }
    return 'Error: unsupported matrix op $op';
  }

  /// Canonical `Matrix([[a, b], [c, d]])` string. The bridge's toString
  /// returns a multi-line `[a, b]\n[c, d]\n` shape, which is hard to feed
  /// back into the engine as an expression and confuses the history view.
  static String _format(SymEngineMatrix m) {
    final rows = <String>[];
    for (var r = 0; r < m.rows; r++) {
      final cells = <String>[];
      for (var c = 0; c < m.cols; c++) {
        cells.add(m.get(r, c));
      }
      rows.add('[${cells.join(', ')}]');
    }
    return 'Matrix([${rows.join(', ')}])';
  }

  /// Element-wise negation. Bridge doesn't expose one, so we build a fresh
  /// matrix and copy `-(cell)` element-by-element.
  static SymEngineMatrix _negate(SymEngineMatrix m, CalculatorEngine engine) {
    final out = engine.createMatrix(m.rows, m.cols);
    if (out == null) {
      throw StateError('matrix negate: failed to allocate result');
    }
    for (var r = 0; r < m.rows; r++) {
      for (var c = 0; c < m.cols; c++) {
        out.set(r, c, '-(${m.get(r, c)})');
      }
    }
    return out;
  }

  /// Transpose by copying elements into a fresh matrix with swapped dims.
  /// The bridge doesn't expose a transpose entry point.
  static SymEngineMatrix _transpose(
      SymEngineMatrix m, CalculatorEngine engine) {
    final out = engine.createMatrix(m.cols, m.rows);
    if (out == null) {
      throw StateError('matrix transpose: failed to allocate result');
    }
    for (var r = 0; r < m.rows; r++) {
      for (var c = 0; c < m.cols; c++) {
        out.set(c, r, m.get(r, c));
      }
    }
    return out;
  }

  /// Reduced row echelon form via Gauss-Jordan elimination. Each elementary
  /// row operation is built as a SymEngine expression string and simplified
  /// through the bridge, so it handles rational and symbolic entries — not
  /// just floats. The algorithm: walk the columns left-to-right, find a
  /// pivot row whose entry in the current column simplifies to a non-zero
  /// expression, swap it up, scale the row so the pivot becomes 1, then
  /// eliminate that column in every other row.
  ///
  /// Symbolic non-zero detection is the soft spot: we ask SymEngine to
  /// simplify each candidate cell and treat the literal string "0" as zero.
  /// Expressions that are mathematically zero but don't simplify to "0"
  /// (rare for the algebraic-rational entries the engine produces) are
  /// treated as non-zero pivots, which is the safe direction — the result
  /// is still a valid row-reduced form, just possibly not fully canonical.
  static SymEngineMatrix _rref(SymEngineMatrix m, CalculatorEngine engine) {
    // Pull cells into a Dart 2-D array of expression strings so we can edit
    // them efficiently and only write the final shape back into a new
    // native matrix at the end.
    final rows = m.rows;
    final cols = m.cols;
    final cells = List<List<String>>.generate(
      rows,
      (r) => List<String>.generate(cols, (c) => m.get(r, c)),
    );

    var pivotRow = 0;
    for (var col = 0; col < cols && pivotRow < rows; col++) {
      // Find the first row at or below pivotRow whose entry in this column
      // simplifies to something non-zero.
      var found = -1;
      for (var r = pivotRow; r < rows; r++) {
        if (!_isZero(cells[r][col], engine)) {
          found = r;
          break;
        }
      }
      if (found == -1) continue;

      // Bring the pivot row to the top of the active submatrix.
      if (found != pivotRow) {
        final tmp = cells[pivotRow];
        cells[pivotRow] = cells[found];
        cells[found] = tmp;
      }

      // Scale the pivot row so the leading entry is 1.
      final pivot = cells[pivotRow][col];
      if (!_isOne(pivot, engine)) {
        for (var c = 0; c < cols; c++) {
          cells[pivotRow][c] =
              _simplify('(${cells[pivotRow][c]})/($pivot)', engine);
        }
      }

      // Eliminate this column in every other row.
      for (var r = 0; r < rows; r++) {
        if (r == pivotRow) continue;
        final factor = cells[r][col];
        if (_isZero(factor, engine)) continue;
        for (var c = 0; c < cols; c++) {
          cells[r][c] = _simplify(
              '(${cells[r][c]}) - ($factor)*(${cells[pivotRow][c]})', engine);
        }
      }

      pivotRow++;
    }

    final out = engine.createMatrix(rows, cols);
    if (out == null) {
      throw StateError('matrix rref: failed to allocate result');
    }
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        out.set(r, c, cells[r][c]);
      }
    }
    return out;
  }

  // === Tiny cell-arithmetic helpers ========================================

  static String _simplify(String expr, CalculatorEngine engine) {
    final result = engine.simplify(expr);
    // engine.simplify returns "Error: …" on bridge failure; in that case
    // keep the original expression — the next pass might still progress.
    if (result.startsWith('Error')) return expr;
    return result;
  }

  static bool _isZero(String expr, CalculatorEngine engine) {
    final s = _simplify(expr, engine).trim();
    if (s == '0' || s == '0.0' || s == '-0') return true;
    final n = double.tryParse(s);
    return n != null && n == 0;
  }

  static bool _isOne(String expr, CalculatorEngine engine) {
    final s = _simplify(expr, engine).trim();
    if (s == '1' || s == '1.0') return true;
    final n = double.tryParse(s);
    return n != null && n == 1.0;
  }

  static String _eigenOp(
      String op, SymEngineMatrix m, CalculatorEngine engine) {
    final rows = m.rows;
    final cols = m.cols;
    if (rows != cols) return 'Error: eigenvalues require a square matrix';

    final data = <List<double>>[];
    for (var r = 0; r < rows; r++) {
      final row = <double>[];
      for (var c = 0; c < cols; c++) {
        final cell = m.get(r, c);
        final v = NumericFallbackEvaluator.evalNumeric(cell);
        if (v == null || !v.isFinite) {
          return 'Error: $op requires numeric entries (got "$cell")';
        }
        row.add(v);
      }
      data.add(row);
    }

    final result = computeEigenvalues(data);
    if (result == null) return 'Error: invalid matrix for $op';

    if (op == 'eigenvalues') {
      return result.formatValues();
    } else {
      final pairs = result.formatPairs(data);
      if (pairs != null) return pairs;
      return result.eigenvalues.any((e) => e.imag.abs() > 1e-9)
          ? 'Error: the eigenvectors are complex; the eigenvalues are '
              '${result.formatValues()}'
          : 'Error: eigenvectors could not be computed; the eigenvalues are '
              '${result.formatValues()}';
    }
  }
}

class _Binary {
  final String lhs;
  final String op;
  final String rhs;
  const _Binary(this.lhs, this.op, this.rhs);
}
