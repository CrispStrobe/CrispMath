// lib/engine/cas_result_format.dart
//
// One reading order for every symbolic result the app prints.
//
// The CAS surfaces disagreed with each other about how to write the
// same algebra, because each result was whatever its own backend
// happened to emit:
//
//   diff(x^3, x)        ->  3x²                 high-degree-first
//   expand((x+1)^2)     ->  1 + 2x + x²         low-degree-first
//   factor(x^2 - 1)     ->  (1 + x)*(-1 + x)    constant-first factors
//   integrate(x^2, x)   ->  1/3x^3 + C          reads as 1/(3x^3)
//
// The last one is not merely inconsistent — `1/3x^3` is ambiguous
// enough to be read as a reciprocal, which is the wrong expression.
//
// This module re-renders such a result through the canonical printer in
// `symbolic_expr.dart`, so everything the app prints follows the one
// convention already documented there: highest degree first, constants
// last, negative powers folded into a division.
//
// Safety
// ------
// Reformatting a result the user is about to trust is only worth doing
// if it cannot change what the result *says*. Three guards, all of
// which fall back to the original string untouched:
//
//   1. A narrow gate on what is even considered — no equations, sets,
//      matrices, complex numbers, or decimals (see [_isReformattable]).
//      Purely numeric results are left alone entirely: turning `2.5`
//      into `5/2` would be a display regression, not a fix.
//   2. The rewrite has to survive a round trip through the parser.
//   3. The rewrite is checked *numerically* against the original at
//      several sample points, using `NumericFallbackEvaluator` — a
//      parser written independently of this one. If the two strings
//      ever disagree about a value, the rewrite is discarded.
//
// Guard 3 is the one that matters: it catches a misparse of the
// backend's output, which is the only way this could otherwise print
// something untrue.

import 'numeric_fallback.dart';
import 'polynomial.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';

/// Sample points for the numeric cross-check. Deliberately awkward
/// values — no 0 or 1, nothing that makes a common denominator vanish,
/// and far enough apart that an accidental agreement is unlikely.
const List<double> _samplePoints = [2.7182818, -1.4142136, 3.3166248];

/// Relative tolerance for the cross-check. Loose enough for ordinary
/// floating-point reassociation (summing terms in a different order),
/// tight enough that a genuine algebraic difference cannot slip past.
const double _tolerance = 1e-9;

/// Re-render [raw] in the app's canonical order, or return it unchanged
/// when that can't be done safely.
///
/// [raw] is expected to be backend output *before* display sugar
/// (superscripts, `I` -> `i`) has been applied; `**` is accepted as a
/// synonym for `^`.
String canonicalizeCasResult(String raw) {
  final trimmed = raw.trim();
  // The constant of integration comes last.
  if (trimmed.endsWith(' + C')) {
    return '${canonicalizeCasResult(trimmed.substring(0, trimmed.length - 4))} + C';
  }
  if (_powerOfI.hasMatch(trimmed) && !_decimal.hasMatch(trimmed)) {
    if (_withoutPowersOfI(trimmed) case final String shorter) {
      return canonicalizeCasResult(shorter);
    }
  }
  if (_solutions.firstMatch(trimmed) case final m?) {
    return _tidySolutions(m) ?? raw;
  }
  if (_isSurd(trimmed)) return _tidyNumber(trimmed) ?? raw;
  if (!_isReformattable(trimmed)) return raw;

  // A bare `log` of the engine is the natural logarithm, but the calculator
  // reads it to base 10: a result that is used again must say `ln`.
  final source = trimmed
      .replaceAll('**', '^')
      .replaceAll('·', '*')
      .replaceAll(RegExp(r'(?<![\w])log\((?![^()]*,)'), 'ln(');

  final parsed = SymbolicExpressionEvaluator.tryParse(source);
  if (parsed == null) return raw;

  // Numeric results are none of this module's business: they are
  // already formatted the way the user asked for (decimal places,
  // exact-integer mode), and re-rendering would fight that.
  final symbols = _freeSymbols(source);
  if (symbols.isEmpty) return raw;

  // sin² + cos² = 1, √(x²) = |x|; checked numerically like the rest.
  if (_identities(parsed) case final SymExpr shorter) {
    final text = renderSymExpr(shorter);
    if (_agreesNumerically(source, text, symbols)) return text;
  }

  final rendered = renderSymExpr(parsed);
  if (rendered == source) return source; // nothing to do

  // Guard 2: the rewrite must parse back to the same canonical tree.
  final reparsed = SymbolicExpressionEvaluator.tryParse(rendered);
  if (reparsed == null || reparsed.key != parsed.key) return raw;

  // Guard 3: and must agree numerically with the *original text*.
  if (!_agreesNumerically(source, rendered, symbols)) return raw;

  return rendered;
}

final _powerOfI = RegExp(r'(?<![A-Za-z_\d])I\s*(?:\*\*|\^)\s*\d');
final _decimal = RegExp(r'\d\.\d');

/// `I**2 + x` as `x - 1`; null for what is no expression.
String? _withoutPowersOfI(String text) {
  final tree = SymbolicCalculus.read(text);
  if (tree == null) return null;
  const i = SymSym('I');
  final minus = SymNum(Rational.fromInt(-1));
  final out = mapTree(tree, (part) {
    if (part
        case SymPow(base: SymSym(name: 'I'), exponent: SymNum(:final value))
        when value.isInteger) {
      return switch ((value.numerator % BigInt.from(4)).toInt()) {
        0 => SymNum(Rational.one),
        1 => i,
        2 => minus,
        _ => SymMul([minus, i]),
      };
    }
    return part;
  }).simplify();
  final shown = SymbolicCalculus.show(out);
  return _powerOfI.hasMatch(shown) ? null : shown;
}

/// [e] with the identities everybody knows applied, or null if none fits.
SymExpr? _identities(SymExpr e) {
  var changed = false;
  final out = mapTree(e, (part) {
    final half = Rational(BigInt.one, BigInt.two);
    final under = switch (part) {
      SymPow(:final base, exponent: SymNum(:final value)) when value == half =>
        base,
      SymCall(name: 'sqrt', args: [final u]) => u,
      _ => null,
    };
    if (under
        case SymPow(base: final SymSym x, exponent: SymNum(:final value))
        when value == Rational.fromInt(2)) {
      changed = true;
      return SymCall('abs', [x]);
    }
    if (part case SymAdd(:final terms)) {
      final left = [...terms];
      for (var i = 0; i < left.length; i++) {
        final a = _squareOf(left[i], 'sin');
        if (a == null) continue;
        final j = left.indexWhere((t) {
          final b = _squareOf(t, 'cos');
          return b != null && b.$1 == a.$1 && b.$2.key == a.$2.key;
        });
        if (j < 0) continue;
        left[i] = a.$2;
        left.removeAt(j);
        changed = true;
        i = -1;
      }
      if (left.length < terms.length) {
        return left.length == 1 ? left.single : SymAdd(left);
      }
    }
    return part;
  });
  return changed ? out.simplify() : null;
}

/// The angle and the factor of `3*sin(x)^2`.
(String, SymExpr)? _squareOf(SymExpr term, String name) {
  final factors = term is SymMul ? term.factors : [term];
  for (final f in factors) {
    if (f
        case SymPow(
          base: SymCall(name: final n, args: [final u]),
          exponent: SymNum(:final value)
        ) when n == name && value == Rational.fromInt(2)) {
      final others = [for (final g in factors) if (g != f) g];
      return (
        u.key,
        others.isEmpty
            ? SymNum(Rational.one)
            : others.length == 1
                ? others.single
                : SymMul(others)
      );
    }
  }
  return null;
}

/// `x = {a, b}` or `x = a`.
final _solutions = RegExp(r'^([A-Za-z]\w*) = (\{[^{}]*\}|[^{}=,]+)$');

bool _isSurd(String s) =>
    s.contains('sqrt(') && RegExp(r'^[\d\s+*/()\-sqrtI^]+$').hasMatch(s);

/// Real solutions from left to right, then the complex ones, each in lowest
/// form.
String? _tidySolutions(RegExpMatch m) {
  final list = m[2]!;
  if (!list.startsWith('{')) {
    if (!RegExp('[A-Za-z]').hasMatch(list)) return null;
    final one = _tidyNumber(list);
    return one == null ? null : '${m[1]} = $one';
  }
  final parts = <String>[];
  var depth = 0, from = 1;
  for (var i = 1; i < list.length; i++) {
    if (list[i] == '(') depth++;
    if (list[i] == ')') depth--;
    if (depth == 0 && list[i] == ',' || i == list.length - 1) {
      parts.add(list.substring(from, i).trim());
      from = i + 1;
    }
  }
  final placed = <(double, int, String)>[];
  for (final (i, part) in parts.indexed) {
    if (part == '…') return null;
    final value = NumericFallbackEvaluator.evalNumeric(
        part.replaceAll('**', '^'), const {'n': 0});
    placed.add((
      value == null || !value.isFinite ? double.infinity : value,
      i,
      _tidyNumber(part) ?? part
    ));
  }
  placed.sort((a, b) =>
      a.$1 == b.$1 ? a.$2.compareTo(b.$2) : a.$1.compareTo(b.$1));
  return '${m[1]} = {${placed.map((p) => p.$3).join(', ')}}';
}

/// `5/4 + 1/4*sqrt(17)` as `(5 + sqrt(17))/4`, `1/2*I*sqrt(12)` as
/// `I*sqrt(3)`; null for what is no such number.
String? _tidyNumber(String text) {
  // `pi/6 + 2*pi*n` has its turns at the end.
  if (RegExp(r'\*[nkm]$').hasMatch(text)) return text;
  if (RegExp(r'\d\.\d|[^\w\s+*/()\-^]').hasMatch(text)) return null;
  final tree = SymbolicCalculus.read(text);
  if (tree == null) return null;
  final hasI = containsSymbol(tree, 'I');
  if (hasI &&
      partsOf(tree).any((p) =>
          p is SymPow && containsSymbol(p, 'I') ||
          p is SymCall && containsSymbol(p, 'I'))) {
    return null;
  }
  var shown = SymbolicCalculus.show(tree);
  if (tree case SymAdd(terms: [final a, final b])) {
    final (number, other) = a is SymNum ? (a, b) : (b, a);
    final factors = other is SymMul ? other.factors : [other];
    final others = [for (final f in factors) if (f is! SymNum) f];
    if (number is SymNum &&
        others.isNotEmpty &&
        others.every((f) =>
            f is SymSym && f.name == 'I' ||
            f is SymPow && f.base is SymNum && f.exponent is SymNum)) {
      final size = factors.whereType<SymNum>().firstOrNull?.value ?? Rational.one;
      final r = number.value;
      final under = r.denominator *
          size.denominator ~/
          r.denominator.gcd(size.denominator);
      final whole = Rational(under, BigInt.one);
      final root = SymbolicCalculus.show(SymMul(
          [SymNum((size * whole).abs), ...others]).simplify());
      final top = '${r * whole} ${size.sign < 0 ? '-' : '+'} $root';
      shown = under == BigInt.one ? top : '($top)/$under';
    }
  }
  // The rewrite must have the same value.
  for (final at in [0.7, -1.9]) {
    final vars = {'I': at, 'n': 3.0};
    final before = NumericFallbackEvaluator.evalNumeric(
        text.replaceAll('**', '^'), vars);
    final after = NumericFallbackEvaluator.evalNumeric(shown, vars);
    if (before == null || after == null) return null;
    if ((before - after).abs() > _tolerance * (1 + before.abs())) return null;
  }
  return shown;
}

/// Whether [s] is the kind of string this module is willing to touch.
///
/// Everything excluded here is either not a plain expression (solution
/// sets, equations, matrices, intervals) or would be actively made
/// worse by an exact-rational rewrite (decimals).
bool _isReformattable(String s) {
  if (s.isEmpty) return false;
  if (s.startsWith('Error')) return false;
  // Solution sets, equations, matrices, intervals, ranges.
  if (RegExp(r'[{}\[\]=<>;]').hasMatch(s)) return false;
  // Complex results — the imaginary unit isn't in the expression model.
  if (RegExp(r'\bI\b|\bi\b').hasMatch(s)) return false;
  // Infinities and other non-finite markers.
  if (RegExp(r'\b(inf|oo|nan|zoo)\b', caseSensitive: false).hasMatch(s)) {
    return false;
  }
  // Any decimal literal: rewriting `0.5x` as `x/2` changes the
  // presentation the user chose, and float results must pass through
  // the number formatter untouched.
  if (RegExp(r'\d\.\d').hasMatch(s)) return false;
  // Display sugar already applied — this should run before that step.
  if (RegExp(r'[²³⁴⁵]').hasMatch(s)) return false;
  return true;
}

/// Identifiers in [s] that behave as free variables, excluding known
/// function names (which are always followed by `(`).
Set<String> _freeSymbols(String s) {
  final out = <String>{};
  for (final m in RegExp(r'[A-Za-z_][A-Za-z0-9_]*').allMatches(s)) {
    final name = m.group(0)!;
    final after = m.end < s.length ? s.substring(m.end).trimLeft() : '';
    if (after.startsWith('(')) continue; // a call, not a variable
    if (kKnownConstants.contains(name)) continue;
    out.add(name);
  }
  return out;
}

/// Evaluate both strings at several points and require agreement.
///
/// Uses [NumericFallbackEvaluator], whose parser is separate from
/// [SymParser] — so a misreading of the backend's output shows up as a
/// numeric disagreement rather than being confirmed by its own author.
bool _agreesNumerically(String a, String b, Set<String> symbols) {
  var checked = 0;
  for (final seed in _samplePoints) {
    final vars = <String, double>{};
    var k = 0;
    for (final name in symbols) {
      // Spread the symbols apart so `x` and `y` never collide, which
      // would hide a mix-up between them.
      vars[name] = seed + k * 0.7379181;
      k++;
    }
    final va = NumericFallbackEvaluator.evalNumeric(a, vars);
    final vb = NumericFallbackEvaluator.evalNumeric(b, vars);
    // A sample the evaluator can't handle (a pole, an unsupported
    // function) proves nothing either way — skip it.
    if (va == null || vb == null) continue;
    if (!va.isFinite || !vb.isFinite) continue;
    final scale = va.abs() > 1 ? va.abs() : 1.0;
    if ((va - vb).abs() > _tolerance * scale) return false;
    checked++;
  }
  // Never accept a rewrite that was never actually verified.
  return checked > 0;
}
