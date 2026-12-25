// lib/engine/calc/calc_functions_stats.dart
//
// Statistics, probability distributions, random numbers and regression for
// the extended calculator language.

import 'dart:math' as math;

import '../polynomial.dart' show Rational;
import 'calc_evaluator.dart';
import 'calc_format.dart';
import 'calc_functions.dart';
import 'calc_integers.dart';
import 'calc_number.dart';
import 'calc_units.dart';
import 'calc_value.dart';
import 'special_functions.dart' as sf;

/// Numbers in one shared unit.
class Series {
  const Series(this.values, this.unit);
  final List<Num> values;
  final UnitExpr unit;
  int get length => values.length;
  Quantity show(Num n, [int power = 1]) =>
      Quantity(n, power == 1 ? unit : unit.pow60(power * Dim.one60));
  List<Num> get sorted => [...values]..sort((a, b) => a.compareTo(b));
}

/// Accepts one list or matrix, or the values as separate arguments.
Series seriesOf(List<CalcValue> args, [int least = 1]) {
  final flat = flattenArgs(args).map(asQuantity).toList();
  if (flat.length < least) {
    throw CalcError('at least $least value${least == 1 ? '' : 's'} required');
  }
  final unit = flat.first.unit;
  return Series([
    for (final q in flat)
      q.dim != unit.dim
          ? throw const CalcError('all values need the same kind of unit')
          : convertTo(q, unit).n
  ], unit);
}

Num sumOf(Iterable<Num> v) => v.fold(Num.zero, (a, b) => a + b);
Num meanOf(List<Num> v) => sumOf(v) / Num.int(v.length);
final Num _half = Num.rational(Rational(BigInt.one, BigInt.two));

/// Sum of squared deviations.
Num _spread(List<Num> v) {
  final m = meanOf(v);
  return sumOf(v.map((x) => (x - m) * (x - m)));
}

Num _variance(List<Num> v, {bool population = false}) =>
    _spread(v) / Num.int(population ? v.length : v.length - 1);

/// Quantile by the nine definitions of R's `quantile`; 7 is the default.
Num quantileOf(List<Num> sorted, Num p, [int type = 7]) {
  if (p.re < 0 || p.re > 1) throw const CalcError('the quantile must be from 0 to 100 %');
  final n = sorted.length;
  Num at(int i) => sorted[i.clamp(1, n) - 1];
  final size = Num.int(n);
  Num ratio(int a, int b) => Num.rational(Rational(BigInt.from(a), BigInt.from(b)));
  if (type >= 1 && type <= 3) {
    final np = type == 3 ? size * p - _half : size * p;
    final j = floorNum(np).toInt();
    final whole = np.sameAs(Num.int(j));
    if (type == 1) return at(whole ? j : j + 1);
    if (type == 2) return whole ? (at(j) + at(j + 1)) * _half : at(j + 1);
    return whole && j.isEven ? at(j) : at(j + 1);
  }
  final h = switch (type) {
    4 => size * p,
    5 => size * p + _half,
    6 => (size + Num.one) * p,
    7 => (size - Num.one) * p + Num.one,
    8 => (size + ratio(1, 3)) * p + ratio(1, 3),
    9 => (size + ratio(1, 4)) * p + ratio(3, 8),
    _ => throw const CalcError('the quantile algorithm is 1 to 9'),
  };
  final j = floorNum(h).toInt();
  return at(j) + (h - Num.int(j)) * (at(j + 1) - at(j));
}

(List<Num>, List<Num>) _pairs(CalcValue a, CalcValue b) {
  final x = seriesOf([a], 2).values, y = seriesOf([b], 2).values;
  if (x.length != y.length) throw const CalcError('both lists need the same length');
  return (x, y);
}

Num _crossSpread(List<Num> x, List<Num> y) {
  final mx = meanOf(x), my = meanOf(y);
  return sumOf([for (var i = 0; i < x.length; i++) (x[i] - mx) * (y[i] - my)]);
}

double _correlation(List<Num> x, List<Num> y) {
  final d = _spread(x).re * _spread(y).re;
  if (d == 0) throw const CalcError('a constant list has no correlation');
  return _crossSpread(x, y).re / math.sqrt(d);
}

/// Ranks from 1, ties sharing their mean rank.
List<Num> ranksOf(List<Num> v) {
  final order = List.generate(v.length, (i) => i)..sort((a, b) => v[a].compareTo(v[b]));
  final out = List.filled(v.length, Num.zero);
  for (var i = 0; i < order.length;) {
    var j = i;
    while (j + 1 < order.length && v[order[j + 1]].sameAs(v[order[i]])) {
      j++;
    }
    for (var k = i; k <= j; k++) {
      out[order[k]] = Num.int(i + j + 2) / Num.int(2);
    }
    i = j + 1;
  }
  return out;
}

List<Num> _trimmed(Series s, CalcValue share, {bool replace = false}) {
  final p = asNum(share);
  if (p.re < 0 || p.re >= 0.5) throw const CalcError('the share at each end must be below 50%');
  final cut = floorNum(p * Num.int(s.length)).toInt();
  final v = s.sorted;
  if (!replace) return v.sublist(cut, v.length - cut);
  return [
    for (var i = 0; i < v.length; i++) v[i.clamp(cut, v.length - 1 - cut)]
  ];
}

/// Covariance or correlation between the columns of a data matrix.
CalcValue _columnMatrix(CalcValue m, {required bool population, required bool scaled}) {
  if (m is! ListValue || !m.isMatrix) throw const CalcError('a matrix with one row per observation is required');
  final rows = m.items.cast<ListValue>();
  final columns = [
    for (var c = 0; c < rows.first.items.length; c++) [for (final r in rows) asNum(r.items[c])]
  ];
  if (rows.length < 2) throw const CalcError('at least two rows are required');
  final n = Num.int(population ? rows.length : rows.length - 1);
  return ListValue([
    for (final a in columns)
      ListValue([
        for (final b in columns)
          Quantity(scaled
              ? (identical(a, b) ? Num.one : Num.real(_correlation(a, b)))
              : _crossSpread(a, b) / n)
      ])
  ]);
}

/// Two-sided p-value of Student's t.
double tTwoSided(double t, double df) => sf.betaI(df / (df + t * t), df / 2, 0.5);

double tCdf(double t, double df) {
  final tail = tTwoSided(t, df) / 2;
  return t > 0 ? 1 - tail : tail;
}

double _positive(double v, String name) =>
    v > 0 ? v : throw CalcError('$name must be positive');

/// A distribution function `name(x, params…[, cumulative])`.
CalcFunction _dist(
        String names,
        String params,
        String description,
        String example,
        String expected,
        double Function(double x, List<double> p) density,
        double Function(double x, List<double> p) cumulative) =>
    fn(names, 'Distributions', '${names.split('|').first}(x, $params[, cumulative])',
        '$description Density by default; cumulative = 1 gives P(X ≤ x).', example, expected, (env, a) {
      final count = params.split(',').length;
      final p = [for (var i = 1; i <= count; i++) asReal(a[i])];
      return real((flag(a, count + 1) ? cumulative : density)(asReal(a[0]), p));
    });

double _chiDensity(double x, double k) {
  if (x < 0) return 0;
  if (x == 0) return k < 2 ? double.infinity : (k == 2 ? 0.5 : 0);
  return math.exp((k / 2 - 1) * math.log(x) - x / 2 - k / 2 * math.ln2 - sf.lgamma(k / 2));
}

double _gammaDensity(double x, double k, double t) {
  if (x < 0) return 0;
  if (x == 0) return k < 1 ? double.infinity : (k == 1 ? 1 / t : 0);
  return math.exp((k - 1) * math.log(x) - x / t - k * math.log(t) - sf.lgamma(k));
}

double _tDensity(double x, double v) => math.exp(sf.lgamma((v + 1) / 2) - sf.lgamma(v / 2)) /
    math.sqrt(v * math.pi) * math.pow(1 + x * x / v, -(v + 1) / 2);

double _fDensity(double x, double m, double n) {
  if (x < 0) return 0;
  if (x == 0) return m < 2 ? double.infinity : (m == 2 ? 1 : 0);
  return math.exp(m / 2 * math.log(m / n) + (m / 2 - 1) * math.log(x) -
      (m + n) / 2 * math.log(1 + m * x / n) - sf.lbeta(m / 2, n / 2));
}

double _fCdf(double x, double m, double n) => x <= 0 ? 0 : sf.betaI(m * x / (m * x + n), m / 2, n / 2);

double _logChoose(double n, double k) => sf.lgamma(n + 1) - sf.lgamma(k + 1) - sf.lgamma(n - k + 1);

double binomialPmf(int k, int n, double p) {
  if (n < 0 || p < 0 || p > 1) throw const CalcError('n must be ≥ 0 and p from 0 to 1');
  if (k < 0 || k > n) return 0;
  if (p == 0 || p == 1) return (p == 0 ? k == 0 : k == n) ? 1 : 0;
  // Exact coefficient while it fits a double; logs lose digits early.
  if (n <= 1000) {
    return rationalToDouble(Rational(chooseBig(BigInt.from(n), k), BigInt.one)) * math.pow(p, k) * math.pow(1 - p, n - k);
  }
  return math.exp(_logChoose(n.toDouble(), k.toDouble()) + k * math.log(p) + (n - k) * math.log(1 - p));
}

double _binomialCdf(double x, int n, double p) {
  final k = x.floor();
  if (n < 0 || p < 0 || p > 1) throw const CalcError('n must be ≥ 0 and p from 0 to 1');
  if (k < 0) return 0;
  if (k >= n) return 1;
  return sf.betaI(1 - p, (n - k).toDouble(), k + 1.0);
}

double _poissonPmf(double x, double mu) {
  _positive(mu, 'the rate');
  if (x < 0 || x != x.roundToDouble()) return 0;
  return math.exp(x * math.log(mu) - mu - sf.lgamma(x + 1));
}

double _poissonCdf(double x, double mu) => x < 0 ? 0 : sf.gammaQ(x.floorToDouble() + 1, _positive(mu, 'the rate'));

/// Exact hypergeometric probability of k marked items in n draws.
Num _hyper(int k, int total, int marked, int draws) {
  if (total < 0 || marked < 0 || draws < 0 || marked > total || draws > total) {
    throw const CalcError('the population must be at least as large as the marked items and the draws');
  }
  if (k < 0 || k > draws || k > marked) return Num.zero;
  final ways = chooseBig(BigInt.from(marked), k) * chooseBig(BigInt.from(total - marked), draws - k);
  return Num.rational(Rational(ways, chooseBig(BigInt.from(total), draws)));
}

double _lower(double x, double at, double Function() f) => x < at ? 0 : f();

/// Least-squares polynomial, lowest power first.
List<double> fitPolynomial(List<double> x, List<double> y, int degree) {
  final m = degree + 1;
  if (x.toSet().length < m) throw CalcError('at least $m different x values are required');
  // Centre and scale, then QR by modified Gram–Schmidt.
  final mid = x.reduce((a, b) => a + b) / x.length;
  final span = x.map((v) => (v - mid).abs()).reduce(math.max);
  final q = [for (var j = 0; j < m; j++) [for (final v in x) math.pow((v - mid) / span, j).toDouble()]];
  final r = [for (var j = 0; j < m; j++) List.filled(m, 0.0)];
  double dot(List<double> a, List<double> b) {
    var s = 0.0;
    for (var i = 0; i < a.length; i++) {
      s += a[i] * b[i];
    }
    return s;
  }

  for (var j = 0; j < m; j++) {
    for (var pass = 0; pass < 2; pass++) {
      for (var k = 0; k < j; k++) {
        final c = dot(q[k], q[j]);
        r[k][j] += c;
        for (var i = 0; i < x.length; i++) {
          q[j][i] -= c * q[k][i];
        }
      }
    }
    r[j][j] = math.sqrt(dot(q[j], q[j]));
    for (var i = 0; i < x.length; i++) {
      q[j][i] /= r[j][j];
    }
  }
  final c = List.filled(m, 0.0);
  for (var j = m - 1; j >= 0; j--) {
    c[j] = dot(q[j], y);
    for (var k = j + 1; k < m; k++) {
      c[j] -= r[j][k] * c[k];
    }
    c[j] /= r[j][j];
  }
  // Expand Σ cⱼ((x − mid)/span)ʲ.
  final out = List.filled(m, 0.0);
  for (var j = m - 1; j >= 0; j--) {
    for (var k = m - 1; k > 0; k--) {
      out[k] = out[k - 1] / span - out[k] * mid / span;
    }
    out[0] = c[j] - out[0] * mid / span;
  }
  return out;
}

String polynomialText(List<double> c) {
  final largest = c.map((v) => v.abs()).reduce(math.max);
  final out = StringBuffer();
  for (var k = c.length - 1; k >= 0; k--) {
    if (c[k].abs() <= largest * 1e-13) continue;
    final size = formatDouble(c[k].abs(), 12);
    out.write(out.isEmpty ? (c[k] < 0 ? '-' : '') : (c[k] < 0 ? ' - ' : ' + '));
    if (k == 0) {
      out.write(size);
    } else {
      out.write('${size == '1' ? '' : '$size*'}x${k == 1 ? '' : '^$k'}');
    }
  }
  return out.isEmpty ? '0' : out.toString();
}

CalcFunction _fit(String name, int degree, String word, String example, String expected) =>
    fn(name, 'Regression', '$name(x[, y])', 'Least-squares $word through the points; one list alone is used as y for x = 1, 2, 3, …', example, expected, (env, a) {
      List<double> x, y;
      if (a.length == 2) {
        final (p, q) = _pairs(a[0], a[1]);
        x = [for (final v in p) v.re];
        y = [for (final v in q) v.re];
      } else if (a[0] case final ListValue m when m.isMatrix && (m.items.first as ListValue).items.length == 2) {
        x = [for (final r in m.items) asReal((r as ListValue).items[0])];
        y = [for (final r in m.items) asReal((r as ListValue).items[1])];
      } else {
        y = [for (final v in seriesOf(a).values) v.re];
        x = [for (var i = 1; i <= y.length; i++) i.toDouble()];
      }
      return TextValue(polynomialText(fitPolynomial(x, y, degree)));
    });

/// One draw, or a list when a count is given.
CalcValue _draws(CalcEnv env, List<CalcValue> a, int at, Quantity Function() draw) {
  if (a.length <= at) return draw();
  final n = asInt(a[at]);
  if (n < 1 || n > 10000) throw const CalcError('the number of values must be 1 to 10000');
  return ListValue([for (var i = 0; i < n; i++) draw()]);
}

double _normalDraw(math.Random r) {
  // Box–Muller; 1 − U avoids log(0).
  return math.sqrt(-2 * math.log(1 - r.nextDouble())) * math.cos(2 * math.pi * r.nextDouble());
}

int _between(math.Random r, int lo, int hi) {
  if (lo > hi) (lo, hi) = (hi, lo);
  final span = hi - lo + 1;
  return span <= 1 << 32 ? lo + r.nextInt(span) : lo + (r.nextDouble() * span).floor();
}

CalcFunction _stat(String names, String description, String example, String expected, Quantity Function(Series) f, {int least = 1}) =>
    fn(names, 'Statistics', '${names.split('|').first}(x, …)', description, example, expected, (env, a) => f(seriesOf(a, least)));

CalcFunction _quantileFn(String name, String word, int parts, String example, String expected) =>
    fn(name, 'Statistics', '$name(data, k[, type])', 'The k-th $word (R quantile type, 7 by default).', example, expected, (env, a) {
      final s = seriesOf([a[0]]);
      return s.show(quantileOf(s.sorted, asNum(a[1]) / Num.int(parts), intArg(a, 2, 7)));
    });

final List<CalcFunction> statisticsFunctions = [
  fn('min', 'Statistics', 'min(a, …)', 'Smallest value.', 'min(3 km, 2 mi)', '3 km', (env, a) => _extreme(a, -1)),
  fn('max', 'Statistics', 'max(a, …)', 'Largest value.', 'max(3 km, 2 mi)', '2 mi', (env, a) => _extreme(a, 1)),
  _stat('mean|average|x̄', 'Arithmetic mean.', 'mean([2, 4, 9])', '5', (s) => s.show(meanOf(s.values))),
  _stat('median', 'Middle value.', 'median([7, 1, 3, 10])', '5', (s) => s.show(quantileOf(s.sorted, _half))),
  fn('mode', 'Statistics', 'mode(x, …)', 'Most frequent value (the smallest of several).', 'mode([1, 2, 2, 3])', '2', (env, a) {
    final s = seriesOf(a);
    final v = s.sorted;
    var best = v.first, most = 0, run = 0;
    for (var i = 0; i < v.length; i++) {
      run = i > 0 && v[i].sameAs(v[i - 1]) ? run + 1 : 1;
      if (run > most) {
        most = run;
        best = v[i];
      }
    }
    return s.show(best);
  }),
  _stat('geomean', 'Geometric mean.', 'geomean([2, 8])', '4', (s) {
    if (s.values.any((v) => v.re < 0)) throw const CalcError('the values must not be negative');
    return s.show(s.values.fold(Num.one, (a, b) => a * b).pow(Num.rational(Rational(BigInt.one, BigInt.from(s.length)))));
  }),
  _stat('harmmean', 'Harmonic mean.', 'harmmean([40, 60])', '48', (s) => s.show(Num.int(s.length) / sumOf(s.values.map((v) => Num.one / v)))),
  _stat('rms', 'Root mean square.', 'rms([1, 7])', '5', (s) => s.show(meanOf([for (final v in s.values) v * v]).pow(_half))),
  fn('weighmean', 'Statistics', 'weighmean(data, weights)', 'Weighted mean.', 'weighmean([1, 2, 3], [3, 2, 1])', '1.66666666666667', (env, a) {
    final s = seriesOf([a[0]]), w = seriesOf([a[1]]).values;
    if (w.length != s.length) throw const CalcError('both lists need the same length');
    return s.show(sumOf([for (var i = 0; i < w.length; i++) s.values[i] * w[i]]) / sumOf(w));
  }),
  fn('trimmean', 'Statistics', 'trimmean(data, share)', 'Mean without the given share of values at each end.', 'trimmean([1, 2, 3, 4, 100], 20%)', '3',
      (env, a) {
    final s = seriesOf([a[0]]);
    return s.show(meanOf(_trimmed(s, a[1])));
  }),
  fn('winsormean', 'Statistics', 'winsormean(data, share)', 'Mean after replacing the given share at each end by the nearest kept value.', 'winsormean([1, 2, 3, 4, 100], 20%)', '3',
      (env, a) {
    final s = seriesOf([a[0]]);
    return s.show(meanOf(_trimmed(s, a[1], replace: true)));
  }),
  fn('number', 'Statistics', 'number(data)', 'Number of values.', 'number([4, 5, 6])', '3', (env, a) => Quantity.int(flattenArgs(a).length)),
  _stat('range', 'Largest minus smallest value.', 'range([3, 9, 5])', '6', (s) => s.show(s.sorted.last - s.sorted.first)),
  _stat('var|vars|variance', 'Sample variance.', 'var([2, 4, 4, 4, 5, 5, 7, 9])', '4.57142857142857', (s) => s.show(_variance(s.values), 2), least: 2),
  _stat('varp', 'Population variance.', 'varp([2, 4, 4, 4, 5, 5, 7, 9])', '4', (s) => s.show(_variance(s.values, population: true), 2)),
  _stat('stdev|stdevs|stddev|std', 'Sample standard deviation.', 'stdev([2, 4, 4, 4, 5, 5, 7, 9])', '2.13808993529939', (s) => s.show(_variance(s.values).pow(_half)), least: 2),
  _stat('stdevp', 'Population standard deviation.', 'stdevp([2, 4, 4, 4, 5, 5, 7, 9])', '2', (s) => s.show(_variance(s.values, population: true).pow(_half))),
  _stat('stderr', 'Standard error of the mean.', 'stderr([2, 4, 4, 4, 5, 5, 7, 9])', '0.755928946018454', (s) => s.show((_variance(s.values) / Num.int(s.length)).pow(_half)), least: 2),
  _stat('meandev|absdev', 'Mean absolute deviation from the mean.', 'meandev([1, 2, 6])', '2', (s) {
    final m = meanOf(s.values);
    return s.show(meanOf([for (final v in s.values) v.compareTo(m) < 0 ? m - v : v - m]));
  }),
  _stat('mad', 'Median absolute deviation from the median.', 'mad([1, 2, 6, 7, 20])', '4', (s) {
    final m = quantileOf(s.sorted, _half);
    final d = [for (final v in s.values) v.compareTo(m) < 0 ? m - v : v - m]..sort((a, b) => a.compareTo(b));
    return s.show(quantileOf(d, _half));
  }),
  _quantileFn('percentile', 'percentile', 100, 'percentile([1, 2, 3, 4, 5], 90)', '4.6'),
  _quantileFn('decile', 'decile', 10, 'decile([1, 2, 3, 4, 5], 9)', '4.6'),
  _quantileFn('quartile', 'quartile', 4, 'quartile([1, 2, 3, 4], 1)', '1.75'),
  fn('iqr', 'Statistics', 'iqr(data[, type])', 'Interquartile range.', 'iqr([1, 2, 3, 4])', '1.5', (env, a) {
    final s = seriesOf([a[0]]);
    final v = s.sorted, type = intArg(a, 1, 7);
    Num at(int k) => quantileOf(v, Num.int(k) / Num.int(4), type);
    return s.show(at(3) - at(1));
  }),
  fn('cov|covar', 'Statistics', 'cov(x, y)', 'Sample covariance.', 'cov([1, 2, 3], [2, 4, 7])', '2.5', (env, a) {
    final (x, y) = _pairs(a[0], a[1]);
    return Quantity(_crossSpread(x, y) / Num.int(x.length - 1));
  }),
  fn('pearson|correl|cor', 'Statistics', 'pearson(x, y)', 'Correlation coefficient.', 'pearson([1, 2, 3], [2, 4, 7])', '0.993399267798783', (env, a) {
    final (x, y) = _pairs(a[0], a[1]);
    return real(_correlation(x, y));
  }),
  fn('spearman', 'Statistics', 'spearman(x, y)', 'Rank correlation.', 'spearman([1, 2, 3, 4], [1, 3, 2, 4])', '0.8', (env, a) {
    final (x, y) = _pairs(a[0], a[1]);
    return real(_correlation(ranksOf(x), ranksOf(y)));
  }),
  fn('covp', 'Statistics', 'covp(matrix)', 'Population covariance of the columns.', 'covp([1, 2; 3, 8])', '[[1, 3], [3, 9]]', (env, a) => _columnMatrix(a[0], population: true, scaled: false)),
  fn('covs', 'Statistics', 'covs(matrix)', 'Sample covariance of the columns.', 'covs([1, 2; 3, 8])', '[[2, 6], [6, 18]]', (env, a) => _columnMatrix(a[0], population: false, scaled: false)),
  fn('corrp|corrs', 'Statistics', 'corrp(matrix)', 'Correlation matrix of the columns (population and sample versions agree).', 'corrp([1, 2; 3, 8])', '[[1, 1], [1, 1]]', (env, a) => _columnMatrix(a[0], population: true, scaled: true)),
  fn('poolvar', 'Statistics', 'poolvar(x, y)', 'Pooled variance of two samples.', 'poolvar([1, 2, 3], [2, 4, 6])', '2.5', (env, a) {
    final x = seriesOf([a[0]], 2).values, y = seriesOf([a[1]], 2).values;
    return Quantity((_spread(x) + _spread(y)) / Num.int(x.length + y.length - 2));
  }),
  fn('ttest', 'Statistics', 'ttest(x, y)', 't statistic for unpaired samples with pooled variance.', 'ttest([1, 2, 3], [2, 4, 6])', '-1.54919333848297', (env, a) {
    final x = seriesOf([a[0]], 2).values, y = seriesOf([a[1]], 2).values;
    final pooled = (_spread(x) + _spread(y)).re / (x.length + y.length - 2);
    return real((meanOf(x) - meanOf(y)).re / math.sqrt(pooled * (1 / x.length + 1 / y.length)));
  }),
  fn('pttest', 'Statistics', 'pttest(x, y)', 't statistic for paired samples.', 'pttest([1, 2, 3], [2, 4, 6])', '-3.46410161513775', (env, a) {
    final (x, y) = _pairs(a[0], a[1]);
    final d = [for (var i = 0; i < x.length; i++) x[i] - y[i]];
    return real(meanOf(d).re / math.sqrt(_variance(d).re / d.length));
  }),
  _fit('linearfit', 1, 'line', 'linearfit([1, 2, 3], [3, 5, 7])', '2*x + 1'),
  _fit('quadraticfit', 2, 'parabola', 'quadraticfit([1, 2, 3, 4], [1, 4, 9, 16])', 'x^2'),
  _fit('cubicfit', 3, 'cubic', 'cubicfit([0, 1, 2, 3, 4], [1, 2, 9, 28, 65])', 'x^3 + 1'),
  // Distributions
  fn('normdist', 'Distributions', 'normdist(x[, mean, stdev, cumulative])', 'Normal distribution. Density by default; cumulative = 1 gives P(X ≤ x).', 'normdist(1.96, 0, 1, 1)', '0.97500210485178', (env, a) {
    final m = a.length > 1 ? asReal(a[1]) : 0.0, s = _positive(a.length > 2 ? asReal(a[2]) : 1, 'the standard deviation');
    final z = (asReal(a[0]) - m) / s;
    return real(flag(a, 3) ? sf.normalCdf(z) : math.exp(-z * z / 2) / (s * math.sqrt(2 * math.pi)));
  }),
  // The names and the order of arguments that graphing calculators use.
  fn('normalcdf|normalCdf', 'Distributions', 'normalcdf(low[, high, mean, stdev])', 'Normal probability between two values, or P(X ≤ x) of a single one.', 'normalcdf(-1.96, 1.96)', '0.95000420970356', (env, a) {
    final m = a.length > 2 ? asReal(a[2]) : 0.0, s = _positive(a.length > 3 ? asReal(a[3]) : 1, 'the standard deviation');
    double z(CalcValue v) => (asReal(v) - m) / s;
    if (a.length == 1) return real(sf.normalCdf(z(a[0])));
    return real(_symmetricBetween(z(a[0]), z(a[1]), sf.normalCdf));
  }),
  fn('normalpdf|normalPdf|normpdf', 'Distributions', 'normalpdf(x[, mean, stdev])', 'Density of the normal distribution.', 'normalpdf(0)', '0.398942280401433', (env, a) {
    final m = a.length > 1 ? asReal(a[1]) : 0.0, s = _positive(a.length > 2 ? asReal(a[2]) : 1, 'the standard deviation');
    final z = (asReal(a[0]) - m) / s;
    return real(math.exp(-z * z / 2) / (s * math.sqrt(2 * math.pi)));
  }),
  fn('normcdf', 'Distributions', 'normcdf(x[, mean, stdev])', 'Normal probability P(X ≤ x).', 'normcdf(115, 100, 15)', '0.841344746068543', (env, a) {
    final m = a.length > 1 ? asReal(a[1]) : 0.0, s = _positive(a.length > 2 ? asReal(a[2]) : 1, 'the standard deviation');
    return real(sf.normalCdf((asReal(a[0]) - m) / s));
  }),
  fn('normdistinv|invNorm|invnorm|norminv', 'Distributions', 'normdistinv(p[, mean, stdev])', 'Normal quantile.', 'normdistinv(0.975)', '1.95996398454005', (env, a) =>
      real((a.length > 1 ? asReal(a[1]) : 0) + (a.length > 2 ? _positive(asReal(a[2]), 'the standard deviation') : 1) * sf.normalQuantile(asReal(a[0])))),
  _dist('tdist', 'df', "Student's t distribution.", 'tdist(2, 10, 1)', '0.96330598261463', (x, p) => _tDensity(x, _positive(p[0], 'df')), (x, p) => tCdf(x, _positive(p[0], 'df'))),
  fn('tcdf', 'Distributions', 'tcdf(low, high, df)', "Probability between two values of Student's t distribution.", 'tcdf(-2, 2, 10)', '0.92661196522926', (env, a) {
    final df = _positive(asReal(a[2]), 'df');
    return real(_symmetricBetween(asReal(a[0]), asReal(a[1]), (t) => tCdf(t, df)));
  }),
  fn('tdistinv|invT|invt|tinv', 'Distributions', 'tdistinv(p, df)', "Quantile of Student's t distribution.", 'tdistinv(0.975, 10)', '2.22813885198627', (env, a) {
    final p = asReal(a[0]), df = _positive(asReal(a[1]), 'df');
    if (p == 0.5) return Quantity.int(0);
    // Solve in the lower tail, where the CDF keeps its relative accuracy.
    final t = -_inverse((t) => tTwoSided(t, df) / 2, math.min(p, 1 - p));
    return real(p < 0.5 ? t : -t);
  }),
  _dist('chisqdist', 'df', 'Chi-squared distribution.', 'chisqdist(3.84, 1, 1)', '0.949956478751295', (x, p) => _chiDensity(x, _positive(p[0], 'df')), (x, p) => _lower(x, 0, () => sf.gammaP(_positive(p[0], 'df') / 2, x / 2))),
  fn('chisqdistinv', 'Distributions', 'chisqdistinv(p, df)', 'Chi-squared quantile.', 'chisqdistinv(0.95, 1)', '3.84145882069412', (env, a) => real(sf.quantile((x) => sf.gammaP(asReal(a[1]) / 2, x / 2), asReal(a[0]), lo: 0))),
  _dist('fdist', 'df1, df2', 'F distribution.', 'fdist(4, 2, 10, 1)', '0.947077850598655', (x, p) => _fDensity(x, _positive(p[0], 'df1'), _positive(p[1], 'df2')), (x, p) => _fCdf(x, _positive(p[0], 'df1'), _positive(p[1], 'df2'))),
  fn('fdistinv', 'Distributions', 'fdistinv(p, df1, df2)', 'F quantile.', 'fdistinv(0.95, 2, 10)', '4.1028210151304', (env, a) => real(sf.quantile((x) => _fCdf(x, asReal(a[1]), asReal(a[2])), asReal(a[0]), lo: 0))),
  _dist('gammadist', 'shape, scale', 'Gamma distribution.', 'gammadist(2, 2, 1, 1)', '0.593994150290162', (x, p) => _gammaDensity(x, _positive(p[0], 'the shape'), _positive(p[1], 'the scale')), (x, p) => _lower(x, 0, () => sf.gammaP(p[0], x / _positive(p[1], 'the scale')))),
  _dist('betadist', 'a, b', 'Beta distribution.', 'betadist(0.5, 2, 3)', '1.5', (x, p) => x < 0 || x > 1 ? 0 : math.pow(x, p[0] - 1) * math.pow(1 - x, p[1] - 1) / math.exp(sf.lbeta(p[0], p[1])), (x, p) => sf.betaI(x.clamp(0.0, 1.0), p[0], p[1])),
  _dist('expondist', 'rate', 'Exponential distribution.', 'expondist(1, 2, 1)', '0.864664716763387', (x, p) => _lower(x, 0, () => p[0] * math.exp(-p[0] * x)), (x, p) => _lower(x, 0, () => 1 - math.exp(-_positive(p[0], 'the rate') * x))),
  fn('expinv', 'Distributions', 'expinv(p, rate)', 'Exponential quantile.', 'expinv(0.5, 2)', '0.346573590279973', (env, a) => real(-math.log(1 - _share(a[0])) / _positive(asReal(a[1]), 'the rate'))),
  _dist('weibulldist', 'scale, shape', 'Weibull distribution.', 'weibulldist(1, 2, 1.5, 1)', '0.29781149867344', (x, p) => _lower(x, 0, () => p[1] / p[0] * math.pow(x / p[0], p[1] - 1) * math.exp(-math.pow(x / p[0], p[1]).toDouble())), (x, p) => _lower(x, 0, () => 1 - math.exp(-math.pow(x / _positive(p[0], 'the scale'), p[1]).toDouble()))),
  fn('wblinv', 'Distributions', 'wblinv(p, scale, shape)', 'Weibull quantile.', 'wblinv(0.5, 2, 1.5)', '1.5664395375493', (env, a) => real(asReal(a[1]) * math.pow(-math.log(1 - _share(a[0])), 1 / _positive(asReal(a[2]), 'the shape')))),
  _dist('cauchydist', 'location, scale', 'Cauchy distribution.', 'cauchydist(1, 0, 1, 1)', '0.75', (x, p) => 1 / (math.pi * p[1] * (1 + math.pow((x - p[0]) / p[1], 2))), (x, p) => 0.5 + math.atan((x - p[0]) / _positive(p[1], 'the scale')) / math.pi),
  fn('logistic', 'Distributions', 'logistic(x, scale[, location, cumulative])', 'Logistic distribution. Density by default; cumulative = 1 gives P(X ≤ x).', 'logistic(1, 1, 0, 1)', '0.731058578630005', (env, a) {
    final s = _positive(asReal(a[1]), 'the scale');
    final e = math.exp(-(asReal(a[0]) - (a.length > 2 ? asReal(a[2]) : 0)) / s);
    return real(flag(a, 3) ? 1 / (1 + e) : e / (s * (1 + e) * (1 + e)));
  }),
  _dist('pareto', 'shape, minimum', 'Pareto distribution.', 'pareto(2, 3, 1, 1)', '0.875', (x, p) => _lower(x, p[1], () => p[0] * math.pow(p[1], p[0]) / math.pow(x, p[0] + 1)), (x, p) => _lower(x, p[1], () => 1 - math.pow(p[1] / x, p[0]).toDouble())),
  _dist('rayleigh', 'scale', 'Rayleigh distribution.', 'rayleigh(1, 1, 1)', '0.393469340287367', (x, p) => _lower(x, 0, () => x / (p[0] * p[0]) * math.exp(-x * x / (2 * p[0] * p[0]))), (x, p) => _lower(x, 0, () => 1 - math.exp(-x * x / (2 * p[0] * p[0])))),
  fn('rayleightail', 'Distributions', 'rayleightail(x, low, scale)', 'Density of a Rayleigh distribution cut off below low.', 'rayleightail(2, 1, 1)', '0.44626032029686', (env, a) {
    final x = asReal(a[0]), low = asReal(a[1]), s = _positive(asReal(a[2]), 'the scale');
    return real(x < low ? 0 : x / (s * s) * math.exp((low * low - x * x) / (2 * s * s)));
  }),
  _dist('poisson', 'rate', 'Poisson distribution.', 'poisson(3, 2, 1)', '0.857123460498547', (x, p) => _poissonPmf(x, p[0]), (x, p) => _poissonCdf(x, p[0])),
  fn('poipmf', 'Distributions', 'poipmf(k, mean)', 'Poisson probability of exactly k.', 'poipmf(3, 2)', '0.180447044315484', (env, a) => real(_poissonPmf(asReal(a[0]), asReal(a[1])))),
  fn('poicdf', 'Distributions', 'poicdf(k, mean)', 'Poisson probability of at most k.', 'poicdf(3, 2)', '0.857123460498547', (env, a) => real(_poissonCdf(asReal(a[0]), asReal(a[1])))),
  fn('poimean|poivar', 'Distributions', 'poimean(mean)', 'Mean (and variance) of a Poisson distribution.', 'poimean(2)', '2', (env, a) => a[0]),
  _dist('binomdist', 'n, p', 'Binomial distribution.', 'binomdist(3, 10, 0.5)', '0.1171875', (x, p) => binomialPmf(x.floor(), p[0].floor(), p[1]), (x, p) => _binomialCdf(x, p[0].floor(), p[1])),
  fn('binompdf|binomPdf', 'Distributions', 'binompdf(n, p, k)', 'Probability of exactly k successes, with the arguments of a graphing calculator.', 'binompdf(10, 0.5, 3)', '0.1171875', (env, a) => real(binomialPmf(asInt(a[2]), asInt(a[0]), asReal(a[1])))),
  fn('poissonpdf|poissonPdf', 'Distributions', 'poissonpdf(mean, k)', 'Poisson probability of exactly k, with the arguments of a graphing calculator.', 'poissonpdf(2, 3)', '0.180447044315484', (env, a) => real(_poissonPmf(asReal(a[1]), asReal(a[0])))),
  fn('poissoncdf|poissonCdf', 'Distributions', 'poissoncdf(mean, k)', 'Poisson probability of at most k, with the arguments of a graphing calculator.', 'poissoncdf(2, 3)', '0.857123460498547', (env, a) => real(_poissonCdf(asReal(a[1]), asReal(a[0])))),
  fn('geometpdf|geometPdf', 'Distributions', 'geometpdf(p, k)', 'Probability that the first success is the k-th try.', 'geometpdf(0.5, 3)', '0.125', (env, a) {
    final p = _share(a[0]), k = asInt(a[1]);
    return real(k < 1 ? 0 : p * math.pow(1 - p, k - 1));
  }),
  fn('geometcdf|geometCdf', 'Distributions', 'geometcdf(p, k)', 'Probability of a success within k tries.', 'geometcdf(0.5, 3)', '0.875', (env, a) {
    final p = _share(a[0]), k = asInt(a[1]);
    return real(k < 1 ? 0 : 1 - math.pow(1 - p, k).toDouble());
  }),
  fn('binompmf', 'Distributions', 'binompmf(k, n, p)', 'Probability of exactly k successes.', 'binompmf(3, 10, 0.5)', '0.1171875', (env, a) => real(binomialPmf(asInt(a[0]), asInt(a[1]), asReal(a[2])))),
  fn('binomcdf|binomCdf', 'Distributions', 'binomcdf(k, n, p)', 'Probability of at most k successes. Also binomcdf(n, p, k), as graphing calculators have it.', 'binomcdf(3, 10, 0.5)', '0.171875', (env, a) {
    // A number of tries has no fraction: `binomcdf(10, 0.5, 3)`.
    final second = asNum(a[1]);
    return second.isInteger
        ? real(_binomialCdf(asReal(a[0]), asInt(a[1]), asReal(a[2])))
        : real(_binomialCdf(asReal(a[2]), asInt(a[0]), second.real));
  }),
  fn('binommean', 'Distributions', 'binommean(n, p)', 'Mean of a binomial distribution.', 'binommean(10, 0.3)', '3', (env, a) => plain(asNum(a[0]) * asNum(a[1]))),
  fn('binomvar', 'Distributions', 'binomvar(n, p)', 'Variance of a binomial distribution.', 'binomvar(10, 0.3)', '2.1', (env, a) => plain(asNum(a[0]) * asNum(a[1]) * (Num.one - asNum(a[1])))),
  fn('hyperpmf', 'Distributions', 'hyperpmf(k, total, marked, draws)', 'Hypergeometric probability of exactly k marked items.', 'hyperpmf(1, 52, 4, 5)', '0.299473635608089', (env, a) => plain(_hyper(asInt(a[0]), asInt(a[1]), asInt(a[2]), asInt(a[3])))),
  fn('hypercdf', 'Distributions', 'hypercdf(k, total, marked, draws)', 'Hypergeometric probability of at most k marked items.', 'hypercdf(1, 52, 4, 5)', '0.958315633945886', (env, a) {
    var sum = 0.0;
    for (var k = 0; k <= math.min(asInt(a[0]), asInt(a[3])); k++) {
      env.tick(50);
      sum += _hyper(k, asInt(a[1]), asInt(a[2]), asInt(a[3])).re;
    }
    return real(math.min(1, sum));
  }),
  fn('hypermean', 'Distributions', 'hypermean(total, marked, draws)', 'Mean of a hypergeometric distribution.', 'hypermean(50, 10, 5)', '1', (env, a) => plain(asNum(a[1]) * asNum(a[2]) / asNum(a[0]))),
  fn('hypervar', 'Distributions', 'hypervar(total, marked, draws)', 'Variance of a hypergeometric distribution.', 'hypervar(50, 10, 5)', '0.73469387755102', (env, a) {
    final n = asNum(a[0]), k = asNum(a[1]), d = asNum(a[2]);
    return plain(d * k / n * (n - k) / n * (n - d) / (n - Num.one));
  }),
  // Random numbers
  fn('rand', 'Random numbers', 'rand([high, count])', 'Random number from 0 to 1, or an integer from 1 to high.', 'rand() < 1', 'true', (env, a) {
    final high = intArg(a, 0, 0);
    if (high < 0) throw const CalcError('the upper limit must be positive');
    return _draws(env, a, 1, () => high == 0 ? real(env.random.nextDouble()) : Quantity.int(_between(env.random, 1, high)));
  }),
  fn('randint', 'Random numbers', 'randint(a[, b])', 'Random integer from 0 to a, or from a to b.', 'randint(4, 4)', '4', (env, a) =>
      Quantity.int(a.length == 1 ? _between(env.random, 0, asInt(a[0])) : _between(env.random, asInt(a[0]), asInt(a[1])))),
  fn('randbetween', 'Random numbers', 'randbetween(low, high[, count])', 'Random integers from low to high.', 'randbetween(4, 4)', '4', (env, a) {
    final lo = asInt(a[0]), hi = asInt(a[1]);
    return _draws(env, a, 2, () => Quantity.int(_between(env.random, lo, hi)));
  }),
  fn('randuniform', 'Random numbers', 'randuniform(low, high[, count])', 'Random real numbers from low to high.', 'randuniform(2, 3) > 2', 'true', (env, a) {
    final lo = asReal(a[0]), hi = asReal(a[1]);
    return _draws(env, a, 2, () => real(lo + (hi - lo) * env.random.nextDouble()));
  }),
  fn('randnorm', 'Random numbers', 'randnorm([mean, stdev, count])', 'Normally distributed random numbers.', 'number(randnorm(0, 1, 5))', '5', (env, a) {
    final m = a.isNotEmpty ? asReal(a[0]) : 0.0, s = a.length > 1 ? asReal(a[1]) : 1.0;
    return _draws(env, a, 2, () => real(m + s * _normalDraw(env.random)));
  }),
  fn('randexp', 'Random numbers', 'randexp(rate[, count])', 'Exponentially distributed random numbers.', 'number(randexp(2, 5))', '5', (env, a) {
    final rate = _positive(asReal(a[0]), 'the rate');
    return _draws(env, a, 1, () => real(-math.log(1 - env.random.nextDouble()) / rate));
  }),
  fn('randpoisson', 'Random numbers', 'randpoisson(rate[, count])', 'Poisson distributed random numbers.', 'number(randpoisson(2, 5))', '5', (env, a) {
    final rate = _positive(asReal(a[0]), 'the rate');
    if (rate > 10000) throw const CalcError('the rate is too large (limit 10000)');
    return _draws(env, a, 1, () {
      // Count unit-rate arrivals; no underflow for large rates.
      var k = 0;
      for (var t = -math.log(1 - env.random.nextDouble()); t < rate; t -= math.log(1 - env.random.nextDouble())) {
        k++;
        env.tick();
      }
      return Quantity.int(k);
    });
  }),
  fn('randrayleigh', 'Random numbers', 'randrayleigh(scale[, count])', 'Rayleigh distributed random numbers.', 'number(randrayleigh(2, 5))', '5', (env, a) {
    final s = _positive(asReal(a[0]), 'the scale');
    return _draws(env, a, 1, () => real(s * math.sqrt(-2 * math.log(1 - env.random.nextDouble()))));
  }),
];

/// P(lo ≤ X ≤ hi) of a symmetric distribution. Far out both values are close
/// to 1 on the right, so the difference is taken on the left.
double _symmetricBetween(double lo, double hi, double Function(double) cdf) =>
    lo > hi
        ? throw const CalcError('the lower limit comes first')
        : lo > 0
            ? cdf(-lo) - cdf(-hi)
            : cdf(hi) - cdf(lo);

double _share(CalcValue v) {
  final p = asReal(v);
  return p < 0 || p > 1 ? throw const CalcError('a probability from 0 to 1 is required') : p;
}

/// t > 0 with tail(t) = p for a decreasing tail.
double _inverse(double Function(double) tail, double p) {
  if (p < 0 || p > 0.5) throw const CalcError('a probability from 0 to 1 is required');
  if (p == 0) return double.infinity;
  var lo = 0.0, hi = 1.0;
  while (tail(hi) > p) {
    hi *= 2;
    if (hi > 1e300) return double.infinity;
  }
  for (var i = 0; i < 200; i++) {
    final mid = (lo + hi) / 2;
    if (mid == lo || mid == hi) break;
    if (tail(mid) > p) {
      lo = mid;
    } else {
      hi = mid;
    }
  }
  return (lo + hi) / 2;
}

CalcValue _extreme(List<CalcValue> a, int sign) {
  final flat = flattenArgs(a);
  if (flat.isEmpty) throw const CalcError('at least 1 value required');
  return flat.reduce((x, y) => compareValues(y, x) * sign > 0 ? y : x);
}
