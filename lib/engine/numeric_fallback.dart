// lib/engine/numeric_fallback.dart
//
// Pure-Dart numeric expression evaluator — the web (and any other
// native-less) fallback for CalculatorEngine.evaluate().
//
// SymEngine (the symbolic core) is C++/FFI and does not run on the web
// target, so on the browser build every scalar expression — even
// `123 + 45` — used to return "requires native library". This evaluator
// resolves the *numeric* subset (arithmetic, the common transcendental
// functions, and the usual constants) entirely in Dart, so basic math
// works in the browser. It deliberately does NOT attempt symbolic work:
// anything with a free variable, a matrix literal, or an unknown
// function returns null, and the caller falls back to the native-only
// path (which surfaces the "get the app" message for genuinely symbolic
// input).
//
// Results are decimal (double) — exact rationals / symbolic simplification
// (`1/3`, `sqrt(2)`) remain native-only; here `1/3` → `0.333333333333333`.
//
// Input is the already-preprocessed, SymEngine-flavoured string
// (`^` for power, `*`/`/`, `pi`, `E`, `sqrt(...)`, …) produced by
// ExpressionPreprocessingUtils, so the grammar mirrors that dialect.

import 'dart:math' as math;

import 'calc/special_functions.dart' as special;

class NumericFallbackEvaluator {
  /// Evaluate [expression] numerically and return a formatted result
  /// string, or null when it can't be handled purely in Dart (free
  /// variables, unknown functions, matrices, parse errors, or a
  /// non-finite result). Returning null lets the caller fall through to
  /// the native bridge / "requires native library" path.
  static String? tryEvaluate(String expression) {
    final value = evalNumeric(expression);
    if (value == null || !value.isFinite) return null;
    return _format(value);
  }

  /// Core numeric evaluation. [vars] binds free identifiers (e.g.
  /// `{'x': 2.0}`) so the same evaluator can back graphing later;
  /// unbound identifiers (other than known constants) make the parse
  /// fail and yield null. Returns null on any parse/eval failure.
  static double? evalNumeric(String expression, [Map<String, double>? vars]) {
    return compile(expression)?.evaluate(vars ?? const {});
  }

  static final _cache = <String, CompiledNumericExpression?>{};

  /// Parse once, bind variables on every evaluation. The bounded cache is
  /// shared by plotting modes so a moving coordinate never changes its key.
  static CompiledNumericExpression? compile(String expression) {
    if (_cache.containsKey(expression)) {
      final hit = _cache.remove(expression);
      _cache[expression] = hit;
      return hit;
    }
    CompiledNumericExpression? compiled;
    try {
      compiled = CompiledNumericExpression._(_Parser(expression).parse());
    } catch (_) {
      compiled = null;
    }
    _cache[expression] = compiled;
    if (_cache.length > 128) _cache.remove(_cache.keys.first);
    return compiled;
  }

  static String _format(double v) {
    if (v == 0) return '0'; // also collapses -0.0
    // Integer-valued within double's exact-integer range → no ".0".
    if (v == v.roundToDouble() && v.abs() < 1e16) {
      return v.toStringAsFixed(0);
    }
    // 15 significant digits — the same width native SymEngine's printer
    // emits for a RealDouble. The extra digits beyond the 12 shown in
    // Auto display mode act as guard digits: `Ans` substitutes this
    // full string, so `8/3` followed by `Ans*3` lands close enough to 8
    // that the display rounding collapses it (see AppState.formatNumber).
    var s = v.toStringAsPrecision(15);
    var eIdx = s.indexOf('e');
    if (eIdx < 0) eIdx = s.indexOf('E');
    if (eIdx >= 0) {
      // Sci-notation: trim mantissa zeros ("1.50000000000000e-10" → "1.5e-10").
      var mant = s.substring(0, eIdx);
      if (!mant.contains('.')) return s;
      mant = mant.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
      return '$mant${s.substring(eIdx)}';
    }
    if (s.contains('.')) {
      s = s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
    }
    return s;
  }
}

/// Thrown internally on any unparseable / unsupported construct; caught
/// by [NumericFallbackEvaluator.evalNumeric] and turned into null.
class _EvalException implements Exception {
  final String message;
  _EvalException(this.message);
  @override
  String toString() => 'EvalException: $message';
}

const _constants = <String, double>{
  'pi': math.pi,
  'PI': math.pi,
  'e': math.e,
  'E': math.e,
  'tau': math.pi * 2,
};

final _functions = <String, double Function(double)>{
  'sqrt': math.sqrt,
  'cbrt': (x) =>
      x < 0 ? -math.pow(-x, 1 / 3).toDouble() : math.pow(x, 1 / 3).toDouble(),
  'exp': math.exp,
  'ln': math.log,
  'log': math.log, // natural log, matching SymEngine
  'log10': (x) => math.log(x) / math.ln10,
  'lg': (x) => math.log(x) / math.ln10,
  'log2': (x) => math.log(x) / math.ln2,
  'abs': (x) => x.abs(),
  'sin': math.sin,
  'cos': math.cos,
  'tan': math.tan,
  'asin': math.asin,
  'acos': math.acos,
  'atan': math.atan,
  'sinh': (x) => (math.exp(x) - math.exp(-x)) / 2,
  'cosh': (x) => (math.exp(x) + math.exp(-x)) / 2,
  'tanh': (x) {
    final a = math.exp(x), b = math.exp(-x);
    return (a - b) / (a + b);
  },
  'asinh': (x) => math.log(x + math.sqrt(x * x + 1)),
  'acosh': (x) => math.log(x + math.sqrt(x * x - 1)),
  'atanh': (x) => 0.5 * math.log((1 + x) / (1 - x)),
  'floor': (x) => x.floorToDouble(),
  'ceil': (x) => x.ceilToDouble(),
  'ceiling': (x) => x.ceilToDouble(),
  'round': (x) => x.roundToDouble(),
  'trunc': (x) => x.truncateToDouble(),
  'sign': (x) => x.sign,
  'gamma': _gamma,
};

/// The logarithm to [base], whole where [x] is a power of it.
double _logTo(double base, double x) {
  if (base <= 0 || base == 1) return double.nan;
  final y = math.log(x) / math.log(base), whole = y.roundToDouble();
  return (y - whole).abs() < 1e-9 && math.pow(base, whole) == x ? whole : y;
}

/// Only along a curve, where there are variables. A single value such as
/// `mod(10^20 + 1, 7)` is exact elsewhere and is not to be rounded here.
final _alongCurves = <String, double Function(List<double>)>{
  'min': (a) => a.reduce(math.min),
  'max': (a) => a.reduce(math.max),
  // With the sign of the divisor
  'mod': (a) => a.length == 2 ? a[0] - a[1] * (a[0] / a[1]).floor() : double.nan,
  'atan2': (a) => a.length == 2 ? math.atan2(a[0], a[1]) : double.nan,
  'cot': (a) => a.length == 1 ? 1 / math.tan(a[0]) : double.nan,
  'sec': (a) => a.length == 1 ? 1 / math.cos(a[0]) : double.nan,
  'csc': (a) => a.length == 1 ? 1 / math.sin(a[0]) : double.nan,
  // What integrals such as that of e^(-x^2) are written with
  'erf': (a) => _special(special.erf, a),
  'erfi': (a) => _special(special.erfi, a),
  'erfc': (a) => 1 - _special(special.erf, a),
  'factorial': (a) => a.length == 1 ? _factorial(a[0]) : double.nan,
  // `{x < 0: -x, x^2}` is `piecewise(above(0 - x), -x, x^2)`.
  'above': (a) => a.single > 0 ? 1 : 0,
  'least': (a) => a.single >= 0 ? 1 : 0,
  'equal': (a) => a.single.abs() < 1e-12 ? 1 : 0,
  'piecewise': (a) {
    for (var i = 0; i + 1 < a.length; i += 2) {
      if (a[i] != 0) return a[i + 1];
    }
    return a.length.isOdd ? a.last : double.nan;
  },
  'Si': (a) => _special(special.sinIntegral, a),
  'Ci': (a) => _special(special.cosIntegral, a),
  'Ei': (a) => _special(special.expIntegralEi, a),
  'li': (a) => _special((x) => special.expIntegralEi(math.log(x)), a),
  'fresnels': (a) => _special((x) => special.fresnel(x).$2, a),
  'fresnelc': (a) => _special((x) => special.fresnel(x).$1, a),
};

double _factorial(double x) {
  final y = _gamma(x + 1);
  return x == x.roundToDouble() && x.abs() < 18 && y.isFinite ? y.roundToDouble() : y;
}

/// The middles and weights of Gauss with five points
const _gauss = [
  (0.0, 0.5688888888888889),
  (0.5384693101056831, 0.47862867049936647),
  (-0.5384693101056831, 0.47862867049936647),
  (0.9061798459386640, 0.23692688505618908),
  (-0.9061798459386640, 0.23692688505618908),
];

/// What counts a variable of its own, along a curve as well: `sum(x^n, n, 0,
/// 5)`, with the formula at a value of that variable, and both limits.
final _counting = <String,
    double Function(double Function(double) f, double from, double to)>{
  'sum': (f, from, to) => _steps(f, from, to, 0, (a, b) => a + b),
  'product': (f, from, to) => _steps(f, from, to, 1, (a, b) => a * b),
  'integrate': (f, from, to) {
    if (!from.isFinite || !to.isFinite) return double.nan;
    final n = (to - from).abs().ceil().clamp(8, 48);
    final half = (to - from) / n / 2;
    var out = 0.0;
    for (var i = 0; i < n; i++) {
      final middle = from + (2 * i + 1) * half;
      for (final (x, w) in _gauss) {
        out += w * f(middle + x * half);
      }
    }
    return out * half;
  },
};

double _steps(double Function(double) f, double from, double to, double start,
    double Function(double, double) join) {
  if (!(to - from).isFinite || to - from > 5000) return double.nan;
  var out = start;
  for (var k = from; k <= to + 1e-9; k++) {
    out = join(out, f(k));
  }
  return out;
}

double _special(double Function(double) f, List<double> a) {
  if (a.length != 1 || a[0].isNaN) return double.nan;
  try {
    return f(a[0]);
  } on Exception {
    return double.nan;
  }
}

/// Lanczos approximation of the Gamma function (g=7, n=9), reflection
/// for x < 0.5. Good to ~14 digits — enough for the numeric fallback.
double _gamma(double x) {
  const g = 7.0;
  const c = <double>[
    0.99999999999980993,
    676.5203681218851,
    -1259.1392167224028,
    771.32342877765313,
    -176.61502916214059,
    12.507343278686905,
    -0.13857109526572012,
    9.9843695780195716e-6,
    1.5056327351493116e-7,
  ];
  if (x < 0.5) {
    return math.pi / (math.sin(math.pi * x) * _gamma(1 - x));
  }
  x -= 1;
  var a = c[0];
  final t = x + g + 0.5;
  for (var i = 1; i < c.length; i++) {
    a += c[i] / (x + i);
  }
  return math.sqrt(2 * math.pi) * math.pow(t, x + 0.5) * math.exp(-t) * a;
}

/// Recursive-descent parser/evaluator over the SymEngine-flavoured
/// numeric dialect. Tokenizes lazily via index walking on the source.
typedef _NumericNode = double Function(Map<String, double> vars);

class CompiledNumericExpression {
  final _NumericNode _root;
  CompiledNumericExpression._(this._root);

  double? evaluate([Map<String, double> vars = const {}]) {
    try {
      return _root(vars);
    } catch (_) {
      return null;
    }
  }
}

class _Parser {
  final String src;
  int _pos = 0;

  _Parser(this.src);

  _NumericNode parse() {
    final v = _parseExpr();
    _skipWs();
    if (_pos != src.length) {
      throw _EvalException('trailing input at $_pos');
    }
    return v;
  }

  // expr := term (('+' | '-') term)*
  _NumericNode _parseExpr() {
    var value = _parseTerm();
    while (true) {
      _skipWs();
      final c = _peek();
      if (c == '+') {
        _pos++;
        final left = value;
        final right = _parseTerm();
        value = (vars) => left(vars) + right(vars);
      } else if (c == '-') {
        _pos++;
        final left = value;
        final right = _parseTerm();
        value = (vars) => left(vars) - right(vars);
      } else {
        return value;
      }
    }
  }

  // term := unary (('*' | '/' | '%') unary | implicit-mult unary)*
  _NumericNode _parseTerm() {
    var value = _parseUnary();
    while (true) {
      _skipWs();
      final c = _peek();
      if (c == '*') {
        _pos++;
        final left = value;
        final right = _parseUnary();
        value = (vars) => left(vars) * right(vars);
      } else if (c == '/') {
        _pos++;
        final left = value;
        final right = _parseUnary();
        value = (vars) => left(vars) / right(vars);
      } else if (c == '%') {
        _pos++;
        final left = value;
        final right = _parseUnary();
        value = (vars) => left(vars) % right(vars);
      } else if (_startsImplicitFactor(c)) {
        // Implicit multiplication: `2pi`, `2sin(1)`, `(1+1)pi`.
        final left = value;
        final right = _parseUnary();
        value = (vars) => left(vars) * right(vars);
      } else {
        return value;
      }
    }
  }

  bool _startsImplicitFactor(String? c) {
    if (c == null) return false;
    return _isDigit(c) || c == '.' || c == '(' || _isAlpha(c);
  }

  // unary := ('+' | '-')* power
  _NumericNode _parseUnary() {
    _skipWs();
    final c = _peek();
    if (c == '+') {
      _pos++;
      return _parseUnary();
    }
    if (c == '-') {
      _pos++;
      final inner = _parseUnary();
      return (vars) => -inner(vars);
    }
    return _parsePower();
  }

  // power := primary ('^' unary)?   (right-associative; `2^-3`, `-2^2`)
  _NumericNode _parsePower() {
    var base = _parsePrimary();
    _skipWs();
    // `n!`, not `n != 2`; a single value is exact elsewhere.
    while (_peek() == '!' && !src.startsWith('!=', _pos)) {
      _pos++;
      final of = base;
      base = (vars) => vars.isEmpty
          ? throw _EvalException('factorial')
          : _factorial(of(vars));
      _skipWs();
    }
    if (_peek() == '^') {
      _pos++;
      final exp = _parseUnary();
      return (vars) => math.pow(base(vars), exp(vars)).toDouble();
    }
    return base;
  }

  // primary := number | constant | func '(' expr ')' | '(' expr ')' | var
  _NumericNode _parsePrimary() {
    _skipWs();
    final c = _peek();
    if (c == null) throw _EvalException('unexpected end');
    if (c == '(') {
      _pos++;
      final v = _parseExpr();
      _skipWs();
      if (_peek() != ')') throw _EvalException('expected )');
      _pos++;
      return v;
    }
    if (_isDigit(c) || c == '.') return _parseNumber();
    if (_isAlpha(c)) return _parseIdentifier();
    throw _EvalException('unexpected "$c"');
  }

  _NumericNode _parseNumber() {
    final start = _pos;
    while (_pos < src.length && _isDigit(src[_pos])) {
      _pos++;
    }
    if (_pos < src.length && src[_pos] == '.') {
      _pos++;
      while (_pos < src.length && _isDigit(src[_pos])) {
        _pos++;
      }
    }
    // Scientific notation: e/E followed by optional sign + digits, only
    // when digits actually follow (otherwise the `e` is Euler's constant
    // sitting after an implicit-multiplication boundary).
    if (_pos < src.length && (src[_pos] == 'e' || src[_pos] == 'E')) {
      var look = _pos + 1;
      if (look < src.length && (src[look] == '+' || src[look] == '-')) {
        look++;
      }
      if (look < src.length && _isDigit(src[look])) {
        _pos = look;
        while (_pos < src.length && _isDigit(src[_pos])) {
          _pos++;
        }
      }
    }
    final text = src.substring(start, _pos);
    final v = double.tryParse(text);
    if (v == null) throw _EvalException('bad number "$text"');
    return (_) => v;
  }

  _NumericNode _parseIdentifier() {
    final start = _pos;
    while (_pos < src.length && _isWordChar(src[_pos])) {
      _pos++;
    }
    final name = src.substring(start, _pos);
    _skipWs();
    // Function call?
    if (_peek() == '(') {
      final counting = _counting[name];
      if (counting != null) {
        _pos++;
        final of = _parseExpr();
        void comma() {
          _skipWs();
          if (_peek() != ',') throw _EvalException('expected , in $name(');
          _pos++;
          _skipWs();
        }

        comma();
        final from = _pos;
        while (_pos < src.length && _isWordChar(src[_pos])) {
          _pos++;
        }
        final variable = src.substring(from, _pos);
        if (variable.isEmpty) throw _EvalException('no variable in $name(');
        comma();
        final low = _parseExpr();
        comma();
        final high = _parseExpr();
        _skipWs();
        if (_peek() != ')') throw _EvalException('expected ) after $name(');
        _pos++;
        return (vars) {
          if (vars.isEmpty) throw _EvalException('unknown function "$name"');
          final a = low(vars), b = high(vars), inner = {...vars};
          return counting((v) {
            inner[variable] = v;
            return of(inner);
          }, a, b);
        };
      }
      final along = _alongCurves[name];
      if (along != null) {
        _pos++;
        final args = [_parseExpr()];
        for (_skipWs(); _peek() == ','; _skipWs()) {
          _pos++;
          args.add(_parseExpr());
        }
        if (_peek() != ')') throw _EvalException('expected ) after $name(');
        _pos++;
        return (vars) => vars.isEmpty
            ? throw _EvalException('unknown function "$name"')
            : along([for (final a in args) a(vars)]);
      }
      final fn = _functions[name];
      if (fn == null) throw _EvalException('unknown function "$name"');
      _pos++; // consume '('
      final arg = _parseExpr();
      _skipWs();
      if (name == 'log' && _peek() == ',') {
        _pos++;
        final base = _parseExpr();
        _skipWs();
        if (_peek() != ')') throw _EvalException('expected ) after $name(');
        _pos++;
        return (vars) => _logTo(base(vars), arg(vars));
      }
      // Reject multi-arg calls — this evaluator only does unary funcs.
      if (_peek() == ',') throw _EvalException('multi-arg "$name"');
      if (_peek() != ')') throw _EvalException('expected ) after $name(');
      _pos++;
      return (vars) => fn(arg(vars));
    }
    // Constant?
    final konst = _constants[name];
    if (konst != null) return (_) => konst;
    // Bound variable?
    return (vars) {
      final bound = vars[name];
      if (bound != null) return bound;
      throw _EvalException('free symbol "$name"');
    };
  }

  String? _peek() => _pos < src.length ? src[_pos] : null;

  void _skipWs() {
    while (_pos < src.length && src[_pos] == ' ') {
      _pos++;
    }
  }

  static bool _isDigit(String c) {
    final u = c.codeUnitAt(0);
    return u >= 48 && u <= 57;
  }

  static bool _isAlpha(String c) {
    final u = c.codeUnitAt(0);
    return (u >= 65 && u <= 90) || (u >= 97 && u <= 122) || c == '_';
  }

  static bool _isWordChar(String c) => _isAlpha(c) || _isDigit(c);
}
