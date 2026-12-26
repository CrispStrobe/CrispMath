// lib/engine/calc/calc_functions_lists.dart
//
// Lists, matrices, loops over an index variable, numeric solving, logic and
// text for the extended calculator language.

import 'infinite_sum.dart';
import 'dart:convert' show utf8;
import 'dart:math' as math;

import 'calc_evaluator.dart';
import 'calc_format.dart';
import 'calc_functions.dart';
import 'calc_functions_stats.dart';
import 'calc_number.dart';
import 'calc_parser.dart';
import 'calc_units.dart';
import 'calc_value.dart';
import '../polynomial.dart' show Rational;
import 'closed_sum.dart';
import 'special_functions.dart' as sf;

const int _maxItems = 20000;

ListValue _list(CalcValue v) {
  final p = v.plain;
  return p is ListValue ? p : throw const CalcError('a list is required');
}

ListValue _matrix(CalcValue v) {
  final l = _list(v);
  return l.isMatrix ? l : throw const CalcError('a matrix is required');
}

List<List<CalcValue>> _rows(CalcValue v) =>
    [for (final r in _matrix(v).items) (r as ListValue).items];

List<List<CalcValue>> _square(CalcValue v) {
  final r = _rows(v);
  if (r.length != r.first.length) throw const CalcError('a square matrix is required');
  if (r.length > 60) throw const CalcError('the matrix is too large (limit 60 × 60)');
  return r;
}

ListValue _toMatrix(List<List<CalcValue>> rows) => ListValue([for (final r in rows) ListValue(r)]);

/// Rows of a matrix; a plain list becomes one row.
List<List<CalcValue>> _anyRows(CalcValue v) {
  final l = _list(v);
  return l.isMatrix ? _rows(l) : [l.items];
}

final _zero = Quantity.int(0);
final _one = Quantity.int(1);

/// Gauss–Jordan on numbers: reduced matrix, determinant, rank.
({List<List<Num>> rows, Num det, int rank}) reduceRows(CalcEnv env, List<List<Num>> input, int pivots) {
  final m = [for (final r in input) [...r]];
  final size = m.expand((r) => r).fold(0.0, (double a, v) => math.max(a, v.magnitude));
  var det = Num.one, rank = 0;
  for (var c = 0; c < pivots && rank < m.length; c++) {
    var best = rank;
    for (var r = rank; r < m.length; r++) {
      if (m[r][c].magnitude > m[best][c].magnitude) best = r;
    }
    final p = m[best][c];
    if (p.isZero || !p.isExact && p.magnitude <= size * 1e-13) {
      det = Num.zero;
      continue;
    }
    if (best != rank) {
      final t = m[best];
      m[best] = m[rank];
      m[rank] = t;
      det = -det;
    }
    det = det * p;
    for (var k = 0; k < m[rank].length; k++) {
      m[rank][k] = m[rank][k] / p;
    }
    for (var r = 0; r < m.length; r++) {
      if (r == rank || m[r][c].isZero) continue;
      final f = m[r][c];
      env.tick(m[r].length);
      for (var k = 0; k < m[r].length; k++) {
        m[r][k] = k == c ? Num.zero : m[r][k] - f * m[rank][k];
      }
    }
    rank++;
  }
  if (rank < m.length) det = Num.zero;
  return (rows: m, det: det, rank: rank);
}

List<List<Num>> _numbers(List<List<CalcValue>> rows) => [for (final r in rows) [for (final v in r) asNum(v)]];

/// Entries of one matrix share a unit; [power] of it scales the result.
(List<List<Num>>, UnitExpr) _withUnit(CalcValue v) {
  final rows = _rows(v);
  final s = seriesOf([v]);
  var i = 0;
  return ([for (final r in rows) [for (final _ in r) s.values[i++]]], s.unit);
}

ListValue _inverse(CalcEnv env, CalcValue v) {
  final n = _square(v).length;
  final (m, unit) = _withUnit(v);
  final reduced = reduceRows(env, [
    for (var i = 0; i < n; i++) [...m[i], for (var j = 0; j < n; j++) i == j ? Num.one : Num.zero]
  ], n);
  if (reduced.rank < n) throw const CalcError('the matrix has no inverse');
  final inverseUnit = unit.pow60(-Dim.one60);
  return _toMatrix([
    for (final r in reduced.rows) [for (final x in r.skip(n)) Quantity(x, inverseUnit)]
  ]);
}

Quantity _determinant(CalcEnv env, CalcValue v) {
  final n = _square(v).length;
  final (m, unit) = _withUnit(v);
  return Quantity(reduceRows(env, m, n).det, unit.pow60(n * Dim.one60));
}

ListValue _without(List<List<CalcValue>> m, int row, int column) => _toMatrix([
      for (var i = 0; i < m.length; i++)
        if (i != row) [for (var j = 0; j < m.length; j++) if (j != column) m[i][j]]
    ]);

CalcValue _cofactor(CalcEnv env, List<List<CalcValue>> m, int i, int j) {
  if (m.length == 1) return _one;
  final d = _determinant(env, _without(m, i, j));
  return (i + j).isOdd ? Quantity(-d.n, d.unit) : d;
}

CalcValue _sum(CalcEnv env, Iterable<CalcValue> items) {
  CalcValue? out;
  for (final v in items) {
    out = out == null ? v : env.binary('+', out, v);
  }
  return out ?? _zero;
}

CalcValue _dot(CalcEnv env, ListValue a, ListValue b) {
  if (a.items.length != b.items.length) throw const CalcError('both lists need the same length');
  return _sum(env, [for (var i = 0; i < a.items.length; i++) env.binary('*', a.items[i].plain, b.items[i].plain)]);
}

CalcValue _norm(CalcEnv env, ListValue v, [Num? power]) {
  final s = seriesOf([v]);
  if (power != null) {
    if (power.re.isInfinite) {
      return s.show(s.values.map((x) => Num.real(x.magnitude)).reduce((a, b) => a.re > b.re ? a : b));
    }
    final total = sumOf(s.values.map((x) => (x.isReal && x.re < 0 ? -x : x).pow(power)));
    return s.show(total.pow(Num.one / power));
  }
  final total = sumOf(s.values.map((x) => x.isReal ? x * x : Num.real(x.magnitude * x.magnitude)));
  return s.show(total.pow(Num.one / Num.int(2)));
}

ListValue _cross(CalcEnv env, ListValue a, ListValue b) {
  if (a.items.length != 3 || b.items.length != 3) throw const CalcError('the cross product needs two lists of three values');
  CalcValue at(int i, int j) => env.binary('-', env.binary('*', a.items[i].plain, b.items[j].plain), env.binary('*', a.items[j].plain, b.items[i].plain));
  return ListValue([at(1, 2), at(2, 0), at(0, 1)]);
}

bool _contains(List<CalcValue> l, CalcValue v) => l.any((x) => equalValues(x, v));

/// Set operation; without [multi] duplicates collapse first.
CalcCall _sets(List<CalcValue> Function(List<CalcValue> a, List<CalcValue> b) f) => (env, a) {
      List<CalcValue> prepare(CalcValue v) {
        final items = _list(v).items;
        if (items.length > 2000) throw const CalcError('the list is too long (limit 2000)');
        return flag(a, 2) ? [...items] : _unique(items);
      }

      return ListValue(f(prepare(a[0]), prepare(a[1])));
    };

List<CalcValue> _unique(List<CalcValue> items) {
  final out = <CalcValue>[];
  for (final v in items) {
    if (!_contains(out, v)) out.add(v);
  }
  return out;
}

/// Elements of [a] left after removing one match for each element of [b].
List<CalcValue> _minus(List<CalcValue> a, List<CalcValue> b) {
  final rest = [...b];
  return [
    for (final v in a)
      if (() {
        final i = rest.indexWhere((x) => equalValues(x, v));
        if (i >= 0) rest.removeAt(i);
        return i < 0;
      }())
        v
  ];
}

int _index(CalcValue v, int length) {
  final i = asInt(v);
  final at = i < 0 ? length + i : i - 1;
  if (i == 0 || at < 0 || at >= length) throw CalcError('position $i is outside 1 to $length');
  return at;
}

/// Names in [node] that have no value here: the loop variable.
Set<String> freeNames(CalcEnv env, CalcNode node) {
  final out = <String>{};
  void walk(CalcNode n) {
    switch (n) {
      case NameNode(:final name, :final asUnit):
        if (asUnit || env.locals.containsKey(name) || env.scope.variables.containsKey(name)) return;
        if (const {'i', 'j', 'k', 'n', 'm', 'x', 'y', 't'}.contains(name)) {
          out.add(name);
          return;
        }
        try {
          env.resolve(name);
        } on CalcDecline {
          out.add(name);
        }
      case CallNode(:final args):
        args.forEach(walk);
      case UnaryNode(:final operand):
        walk(operand);
      case BinaryNode(:final left, :final right):
        walk(left);
        walk(right);
      case ListNode(:final items):
        items.forEach(walk);
      default:
        break;
    }
  }

  walk(node);
  return out;
}

String nameOf(CalcNode node) =>
    node is NameNode ? node.name : throw const CalcError('a variable name is required');

/// The index of `f(…k…)`: the given one, or the only name without a value.
String indexName(CalcEnv env, CallNode node, int at, CalcNode body) {
  if (node.args.length > at) return nameOf(node.args[at]);
  final free = freeNames(env, body);
  if (free.length == 1) return free.single;
  if (free.isEmpty) return 'x';
  if (free.contains('x')) return 'x';
  throw CalcError('name the variable: ${free.join(', ')} have no value');
}

/// `sum(k^2, 1, 10)`, `sum(k^2, k, 1, 10)`, `summation(1, 10, n^2)`, or the
/// plain total of the arguments.
CalcValue _series(CalcEnv env, CallNode node, String op) {
  final args = node.args;
  CalcNode? body, low, high;
  String? name;
  if (args.length == 4 && args[1] is NameNode && freeNames(env, args[1]).isNotEmpty) {
    (body, name, low, high) = (args[0], nameOf(args[1]), args[2], args[3]);
  } else if (args.length == 4 && args[3] is NameNode && freeNames(env, args[3]).isNotEmpty) {
    (body, low, high, name) = (args[0], args[1], args[2], nameOf(args[3]));
  } else if (args.length == 3 && freeNames(env, args[0]).isNotEmpty) {
    (body, low, high) = (args[0], args[1], args[2]);
    name = indexName(env, node, 3, body);
  } else if (args.length == 3 && freeNames(env, args[2]).isNotEmpty) {
    (low, high, body) = (args[0], args[1], args[2]);
    name = indexName(env, node, 3, body);
  }
  if (body == null) {
    final items = flattenArgs([for (final a in args) env.eval(a)]);
    if (items.isEmpty) return op == '+' ? _zero : _one;
    return items.reduce((a, b) => env.binary(op, a, b).plain);
  }
  final unknown = freeNames(env, high!);
  if (unknown.isNotEmpty && !unknown.contains(name)) {
    return TextValue(_formula(env, op, body, name!, low!,
        node.source[node.args.indexOf(high)].trim()));
  }
  final last = asNum(env.eval(high));
  if (op == '+' && last.isReal && last.re == double.infinity) {
    final first = asNum(env.eval(low!)).toInt();
    return Quantity.real(infiniteSum(
        (n) => asReal(env.evalWith(body!, {name!: Quantity.int(n)})), first));
  }
  final a = asNum(env.eval(low!)).toInt(), b = last.toInt();
  if (b - a > 100000) throw const CalcError('too many terms (limit 100000)');
  CalcValue? out;
  for (var i = a; i <= b; i++) {
    final term = env.evalWith(body, {name!: Quantity.int(i)});
    out = out == null ? term : env.binary(op, out, term).plain;
    if (out is Quantity && out.n.isExact && out.n.q!.denominator.bitLength > 4096) {
      // Long exact fractions cost more than they tell; go on in doubles.
      out = Quantity(Num.real(out.n.re), out.unit);
    }
  }
  return out ?? (op == '+' ? _zero : _one);
}

/// Whether [n] is made of numbers, names and arithmetic alone. The first terms
/// of `floor(k/20)` say nothing about the later ones.
bool _isArithmetic(CalcNode n) => switch (n) {
      NumberNode() || NameNode() => true,
      UnaryNode(:final op, :final operand) =>
        const {'-', '+'}.contains(op) && _isArithmetic(operand),
      BinaryNode(:final op, :final left, :final right) =>
        const {'+', '-', '*', '/', '^'}.contains(op) &&
            _isArithmetic(left) &&
            _isArithmetic(right),
      _ => false,
    };

/// `n*(n + 1)/2` for a sum of [body] up to a [high] with a letter in it.
String _formula(CalcEnv env, String op, CalcNode body, String name,
    CalcNode low, String high) {
  if (!_isArithmetic(body)) throw const NoClosedForm();
  Rational? term(int i) {
    final v = env.evalWith(body, {name: Quantity.int(i)}).plain;
    return v is Quantity && v.unit.isEmpty ? v.n.q : null;
  }

  // `n - 1` is a step away from n and needs no brackets.
  final near = RegExp(r'^([A-Za-z]\w*)\s*(?:([-+])\s*(\d{1,3}))?$').firstMatch(high);
  String? form;
  try {
    final first = asNum(env.eval(low)).toInt();
    if (op == '+' && near != null) {
      form = closedSum(term, first, near[1]!, int.parse('${near[2] ?? ''}${near[3] ?? 0}'));
    } else {
      final whole = near != null && near[2] == null ? high : '($high)';
      form = (op == '+' ? closedSum : closedProduct)(term, first, whole)
          ?.replaceAll('($whole ', '($high ');
      if (!high.contains(RegExp(r'[-+/]'))) form = form?.replaceAll('$whole*', '$high*');
    }
  } on CalcError {
    // Another letter in the term
  } on CalcDecline {
    // The same
  }
  return form ?? (throw const NoClosedForm());
}

/// The equation as a function whose root is wanted.
double Function(double) realFunction(CalcEnv env, CalcNode node, String name) => (x) {
      final names = {name: Quantity.real(x)};
      if (node is BinaryNode && node.op == '==') {
        return asReal(env.evalWith(node.left, names)) - asReal(env.evalWith(node.right, names));
      }
      return asReal(env.evalWith(node, names));
    };

double slopeAt(double Function(double) f, double x) {
  final h = math.max(x.abs(), 1e-2) * 1e-3;
  double d(double h) => (f(x + h) - f(x - h)) / (2 * h);
  // Two Richardson steps.
  final a = d(h), b = d(h / 2), c = d(h / 4);
  final ab = (4 * b - a) / 3, bc = (4 * c - b) / 3;
  return (16 * bc - ab) / 15;
}

double _snapRoot(double Function(double) f, double x) {
  final near = x.roundToDouble();
  return (x - near).abs() < 1e-9 && f(near) == 0 ? near : x;
}

/// Adaptive Gauss–Legendre integration.
double integrate(CalcEnv env, double Function(double) f, double a, double b) {
  double go(double lo, double hi, double whole, double scale, int depth) {
    final mid = (lo + hi) / 2;
    env.tick(40);
    final l = sf.quadrature(f, lo, mid, 1), r = sf.quadrature(f, mid, hi, 1);
    final error = (l + r - whole).abs();
    if (error <= 1e-13 * scale) return l + r;
    if (depth <= 0) {
      // Still changing at the hundredth halving: a pole, not a root.
      if (!(error <= 1e-8 * scale)) {
        throw const CalcError('the integral does not converge');
      }
      return l + r;
    }
    return go(lo, mid, l, scale, depth - 1) + go(mid, hi, r, scale, depth - 1);
  }

  final whole = sf.quadrature(f, a, b, 1);
  final scale = math.max(sf.quadrature((x) => f(x).abs(), a, b, 4).abs(), 1e-300);
  final out = go(a, b, whole, scale, 100);
  if (!out.isFinite) throw const CalcError('the integral does not converge');
  return out;
}

CalcFunction lazyFn(String names, String category, String signature, String description, String example, String expected,
        CalcValue Function(CalcEnv, CallNode) f) =>
    fn(names, category, signature, description, example, expected, null, lazy: f);

final List<CalcFunction> listFunctions = [
  // Sums and loops
  lazyFn('sum', 'Sums and loops', 'sum(a, …)', 'Total of the values, or Σ: sum(k^2, 1, 10) and sum(k^2, k, 1, 10).', 'sum(k^2, 1, 10)', '385', (e, n) => _series(e, n, '+')),
  lazyFn('product', 'Sums and loops', 'product(a, …)', 'Product of the values, or Π: product(k, 1, 5).', 'product(k, 1, 5)', '120', (e, n) => _series(e, n, '*')),
  lazyFn('summation|∑|Σ', 'Sums and loops', 'summation(low, high, expression)', 'Σ over integers; the index is the name without a value.', 'summation(1, 10, 2 + n)', '75', (e, n) => _series(e, n, '+')),
  fn('total|add', 'Sums and loops', 'total(a, …)', 'Sum of all values.', 'total([1, 2, 3])', '6', (env, a) => _sum(env, flattenArgs(a))),
  fn('subtract', 'Sums and loops', 'subtract(a, …)', 'First value minus all others.', 'subtract(10, 2, 3)', '5', (env, a) => flattenArgs(a).reduce((x, y) => env.binary('-', x, y))),
  fn('parallel', 'Sums and loops', 'parallel(a, b, …)', 'Parallel sum 1/(1/a + 1/b + …), as for resistors.', 'parallel(10 Ω, 15 Ω)', '6 Ω', (env, a) => flattenArgs(a).reduce((x, y) => env.binary('∥', x, y))),
  lazyFn('for', 'Sums and loops', 'for(start, counter, condition, next, value, body, name)', 'Loop: repeat body, updating name, while the condition holds.', 'for(1, x, x < 10, x + 1, 2, y*x, y)', '725760', (env, node) {
    final a = node.args;
    final counter = nameOf(a[1]), name = nameOf(a[6]);
    var i = env.eval(a[0]).plain, value = env.eval(a[4]).plain;
    while (asBool(env.evalWith(a[2], {counter: i, name: value}))) {
      value = env.evalWith(a[5], {counter: i, name: value});
      i = env.evalWith(a[3], {counter: i, name: value});
    }
    return value;
  }),
  lazyFn('while', 'Sums and loops', 'while(condition, start, body[, name])', 'Repeat body from a start value while the condition holds.', 'while(x < 10, 1, x*2)', '16', (env, node) {
    final a = node.args;
    final name = indexName(env, node, 3, a[2]);
    var value = env.eval(a[1]).plain;
    while (asBool(env.evalWith(a[0], {name: value}))) {
      value = env.evalWith(a[2], {name: value});
    }
    return value;
  }),
  lazyFn('foreach', 'Sums and loops', 'foreach(list, start, body[, value, element])', 'Fold a list; in body, y is the value so far and x the element.', 'foreach([1...5], 0, y + x)', '15', (env, node) {
    final a = node.args;
    final value = a.length > 3 ? nameOf(a[3]) : 'y', element = a.length > 4 ? nameOf(a[4]) : 'x';
    var out = env.eval(a[1]).plain;
    for (final v in flattenArgs([env.eval(a[0])])) {
      out = env.evalWith(a[2], {value: out, element: v});
    }
    return out;
  }),
  lazyFn('process', 'Sums and loops', 'process(body, element, list)', 'Apply an expression to every element.', 'process(x^2, x, [1, 2, 3])', '[1, 4, 9]', (env, node) {
    final name = nameOf(node.args[1]);
    return ListValue([for (final v in _list(env.eval(node.args[2])).items) env.evalWith(node.args[0], {name: v.plain})]);
  }),
  lazyFn('processm', 'Sums and loops', 'processm(body, element, matrix)', 'Apply an expression to every entry of a matrix.', 'processm(x^2, x, [1, 2; 3, 4])', '[[1, 4], [9, 16]]', (env, node) {
    final name = nameOf(node.args[1]);
    return _toMatrix([for (final r in _rows(env.eval(node.args[2]))) [for (final v in r) env.evalWith(node.args[0], {name: v.plain})]]);
  }),
  lazyFn('select', 'Sums and loops', 'select(list, condition[, element, first])', 'Elements that meet a condition.', 'select([1...10], x > 7)', '[8, 9, 10]', (env, node) {
    final name = indexName(env, node, 2, node.args[1]);
    final out = [for (final v in _list(env.eval(node.args[0])).items) if (asBool(env.evalWith(node.args[1], {name: v.plain}))) v];
    if (node.args.length > 3 && asBool(env.eval(node.args[3]))) return out.isEmpty ? throw const CalcError('no element meets the condition') : out.first;
    return ListValue(out);
  }),
  lazyFn('find', 'Sums and loops', 'find(list, condition[, element, first])', 'Positions of the elements that meet a condition.', 'find([5, 8, 9], x > 6)', '[2, 3]', (env, node) {
    final name = indexName(env, node, 2, node.args[1]);
    final items = _list(env.eval(node.args[0])).items;
    final out = [for (var i = 0; i < items.length; i++) if (asBool(env.evalWith(node.args[1], {name: items[i].plain}))) Quantity.int(i + 1)];
    if (node.args.length > 3 && asBool(env.eval(node.args[3]))) return out.isEmpty ? Quantity.int(0) : out.first;
    return ListValue(out);
  }),
  lazyFn('csum', 'Sums and loops', 'csum(first, last, start, body, element, value, list)', 'Fold the elements first to last of a list (last may count from the end).', 'csum(1, -1, 0, y + x^2, x, y, [1, 2, 3])', '14', (env, node) {
    final a = node.args;
    final items = _list(env.eval(a[6])).items;
    final from = _index(env.eval(a[0]), items.length), to = _index(env.eval(a[1]), items.length);
    final element = nameOf(a[4]), value = nameOf(a[5]);
    var out = env.eval(a[2]).plain;
    for (var i = from; i <= to; i++) {
      out = env.evalWith(a[3], {element: items[i].plain, value: out});
    }
    return out;
  }),
  lazyFn('genvector', 'Lists', 'genvector(expression, low, high[, step_or_count, name, use_step])', 'List of values of an expression over a range. The 4th argument is a step if it is 1, negative or not an integer, otherwise a count.', 'genvector(x^2, 1, 5)', '[1, 4, 9, 16, 25]', (env, node) {
    final a = node.args;
    final name = indexName(env, node, 4, a[0]);
    final lo = asNum(env.eval(a[1])), hi = asNum(env.eval(a[2]));
    final given = a.length > 3 ? asNum(env.eval(a[3])) : Num.one;
    final mode = a.length > 5 ? asInt(env.eval(a[5])) : -1;
    final isStep = mode == 1 || mode == -1 && (given.re == 1 || given.re < 0 || !given.isInteger);
    if (given.isZero) throw const CalcError('the step must not be zero');
    final Num step;
    final int count;
    if (isStep) {
      step = given;
      count = math.max(0, (((hi - lo) / step).real + 1e-9).floor() + 1);
    } else {
      count = given.toInt();
      step = count > 1 ? (hi - lo) / Num.int(count - 1) : Num.zero;
    }
    if (count > _maxItems) throw const CalcError('the list would be too long');
    return ListValue([for (var i = 0; i < count; i++) env.evalWith(a[0], {name: Quantity(lo + step * Num.int(i))})]);
  }),
  lazyFn('function', 'Sums and loops', 'function(expression, …)', 'Evaluate an expression with values for x, y, z, …', 'function(x + 2*y, 1, 2)', '5', (env, node) {
    const names = ['x', 'y', 'z', 'a', 'b', 'c'];
    if (node.args.length > names.length + 1) throw const CalcError('at most six values');
    final body = node.args[0];
    final values = {for (var i = 1; i < node.args.length; i++) names[i - 1]: env.eval(node.args[i]).plain};
    if (body is TextNode) {
      final parsed = CalcParser(body.text, isVariable: values.containsKey, isFunction: calcFunctions.containsKey).parse();
      return env.evalWith(parsed.expression, values);
    }
    return env.evalWith(body, values);
  }),
  lazyFn('replace', 'Sums and loops', 'replace(expression, name, value)', 'Evaluate an expression with a name replaced.', 'replace(x^2 + 1, x, 3)', '10', (env, node) => env.evalWith(node.args[0], {nameOf(node.args[1]): env.eval(node.args[2]).plain})),
  // Numeric analysis
  lazyFn('newtonsolve', 'Numeric solving', 'newtonsolve(equation, guess[, name])', "Root near a guess by Newton's method.", 'newtonsolve(x^2 = 2, 1)', '1.4142135623731', (env, node) {
    final f = realFunction(env, node.args[0], indexName(env, node, 2, node.args[0]));
    var x = asReal(env.eval(node.args[1]));
    for (var i = 0; i < 200; i++) {
      final y = f(x);
      if (y == 0) return real(_snapRoot(f, x));
      final slope = slopeAt(f, x);
      if (slope == 0 || !slope.isFinite) break;
      final step = y / slope;
      x -= step;
      if (step.abs() <= 1e-14 * math.max(x.abs(), 1e-300)) return real(_snapRoot(f, x));
    }
    throw const CalcError('no root found from that guess');
  }),
  lazyFn('secantsolve', 'Numeric solving', 'secantsolve(equation, guess1, guess2[, name])', 'Root by the secant method.', 'secantsolve(cos(x) = x, 0, 1)', '0.739085133215161', (env, node) {
    final f = realFunction(env, node.args[0], indexName(env, node, 3, node.args[0]));
    var a = asReal(env.eval(node.args[1])), b = asReal(env.eval(node.args[2]));
    var fa = f(a), fb = f(b);
    for (var i = 0; i < 300; i++) {
      if (fb == 0) return real(_snapRoot(f, b));
      if (fb == fa) break;
      final c = b - fb * (b - a) / (fb - fa);
      (a, fa) = (b, fb);
      if ((c - b).abs() <= 1e-15 * math.max(c.abs(), 1e-300)) return real(_snapRoot(f, c));
      b = c;
      fb = f(b);
    }
    if (fb.abs() < 1e-12) return real(b);
    throw const CalcError('no root found from those guesses');
  }),
  lazyFn('romberg|nintegrate', 'Numeric solving', 'nintegrate(expression, low, high[, name])', 'Numeric integral over an interval.', 'nintegrate(x^2, 0, 3)', '9', (env, node) {
    final f = realFunction(env, node.args[0], indexName(env, node, 3, node.args[0]));
    final v = integrate(env, f, asReal(env.eval(node.args[1])), asReal(env.eval(node.args[2])));
    return real(double.parse(v.toStringAsPrecision(12)));
  }),
  lazyFn('nderivative', 'Numeric solving', 'nderivative(expression, at[, name])', 'Numeric derivative at a point.', 'nderivative(x^3, 2)', '12', (env, node) {
    final f = realFunction(env, node.args[0], indexName(env, node, 2, node.args[0]));
    return real(double.parse(slopeAt(f, asReal(env.eval(node.args[1]))).toStringAsPrecision(11)));
  }),
  lazyFn('elasticity', 'Finance', 'elasticity(demand, price[, name])', 'Price elasticity (dQ/dP)·P/Q of a demand function.', 'elasticity(100 - x^2, 3)', '-0.197802197802', (env, node) {
    final f = realFunction(env, node.args[0], indexName(env, node, 2, node.args[0]));
    final p = asReal(env.eval(node.args[1]));
    return real(double.parse((slopeAt(f, p) * p / f(p)).toStringAsPrecision(12)));
  }),
  // Logic
  lazyFn('if', 'Logic', 'if(condition, then[, otherwise])', 'One of two values.', 'if(5 km > 3 mi, 1, 2)', '1', (env, node) {
    if (asBool(env.eval(node.args[0]))) return env.eval(node.args[1]);
    return node.args.length > 2 ? env.eval(node.args[2]) : _zero;
  }),
  fn('isInteger|representsInteger', 'Logic', 'isInteger(x)', 'Whether x is an integer.', 'isInteger(5 + 2)', 'true', (env, a) => BoolValue(a[0] is Quantity && (a[0] as Quantity).isPlain && (a[0] as Quantity).n.isInteger)),
  fn('isRational|representsRational', 'Logic', 'isRational(x)', 'Whether x is an exact rational number.', 'isRational(1/3)', 'true', (env, a) => BoolValue(a[0] is Quantity && (a[0] as Quantity).isPlain && (a[0] as Quantity).n.isExact)),
  fn('isReal|representsReal', 'Logic', 'isReal(x)', 'Whether x is a real number.', 'isReal(sqrt(-1))', 'false', (env, a) => BoolValue(a[0] is Quantity && (a[0] as Quantity).isPlain && (a[0] as Quantity).n.isReal)),
  fn('isNumber|representsNumber', 'Logic', 'isNumber(x)', 'Whether x is a number without a unit.', 'isNumber(5 km)', 'false', (env, a) => BoolValue(a[0] is Quantity && (a[0] as Quantity).isPlain)),
  // Lists
  fn('colon', 'Lists', 'colon(first, step_or_last[, last])', 'Evenly spaced list; [1...5] is the short form.', 'colon(1, 5)', '[1, 2, 3, 4, 5]', (env, a) {
    final lo = asNum(a[0]), hi = asNum(a.last), step = a.length > 2 ? asNum(a[1]) : (hi.compareTo(lo) < 0 ? Num.int(-1) : Num.one);
    if (step.isZero) throw const CalcError('the step must not be zero');
    final n = (((hi - lo) / step).real + 1e-9).floor() + 1;
    if (n > _maxItems) throw const CalcError('the list would be too long');
    return ListValue([for (var i = 0; i < n; i++) Quantity(lo + step * Num.int(i))]);
  }),
  fn('vector', 'Lists', 'vector([…])', 'List of the arguments.', 'vector(1, 2, 3)', '[1, 2, 3]', (env, a) => ListValue(a)),
  fn('dimension|elements', 'Lists', 'dimension(list)', 'Number of elements.', 'dimension([4, 5, 6])', '3', (env, a) => Quantity.int(flattenArgs(a).length)),
  fn('count', 'Lists', 'count(list, …)', 'Number of values, or how often a value occurs in a list.', 'count([1, 2, 2, 3], 2)', '2', (env, a) {
    if (a.length == 2 && a[0] is ListValue && a[1] is! ListValue) return Quantity.int(flattenArgs([a[0]]).where((v) => equalValues(v, a[1])).length);
    return Quantity.int(flattenArgs(a).length);
  }),
  fn('element', 'Lists', 'element(list, index[, column])', 'One element; negative positions count from the end.', 'element([4, 5, 6], 2)', '5', (env, a) {
    final l = _list(a[0]);
    final v = l.items[_index(a[1], l.items.length)].plain;
    if (a.length < 3) return v;
    final row = _list(v);
    return row.items[_index(a[2], row.items.length)];
  }),
  fn('slice|limits', 'Lists', 'slice(list, first[, last])', 'Part of a list.', 'slice([1, 2, 3, 4], 2, 3)', '[2, 3]', (env, a) {
    final l = _list(a[0]).items;
    return ListValue(l.sublist(_index(a[1], l.length), a.length > 2 ? _index(a[2], l.length) + 1 : l.length));
  }),
  fn('sort', 'Lists', 'sort(list[, ascending])', 'Sorted list.', 'sort([3, 1, 2])', '[1, 2, 3]', (env, a) {
    final out = [..._list(a[0]).items]..sort(compareValues);
    return ListValue(flag(a, 1, true) ? out : out.reversed.toList());
  }),
  fn('flip', 'Lists', 'flip(list)', 'Reversed list.', 'flip([1, 2, 3])', '[3, 2, 1]', (env, a) => ListValue(_list(a[0]).items.reversed.toList())),
  fn('unique', 'Lists', 'unique(list)', 'Distinct values in order of appearance.', 'unique([2, 1, 2])', '[2, 1]', (env, a) => ListValue(_unique(_list(a[0]).items))),
  fn('circshift', 'Lists', 'circshift(list, steps)', 'Rotate a list.', 'circshift([1, 2, 3], 1)', '[3, 1, 2]', (env, a) {
    final l = _list(a[0]).items;
    if (l.isEmpty) return a[0];
    final k = -asInt(a[1]) % l.length;
    return ListValue([...l.skip(k), ...l.take(k)]);
  }),
  fn('combine|mergevectors', 'Lists', 'combine(list, …)', 'Join lists.', 'combine([1, 2], [3])', '[1, 2, 3]', (env, a) => ListValue([for (final v in a) if (v is ListValue) ...v.items else v])),
  fn('union', 'Lists', 'union(a, b[, multiset])', 'Values in either list.', 'union([1, 2], [2, 3])', '[1, 2, 3]', _sets((a, b) => [...a, ..._minus(b, a)])),
  fn('intersect', 'Lists', 'intersect(a, b[, multiset])', 'Values in both lists.', 'intersect([1, 2, 3], [2, 3, 4])', '[2, 3]', _sets((a, b) => _minus(a, _minus(a, b)))),
  fn('setdiff', 'Lists', 'setdiff(a, b[, multiset])', 'Values of a that are not in b.', 'setdiff([1, 2, 3], [2])', '[1, 3]', _sets(_minus)),
  fn('setxor', 'Lists', 'setxor(a, b[, multiset])', 'Values in exactly one list.', 'setxor([1, 2], [2, 3])', '[1, 3]', _sets((a, b) => [..._minus(a, b), ..._minus(b, a)])),
  fn('isMember', 'Lists', 'isMember(a, b)', 'For each value of a, whether it is in b.', 'isMember([1, 5], [1, 2])', '[true, false]', (env, a) => ListValue([for (final v in (a[0] is ListValue ? (a[0] as ListValue).items : [a[0]])) BoolValue(_contains(_list(a[1]).items, v))])),
  fn('isSubset', 'Lists', 'isSubset(a, b[, strict])', 'Whether b holds every value of a.', 'isSubset([1, 2], [1, 2, 3])', 'true', (env, a) {
    final x = _unique(_list(a[0]).items), y = _unique(_list(a[1]).items);
    return BoolValue(_minus(x, y).isEmpty && (!flag(a, 2) || y.length > x.length));
  }),
  fn('dot', 'Lists', 'dot(a, b)', 'Scalar product.', 'dot([1, 2, 3], [4, 5, 6])', '32', (env, a) => _dot(env, _list(a[0]), _list(a[1])), legacy: true),
  fn('cross', 'Lists', 'cross(a, b)', 'Vector product.', 'cross([1, 0, 0], [0, 1, 0])', '[0, 0, 1]', (env, a) => _cross(env, _list(a[0]), _list(a[1])), legacy: true),
  fn('tripleProduct|triple', 'Lists', 'tripleProduct(a, b, c)', 'a · (b × c)', 'tripleProduct([1, 0, 0], [0, 1, 0], [0, 0, 1])', '1', (env, a) => _dot(env, _list(a[0]), _cross(env, _list(a[1]), _list(a[2])))),
  fn('norm|magnitude', 'Lists', 'norm(list[, p])', 'Euclidean length, or the p-norm.', 'norm([3, 4])', '5', (env, a) => a[0] is ListValue ? _norm(env, a[0] as ListValue, a.length > 1 ? asNum(a[1]) : null) : env.callByName('abs', [a[0]]), legacy: true),
  fn('unit', 'Lists', 'unit(list)', 'The vector of length 1 in the same direction.', 'unit([3, 4])', '[0.6, 0.8]', (env, a) {
    final v = _list(a[0]);
    return env.binary('/', v, _norm(env, v));
  }, legacy: true),
  fn('multiply|times|hadamard', 'Lists', 'multiply(a, b, …)', 'Element-by-element product.', 'multiply([1, 2], [3, 4])', '[3, 8]', (env, a) => a.reduce((x, y) => env.binary('.*', x, y).plain)),
  fn('divide|rdivide', 'Lists', 'divide(a, b)', 'Element-by-element quotient.', 'divide([6, 8], [2, 4])', '[3, 2]', (env, a) => env.binary('./', a[0], a[1])),
  fn('pow|raise|power', 'Lists', 'pow(a, b)', 'Element-by-element power.', 'pow([2, 3], 2)', '[4, 9]', (env, a) => env.binary('.^', a[0], a[1])),
  // Matrices
  fn('matrix', 'Matrices', 'matrix(rows, columns, elements)', 'Matrix from a list, row by row.', 'matrix(2, 2, [1, 2, 3, 4])', '[[1, 2], [3, 4]]', (env, a) {
    final r = asInt(a[0], max: 200), c = asInt(a[1], max: 200);
    final v = flattenArgs([a[2]]);
    if (r < 1 || c < 1) throw const CalcError('the size must be at least 1 × 1');
    return _toMatrix([for (var i = 0; i < r; i++) [for (var j = 0; j < c; j++) i * c + j < v.length ? v[i * c + j] : _zero]]);
  }),
  fn('matrix2vector|flatten', 'Matrices', 'flatten(matrix)', 'All entries as one list.', 'flatten([1, 2; 3, 4])', '[1, 2, 3, 4]', (env, a) => ListValue(flattenArgs([a[0]]))),
  fn('reshape', 'Matrices', 'reshape(matrix, rows[, columns])', 'Refill the entries column by column into a new shape.', 'reshape([1, 2, 3, 4], 2, 2)', '[[1, 3], [2, 4]]', (env, a) {
    final m = _anyRows(a[0]);
    final v = [for (var j = 0; j < m.first.length; j++) for (final r in m) r[j]];
    final rows = asInt(a[1], max: 2000);
    if (rows < 1) throw const CalcError('at least one row is required');
    final columns = a.length > 2 ? asInt(a[2], max: 2000) : (v.length / rows).ceil();
    if (rows * columns < v.length) throw const CalcError('the new shape is too small');
    if (rows * columns > _maxItems) throw const CalcError('the matrix would be too large');
    return _toMatrix([for (var i = 0; i < rows; i++) [for (var j = 0; j < columns; j++) i + j * rows < v.length ? v[i + j * rows] : _zero]]);
  }),
  fn('pauli', 'Matrices', 'pauli(n)', 'Pauli matrix 1, 2 or 3 (x, y, z).', 'pauli(2)', '[[0, -i], [i, 0]]', (env, a) {
    final i = Quantity(Num.complex(0, 1)), minusI = Quantity(Num.complex(0, -1));
    return _toMatrix(switch (asInt(a[0])) {
      1 => [[_zero, _one], [_one, _zero]],
      2 => [[_zero, minusI], [i, _zero]],
      3 => [[_one, _zero], [_zero, Quantity.int(-1)]],
      _ => throw const CalcError('there are three Pauli matrices'),
    });
  }),
  fn('identity', 'Matrices', 'identity(n)', 'Identity matrix of size n, or of the size of a matrix.', 'identity(2)', '[[1, 0], [0, 1]]', (env, a) {
    final n = a[0] is ListValue ? _square(a[0]).length : asInt(a[0], max: 100);
    if (n < 1) throw const CalcError('the size must be at least 1');
    return _toMatrix([for (var i = 0; i < n; i++) [for (var j = 0; j < n; j++) i == j ? _one : _zero]]);
  }),
  fn('rows', 'Matrices', 'rows(matrix)', 'Number of rows.', 'rows([1, 2; 3, 4; 5, 6])', '3', (env, a) => Quantity.int(_anyRows(a[0]).length)),
  fn('columns|cols', 'Matrices', 'columns(matrix)', 'Number of columns.', 'columns([1, 2; 3, 4; 5, 6])', '2', (env, a) => Quantity.int(_anyRows(a[0]).first.length)),
  fn('shape', 'Matrices', 'shape(matrix)', 'Rows and columns.', 'shape([1, 2; 3, 4; 5, 6])', '[3, 2]', (env, a) => _list(a[0]).isMatrix ? ListValue([Quantity.int(_rows(a[0]).length), Quantity.int(_rows(a[0]).first.length)]) : ListValue([Quantity.int(_list(a[0]).items.length)])),
  fn('row', 'Matrices', 'row(matrix, i)', 'One row.', 'row([1, 2; 3, 4], 2)', '[3, 4]', (env, a) => ListValue(_rows(a[0])[_index(a[1], _rows(a[0]).length)])),
  fn('column', 'Matrices', 'column(matrix, j)', 'One column.', 'column([1, 2; 3, 4], 2)', '[2, 4]', (env, a) {
    final m = _rows(a[0]);
    final j = _index(a[1], m.first.length);
    return ListValue([for (final r in m) r[j]]);
  }),
  fn('part|area', 'Matrices', 'part(matrix, row1[, column1, row2, column2])', 'Rectangular part of a matrix.', 'part([1, 2, 3; 4, 5, 6], 1, 2, 2, 3)', '[[2, 3], [5, 6]]', (env, a) {
    final m = _rows(a[0]);
    final w = m.first.length;
    final r1 = _index(a[1], m.length), c1 = a.length > 2 ? _index(a[2], w) : 0;
    final r2 = a.length > 3 ? _index(a[3], m.length) : m.length - 1, c2 = a.length > 4 ? _index(a[4], w) : w - 1;
    if (r2 < r1 || c2 < c1) throw const CalcError('the end lies before the start');
    return _toMatrix([for (var i = r1; i <= r2; i++) m[i].sublist(c1, c2 + 1)]);
  }),
  fn('replacePart', 'Matrices', 'replacePart(matrix, replacement, row[, column])', 'Matrix with a block overwritten.', 'replacePart([1, 2; 3, 4], [9], 2, 2)', '[[1, 2], [3, 9]]', (env, a) {
    final m = [for (final r in _rows(a[0])) [...r]], b = _anyRows(a[1]);
    final r0 = _index(a[2], m.length), c0 = a.length > 3 ? _index(a[3], m.first.length) : 0;
    if (r0 + b.length > m.length || c0 + b.first.length > m.first.length) throw const CalcError('the replacement does not fit');
    for (var i = 0; i < b.length; i++) {
      for (var j = 0; j < b[i].length; j++) {
        m[r0 + i][c0 + j] = b[i][j];
      }
    }
    return _toMatrix(m);
  }),
  fn('horzcat', 'Matrices', 'horzcat(a, b, …)', 'Join matrices side by side.', 'horzcat([1; 2], [3; 4])', '[[1, 3], [2, 4]]', (env, a) {
    final m = a.map(_anyRows).toList();
    if (m.any((x) => x.length != m.first.length)) throw const CalcError('the matrices need the same number of rows');
    return _toMatrix([for (var i = 0; i < m.first.length; i++) [for (final x in m) ...x[i]]]);
  }),
  fn('vertcat', 'Matrices', 'vertcat(a, b, …)', 'Stack matrices.', 'vertcat([1, 2], [3, 4])', '[[1, 2], [3, 4]]', (env, a) {
    final m = [for (final x in a) ..._anyRows(x)];
    if (m.any((r) => r.length != m.first.length)) throw const CalcError('the matrices need the same number of columns');
    return _toMatrix(m);
  }),
  fn('transpose', 'Matrices', 'transpose(matrix)', 'Rows and columns exchanged.', 'transpose([1, 2; 3, 4])', '[[1, 3], [2, 4]]', (env, a) {
    final m = _anyRows(a[0]);
    return _toMatrix([for (var j = 0; j < m.first.length; j++) [for (final r in m) r[j]]]);
  }, legacy: true),
  fn('trace', 'Matrices', 'trace(matrix)', 'Sum of the diagonal.', 'trace([1, 2; 3, 4])', '5', (env, a) {
    final m = _square(a[0]);
    return _sum(env, [for (var i = 0; i < m.length; i++) m[i][i]]);
  }),
  fn('det', 'Matrices', 'det(matrix)', 'Determinant.', 'det([1, 2; 3, 4])', '-2', (env, a) => _determinant(env, a[0]), legacy: true),
  fn('permanent', 'Matrices', 'permanent(matrix)', 'Permanent.', 'permanent([1, 2; 3, 4])', '10', (env, a) {
    final m = _numbers(_square(a[0]));
    final n = m.length;
    if (n > 14) throw const CalcError('the matrix is too large (limit 14 × 14)');
    // Expand row by row over the set of used columns.
    var ways = {0: Num.one};
    for (final r in m) {
      final next = <int, Num>{};
      ways.forEach((mask, v) {
        env.tick(n);
        for (var j = 0; j < n; j++) {
          if (mask & (1 << j) == 0) next[mask | 1 << j] = (next[mask | 1 << j] ?? Num.zero) + v * r[j];
        }
      });
      ways = next;
    }
    return Quantity(ways.values.single);
  }),
  fn('inv|inverse', 'Matrices', 'inv(matrix)', 'Inverse matrix.', 'inv([1, 2; 3, 4])', '[[-2, 1], [1.5, -0.5]]', (env, a) => a[0] is ListValue ? _inverse(env, a[0]) : env.binary('/', _one, a[0]), legacy: true),
  fn('adj', 'Matrices', 'adj(matrix)', 'Adjugate matrix.', 'adj([1, 2; 3, 4])', '[[4, -2], [-3, 1]]', (env, a) {
    final m = _square(a[0]);
    return _toMatrix([for (var i = 0; i < m.length; i++) [for (var j = 0; j < m.length; j++) _cofactor(env, m, j, i)]]);
  }),
  fn('cofactor', 'Matrices', 'cofactor(matrix, i, j)', 'Cofactor of an entry.', 'cofactor([1, 2; 3, 4], 1, 2)', '-3', (env, a) {
    final m = _square(a[0]);
    return _cofactor(env, m, _index(a[1], m.length), _index(a[2], m.length));
  }),
  fn('rref', 'Matrices', 'rref(matrix)', 'Reduced row echelon form.', 'rref([1, 2, 3; 4, 5, 6])', '[[1, 0, -1], [0, 1, 2]]', (env, a) {
    final m = _numbers(_rows(a[0]));
    return _toMatrix([for (final r in reduceRows(env, m, m.first.length).rows) [for (final v in r) Quantity(v)]]);
  }, legacy: true),
  fn('rk', 'Matrices', 'rk(matrix)', 'Rank of a matrix.', 'rk([1, 2; 2, 4])', '1', (env, a) {
    final m = _numbers(_rows(a[0]));
    return Quantity.int(reduceRows(env, m, m.first.length).rank);
  }),
  fn('rank', 'Matrices', 'rank(matrix_or_list[, ascending])', 'Rank of a matrix, or the position of each list value in sorted order.', 'rank([6, 1, 4])', '[3, 1, 2]', (env, a) {
    if (_list(a[0]).isMatrix) return env.callByName('rk', [a[0]]);
    final v = seriesOf([a[0]]).values;
    return ListValue([for (final r in ranksOf(flag(a, 1, true) ? v : [for (final x in v) -x])) Quantity(r)]);
  }),
  fn('kron', 'Matrices', 'kron(a, b)', 'Kronecker product.', 'kron([1, 2], [1; 1])', '[[1, 2], [1, 2]]', (env, a) {
    final x = _anyRows(a[0]), y = _anyRows(a[1]);
    if (x.length * y.length * x.first.length * y.first.length > _maxItems) throw const CalcError('the matrix would be too large');
    return _toMatrix([for (final r in x) for (final s in y) [for (final p in r) for (final q in s) env.binary('*', p.plain, q.plain)]]);
  }),
  // Text
  fn('len', 'Text', 'len(text)', 'Number of characters.', 'len("Hello")', '5', (env, a) => Quantity.int((a[0] as TextValue).text.runes.length), text: {0}),
  fn('concatenate|strcat', 'Text', 'concatenate(a, …)', 'Join texts.', 'concatenate("ab", "cd")', 'abcd', (env, a) => TextValue(a.map(formatValue).join())),
  fn('string', 'Text', 'string(x, …)', 'Values as text.', 'string(2 + 3)', '5', (env, a) => TextValue(a.map(formatValue).join())),
  fn('characters', 'Text', 'characters(text)', 'List of characters.', 'characters("abc")', '["a", "b", "c"]', (env, a) => ListValue([for (final r in (a[0] as TextValue).text.runes) TextValue(String.fromCharCode(r))]), text: {0}),
  fn('char', 'Text', 'char(code)', 'Character with a Unicode number.', 'char(0x178)', 'Ÿ', (env, a) {
    final c = asInt(a[0]);
    if (c < 0 || c > 0x10FFFF || c >= 0xD800 && c < 0xE000) throw const CalcError('not a Unicode code point');
    return TextValue(String.fromCharCode(c));
  }),
  fn('code', 'Text', 'code(text[, encoding])', 'Code units of a text: UTF-32 (2, default), UTF-16 (1) or UTF-8 (0).', 'code("A")', '65', (env, a) {
    final t = (a[0] as TextValue).text;
    final units = switch (intArg(a, 1, 2)) {
      0 => utf8.encode(t),
      1 => t.codeUnits,
      2 => t.runes.toList(),
      _ => throw const CalcError('the encoding is 0, 1 or 2'),
    };
    final out = [for (final u in units) Quantity.int(u)];
    return out.length == 1 ? out.single : ListValue(out);
  }, text: {0}),
];
