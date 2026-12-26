part of 'analysis_engine.dart';

// What a curve looks like as a whole: where it is, how high it gets, what it
// comes close to and what repeats. Each answer is null where it is not known;
// nothing is guessed from a picture.

enum CurveSymmetry { even, odd, none }

class CurveShape {
  /// `x ≥ 2`
  final String? domain;

  /// `y ≥ -3`
  final String? range;

  /// `x = 2`, `y = 0`, `y = x + 1`; empty if there are none.
  final List<String>? asymptotes;
  final CurveSymmetry? symmetry;

  /// `2*pi`; null as well if nothing repeats.
  final String? period;

  const CurveShape(
      {this.domain, this.range, this.asymptotes, this.symmetry, this.period});
}

/// Where [f] goes at an end: a height, or up or down without one.
typedef _End = ({String text, double value, bool open});

extension CurveShapes on AnalysisEngine {
  /// The shape of [input], a function of x; [found] is its analysis.
  CurveShape shape(String input, {AnalysisResult? found}) {
    final function = explicitProducts(readLogarithms(input.trim()));
    if (!AnalysisEngine._hasX.hasMatch(function)) return const CurveShape();
    final f = _compile(function);
    if (f == null) return const CurveShape();
    final period = _period(function, f);
    final domain = InequalitySolver.domain(function, 'x');
    final known = !domain.startsWith('Error');
    return CurveShape(
      domain: known ? domain : null,
      range: known
          ? _range(function, f, found ?? analyze(function), period?.$2)
          : null,
      asymptotes: known ? _asymptotes(function, f, domain) : null,
      symmetry: _symmetry(f),
      period: period?.$1,
    );
  }

  /// The zeros of [input] from [low] to [high], or null if some may be missing.
  List<({String text, double value})>? zerosBetween(
      String input, double low, double high) {
    final f = _compile(input);
    if (f == null) return null;
    bool inside(double x) =>
        (x >= low || _same(x, low)) &&
        (x <= high || _same(x, high));
    final out = <({String text, double value})>[];
    void add(String text, double value) {
      if (inside(value) && !out.any((z) => (z.value - value).abs() < 1e-9)) {
        out.add((text: text, value: value));
      }
    }

    final families = InequalitySolver.solutions(input, 'x');
    if (families != null && families.any((s) => s.contains('*n'))) {
      if (!low.isFinite || !high.isFinite) return null;
      double? at(String s, int n) => NumericFallbackEvaluator.evalNumeric(
          s.replaceAll('**', '^'), {'n': n.toDouble()});
      for (final s in families) {
        final start = at(s, 0), next = at(s, 1);
        if (start == null || next == null) return null;
        final step = next - start;
        if (step == 0) {
          add(s, start);
          continue;
        }
        final a = (low - start) / step, b = (high - start) / step;
        final first = math.min(a, b).floor(), last = math.max(a, b).ceil();
        if (last - first > 200) return null;
        for (var n = first; n <= last; n++) {
          final x = at(s, n);
          if (x == null) return null;
          // Where the function has no value is no solution.
          final near = f(x);
          if (near == null || near.abs() > 1e-6) continue;
          add(_turns(x), x);
        }
      }
    } else if (_solve(input, f) case final solved?) {
      for (final z in solved) {
        add(z.text, z.value);
      }
    } else {
      if (!low.isFinite || !high.isFinite) return null;
      // Looks where it has been asked to, on a little more than that
      const from = AnalysisEngine.from, to = AnalysisEngine.to;
      final edge = (high - low) * 1e-3;
      double real(double t) =>
          low - edge + (t - from) * (high - low + 2 * edge) / (to - from);
      final searched = _search((t) => f(real(t)));
      if (searched == null) return null;
      for (final t in searched.zeros) {
        final name = AnalysisEngine._named(real(t), (value) {
          final near = f(value);
          return near != null &&
              near.abs() <=
                  1e-12 * math.max(1, AnalysisEngine._around(f, value));
        });
        add(name.text, name.value);
      }
    }
    return out..sort((a, b) => a.value.compareTo(b.value));
  }

  /// Every place from [low] to [high] at which [input] may be highest or
  /// lowest, the ends last. Null if one could be missing.
  List<CurvePoint>? candidates(String input, String low, String high) {
    final function = explicitProducts(readLogarithms(input.trim()));
    final f = _compile(function), slope = _differentiate(function);
    double? number(String s) =>
        NumericFallbackEvaluator.evalNumeric(explicitProducts(s));
    final from = number(low), to = number(high);
    if (f == null || slope == null || from == null || to == null) return null;
    if (!from.isFinite || !to.isFinite || from >= to) return null;
    CurvePoint? point(String text, double x) {
      final y = f(x);
      if (y == null) return null;
      final named = _valueAt(function, f, _Zero(text, x));
      return CurvePoint(CurvePointKind.root, text,
          named == null ? AnalysisEngine._rounded(y) : _height(named, y), x,
          yValue: y);
    }

    final still = zerosBetween(slope, from, to);
    if (still == null) return null;
    final found = <CurvePoint?>[
      for (final z in still)
        if (!_same(z.value, from) && !_same(z.value, to))
          point(z.text, z.value),
      // Kinks, as of abs(x)
      for (final p in analyze(function).criticalPoints.points)
        if (p.value > from &&
            p.value < to &&
            !_same(p.value, from) &&
            !_same(p.value, to) &&
            !still.any((z) => (z.value - p.value).abs() < 1e-6))
          point(p.x, p.value),
      point(_turns(from), from),
      point(_turns(to), to),
    ];
    if (found.contains(null)) return null;
    final points = found.cast<CurvePoint>();
    final heights = [for (final p in points) p.yValue!];
    final least = heights.reduce(math.min), most = heights.reduce(math.max);
    final slack = 1e-7 * math.max(1, math.max(least.abs(), most.abs()));
    // A pole, a gap or a turning point that was missed
    for (var i = 1; i < 997; i++) {
      final y = f(from + (to - from) * i / 997);
      if (y == null || y < least - slack || y > most + slack) return null;
    }
    return points;
  }

  /// `5*pi/12`, or a rounded number
  static String _turns(double x) {
    for (final (unit, name) in [(1.0, ''), (math.pi, 'pi')]) {
      for (var d = 1; d <= 24; d++) {
        final n = (x / unit * d).round();
        if ((n * unit / d - x).abs() > 1e-11 * math.max(1, x.abs())) continue;
        final top = name.isEmpty || n == 0
            ? '$n'
            : switch (n) { 1 => name, -1 => '-$name', _ => '$n*$name' };
        return d == 1 || n == 0 ? top : '$top/$d';
      }
    }
    return AnalysisEngine._rounded(x);
  }

  // -- Symmetry and period --------------------------------------------------

  static const _samples = [
    .0137, .137, .271, .531, .777, 1.137, 1.414, 1.93, 2.31, 2.718, 3.33, //
    4.1, 5.07, 6.61, 7.77, 9.13, 11.9,
  ];

  static bool _same(double a, double b) =>
      a == b ||
      a.isFinite &&
          b.isFinite &&
          (a - b).abs() <= 1e-9 * math.max(1, math.max(a.abs(), b.abs()));

  static CurveSymmetry? _symmetry(_Function f) {
    var even = true, odd = true, both = 0;
    for (final x in _samples) {
      final right = f(x), left = f(-x);
      if (right == null && left == null) continue;
      if (right == null || left == null) return CurveSymmetry.none;
      both++;
      even &= _same(right, left);
      odd &= _same(right, -left);
    }
    if (both < 6) return null;
    // Zero everywhere is both, and nothing to mention.
    if (even == odd) return even ? null : CurveSymmetry.none;
    return even ? CurveSymmetry.even : CurveSymmetry.odd;
  }

  /// The shortest length after which the curve repeats, if every x stands in
  /// a sine or the like.
  static (String, double)? _period(String function, _Function f) {
    final tree = SymbolicCalculus.read(function);
    if (tree == null) return null;
    final rates = <double>[];
    bool inside(SymExpr e) {
      if (!containsSymbol(e, 'x')) return true;
      if (e is SymCall &&
          const {'sin', 'cos', 'tan', 'cot', 'sec', 'csc'}.contains(e.name)) {
        // Only a straight line within it keeps the pace.
        final u = SymbolicCalculus.show(e.args.single);
        double? at(double x) =>
            NumericFallbackEvaluator.evalNumeric(u, {'x': x});
        final a = at(0), b = at(1), c = at(2.5);
        if (a == null || b == null || c == null) return false;
        if (!_same(c - a, 2.5 * (b - a)) || b == a) return false;
        rates.add((b - a).abs());
        return true;
      }
      return switch (e) {
        SymAdd(:final terms) => terms.every(inside),
        SymMul(:final factors) => factors.every(inside),
        SymPow(:final base, :final exponent) => inside(base) && inside(exponent),
        SymCall(:final args) => args.every(inside),
        _ => false,
      };
    }

    if (!inside(tree) || rates.isEmpty) return null;
    // 2π/rate each; together after a common multiple.
    final least = rates.reduce(math.min);
    for (var k = 1; k <= 60; k++) {
      final whole = 2 * math.pi / least * k;
      final turns = [for (final r in rates) whole * r / (2 * math.pi)];
      if (turns.any((t) => (t - t.round()).abs() > 1e-9)) continue;
      bool repeats(double p) => _samples.every((x) {
            final a = f(x), b = f(x + p);
            return a == null ? b == null : b != null && (a - b).abs() < 1e-7 * math.max(1, a.abs());
          });
      if (!repeats(whole)) return null;
      var shortest = whole;
      for (var d = 2; d <= 24; d++) {
        if (repeats(whole / d)) shortest = whole / d;
      }
      final name = AnalysisEngine._named(shortest, (_) => true);
      return (name.text, shortest);
    }
    return null;
  }

  // -- Ends -----------------------------------------------------------------

  /// The limit of [function] far to the right or left.
  double? _far(String function, String point, void Function(String) text) {
    String limit;
    try {
      limit = _engine.limit(function, 'x', point).trim();
    } catch (_) {
      return null;
    }
    final infinite = RegExp(r'^([-+]?)(?:∞|oo|inf|infinity)$').firstMatch(limit);
    if (infinite != null) {
      return infinite[1] == '-' ? double.negativeInfinity : double.infinity;
    }
    if (limit.startsWith('Error')) return null;
    final value =
        NumericFallbackEvaluator.evalNumeric(limit.replaceAll('**', '^'));
    if (value == null || !value.isFinite) return null;
    // -1.570796327 is -pi/2.
    text(limit.contains('.') ? AnalysisEngine._named(value, (_) => true).text : limit);
    return value;
  }

  /// Where [f] goes beside [x], on the side of [sign].
  static _End? _beside(_Function f, double x, int sign) {
    final values = [
      for (final d in const [1e-3, 1e-5, 1e-7, 1e-9])
        f(x + sign * d * math.max(1, x.abs()))
    ];
    if (values.contains(null)) return null;
    final v = values.cast<double>();
    final steps = [for (var i = 1; i < 4; i++) v[i] - v[i - 1]];
    // Settles down
    if (steps[2].abs() <= 1e-5 * math.max(1, v[3].abs()) &&
        steps[1].abs() <= .2 * math.max(steps[0].abs(), 1e-6)) {
      final name = AnalysisEngine._named(v[3], (_) => true);
      return (text: name.text, value: name.value, open: true);
    }
    // Grows by as much with each step or more, all in one direction
    final up = steps.every((s) => s > 0), down = steps.every((s) => s < 0);
    if (!up && !down || steps[2].abs() < .8 * steps[0].abs()) return null;
    return (
      text: '',
      value: up ? double.infinity : double.negativeInfinity,
      open: true
    );
  }

  List<String>? _asymptotes(String function, _Function f, String domain) {
    final out = <String>[];
    final gaps = InequalitySolver.periodicGaps(function, 'x');
    if (gaps == null) return null;
    if (gaps.isNotEmpty) {
      out.addAll([for (final g in gaps) 'x = $g']);
    } else {
      final edges = InequalitySolver.edges(function, 'x');
      if (edges == null) return null;
      for (final e in edges) {
        if (!e.open) continue;
        final sides = [
          for (final s in const [-1, 1])
            if (f(e.value + s * 1e-6) != null) _beside(f, e.value, s)
        ];
        if (sides.any((s) => s != null && s.value.isInfinite)) {
          out.add('x = ${e.text}');
        } else if (sides.contains(null)) {
          return null;
        }
      }
    }
    for (final (point, x) in const [('-oo', -1e4), ('oo', 1e4)]) {
      // Not where there is no curve
      if (f(x) == null && f(x * 1.7) == null) continue;
      String? height, slope;
      final end = _far(function, point, (t) => height = t);
      if (end == null) {
        // sin(x) comes close to nothing.
        if (_period(function, f) != null) continue;
        return null;
      }
      // A straight piece, as of abs(x), is no asymptote of itself.
      bool own(double m, double b) => const [3.1, 4.7, 9.1, 12.3].every((s) {
            final at = x.sign * s, y = f(at);
            return y != null && _same(y, m * at + b);
          });
      if (end.isFinite) {
        final line = 'y = $height';
        if (!own(0, end) && !out.contains(line)) out.add(line);
        continue;
      }
      // Grows faster than any line, or like one
      final rate = _far('($function)/x', point, (t) => slope = t);
      if (rate == null) return null;
      if (rate.isInfinite || rate == 0) continue;
      final rest = _far('($function) - ($slope)*x', point, (t) => height = t);
      if (rest == null) return null;
      if (rest.isInfinite) continue;
      final line = 'y = ${_straight(slope!, rate, height!, rest)}';
      if (!own(rate, rest) && !out.contains(line)) out.add(line);
    }
    return out;
  }

  static String _straight(String slope, double m, String height, double b) {
    final lead = m == 1
        ? 'x'
        : m == -1
            ? '-x'
            : RegExp(r'^-?[\d.]+$').hasMatch(slope)
                ? '$slope*x'
                : '($slope)*x';
    if (b == 0) return lead;
    final below = height.startsWith('-') &&
        !height.substring(1).contains(RegExp('[-+]'));
    return below ? '$lead - ${height.substring(1)}' : '$lead + $height';
  }

  // -- Range ----------------------------------------------------------------

  String? _range(
      String function, _Function f, AnalysisResult found, double? period) {
    final turns = found.criticalPoints;
    // Without all turning points the highest may be missing.
    if (turns.coverage == CurveCoverage.unknown) return null;
    if (turns.coverage == CurveCoverage.everywhere) {
      final y = found.yIntercept ?? '${f(1)}';
      return InequalitySolver.edges(function, 'x')?.isEmpty ?? false
          ? 'y = $y'
          : null;
    }
    if (period == null && !_allTurns(function, f, turns)) return null;
    var edges = InequalitySolver.edges(function, 'x');
    final gaps = InequalitySolver.periodicGaps(function, 'x');
    if (gaps == null) return null;
    if (gaps.isNotEmpty) {
      // One period says it all; its poles from the pattern
      edges = [
        for (final g in gaps)
          for (var n = -8; n <= 8; n++)
            if (NumericFallbackEvaluator.evalNumeric(g, {'n': n.toDouble()})
                case final x? when x.abs() < 40)
              (text: g, value: x, open: true)
      ]..sort((a, b) => a.value.compareTo(b.value));
    }
    if (edges == null) return null;

    final pieces = <({_End low, _End high})>[];
    final bounds = [null, ...edges, null];
    for (var i = 0; i + 1 < bounds.length; i++) {
      final a = bounds[i], b = bounds[i + 1];
      if (period != null && gaps.isNotEmpty && (a == null || b == null)) {
        continue;
      }
      final from = a?.value ?? double.negativeInfinity;
      final to = b?.value ?? double.infinity;
      final middle = a == null
          ? (b == null ? .137 : to - 1)
          : b == null
              ? from + 1
              : (from + to) / 2;
      if (f(middle) == null) continue;
      final ends = <_End>[
        for (final p in turns.points)
          if (p.value > from && p.value < to && p.yValue != null && p.y != null)
            (text: _height(p.y!, p.yValue!), value: p.yValue!, open: false)
      ];
      for (final (edge, sign, point) in [(a, 1, '-oo'), (b, -1, 'oo')]) {
        if (edge == null) {
          if (period != null) continue;
          String? text;
          final value = _far(function, point, (t) => text = t);
          if (value == null) return null;
          ends.add((text: text ?? '', value: value, open: true));
        } else if (!edge.open) {
          final zero = _Zero(edge.text, edge.value);
          final y = _valueAt(function, f, zero), v = f(edge.value);
          if (y == null || v == null) return null;
          ends.add((text: y, value: v, open: false));
        } else {
          final end = _beside(f, edge.value, sign);
          if (end == null) return null;
          ends.add(end);
        }
      }
      if (ends.isEmpty) return null;
      // Up at both ends and no lowest point between them: one is missing.
      if (ends.every((e) => e.value == ends.first.value && e.value.isInfinite)) {
        if (period != null) continue;
        return null;
      }
      _End most(bool Function(double, double) better) => ends.reduce((p, q) =>
          _same(p.value, q.value) || p.value == q.value
              ? (p.open ? q : p)
              : better(p.value, q.value)
                  ? p
                  : q);
      pieces.add((low: most((p, q) => p < q), high: most((p, q) => p > q)));
    }
    if (pieces.isEmpty) return null;

    // Nothing may lie outside, or a turning point has been missed.
    for (var x = -30.0; x <= 30; x += .173) {
      final y = f(x);
      if (y == null) continue;
      final slack = 1e-7 * math.max(1, y.abs());
      if (!pieces.any((p) =>
          y >= p.low.value - slack && y <= p.high.value + slack)) {
        return null;
      }
    }

    pieces.sort((a, b) => a.low.value.compareTo(b.low.value));
    final joined = [pieces.first];
    for (final p in pieces.skip(1)) {
      final last = joined.last;
      final meet = p.low.value < last.high.value - 1e-9 ||
          _same(p.low.value, last.high.value) && !(p.low.open && last.high.open);
      if (!meet) {
        joined.add(p);
      } else if (p.high.value > last.high.value ||
          _same(p.high.value, last.high.value) && !p.high.open) {
        joined.last = (low: last.low, high: p.high);
      }
      final now = joined.last;
      if (meet && _same(now.low.value, p.low.value) && !p.low.open) {
        joined.last = (low: p.low, high: now.high);
      }
    }
    // All numbers but some
    if (joined.length > 1 &&
        joined.first.low.value == double.negativeInfinity &&
        joined.last.high.value == double.infinity &&
        [for (var i = 1; i < joined.length; i++) i].every((i) =>
            _same(joined[i].low.value, joined[i - 1].high.value))) {
      return joined.skip(1).map((p) => 'y ≠ ${p.low.text}').join(' ∧ ');
    }
    return joined.map((p) {
      final (low, high) = (p.low, p.high);
      if (low.value.isInfinite && high.value.isInfinite) return 'y ∈ ℝ';
      final l = low.open ? '<' : '≤', h = high.open ? '<' : '≤';
      if (low.value.isInfinite) return 'y $h ${high.text}';
      if (high.value.isInfinite) return 'y ${low.open ? '>' : '≥'} ${low.text}';
      return '${low.text} $l y $h ${high.text}';
    }).join(' ∨ ');
  }

  /// `exp(-1)` for 0.3678794 and `sqrt(2)/2` for 0.7071068
  static String _height(String text, double value) {
    if (!text.contains('.')) return text;
    final sign = value < 0 ? '-' : '', size = value.abs();
    bool close(double v) => (v - size).abs() <= 1e-10 * size;
    for (var k = -3; k <= 3; k++) {
      if (k != 0 && close(math.exp(k))) return '${sign}exp($k)';
    }
    for (var d = 1; d <= 9; d++) {
      final square = size * size * d * d, n = square.round();
      if (n < 1 || n > 999 || (square - n).abs() > 1e-9 * n) continue;
      return '${sign}sqrt($n)${d > 1 ? '/$d' : ''}';
    }
    return text;
  }

  /// Whether no turning point can be missing: the solver knew them all, or
  /// far out the slope has settled on one sign.
  bool _allTurns(String function, _Function f, CurvePoints turns) {
    if (turns.coverage == CurveCoverage.complete) return true;
    double? slope(double x) {
      final a = f(x * 1.0001), b = f(x);
      return a == null || b == null ? null : (a - b) * (x < 0 ? -1 : 1);
    }

    for (final side in const [-1, 1]) {
      final signs = {
        for (final x in const [101.0, 137.7, 251.3, 611.9, 1417.1, 3333.3])
          if (slope(side * x) case final s? when s != 0) s.sign
      };
      if (signs.length > 1) return false;
    }
    return true;
  }
}
