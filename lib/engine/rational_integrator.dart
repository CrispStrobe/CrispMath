// Exact integration of rational functions P(x)/Q(x) (roadmap C3).
//
//   ∫ (x^3+1)/x^2      -> x^2/2 - 1/x
//   ∫ 1/(x^2 - 1)      -> 1/2*log(x - 1) - 1/2*log(x + 1)
//   ∫ 1/(x^2 + x + 1)  -> 2/sqrt(3)*atan((2*x + 1)/sqrt(3))
//   ∫ 1/(x - 1)^2      -> -1/(x - 1)
//
// Algorithm (complete for its input class, all in exact ℚ arithmetic):
//   1. polynomial division      P/Q = S + R/Q, deg R < deg Q
//   2. Yun squarefree decomposition of Q = ∏ Dᵢ^i
//   3. partial fractions across the coprime moduli Dᵢ^i
//   4. Hermite-style power reduction via Bézout (1 = σD + τD′) until
//      every remaining integrand is A/D with D squarefree
//   5. split D into ℚ-irreducible factors — native FLINT factor when the
//      bridge is loaded, rational-root extraction otherwise — and emit
//      c·log(x−a) for linear factors and
//      (u/2)·log(q) + κ·atan(…) / κ·log-quotient for quadratics
//      (Δ < 0 / Δ > 0), with exact sqrt(Δ) endpoints.
//
// Irreducible factors of degree ≥ 3 need algebraic logarithms
// (Lazard–Rioboo–Trager) — out of scope here; we return null and the
// caller falls through to the rule walker / numeric path.

import 'calculator_engine.dart';
import 'polynomial.dart';
import 'symbolic_integral.dart';
import 'symbolic_web.dart';

class RationalIntegrator {
  /// Antiderivative of [expression] (a univariate rational function in
  /// [variable]) as an engine-syntax string, or null if the input is not
  /// a rational function this integrator supports.
  static String? integrate(
      CalculatorEngine engine, String expression, String variable) {
    final parts = _splitTopLevelDivision(expression);
    if (parts == null) return null;
    final num = _parsePoly(parts.$1, variable);
    final den = _parsePoly(parts.$2, variable);
    if (num == null || den == null || den.isZero) return null;
    if (den.degree == 0) return null; // plain polynomial — poly path owns it

    // Normalize to monic denominator: P/(c·Qm) = (P/c)/Qm.
    final lc = den.leading;
    final q = den.monic();
    var p = num.scale(Rational.one / lc);

    final out = _Sum(variable);

    // 1. Polynomial part.
    final dm = p.divmod(q);
    out.addPolynomialIntegral(dm.quotient);
    p = dm.remainder;
    if (p.isZero) return out.render();

    // 2. Squarefree decomposition q = ∏ dᵢ^i.
    final sqf = _yun(q);

    // 3. Partial fractions across the coprime moduli dᵢ^i.
    final moduli = <(Polynomial, int)>[];
    for (var i = 0; i < sqf.length; i++) {
      if (sqf[i].degree > 0) moduli.add((sqf[i], i + 1));
    }
    for (final (d, k) in moduli) {
      final m = d.pow(k);
      final rest = _divideExact(q, m);
      // pᵢ = p · rest⁻¹ mod m
      final inv = _modInverse(rest, m);
      if (inv == null) return null; // shouldn't happen (coprime)
      final pi = _mod(p * inv, m);
      if (!_integrateOverPower(engine, out, pi, d, k)) return null;
    }
    return out.render();
  }

  /// [expression] as a sum of partial fractions over the rationals, or null
  /// if it is no quotient of polynomials in [variable].
  static String? partialFractions(
      CalculatorEngine engine, String expression, String variable) {
    final whole = SymbolicIntegral.quotient(expression, variable);
    if (whole == null || whole.$2.isZero) return null;
    final lc = whole.$2.leading;
    final q = whole.$2.monic();
    final dm = whole.$1.scale(Rational.one / lc).divmod(q);
    final p = dm.remainder;
    final terms = <(bool, String)>[];
    if (!dm.quotient.isZero) terms.add((false, _renderPoly(dm.quotient)));
    if (!p.isZero) {
      final sqf = _yun(q);
      final factors = <(Polynomial, int)>[
        for (var i = 0; i < sqf.length; i++)
          if (sqf[i].degree > 0)
            for (final f in _irreducibleFactors(engine, sqf[i]) ??
                _withoutRoots(sqf[i]))
              (f, i + 1)
      ]..sort((a, b) => a.$1.degree != b.$1.degree
          ? a.$1.degree - b.$1.degree
          // x - 1 before x + 2
          : (a.$1.coeffs[0] - b.$1.coeffs[0]).sign);
      for (final (f, k) in factors) {
        final m = f.pow(k);
        final inv = _modInverse(_divideExact(q, m), m);
        if (inv == null) return null;
        var rest = _mod(p * inv, m);
        // rest/f^k = r/f^k + s/f^(k-1) + …
        final digits = <Polynomial>[];
        for (var i = 0; i < k; i++) {
          final step = rest.divmod(f);
          digits.add(step.remainder);
          rest = step.quotient;
        }
        for (var power = 1; power <= k; power++) {
          final r = digits[k - power];
          if (!r.isZero) terms.add(_fraction(r, f, power));
        }
      }
    }
    if (terms.isEmpty) return '0';
    final out = StringBuffer();
    for (final (i, (negative, text)) in terms.indexed) {
      out.write(i == 0 ? (negative ? '-' : '') : (negative ? ' - ' : ' + '));
      out.write(text);
    }
    return '$out';
  }

  /// The linear factors of [d] and what is left, where nothing better factors.
  static List<Polynomial> _withoutRoots(Polynomial d) {
    var rest = d;
    final out = <Polynomial>[];
    for (final root in _rationalRoots(d)) {
      final line = Polynomial.fromCoeffs([-root, Rational.one], d.variable);
      out.add(line);
      rest = _divideExact(rest, line);
    }
    return [...out, if (rest.degree > 0) rest.monic()];
  }

  /// r/f^k with whole numbers and the sign in front.
  static (bool, String) _fraction(Polynomial r, Polynomial f, int k) {
    BigInt below(Polynomial p) => p.coeffs.fold(
        BigInt.one, (n, c) => n * c.denominator ~/ n.gcd(c.denominator));
    final scale = below(f);
    final whole = f.scale(Rational(scale, BigInt.one));
    final top = r.scale(Rational(scale.pow(k), BigInt.one));
    final d = below(top);
    final common = top.coeffs.fold(
        BigInt.zero,
        (g, c) =>
            g.gcd((c * Rational(d, BigInt.one)).numerator.abs()));
    final negative = top.leading.sign < 0;
    final outside = Rational(common, d); // top = ± outside · inner
    final inner = top.scale(
        (negative ? -Rational.one : Rational.one) / outside);
    final one = outside.numerator == BigInt.one;
    final up = inner.degree == 0
        ? '${outside.numerator}'
        : '${one ? '' : '${outside.numerator}*'}'
            '${_renderPoly(inner).contains(' ') ? '(${_renderPoly(inner)})' : _renderPoly(inner)}';
    final factor = whole.degree == 1 && whole.coeffs[0].isZero && whole.leading == Rational.one
        ? whole.variable
        : '(${_renderPoly(whole)})';
    final down = '$factor${k == 1 ? '' : '^$k'}';
    return (
      negative,
      outside.denominator == BigInt.one
          ? '$up/$down'
          : '$up/(${outside.denominator}*$down)'
    );
  }

  /// ∫ a/d^k with d squarefree, deg a < deg d^k. Returns false when the
  /// final log part needs unsupported (deg ≥ 3 irreducible) factors.
  static bool _integrateOverPower(
      CalculatorEngine engine, _Sum out, Polynomial a, Polynomial d, int k) {
    var cur = a;
    var power = k;
    while (power > 1) {
      // Bézout: 1 = σ·d + τ·d′  (d squarefree ⇒ gcd(d, d′) = 1).
      final bez = _extendedGcd(d, d.derivative());
      if (bez == null) return false;
      final (sigma, tau) = bez;
      // cur/d^power = cur·σ/d^(power-1) + cur·τ·d′/d^power, and the
      // second term integrates by parts:
      //   ∫ cur·τ·d′/d^power = −cur·τ/((power−1)·d^(power−1))
      //                        + ∫ (cur·τ)′/((power−1)·d^(power−1))
      final ct = _mod(cur * tau, d.pow(power)); // keep degrees sane
      final w = Rational.one / Rational.fromInt(power - 1);
      out.addRationalTerm(ct.scale(-w), d, power - 1);
      cur = _mod(cur * sigma + ct.derivative().scale(w), d.pow(power - 1));
      power--;
    }
    // Now ∫ cur/d: split off any polynomial part, then logs.
    final dm = cur.divmod(d);
    out.addPolynomialIntegral(dm.quotient);
    final r = dm.remainder;
    if (r.isZero) return true;
    return _logPart(engine, out, r, d);
  }

  /// ∫ r/d with d squarefree monic, deg r < deg d: split d into
  /// ℚ-irreducible monic factors and emit log/atan terms.
  static bool _logPart(
      CalculatorEngine engine, _Sum out, Polynomial r, Polynomial d) {
    final factors = _irreducibleFactors(engine, d);
    // Degree-≥3 irreducible factors (or an unfactorable denominator) are
    // Rothstein–Trager territory: the per-factor log/atan approach only
    // covers linear + quadratic. Try RT first for the rational-root case
    // (e.g. ∫D'/D = log D over an irreducible cubic); the fully-algebraic
    // case (RootSum output) is a documented non-goal → false / fall-through.
    if (factors == null || factors.any((f) => f.degree >= 3)) {
      if (_rothsteinTrager(out, r, d)) return true;
      if (factors == null) return false;
    }
    for (final f in factors) {
      final rest = _divideExact(d, f);
      Polynomial rj;
      if (rest.degree == 0) {
        rj = r.scale(Rational.one / rest.coeffs[0]);
      } else {
        final inv = _modInverse(rest, f);
        if (inv == null) return false;
        rj = _mod(r * inv, f);
      }
      if (rj.isZero) continue;
      if (f.degree == 1) {
        // f = x + a  (monic) → c·log(x + a), c = rj (a constant).
        out.addLog(rj.coeffs[0], f);
      } else if (f.degree == 2) {
        out.addQuadraticLogAtan(rj, f);
      } else if (f.degree == 4 && out.addBiquadratic(rj, f)) {
        continue;
      } else {
        return false; // needs Lazard–Rioboo–Trager
      }
    }
    return true;
  }

  // --- ℚ[x] helper algorithms -------------------------------------------

  /// Yun's squarefree decomposition: returns [a1, a2, …] with
  /// input = ∏ aᵢ^i (monic input assumed; factors monic).
  static List<Polynomial> _yun(Polynomial p) {
    final result = <Polynomial>[];
    var g = Polynomial.gcd(p, p.derivative());
    if (g.degree == 0) return [p];
    var b = _divideExact(p, g);
    var c = _divideExact(p.derivative(), g);
    var d = c - b.derivative();
    while (true) {
      final a = Polynomial.gcd(b, d);
      result.add(a);
      b = _divideExact(b, a);
      if (b.degree == 0) break;
      c = _divideExact(d, a);
      d = c - b.derivative();
    }
    return result;
  }

  /// Extended Euclid on monic-friendly ℚ[x]: returns (s, t) with
  /// s·a + t·b = 1, or null if gcd(a, b) ≠ 1.
  static (Polynomial, Polynomial)? _extendedGcd(Polynomial a, Polynomial b) {
    final v = a.variable;
    var r0 = a, r1 = b;
    var s0 = Polynomial.constant(Rational.one, v), s1 = Polynomial.zero(v);
    var t0 = Polynomial.zero(v), t1 = Polynomial.constant(Rational.one, v);
    while (!r1.isZero) {
      final dm = r0.divmod(r1);
      final q = dm.quotient;
      (r0, r1) = (r1, dm.remainder);
      (s0, s1) = (s1, s0 - q * s1);
      (t0, t1) = (t1, t0 - q * t1);
    }
    if (r0.degree != 0) return null; // non-trivial gcd
    final inv = Rational.one / r0.coeffs[0];
    return (s0.scale(inv), t0.scale(inv));
  }

  /// a⁻¹ mod m, or null when not coprime.
  static Polynomial? _modInverse(Polynomial a, Polynomial m) {
    final bez = _extendedGcd(_mod(a, m), m);
    return bez?.$1;
  }

  static Polynomial _mod(Polynomial a, Polynomial m) => a.divmod(m).remainder;

  /// Exact division (throws-by-assert if not exact — callers only divide
  /// known divisors).
  static Polynomial _divideExact(Polynomial a, Polynomial b) {
    final dm = a.divmod(b);
    assert(dm.remainder.isZero, 'non-exact polynomial division');
    return dm.quotient;
  }

  /// Rothstein–Trager for ∫ A/D with D squarefree monic (deg A < deg D):
  ///   ∫ A/D = Σ_{c : R(c)=0} c · log gcd_x(D, A − c·D'),
  /// where R(t) = res_x(A − t·D', D). We handle the RATIONAL-root case
  /// (clean, derivative-verifiable — e.g. ∫D'/D = log D over an
  /// irreducible cubic). Non-rational roots (genuine algebraic /
  /// RootSum output) → return false so the caller falls through.
  static bool _rothsteinTrager(_Sum out, Polynomial a, Polynomial d) {
    final dp = d.derivative();
    final n = d.degree;
    if (n < 1) return false;

    // R(t) = res_x(A − t·D', D), a polynomial in t of degree ≤ n. Recover
    // it by sampling at n+1 rational t values and Lagrange-interpolating.
    final pts = <(Rational, Rational)>[];
    for (var k = 0; k <= n; k++) {
      final tk = Rational.fromInt(k);
      final ak = a - dp.scale(tk); // A − t_k·D'
      pts.add((tk, Polynomial.resultant(ak, d)));
    }
    final rPoly = _lagrange(pts, 't');
    if (rPoly.isZero || rPoly.degree < 1) return false;

    final roots = _rationalRoots(rPoly);
    if (roots.isEmpty) return false;

    // Accumulate the log terms, checking the gcds reconstruct all of D
    // (otherwise part of the answer is algebraic → bail).
    final terms = <(Rational, Polynomial)>[];
    var product = Polynomial.constant(Rational.one, d.variable);
    for (final c in roots) {
      final g = Polynomial.gcd(d, a - dp.scale(c)).monic();
      if (g.degree < 1) continue;
      terms.add((c, g));
      product = product * g;
    }
    if (terms.isEmpty) return false;
    if (_renderPoly(product) != _renderPoly(d)) return false; // incomplete

    for (final (c, g) in terms) {
      out.addLog(c, g);
    }
    return true;
  }

  /// Lagrange interpolation of the points into a Polynomial in [variable].
  static Polynomial _lagrange(List<(Rational, Rational)> pts,
      [String variable = 't']) {
    var result = Polynomial.zero(variable);
    for (var i = 0; i < pts.length; i++) {
      var term = Polynomial.constant(pts[i].$2, variable); // y_i
      for (var j = 0; j < pts.length; j++) {
        if (j == i) continue;
        // (x − x_j) / (x_i − x_j)
        final denom = pts[i].$1 - pts[j].$1;
        final linear = Polynomial.fromCoeffs(
            [-pts[j].$1, Rational.one], variable); // x − x_j
        term = term * linear.scale(Rational.one / denom);
      }
      result = result + term;
    }
    return result;
  }

  /// Rational roots of [poly] (distinct) via the rational-root theorem.
  static List<Rational> _rationalRoots(Polynomial poly) {
    // Clear denominators → integer coefficients.
    var lcm = BigInt.one;
    for (final c in poly.coeffs) {
      lcm = lcm * (c.denominator ~/ lcm.gcd(c.denominator));
    }
    final ints = poly.coeffs
        .map((c) => (c * Rational(lcm, BigInt.one)).numerator)
        .toList();
    // Strip trailing (high-degree) zeros already handled by Polynomial.
    var lead = ints.last.abs();
    // 0 is handled separately below; keep _divisors off zero.
    var constant = ints.first.abs();
    if (constant == BigInt.zero) {
      constant = BigInt.one;
    }
    final roots = <Rational>{};
    if (ints.first == BigInt.zero) roots.add(Rational.zero);

    final ps = _divisors(constant);
    final qs = _divisors(lead);
    for (final pp in ps) {
      for (final q in qs) {
        for (final sign in [BigInt.one, -BigInt.one]) {
          final cand = Rational(sign * pp, q);
          if (_evalPoly(poly, cand).isZero) roots.add(cand);
        }
      }
    }
    return roots.toList();
  }

  static List<BigInt> _divisors(BigInt n) {
    final v = n.abs();
    final out = <BigInt>[];
    for (var i = BigInt.one; i <= v; i += BigInt.one) {
      if (v % i == BigInt.zero) out.add(i);
    }
    return out.isEmpty ? [BigInt.one] : out;
  }

  static Rational _evalPoly(Polynomial p, Rational x) {
    var acc = Rational.zero;
    for (var i = p.degree; i >= 0; i--) {
      acc = acc * x + p.coeffs[i];
    }
    return acc;
  }

  /// Split d (squarefree monic) into ℚ-irreducible monic factors.
  /// Native: FLINT factor via the bridge. Fallback: rational-root
  /// extraction + a deg ≤ 2 remainder. Null when neither succeeds.
  static List<Polynomial>? _irreducibleFactors(
      CalculatorEngine engine, Polynomial d) {
    if (d.degree == 1) return [d];

    if (engine.isNativeAvailable) {
      final parsed = _factorViaEngine(engine, d);
      if (parsed != null) return parsed;
    }

    // Fallback: strip rational roots via the pure-Dart factorer.
    final factored = SymbolicWeb.factor(_renderPoly(d));
    if (factored != null) {
      final parsed = _parseFactorProduct(factored, d);
      if (parsed != null) return parsed;
    }
    return d.degree <= 2 ? [d] : null;
  }

  static List<Polynomial>? _factorViaEngine(
      CalculatorEngine engine, Polynomial d) {
    // FLINT factors over ℤ — clear denominators first.
    var lcm = BigInt.one;
    for (final c in d.coeffs) {
      lcm = lcm * (c.denominator ~/ lcm.gcd(c.denominator));
    }
    final cleared = d.scale(Rational(lcm, BigInt.one));
    final out = engine.factor(_renderPoly(cleared));
    if (out.startsWith('Error')) return null;
    return _parseFactorProduct(out, d);
  }

  /// Parse "(2*x - 1)*(x + 3)^2*5" into monic factors, checking the
  /// product matches [expected] up to a constant.
  static List<Polynomial>? _parseFactorProduct(
      String product, Polynomial expected) {
    final v = expected.variable;
    final factors = <Polynomial>[];
    for (final piece in _splitTopLevelStars(product.replaceAll(' ', ''))) {
      var body = piece;
      var exp = 1;
      final pm = RegExp(r'^\((.*)\)\^(\d+)$').firstMatch(body);
      if (pm != null) {
        body = pm.group(1)!;
        exp = int.parse(pm.group(2)!);
      } else if (body.startsWith('(') && body.endsWith(')')) {
        body = body.substring(1, body.length - 1);
      }
      final poly = Polynomial.tryParse(body);
      if (poly == null) return null;
      if (poly.degree == 0) continue; // constant — absorbed by monic form
      if (poly.variable != v && poly.degree > 0) return null;
      for (var i = 0; i < exp; i++) {
        factors.add(poly.monic());
      }
    }
    // Verify: ∏ factors == expected (both monic).
    var prod = Polynomial.constant(Rational.one, v);
    for (final f in factors) {
      prod = prod * f;
    }
    if (_renderPoly(prod) != _renderPoly(expected.monic())) return null;
    return factors;
  }

  static List<String> _splitTopLevelStars(String s) {
    final parts = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(') depth++;
      if (ch == ')') depth--;
      if (ch == '*' && depth == 0) {
        // `^` exponents keep their `*`-free form, so a bare top-level
        // star is always a factor separator here.
        parts.add(s.substring(start, i));
        start = i + 1;
      }
    }
    parts.add(s.substring(start));
    return parts.where((p) => p.isNotEmpty).toList();
  }

  // --- input parsing ------------------------------------------------------

  static (String, String)? _splitTopLevelDivision(String s) {
    var depth = 0;
    int? slash;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(' || ch == '[') depth++;
      if (ch == ')' || ch == ']') depth--;
      if (ch == '/' && depth == 0) {
        if (slash != null) return null; // a/b/c — not supported
        slash = i;
      }
    }
    if (slash == null) return null;
    final num = s.substring(0, slash).trim();
    final den = s.substring(slash + 1).trim();
    if (num.isEmpty || den.isEmpty) return null;
    return (num, den);
  }

  static Polynomial? _parsePoly(String s, String variable) {
    var t = s.trim();
    while (t.startsWith('(') && t.endsWith(')')) {
      // strip if the parens match each other
      var depth = 0;
      var wraps = true;
      for (var i = 0; i < t.length; i++) {
        if (t[i] == '(') depth++;
        if (t[i] == ')') depth--;
        if (depth == 0 && i < t.length - 1) {
          wraps = false;
          break;
        }
      }
      if (!wraps) break;
      t = t.substring(1, t.length - 1).trim();
    }
    var p = Polynomial.tryParse(t);
    if (p == null) {
      // Parenthesized / product forms: expand to the canonical string
      // first (pure Dart; null for anything non-polynomial).
      final expanded = SymbolicWeb.expand(t);
      if (expanded == null) return null;
      p = Polynomial.tryParse(expanded);
    }
    if (p == null) return null;
    if (p.degree > 0 && p.variable != variable) return null;
    return Polynomial.fromCoeffs(p.coeffs, variable);
  }

  static String _renderPoly(Polynomial p) => _Sum.renderPoly(p);
}

/// Accumulates the answer's terms and renders the final string.
class _Sum {
  final String v;
  final List<String> _terms = [];
  _Sum(this.v);

  static String fmtRational(Rational r) =>
      r.isInteger ? r.numerator.toString() : '${r.numerator}/${r.denominator}';

  /// "x^2/2 + 3*x" style polynomial rendering (descending powers).
  static String renderPoly(Polynomial p) {
    if (p.isZero) return '0';
    final parts = <String>[];
    for (var i = p.degree; i >= 0; i--) {
      final c = p.coeffs[i];
      if (c.isZero) continue;
      final mag = c.abs;
      final coeffStr = fmtRational(mag);
      String term;
      if (i == 0) {
        term = coeffStr;
      } else {
        final x = i == 1 ? p.variable : '${p.variable}^$i';
        term = mag == Rational.one ? x : '$coeffStr*$x';
      }
      if (parts.isEmpty) {
        parts.add(c.sign < 0 ? '-$term' : term);
      } else {
        parts.add(c.sign < 0 ? '- $term' : '+ $term');
      }
    }
    return parts.join(' ');
  }

  void _add(String term, {required bool negative}) {
    if (_terms.isEmpty) {
      _terms.add(negative ? '-$term' : term);
    } else {
      _terms.add(negative ? '- $term' : '+ $term');
    }
  }

  /// ∫ poly dx, added term by term.
  void addPolynomialIntegral(Polynomial p) {
    for (var i = 0; i <= p.degree && !p.isZero; i++) {
      final c = p.coeffs[i];
      if (c.isZero) continue;
      final integrated = c / Rational.fromInt(i + 1);
      final mag = integrated.abs;
      final x = i == 0 ? v : '$v^${i + 1}';
      final term = mag == Rational.one ? x : '${fmtRational(mag)}*$x';
      _add(term, negative: integrated.sign < 0);
    }
  }

  /// numer/denomPoly^power (the Hermite rational part).
  void addRationalTerm(Polynomial numer, Polynomial denom, int power) {
    if (numer.isZero) return;
    // Pull a leading sign out for readability when the numerator is a
    // negative constant.
    var n = numer;
    var negative = false;
    if (n.degree == 0 && n.coeffs[0].sign < 0) {
      negative = true;
      n = n.scale(Rational.fromInt(-1));
    }
    final numStr =
        n.degree == 0 ? fmtRational(n.coeffs[0]) : '(${renderPoly(n)})';
    final denStr =
        power == 1 ? '(${renderPoly(denom)})' : '(${renderPoly(denom)})^$power';
    _add('$numStr/$denStr', negative: negative);
  }

  /// c·log(f) for a linear (or any) monic factor f.
  void addLog(Rational c, Polynomial f) {
    if (c.isZero) return;
    final mag = c.abs;
    final logStr = 'log(${renderPoly(f)})';
    final term = mag == Rational.one ? logStr : '${fmtRational(mag)}*$logStr';
    _add(term, negative: c.sign < 0);
  }

  /// ∫ (u·x + w)/f for monic irreducible quadratic f = x² + b·x + c:
  ///   (u/2)·log(f) + κ·atan((2x+b)/√(−Δ))        (Δ < 0)
  ///   (u/2)·log(f) + κ′·log((2x+b−√Δ)/(2x+b+√Δ)) (Δ > 0)
  /// with Δ = b² − 4c and κ = (w − u·b/2)·2/√(−Δ), κ′ = (w − u·b/2)/√Δ.
  void addQuadraticLogAtan(Polynomial r, Polynomial f) {
    final u = r.degree >= 1 ? r.coeffs[1] : Rational.zero;
    final w = r.coeffs.isNotEmpty ? r.coeffs[0] : Rational.zero;
    final b = f.coeffs[1];
    final c = f.coeffs[0];
    final half = Rational(BigInt.one, BigInt.two);

    final logCoeff = u * half;
    addLog(logCoeff, f);

    final rest = w - u * b * half; // coefficient of ∫ 1/f
    if (rest.isZero) return;
    final delta = b * b - Rational.fromInt(4) * c;
    final lin = '(${renderPoly(Polynomial.fromCoeffs([
          b,
          Rational.fromInt(2),
        ], f.variable))})'; // (2x + b) rendered via poly for exact b

    if (delta.sign < 0) {
      final negDelta = -delta;
      final root = _sqrtString(negDelta);
      final k = rest * Rational.fromInt(2);
      final mag = k.abs;
      final term = '${_coeffOverRoot(mag, root)}atan($lin/$root)';
      _add(term, negative: k.sign < 0);
    } else {
      final root = _sqrtString(delta);
      final mag = rest.abs;
      final term =
          '${_coeffOverRoot(mag, root)}log(($lin - $root)/($lin + $root))';
      _add(term, negative: rest.sign < 0);
    }
  }

  /// ∫ r/(x⁴ + a·x² + q²) for q > 0 and |a| < 2q, over the two factors
  /// x² ± p·x + q with p = √(2q - a). False for any other quartic.
  bool addBiquadratic(Polynomial r, Polynomial f) {
    if (!f.coeffs[3].isZero || !f.coeffs[1].isZero) return false;
    final a = f.coeffs[2], square = f.coeffs[0];
    if (square.sign <= 0) return false;
    final root = Rational(_isqrt(square.numerator * square.denominator),
        square.denominator);
    if (root * root != square) return false;
    final q = root, two = Rational.fromInt(2), four = Rational.fromInt(4);
    final plus = two * q + a, minus = two * q - a;
    if (plus.sign <= 0 || minus.sign <= 0) return false;
    Rational c(int i) => i <= r.degree ? r.coeffs[i] : Rational.zero;

    // The odd part in t = x²: 1/2·∫(c₃t + c₁)/(t² + a·t + q²) dt
    addLog(c(3) / four, f);
    final odd = c(1) / two - c(3) * a / four;
    if (!odd.isZero) {
      final width = _sqrtString(four * square - a * a);
      final k = odd * two;
      _add(
          '${_coeffOverRoot(k.abs, width)}atan((${renderPoly(Polynomial.fromCoeffs([
                a,
                Rational.zero,
                two
              ], f.variable))})/$width)',
          negative: k.sign < 0);
    }

    // The even part, c₂x² + c₀
    final wide = _sqrtString(minus), narrow = _sqrtString(plus);
    final logs = (c(0) / q - c(2)) / four;
    final middle = wide == '1' ? f.variable : '$wide*${f.variable}';
    if (!logs.isZero) {
      final end = fmtRational(q);
      _add(
          '${_coeffOverRoot(logs.abs, wide)}log((${f.variable}^2 + $middle + $end)'
          '/(${f.variable}^2 - $middle + $end))',
          negative: logs.sign < 0);
    }
    final arcs = (c(0) / q + c(2)) / two;
    if (!arcs.isZero) {
      for (final sign in ['+', '-']) {
        _add(
            '${_coeffOverRoot(arcs.abs, narrow)}atan((2*${f.variable} $sign $wide)'
            '/$narrow)',
            negative: arcs.sign < 0);
      }
    }
    return true;
  }

  /// "c/sqrt(d)*" (or "1/sqrt(d)*" collapsed) prefix for atan/log terms.
  static String _coeffOverRoot(Rational mag, String root) =>
      mag == Rational.one ? '1/$root*' : '${fmtRational(mag)}/$root*';

  /// Exact sqrt string; extracts perfect-square parts of the rational.
  static String _sqrtString(Rational r) {
    // sqrt(p/q) = sqrt(p*q)/q
    final scaled = r.numerator * r.denominator;
    final root = _isqrt(scaled);
    if (root * root == scaled) {
      return fmtRational(Rational(root, r.denominator));
    }
    if (r.isInteger) return 'sqrt(${r.numerator})';
    return '(sqrt($scaled)/${r.denominator})';
  }

  static BigInt _isqrt(BigInt n) {
    if (n < BigInt.two) return n;
    var x = n, y = (x + BigInt.one) >> 1;
    while (y < x) {
      x = y;
      y = (x + n ~/ x) >> 1;
    }
    return x;
  }

  String render() => _terms.isEmpty ? '0' : _terms.join(' ');
}
