// lib/engine/graph_tools.dart
//
// What can be measured on a graph: where curves meet, the tangent at a point,
// the area under a curve or between two, and the curve through data points.

import 'dart:math' as math;

import 'graph_expression.dart';
import 'statistics.dart';

typedef GraphCurve = double? Function(double x);

double _at(GraphCurve f, double x) {
  final y = f(x);
  return y == null || !y.isFinite ? double.nan : y;
}

/// [x] with no more digits than [pixel], the width of one, can show.
double neatCoordinate(double x, double pixel) {
  if (!x.isFinite || !(pixel > 0) || !pixel.isFinite) return x;
  final digits = -(math.log(pixel) / math.ln10).floor();
  if (digits > 15 || digits < -15) return x;
  // 12 / 10 is 1.2, but 12 * 0.1 is 1.2000000000000002.
  final neat = digits >= 0
      ? (x * math.pow(10.0, digits)).roundToDouble() / math.pow(10.0, digits)
      : (x / math.pow(10.0, -digits)).roundToDouble() * math.pow(10.0, -digits);
  return neat == 0 || !neat.isFinite ? 0 : neat;
}

/// From one [neatCoordinate] to the next.
double neatStep(double pixel) =>
    math.pow(10.0, (math.log(pixel) / math.ln10).floor()).toDouble();

/// Zeros of [f] along [xs]: where it changes its sign, and where it only
/// touches zero. A pole is none. [values] are those at [xs], if known.
List<double> zerosAlong(GraphCurve f, List<double> xs,
    {List<double>? values}) {
  final out = <double>[];
  if (xs.length < 3) return out;
  final near = (xs.last - xs.first).abs() * 1e-7;
  void add(double x) {
    if (out.isEmpty || (x - out.last).abs() > near) out.add(x);
  }

  final ys = values ?? [for (final x in xs) _at(f, x)];
  // Two curves that lie on each other meet everywhere, which is no point.
  final size = ys.where((y) => y.isFinite).fold(0.0, (m, y) => math.max(m, y.abs()));
  final flat = ys.where((y) => y.isFinite && y.abs() <= 1e-13 * math.max(1, size));
  if (size == 0 || flat.length > ys.length / 4) return out;

  for (var i = 1; i < xs.length; i++) {
    final a = ys[i - 1], b = ys[i];
    if (a.isNaN || b.isNaN) continue;
    if (a == 0) {
      // Where they lie on each other for a while there is no single point.
      final before = i > 1 ? ys[i - 2] : double.nan;
      if (b != 0 && before != 0) add(xs[i - 1]);
      continue;
    }
    if (b == 0) {
      if (i == xs.length - 1) add(xs[i]);
      continue;
    }
    if (a.sign != b.sign) {
      var lo = xs[i - 1], hi = xs[i], low = a;
      var bad = false;
      for (var n = 0; n < 60 && hi - lo > near * 1e-6; n++) {
        final mid = (lo + hi) / 2, y = _at(f, mid);
        if (y.isNaN) {
          bad = true;
          break;
        }
        if (y == 0) {
          lo = hi = mid;
          break;
        }
        if (y.sign == low.sign) {
          (lo, low) = (mid, y);
        } else {
          hi = mid;
        }
      }
      // Next to a zero the values are small, next to a pole or a step large.
      final x = (lo + hi) / 2, there = _at(f, x).abs();
      if (!bad && there <= 1e-4 * math.max(a.abs(), b.abs())) add(x);
      continue;
    }
    if (i + 1 >= xs.length || ys[i + 1].isNaN) continue;
    final c = ys[i + 1];
    // The smallest of three on the same side may touch.
    if (c.sign != b.sign || b.abs() > a.abs() || b.abs() > c.abs()) continue;
    // Where it does, the middle one is well below the higher side: 1/4 for a
    // parabola, 1/2 for a corner. Two parallel curves are level everywhere.
    if (b.abs() > 0.9 * math.max(a.abs(), c.abs())) continue;
    var lo = xs[i - 1], hi = xs[i + 1];
    for (var n = 0; n < 80; n++) {
      final p = lo + (hi - lo) / 3, q = hi - (hi - lo) / 3;
      final fp = _at(f, p).abs(), fq = _at(f, q).abs();
      if (fp.isNaN || fq.isNaN) break;
      if (fp < fq) {
        hi = q;
      } else {
        lo = p;
      }
    }
    final x = (lo + hi) / 2;
    if (_at(f, x).abs() < 1e-10 * math.max(1, math.max(a.abs(), c.abs()))) {
      add(x);
    }
  }
  return out;
}

/// The slope of [f] at [x]; NaN at a corner, a jump or an edge.
double slopeAt(GraphCurve f, double x) {
  final h = 1e-4 * math.max(1.0, x.abs());
  final y = _at(f, x);
  final a = _at(f, x - h), b = _at(f, x + h);
  final a2 = _at(f, x - h / 2), b2 = _at(f, x + h / 2);
  if ([y, a, b, a2, b2].any((v) => v.isNaN)) return double.nan;
  final left = (y - a2) / (h / 2), right = (b2 - y) / (h / 2);
  final size = math.max(1.0, math.max(left.abs(), right.abs()));
  if ((left - right).abs() > 0.02 * size) return double.nan;
  final slope = (4 * (b2 - a2) / h - (b - a) / (2 * h)) / 3;
  // What is left of rounding: a slope of 0 or 2, not 2.0000000001.
  final short = double.parse(slope.toStringAsPrecision(9));
  return short.abs() < 1e-9 ? 0 : short;
}

/// ∫ (f - g) and the area between them from [a] to [b], or null where a curve
/// has a gap or no finite area. Without [g] it is the area to the x-axis.
({double integral, double area})? areaBetween(
    GraphCurve f, GraphCurve? g, double a, double b) {
  if (a == b) return (integral: 0, area: 0);
  final lo = math.min(a, b), hi = math.max(a, b);
  double d(double x) => _at(f, x) - (g == null ? 0 : _at(g, x));
  double simpson(double from, double to, int n) {
    final h = (to - from) / n;
    var sum = d(from) + d(to);
    for (var i = 1; i < n; i++) {
      sum += (i.isOdd ? 4 : 2) * d(from + i * h);
    }
    return sum * h / 3;
  }

  final cuts = [
    lo,
    ...zerosAlong(d, [for (var i = 0; i <= 400; i++) lo + (hi - lo) * i / 400])
        .where((x) => x > lo && x < hi),
    hi
  ];
  var integral = 0.0, area = 0.0;
  for (var i = 1; i < cuts.length; i++) {
    final n = math.max(64, 800 ~/ cuts.length ~/ 2 * 2);
    final fine = simpson(cuts[i - 1], cuts[i], 2 * n);
    final coarse = simpson(cuts[i - 1], cuts[i], n);
    if (!fine.isFinite ||
        (fine - coarse).abs() > 1e-3 * math.max(1e-9, fine.abs())) {
      return null;
    }
    // Two steps of Simpson's rule know the next digits as well.
    final part = fine + (fine - coarse) / 15;
    integral += part;
    area += part.abs();
  }
  return (integral: a > b ? -integral : integral, area: area);
}

/// `y = 2x - 1` for a line through ([x], [y]).
String lineText(double slope, double x, double y) {
  final b = y - slope * x;
  final size = math.max(1.0, math.max(y.abs(), (slope * x).abs()));
  final constant = b.abs() < 1e-9 * size ? 0.0 : b;
  if (slope == 0) return 'y = ${shortNumber(constant)}';
  final front = switch (shortNumber(slope)) {
    '1' => 'x',
    '-1' => '-x',
    final s => s.contains('e') ? '$s*x' : '${s}x',
  };
  return constant == 0
      ? 'y = $front'
      : 'y = $front ${constant < 0 ? '-' : '+'} ${shortNumber(constant.abs())}';
}

/// Up to [digits] digits, without zeros at the end.
String shortNumber(double v, [int digits = 6]) {
  if (v == 0) return '0';
  final text = v.toStringAsPrecision(digits);
  final parts = text.split('e');
  final body = parts[0].contains('.')
      ? parts[0].replaceFirst(RegExp(r'\.?0+$'), '')
      : parts[0];
  if (parts.length == 1) return body;
  final power = int.parse(parts[1]);
  return power > 0 && power < 15 ? v.toStringAsFixed(0) : '${body}e$power';
}

// === Data points ============================================================

/// The rows of a table, `1, 2` or `1<tab>2,5`; one number in a row counts
/// from 1. Null where a row is no pair of numbers.
List<(double, double)>? readDataPoints(String text) {
  final rows = [
    for (final line in text.split(RegExp(r'[\r\n]+')))
      if (line.trim().isNotEmpty) line.trim()
  ];
  if (rows.isEmpty) return null;
  // `(1, 2), (3, 4)` as in the graph itself
  if (rows.length == 1 && rows.single.contains('(')) {
    final read = GraphExpression.read(rows.single);
    return read.problem != null || read.kind != GraphKind.points
        ? null
        : _numbers(read.parts);
  }
  List<double?> cells(String row) {
    row = row.replaceAll(RegExp(r'^[(\[{]|[)\]}],?$'), '').trim();
    // With tabs, semicolons or blanks between them, commas are decimal.
    final parts = row.contains(RegExp(r'[\t;|]'))
        ? row.split(RegExp(r'\s*[\t;|]\s*'))
        : RegExp(r',\s|,.*,|\d,\d').hasMatch(row) && !RegExp(r'\d\s+[-\d]').hasMatch(row.replaceAll(RegExp(r',\s+'), ','))
            ? row.split(RegExp(r'\s*,\s*'))
            : row.split(RegExp(r'\s+'));
    return [
      for (final p in parts)
        if (p.isNotEmpty)
          double.tryParse(p.replaceAll('−', '-').replaceFirst(',', '.'))
    ];
  }

  final table = [for (final row in rows) cells(row)];
  // A heading such as `x y`
  if (table.length > 1 && table.first.every((c) => c == null)) table.removeAt(0);
  final width = table.first.length;
  if (width < 1 || width > 2) return null;
  if (table.any((r) => r.length != width || r.any((c) => c == null || !c.isFinite))) {
    return null;
  }
  return [
    for (final (i, r) in table.indexed)
      width == 1 ? (i + 1.0, r[0]!) : (r[0]!, r[1]!)
  ];
}

List<(double, double)>? _numbers(List<String> parts) {
  final values = [for (final p in parts) double.tryParse(p)];
  if (values.contains(null)) return null;
  return [
    for (var i = 0; i + 1 < values.length; i += 2) (values[i]!, values[i + 1]!)
  ];
}

/// The points in a slot of the graph, if they are plain numbers.
List<(double, double)>? pointsOf(String text) {
  final read = GraphExpression.read(text);
  return read.problem != null || read.kind != GraphKind.points
      ? null
      : _numbers([
          for (final p in read.parts) p.replaceAll(RegExp(r'[()\s]'), '')
        ]);
}

String pointsText(List<(double, double)> points) => [
      for (final (x, y) in points) '(${shortNumber(x, 12)}, ${shortNumber(y, 12)})'
    ].join(', ');

enum FitKind { linear, quadratic, cubic, exponential, logarithmic, power }

typedef GraphFit = ({FitKind kind, String formula, double rSquared});

/// The usual curves through [points], the best first. A curve with more terms
/// comes before a simpler one only if it is clearly closer.
List<GraphFit> fitsFor(List<(double, double)> points) {
  final xs = [for (final p in points) p.$1], ys = [for (final p in points) p.$2];
  final different = xs.toSet().length;
  final out = <(GraphFit, double)>[];
  final mean = ys.fold(0.0, (s, y) => s + y) / ys.length;
  final spread = ys.fold(0.0, (s, y) => s + (y - mean) * (y - mean));
  void add(FitKind kind, int terms, String Function() formula,
      double Function(double) f) {
    var rest = 0.0;
    for (var i = 0; i < xs.length; i++) {
      final d = ys[i] - f(xs[i]);
      rest += d * d;
    }
    if (!rest.isFinite) return;
    final r2 = spread == 0 ? (rest < 1e-18 ? 1.0 : 0.0) : 1 - rest / spread;
    // For the order each term costs something, as in the adjusted R².
    final free = xs.length - terms;
    final rank = free <= 0
        ? r2 - 0.01 * terms
        : 1 - (1 - r2) * (xs.length - 1) / free - 1e-9 * terms;
    out.add(((kind: kind, formula: formula(), rSquared: r2), rank));
  }

  void polynomial(FitKind kind, int degree) {
    if (different <= degree) return;
    try {
      final c = Statistics.polynomialFit(xs, ys, degree).coefficients;
      if (c.any((v) => !v.isFinite)) return;
      add(kind, degree + 1, () => _polynomial(c),
          (x) => c.reversed.fold(0.0, (s, v) => s * x + v));
    } on ArgumentError {
      return;
    }
  }

  polynomial(FitKind.linear, 1);
  polynomial(FitKind.quadratic, 2);
  polynomial(FitKind.cubic, 3);
  if (different > 1) {
    double ln(double v) => math.log(v);
    if (ys.every((y) => y > 0)) {
      final e = Statistics.linearFit(xs, [for (final y in ys) ln(y)]);
      final a = math.exp(e.intercept), b = e.slope;
      if (a.isFinite && b != 0) {
        add(FitKind.exponential, 2,
            () => '${shortNumber(a)}*exp(${shortNumber(b)}*x)',
            (x) => a * math.exp(b * x));
      }
    }
    if (xs.every((x) => x > 0)) {
      final l = Statistics.linearFit([for (final x in xs) ln(x)], ys);
      add(
          FitKind.logarithmic,
          2,
          () => '${shortNumber(l.slope)}*ln(x)${_term(l.intercept)}',
          (x) => l.slope * ln(x) + l.intercept);
      if (ys.every((y) => y > 0)) {
        final p = Statistics.linearFit(
            [for (final x in xs) ln(x)], [for (final y in ys) ln(y)]);
        final a = math.exp(p.intercept);
        if (a.isFinite) {
          add(FitKind.power, 2,
              () => '${shortNumber(a)}*x^${p.slope < 0 ? '(${shortNumber(p.slope)})' : shortNumber(p.slope)}',
              (x) => a * math.pow(x, p.slope));
        }
      }
    }
  }
  out.sort((a, b) => b.$2.compareTo(a.$2));
  return [for (final (fit, _) in out) fit];
}

String _term(double v) => v == 0
    ? ''
    : ' ${v < 0 ? '-' : '+'} ${shortNumber(v.abs())}';

String _polynomial(List<double> c) {
  final size = c.fold(0.0, (m, v) => math.max(m, v.abs()));
  final out = StringBuffer();
  for (var i = c.length - 1; i >= 0; i--) {
    // Rounding leaves 1e-15 where there is nothing.
    if (c[i].abs() < 1e-10 * size) continue;
    final x = switch (i) { 0 => '', 1 => '*x', _ => '*x^$i' };
    final n = shortNumber(c[i].abs());
    final term = n == '1' && i > 0 ? x.substring(1) : '$n$x';
    out.write(out.isEmpty
        ? (c[i] < 0 ? '-$term' : term)
        : ' ${c[i] < 0 ? '-' : '+'} $term');
  }
  return out.isEmpty ? '0' : '$out';
}
