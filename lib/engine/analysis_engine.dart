// lib/engine/analysis_engine.dart
//
// Curve sketching on top of CalculatorEngine: derivatives, roots, extrema and
// inflection points of f(x). The solver's answers are checked against the
// function itself, and where it has none the range from -10 to 10 is searched.
// Expressions are calculated with exactly as the engine returned them;
// formatting is left to whoever shows them.

import '../utils/logarithms.dart';
import 'dart:math' as math;

import 'calculator_engine.dart';
import 'scene_3d/equation_object.dart' show explicitProducts;
import 'inequality_solver.dart';
import 'numeric_fallback.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';

part 'curve_shape.dart';

enum CurvePointKind { root, minimum, maximum, saddle, critical, inflection }

class CurvePoint {
  final CurvePointKind kind;

  /// Coordinates as expressions, such as `-sqrt(3)`; [y] is null where it has
  /// no value.
  final String x;
  final String? y;
  final double value;

  /// [y] as a number.
  final double? yValue;

  /// Whether [x] is rounded.
  final bool approximate;

  const CurvePoint(this.kind, this.x, this.y, this.value,
      {this.yValue, this.approximate = false});

  @override
  String toString() => '${kind.name}(${approximate ? '~' : ''}$x, $y)';
}

/// How far a list of points can be trusted to be complete.
enum CurveCoverage {
  /// These are all there are.
  complete,

  /// All that were found between [AnalysisEngine.from] and [AnalysisEngine.to].
  searched,

  /// The expression is zero wherever it is defined.
  everywhere,

  /// Neither solved nor searched, as with further variables.
  unknown,
}

class CurvePoints {
  final List<CurvePoint> points;
  final CurveCoverage coverage;
  const CurvePoints(this.points, this.coverage);
  static const none = CurvePoints([], CurveCoverage.unknown);

  @override
  String toString() => '${coverage.name}$points';
}

class AnalysisResult {
  final String originalFunction;

  /// Null where the engine could not differentiate.
  final String? firstDerivative;
  final String? secondDerivative;

  /// f(0), or null if the function has no value there.
  final String? yIntercept;
  final CurvePoints roots;

  /// Where f' is zero, or changes its sign in a kink.
  final CurvePoints criticalPoints;
  final CurvePoints inflectionPoints;

  /// Whether the input is a function of x that can be calculated at all.
  final bool isValid;

  const AnalysisResult({
    required this.originalFunction,
    this.firstDerivative,
    this.secondDerivative,
    this.yIntercept,
    this.roots = CurvePoints.none,
    this.criticalPoints = CurvePoints.none,
    this.inflectionPoints = CurvePoints.none,
    this.isValid = true,
  });
}

typedef _Function = double? Function(double x);

class AnalysisEngine {
  final CalculatorEngine _engine;

  AnalysisEngine(this._engine);

  static const from = -10.0, to = 10.0;
  static const _steps = 2000;

  static final _hasX = RegExp(r'(?<![A-Za-z_0-9])x(?![A-Za-z_0-9(])');
  static final _imaginary = RegExp(r'(?<![A-Za-z_])I(?![A-Za-z_])');
  static final _zeroImaginary =
      RegExp(r'\s*[+-]\s*-?0(?:\.0*)?\s*\*\s*I(?![A-Za-z_])');
  static final _noValue = RegExp(r'zoo|nan|\boo\b|inf', caseSensitive: false);

  AnalysisResult analyze(String input) {
    final function = explicitProducts(readLogarithms(input.trim()));
    final invalid = AnalysisResult(originalFunction: input, isValid: false);
    if (!_hasX.hasMatch(function)) return invalid;
    final f = _compile(function);
    final first = _differentiate(function);
    if (f == null && first == null) return invalid;
    final second = first == null ? null : _differentiate(first);
    // Without a derivative its slope still shows where a function turns.
    final f1 = first != null
        ? _compile(first)
        : f == null
            ? null
            : (double x) {
                final left = f(x - 1e-6), right = f(x + 1e-6);
                return left == null || right == null
                    ? null
                    : (right - left) / 2e-6;
              };
    final f2 = second == null ? null : _compile(second);

    CurvePoint point(_Zero zero, CurvePointKind kind) {
      final y = _valueAt(function, f, zero);
      return CurvePoint(kind, zero.text, y, zero.value,
          yValue: f?.call(zero.value), approximate: zero.approximate);
    }

    final roots = _zeros(function, f);
    final critical = first == null && f1 == null
        ? const _Zeros([], CurveCoverage.unknown)
        : _zeros(first, f1);
    final bends = second == null
        ? const _Zeros([], CurveCoverage.unknown)
        : _zeros(second, f2);

    final extrema = [
      for (final (i, zero) in critical.found.indexed)
        // A solution at which the function has no value is none.
        if (f == null || f(zero.value) != null)
          point(zero, _extremum(critical.found, i, f1)),
      // A kink, as in abs(x), has no derivative but is an extremum.
      if (f != null && f1 != null)
        for (final x in critical.jumps)
          if (_continuous(f, x))
            point(
                _named(x, (value) => f(value) != null),
                _change(f1, x, 1e-4) > 0
                    ? CurvePointKind.minimum
                    : CurvePointKind.maximum),
    ]..sort((a, b) => a.value.compareTo(b.value));

    return AnalysisResult(
      originalFunction: input,
      firstDerivative: first,
      secondDerivative: second,
      yIntercept: _valueAt(function, f, const _Zero('0', 0)),
      roots: CurvePoints(
          [for (final zero in roots.found) point(zero, CurvePointKind.root)],
          roots.coverage),
      criticalPoints: CurvePoints(extrema, critical.coverage),
      inflectionPoints: CurvePoints([
        for (final (i, zero) in bends.found.indexed)
          // f'' has to change its sign: x^4 has no inflection point at 0.
          if (f2 == null || _change(f2, zero.value, _gap(bends.found, i)) != 0)
            if (f == null || f(zero.value) != null)
              point(zero, CurvePointKind.inflection),
      ], bends.coverage),
    );
  }

  /// f([at]) and f'([at]) for a tangent, exactly where the engine can, and as
  /// numbers.
  ({String y, String slope, double yValue, double slopeValue})? tangent(
      String function, String at) {
    final x = NumericFallbackEvaluator.evalNumeric(at);
    final first = _differentiate(function);
    if (x == null || first == null) return null;
    final zero = _Zero(at, x);
    final f = _compile(function), f1 = _compile(first);
    final y = _valueAt(function, f, zero);
    // A straight line has a derivative without x.
    final slope = _hasX.hasMatch(explicitProducts(first))
        ? _valueAt(first, f1, zero)
        : first;
    final yValue = f?.call(x), slopeValue = f1?.call(x);
    return y == null || slope == null || yValue == null || slopeValue == null
        ? null
        : (y: y, slope: slope, yValue: yValue, slopeValue: slopeValue);
  }

  /// The value of [function] at a point of another one.
  String? valueAt(String function, CurvePoint at) => _valueAt(
      function, _compile(function), _Zero(at.x, at.value, approximate: at.approximate));

  // -- Expressions ----------------------------------------------------------

  String? _differentiate(String expression) {
    try {
      final result =
          _engine.differentiate(expression, 'x').replaceAll(_zeroImaginary, '');
      // `Derivative(abs(x), x)` only repeats the question.
      return result.isEmpty ||
              result.startsWith('Error') ||
              result.contains('Derivative(')
          ? null
          : result.trim();
    } catch (_) {
      return null;
    }
  }

  _Function? _compile(String expression) {
    final compiled =
        NumericFallbackEvaluator.compile(expression.replaceAll('**', '^'));
    if (compiled == null) return null;
    double? value(double x) {
      final y = compiled.evaluate({'x': x});
      return y != null && y.isFinite ? y : null;
    }

    // Further variables leave nothing to calculate with.
    for (final x in const [0.37, 1.93, -0.71, 5.3, -4.7, 9.1]) {
      if (value(x) != null) return value;
    }
    return null;
  }

  static String _substitute(String expression, String value) =>
      explicitProducts(expression).replaceAll(_hasX, '($value)');

  /// f at [zero], exactly if the engine knows it and agrees with the number.
  String? _valueAt(String function, _Function? f, _Zero zero) {
    final expected = f?.call(zero.value);
    if (f != null && expected == null) return null;
    if (!zero.approximate) {
      try {
        final result = _engine
            .evaluate(_substitute(function, zero.text))
            .replaceAll(_zeroImaginary, '')
            .trim();
        if (!result.startsWith('Error') && !_noValue.hasMatch(result)) {
          final value = NumericFallbackEvaluator.evalNumeric(
              result.replaceAll('**', '^'));
          if (expected == null && value == null) return result;
          if (value != null &&
              (expected == null ||
                  (value - expected).abs() <=
                      1e-9 * math.max(1, expected.abs()))) {
            return double.tryParse(result) == null ? result : _rounded(value);
          }
        }
      } catch (_) {
        // The number is still there.
      }
    }
    return expected == null ? null : _rounded(expected);
  }

  static String rounded(double value) => _rounded(value);

  static String _rounded(double value) {
    if (value.abs() < 1e-12) return '0';
    final text = value.toStringAsPrecision(7);
    return double.parse(text) == value.roundToDouble() && value.abs() < 1e6
        ? value.round().toString()
        : text.contains('e') || !text.contains('.')
            ? text
            : text.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  // -- Zeros ----------------------------------------------------------------

  /// Where [expression] is zero: from the solver if its answers hold and none
  /// is missing, otherwise from a search.
  _Zeros _zeros(String? expression, _Function? h) {
    final solved = expression == null ? null : _solve(expression, h);
    if (h == null) {
      return solved == null
          ? const _Zeros([], CurveCoverage.unknown)
          : _Zeros(solved, CurveCoverage.complete);
    }
    final searched = _search(h);
    if (searched == null) return const _Zeros([], CurveCoverage.everywhere);
    bool known(double x) =>
        solved
            ?.any((z) => (z.value - x).abs() <= 1e-6 * math.max(1, x.abs())) ??
        false;
    final missing = [
      for (final x in searched.zeros)
        if (!known(x))
          _named(x, (value) {
            final near = h(value);
            return near != null &&
                near.abs() <= 1e-12 * math.max(1, _around(h, value));
          }),
    ];
    return _Zeros(
        [...?solved, ...missing]..sort((a, b) => a.value.compareTo(b.value)),
        solved != null && missing.isEmpty
            ? CurveCoverage.complete
            : CurveCoverage.searched,
        jumps: searched.jumps);
  }

  /// The solver's real solutions, or null if it has no usable answer.
  List<_Zero>? _solve(String expression, _Function? h) {
    String text;
    if (!_hasX.hasMatch(expression)) {
      final value = NumericFallbackEvaluator.evalNumeric(expression);
      return value != null && value != 0 ? const [] : null;
    }
    try {
      text = _engine.solve(expression, 'x').trim();
    } catch (_) {
      return null;
    }
    final match = RegExp(r'^x\s*=\s*(.+)$').firstMatch(text);
    if (match == null) return null;
    text = match[1]!;
    if (text == '(no solutions)' || text == '(no real solutions)') {
      return const [];
    }
    if ((text.startsWith('{') && text.endsWith('}')) ||
        (text.startsWith('[') && text.endsWith(']'))) {
      text = text.substring(1, text.length - 1);
    }
    final zeros = <_Zero>[];
    for (final part in _split(text)) {
      final solution = part.replaceAll(_zeroImaginary, '').trim();
      if (_imaginary.hasMatch(solution)) continue;
      final value =
          NumericFallbackEvaluator.evalNumeric(solution.replaceAll('**', '^'));
      if (value == null || !value.isFinite) return null;
      if (h != null) {
        final near = h(value);
        // Compared with its surroundings, the value there must be nothing.
        if (near == null ||
            near.abs() > 1e-6 * math.max(_around(h, value), 1e-9)) {
          return null;
        }
      }
      if (zeros.any((z) => (z.value - value).abs() < 1e-12)) {
        continue;
      }
      final decimal = double.tryParse(solution);
      zeros.add(decimal == null
          ? _Zero(solution, value)
          : _Zero(_rounded(decimal), value,
              approximate: double.parse(_rounded(decimal)) != decimal));
    }
    return zeros;
  }

  static double _around(_Function h, double x) {
    final d = 1e-3 * math.max(1.0, x.abs());
    return math.max((h(x + d) ?? 0).abs(), (h(x - d) ?? 0).abs());
  }

  static List<String> _split(String list) {
    final parts = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < list.length; i++) {
      final c = list[i];
      if ('([{'.contains(c)) depth++;
      if (')]}'.contains(c)) depth--;
      if (c == ',' && depth == 0) {
        parts.add(list.substring(start, i));
        start = i + 1;
      }
    }
    return parts..add(list.substring(start));
  }

  /// Zeros and sign changes without a zero, or null if [h] is zero everywhere.
  ({List<double> zeros, List<double> jumps})? _search(_Function h) {
    // Off the round numbers: a pole or a zero rarely falls on a sample.
    double at(int i) => from + (to - from) * i / _steps;
    final values = [for (var i = 0; i <= _steps; i++) h(at(i))];
    final defined = values.whereType<double>();
    if (defined.isNotEmpty && defined.every((v) => v.abs() < 1e-13)) {
      return null;
    }
    final zeros = <double>[], jumps = <double>[];
    for (var i = 0; i <= _steps; i++) {
      final v = values[i];
      final before = i > 0 ? values[i - 1] : null;
      final after = i < _steps ? values[i + 1] : null;
      if (v == null) {
        // A kink may fall on a sample, as with abs(x) at 0.
        if (before != null && after != null && before * after < 0) {
          jumps.add(at(i));
        }
        continue;
      }
      if (v == 0) {
        // Not where a tail has become too small to be a number.
        if (before != 0 && after != 0) {
          final jump = before != null &&
              after != null &&
              before * after < 0 &&
              math.min(before.abs(), after.abs()) > .5 * _reach(h, at(i));
          (jump ? jumps : zeros).add(at(i));
        }
        continue;
      }
      if (after != null && after != 0 && v * after < 0) {
        final x = _bisect(h, at(i), at(i + 1));
        final near = h(x);
        if (near != null &&
            near.abs() < 1e-6 * math.max(v.abs(), after.abs())) {
          zeros.add(x);
        } else {
          jumps.add(x);
        }
      } else if (before != null &&
          after != null &&
          before * v > 0 &&
          v * after > 0 &&
          v.abs() <= before.abs() &&
          v.abs() <= after.abs()) {
        // Touches the axis without crossing it.
        final x = _lowest(h, at(i - 1), at(i + 1));
        final near = h(x);
        if (near != null &&
            near.abs() < 1e-12 * math.min(before.abs(), after.abs())) {
          zeros.add(x);
        }
      }
    }
    return (zeros: zeros, jumps: jumps);
  }

  /// How large [h] is close to [x]; a jump keeps it, a zero does not.
  static double _reach(_Function h, double x) {
    const step = (to - from) / _steps;
    return math.max((h(x - step) ?? 0).abs(), (h(x + step) ?? 0).abs()) *
        ((h(x - step / 100) ?? 0).abs() >
                .5 * (h(x - step) ?? double.infinity).abs()
            ? 1
            : double.infinity);
  }

  static double _bisect(_Function h, double low, double high) {
    final negative = h(low)! < 0;
    for (var i = 0; i < 80; i++) {
      final middle = (low + high) / 2;
      final v = h(middle);
      if (v == 0) return middle;
      if (v == null) return middle;
      if ((v < 0) == negative) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return (low + high) / 2;
  }

  static double _lowest(_Function h, double low, double high) {
    double size(double x) => h(x)?.abs() ?? double.infinity;
    for (var i = 0; i < 120; i++) {
      final a = low + (high - low) / 3, b = high - (high - low) / 3;
      if (size(a) < size(b)) {
        high = b;
      } else {
        low = a;
      }
    }
    return (low + high) / 2;
  }

  /// Calls [x] by a fraction or a part of pi if it is one, which [holds] has
  /// to confirm.
  static _Zero _named(double x, bool Function(double value) holds) {
    for (final (unit, name) in [(1.0, ''), (math.pi, 'pi')]) {
      for (final d in const [1, 2, 3, 4, 5, 6, 8]) {
        final n = (x / unit * d).round();
        final value = n * unit / d;
        // A touching zero is found less precisely than a crossing one.
        if ((value - x).abs() > 1e-7 || (n == 0 && name.isNotEmpty)) continue;
        final whole = name.isEmpty
            ? '$n'
            : n.abs() == 1
                ? '${n < 0 ? '-' : ''}$name'
                : '$n*$name';
        final text = d > 1 ? '$whole/$d' : whole;
        if (holds(value)) return _Zero(text, value);
        return _Zero(_rounded(x), x, approximate: true);
      }
    }
    return _Zero(_rounded(x), x, approximate: true);
  }

  // -- Kinds ----------------------------------------------------------------

  /// A distance from zero [i] that stays clear of its neighbours.
  static double _gap(List<_Zero> zeros, int i) {
    final x = zeros[i].value;
    var gap = 1e-3 * math.max(1.0, x.abs());
    for (final (j, other) in zeros.indexed) {
      if (j != i) gap = math.min(gap, (other.value - x).abs() / 2);
    }
    return gap;
  }

  /// 1 where [h] changes from negative to positive, -1 the other way, else 0.
  static int _change(_Function h, double x, double gap) {
    final left = h(x - gap), right = h(x + gap);
    if (left == null || right == null || left * right >= 0) return 0;
    return right > 0 ? 1 : -1;
  }

  static CurvePointKind _extremum(List<_Zero> zeros, int i, _Function? f1) {
    if (f1 == null) return CurvePointKind.critical;
    final x = zeros[i].value, gap = _gap(zeros, i);
    if (f1(x - gap) == null || f1(x + gap) == null) {
      return CurvePointKind.critical;
    }
    return switch (_change(f1, x, gap)) {
      1 => CurvePointKind.minimum,
      -1 => CurvePointKind.maximum,
      _ => CurvePointKind.saddle,
    };
  }

  static bool _continuous(_Function f, double x) {
    final here = f(x);
    if (here == null) return false;
    double? apart(double d) {
      final left = f(x - d), right = f(x + d);
      if (left == null || right == null) return null;
      return math.max((left - here).abs(), (right - here).abs());
    }

    final far = apart(1e-3), close = apart(1e-6);
    return far != null && close != null && (close < far / 10 || close == 0);
  }
}

class _Zero {
  final String text;
  final double value;
  final bool approximate;
  const _Zero(this.text, this.value, {this.approximate = false});
}

class _Zeros {
  final List<_Zero> found;
  final CurveCoverage coverage;

  /// Where the sign changes in a jump or at a pole.
  final List<double> jumps;
  const _Zeros(this.found, this.coverage, {this.jumps = const []});
}
