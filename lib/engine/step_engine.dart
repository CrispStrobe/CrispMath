// lib/engine/step_engine.dart
//
// Step-by-step differentiation. The motivation: SymEngine answers
// "d/dx[x*sin(x)] = sin(x) + x*cos(x)" but never says *why*. For a
// student that's the most important part. This engine inspects the
// top-level structure of the expression, emits a step describing the
// rule that applies, and recurses on the sub-expressions. The final
// answer still comes from SymEngine (so we don't drift from the
// canonical result); the steps explain the path.
//
// Coverage today: constant, identity, sum/difference, product,
// quotient, power (numeric exponent), chain rule for standard
// functions (sin, cos, tan, asin, acos, atan, sinh, cosh, tanh,
// exp, ln/log, sqrt). Anything else falls through to a generic
// "differentiate" step that just shows SymEngine's result without
// elaboration — still useful, just unaugmented.
//
// Scope is deliberately session-one. Integration and equation
// solving get their own engines (PLAN P5 "Recommended next").

import 'calculator_engine.dart';
import 'numeric_fallback.dart';
import 'polynomial.dart';
import 'rational_integrator.dart';
import 'symbolic_integral.dart';
import 'scene_3d/equation_object.dart' show explicitProducts;

/// A single step in a derivation. Each piece is plain text that the
/// renderer wraps in LaTeX as needed.
class MathStep {
  /// Human-readable rule name. e.g. "Product rule".
  final String rule;

  /// Generic LaTeX-ready formula for the rule. e.g. r"(fg)' = f'g + fg'".
  /// Empty for the final-result step.
  final String formula;

  /// The expression at the input of this step, in `d/dvar[expr]` form.
  final String before;

  /// The expression after applying the rule (rule-unfolded, not yet
  /// simplified). For the final step this is SymEngine's simplified
  /// answer.
  final String after;

  /// Optional one-sentence plain-language note (English). Rendered as
  /// the fallback when no `noteI18n` is set or the locale lacks a
  /// translation for that key.
  final String? note;

  /// Structured form of [note] for localization. The renderer asks the
  /// current `AppLocalizations` for a translated template and
  /// interpolates [StepNote.params]. Falls back to [note] when the
  /// locale doesn't have an entry for the given key.
  final StepNote? noteI18n;

  const MathStep({
    required this.rule,
    required this.formula,
    required this.before,
    required this.after,
    this.note,
    this.noteI18n,
  });
}

/// I18n key + interpolation args for a step note. Kept structurally
/// minimal so the call sites in [StepEngine] stay readable — the
/// English `note` field on [MathStep] is the source-of-truth fallback,
/// this just gives the renderer a hook to swap in a localized form.
class StepNote {
  final String key;
  final Map<String, String> params;
  const StepNote(this.key, [this.params = const {}]);
}

class StepEngine {
  /// Produce a step-by-step trace for d/d[variable] of [expression].
  /// The last step always carries SymEngine's simplified answer in its
  /// `after` field.
  static List<MathStep> differentiate(
      String expression, String variable, CalculatorEngine engine) {
    expression = explicitProducts(expression);
    final steps = <MathStep>[];
    _trace(expression, variable, engine, steps);

    // Append a "Result" step with the simplified canonical form from
    // SymEngine. That's what the user actually wants to copy, even if
    // they enjoy the path.
    final simplified = engine.differentiate(expression, variable);
    steps.add(MathStep(
      rule: 'Result',
      formula: '',
      before: 'd/d$variable[$expression]',
      after: simplified,
    ));

    return steps;
  }

  /// Produce a step-by-step trace for solving [input] for [variable].
  /// [input] may be `lhs = rhs` (we split on top-level `=`) or just a
  /// polynomial expression to set equal to zero. Detects degree via
  /// SymEngine derivatives: linear if d/dvar is a non-zero constant,
  /// quadratic if d²/dvar² is a non-zero constant. Anything else
  /// falls through to a single "Symbolic solve" step carrying
  /// SymEngine's `solve()` result — still useful, just un-elaborated.
  static List<MathStep> solve(
      String input, String variable, CalculatorEngine engine) {
    input = explicitProducts(input);
    final steps = <MathStep>[];

    // 1. Normalize to `lhs - rhs = 0`.
    String body;
    final eqSplit = _splitTopLevelOnce(input, '=');
    if (eqSplit != null) {
      steps.add(MathStep(
        rule: 'Original equation',
        formula: '',
        before: input,
        after: '${eqSplit.lhs} = ${eqSplit.rhs}',
        note: 'Start with the equation as given.',
        noteI18n: const StepNote('startEquation'),
      ));
      final combined = '(${eqSplit.lhs}) - (${eqSplit.rhs})';
      body = engine.simplify(combined);
      if (body.startsWith('Error')) body = combined;
      steps.add(MathStep(
        rule: 'Move all terms to one side',
        formula: r"f(x) = g(x) \;\Longleftrightarrow\; f(x) - g(x) = 0",
        before: '${eqSplit.lhs} = ${eqSplit.rhs}',
        after: '$body = 0',
        note: 'Subtracting the right side from both sides puts the '
            'equation in standard form `expression = 0`, which lets us '
            'apply the linear or quadratic solver.',
        noteI18n: const StepNote('moveRightSideOver'),
      ));
    } else {
      body = input;
      steps.add(MathStep(
        rule: 'Treat as equation = 0',
        formula: '',
        before: input,
        after: '$body = 0',
        note: 'No `=` in input; treating as $body = 0.',
        noteI18n: StepNote('noEqualsSign', {'body': body}),
      ));
    }

    if (!_containsVar(body, variable)) {
      steps.add(MathStep(
        rule: 'No variable present',
        formula: '',
        before: '$body = 0',
        after: body.trim() == '0' ? 'always true' : 'no solution',
        note: 'The equation does not depend on $variable.',
        noteI18n: StepNote('doesNotDependOn', {'var': variable}),
      ));
      return steps;
    }

    // 2. Degree detection via derivatives.
    final firstDeriv = engine.differentiate(body, variable);
    final secondDeriv = engine.differentiate(firstDeriv, variable);
    final firstHasVar = _containsVar(firstDeriv, variable);
    final secondIsZero = _looksLikeZero(secondDeriv);

    if (!firstHasVar && firstDeriv.trim() != '0') {
      // Linear: body = a*x + b
      _linearSteps(body, firstDeriv, variable, engine, steps);
    } else if (secondIsZero == false && !_containsVar(secondDeriv, variable)) {
      // Quadratic: body = a*x^2 + b*x + c
      _quadraticSteps(body, variable, engine, steps);
    } else {
      // Fall through — let SymEngine handle it.
      steps.add(MathStep(
        rule: 'Symbolic solve',
        formula: '',
        before: '$body = 0',
        after: engine.solve(body, variable),
        note: 'Not a standard linear or quadratic form — handing off '
            'to the symbolic solver for the answer.',
        noteI18n: const StepNote('solveFallthroughSymbolic'),
      ));
    }
    return steps;
  }

  // === Solve helpers =======================================================

  static void _linearSteps(String body, String coefA, String variable,
      CalculatorEngine engine, List<MathStep> steps) {
    // body = a*x + b, with a = d/dx[body] (constant).
    // b = body | x=0.
    final b = engine.evaluate(_substitute(body, variable, '0'));
    final a = coefA.trim();

    steps.add(MathStep(
      rule: 'Identify coefficients',
      formula: 'a\\,$variable + b = 0',
      before: '$body = 0',
      after: 'a = $a,  b = $b',
      note: 'Pick off the leading coefficient and the constant term — '
          'this is a linear equation.',
      noteI18n: const StepNote('linearIdentifyCoefs'),
    ));

    // a*x = -b
    final negB = engine.simplify('-($b)');
    steps.add(MathStep(
      rule: 'Subtract the constant',
      formula: 'a\\,$variable = -b',
      before: '$a·$variable + ($b) = 0',
      after: '$a·$variable = $negB',
      note: 'Move the constant to the other side.',
      noteI18n: const StepNote('moveConstant'),
    ));

    // x = -b/a
    final solution = engine.simplify('-($b)/($a)');
    steps.add(MathStep(
      rule: 'Divide by the coefficient',
      formula: '$variable = -\\dfrac{b}{a}',
      before: '$a·$variable = $negB',
      after: '$variable = $solution',
      note: 'Divide both sides by the leading coefficient to isolate '
          '$variable.',
      noteI18n: StepNote('divideByCoef', {'var': variable}),
    ));

    steps.add(MathStep(
      rule: 'Result',
      formula: '',
      before: 'solve($body, $variable)',
      after: '$variable = $solution',
    ));
  }

  static void _quadraticSteps(String body, String variable,
      CalculatorEngine engine, List<MathStep> steps) {
    // body = a*x^2 + b*x + c with
    //   a = (d^2/dvar^2 body) / 2
    //   b = (d/dvar body) | var=0
    //   c = body | var=0
    final d2 =
        engine.differentiate(engine.differentiate(body, variable), variable);
    final d1 = engine.differentiate(body, variable);
    final a = engine.simplify('($d2)/2');
    final b = engine.simplify(_substitute(d1, variable, '0'));
    final c = engine.simplify(_substitute(body, variable, '0'));

    steps.add(MathStep(
      rule: 'Identify coefficients',
      formula: r"a\,x^2 + b\,x + c = 0",
      before: '$body = 0',
      after: 'a = $a,  b = $b,  c = $c',
      note: 'Read the three coefficients off the polynomial. We pull '
          'a from the second derivative ÷ 2, b from the first '
          'derivative at $variable = 0, and c from the polynomial at '
          '$variable = 0.',
      noteI18n: StepNote('quadraticIdentifyCoefs', {'var': variable}),
    ));

    // Discriminant.
    final disc = engine.simplify('($b)^2 - 4·($a)·($c)');
    steps.add(MathStep(
      rule: 'Compute the discriminant',
      formula: r"\Delta = b^2 - 4ac",
      before: 'a = $a,  b = $b,  c = $c',
      after: 'Δ = $disc',
      note: 'The discriminant tells us how many real roots: positive '
          '→ two distinct real roots; zero → one double root; '
          'negative → two complex conjugate roots.',
      noteI18n: const StepNote('discriminant'),
    ));

    // Roots via quadratic formula.
    final rootPlus = engine.simplify('(-($b) + sqrt($disc))/(2·($a))');
    final rootMinus = engine.simplify('(-($b) - sqrt($disc))/(2·($a))');
    steps.add(MathStep(
      rule: 'Apply the quadratic formula',
      formula: r"x = \dfrac{-b \pm \sqrt{\Delta}}{2a}",
      before: 'a = $a,  b = $b,  c = $c,  Δ = $disc',
      after: '$variable = $rootPlus  or  $variable = $rootMinus',
      note: 'Plug a, b, and Δ into the quadratic formula. The `±` '
          'gives both roots in one step.',
      noteI18n: const StepNote('quadFormulaApply'),
    ));

    // Final canonical result via SymEngine.solve — confirms our answer
    // and presents it in whatever shape SymEngine prefers.
    steps.add(MathStep(
      rule: 'Result',
      formula: '',
      before: 'solve($body, $variable)',
      after: engine.solve(body, variable),
    ));
  }

  /// Inline a substitution like `subst(expr, var, value)` as a raw
  /// expression we can hand to the bridge. We don't have a public
  /// substitute method on CalculatorEngine, so build the SymEngine-style
  /// `subs(...)` form which the parser accepts.
  static String _substitute(String expr, String variable, String value) {
    // Wrap each variable occurrence with the value in parens. Doesn't
    // handle every edge case but covers the polynomial cases this
    // engine generates internally.
    final pattern =
        RegExp('(?<![a-zA-Z_])${RegExp.escape(variable)}(?![a-zA-Z_0-9])');
    // A derivative may read `2x`, and the bridge knows no `2(3)`.
    return explicitProducts(expr).replaceAll(pattern, '($value)');
  }

  static bool _looksLikeZero(String s) {
    final t = s.trim();
    if (t == '0' || t == '0.0' || t == '-0') return true;
    final n = double.tryParse(t);
    return n != null && n == 0.0;
  }

  /// Produce a step-by-step trace for the indefinite integral of [expr]
  /// with respect to [variable]. Mirrors the spirit of SymPy's
  /// `manualintegrate`: a fixed rule list tried in order, each rule
  /// either emits a step and recurses on a simpler sub-integrand or
  /// declines and lets the next rule try. The final step always carries
  /// SymEngine's canonical antiderivative — so even when our rule walker
  /// can't elaborate, the user still gets the right answer.
  ///
  /// V1 covers constant, identity, power (constant exponent ≠ -1),
  /// reciprocal (1/x → ln|x|), sum/difference, constant-multiple, and
  /// standard antiderivatives for sin/cos/exp/sinh/cosh when the
  /// argument is exactly [variable].
  ///
  /// V2 adds: linear u-substitution (∫f(ax+b)dx = F(ax+b)/a) for the
  /// power rule, the logarithm rule, and standard sin/cos/exp/sinh/cosh;
  /// integration by parts for ∫x·f(x)dx with f ∈ {sin, cos, exp, sinh,
  /// cosh}; and the special case ∫ln(x)dx = x·ln(x) − x.
  static List<MathStep> integrate(
      String expr, String variable, CalculatorEngine engine) {
    expr = explicitProducts(expr);
    final steps = <MathStep>[];
    var antideriv = _traceIntegrate(expr, variable, engine, steps);
    if (antideriv == null) {
      final way = <IntegralStep>[];
      final found = SymbolicIntegral.integrate(expr, variable,
          rational: (source, x) => RationalIntegrator.integrate(engine, source, x),
          steps: way);
      if (found != null) {
        antideriv = found;
        steps
          ..clear()
          ..addAll([
            for (final s in way) ..._asSteps(s, engine)
          ]);
      }
    }

    // Append the assembled antiderivative as the final Result step.
    // Without one the integral stays as it was asked for.
    steps.add(MathStep(
      rule: 'Result',
      formula: '',
      before: '∫ $expr d$variable',
      // The last step may have been about one part of a sum only.
      after:
          antideriv != null
              ? '${_shorter(antideriv, engine)} + C'
              : '∫ $expr d$variable',
    ));

    return steps;
  }

  static Iterable<MathStep> _asSteps(IntegralStep s, CalculatorEngine engine) sync* {
    var before = s.before;
    final fraction = RegExp(r'^∫ (.+) d([A-Za-z]\w*)$').firstMatch(before);
    if (s.rule == 'Integrate the fraction' && fraction != null) {
      final sum = RationalIntegrator.partialFractions(
          engine, fraction[1]!, fraction[2]!);
      var depth = 0, several = false;
      for (var i = 1; sum != null && i < sum.length; i++) {
        if (sum[i] == '(') depth++;
        if (sum[i] == ')') depth--;
        if (depth == 0 && (sum[i] == '+' || sum[i] == '-')) several = true;
      }
      if (sum != null && several && sum != fraction[1]) {
        before = '∫ ($sum) d${fraction[2]}';
        yield MathStep(
          rule: 'Partial fraction decomposition',
          formula: '',
          before: s.before,
          after: before,
        );
      }
    }
    yield MathStep(
      rule: s.rule,
      formula: s.note == 'ibpGeneral' ? r"\int u \, dv = u v - \int v \, du" : '',
      before: before,
      after: s.after,
      noteI18n: s.note == null ? null : StepNote(s.note!, s.values),
    );
  }

  /// [antiderivative] without the brackets and factors that the rules leave,
  /// such as `3·(x^3/3)`.
  static String _shorter(String antiderivative, CalculatorEngine engine) {
    // The bridge reads no `ln|x|`.
    if (!engine.isNativeAvailable || antiderivative.contains('|')) {
      return antiderivative;
    }
    final simple = engine.simplify(antiderivative);
    return simple.startsWith('Error') || simple.length > antiderivative.length
        ? antiderivative
        : simple;
  }

  /// Authoritative antiderivative: runs the rule walker and returns the
  /// assembled antiderivative string (WITHOUT "+ C"), or null when no rule
  /// matched. Unlike [integrate] this discards the step trace — it's the
  /// answer-only entry point used by [CalculatorEngine.integrate] (SymEngine
  /// has no integrator, so this Dart walker is the real engine). Recursion-
  /// safe: the walker never calls `engine.integrate`.
  static String? antiderivative(
      String expr, String variable, CalculatorEngine engine) {
    return _traceIntegrate(
        explicitProducts(expr), variable, engine, <MathStep>[]);
  }

  /// Recursive walker. Returns the assembled antiderivative string
  /// when a rule (possibly with nested rules) handled the input, or
  /// null when the integrator fell through and the final step's
  /// `after` field is the only available answer.
  static String? _traceIntegrate(String expr, String variable,
      CalculatorEngine engine, List<MathStep> steps) {
    final s = _stripOuterParens(expr.trim());

    // Leading minus: ∫(-f) dx = -∫f dx. This is structurally a
    // constant-multiple step but the splitter only sees an explicit `*`,
    // so we handle it inline.
    if (s.startsWith('-') && s.length > 1) {
      final body = s.substring(1).trim();
      steps.add(MathStep(
        rule: 'Constant multiple',
        formula: r"\int -f(x) \, dx = -\int f(x) \, dx",
        before: '∫ $s d$variable',
        after: '-∫ $body d$variable',
        note: 'Pull the leading minus sign out of the integral; the '
            'rest is just ∫f.',
        noteI18n: const StepNote('integralPullMinusOut'),
      ));
      final inner = _traceIntegrate(body, variable, engine, steps);
      return inner == null ? null : '-($inner)';
    }

    // Constant rule: ∫c d/var = c·var
    if (!_containsVar(s, variable)) {
      final result = '($s)·$variable';
      steps.add(MathStep(
        rule: 'Constant rule',
        formula: r"\int c \, dx = c\,x",
        before: '∫ $s d$variable',
        after: result,
        note: '$s does not depend on $variable.',
        noteI18n: StepNote('exprDoesNotDependOn', {'expr': s, 'var': variable}),
      ));
      return result;
    }

    // Identity: ∫x dx = x²/2  (power rule with n = 1)
    if (s == variable) {
      final result = '($variable)^2/2';
      steps.add(MathStep(
        rule: 'Power rule (n=1)',
        formula: r"\int x \, dx = \frac{x^2}{2}",
        before: '∫ $s d$variable',
        after: result,
        note: 'The power rule for n=1: bump the exponent up to 2 and '
            'divide by the new exponent.',
        noteI18n: const StepNote('integralIdentityPower1'),
      ));
      return result;
    }

    // Sum/difference rule: ∫(f ± g) dx = ∫f dx ± ∫g dx
    final sumTerms = _splitTopLevelSum(s);
    if (sumTerms != null && sumTerms.length >= 2) {
      final parts =
          sumTerms.map((t) => '${t.sign}∫ ${t.body} d$variable').join(' ');
      steps.add(MathStep(
        rule: 'Sum/difference rule (linearity)',
        formula: r"\int (f \pm g) \, dx = \int f \, dx \pm \int g \, dx",
        before: '∫ $s d$variable',
        after: parts,
        note: 'Integration is linear: the integral of a sum is the '
            'sum of the integrals.',
        noteI18n: const StepNote('integralLinearity'),
      ));
      final pieces = <String>[];
      var allMatched = true;
      for (final term in sumTerms) {
        final sub = _traceIntegrate(term.body, variable, engine, steps);
        if (sub == null) {
          allMatched = false;
          break;
        }
        pieces.add('${term.sign}($sub)');
      }
      return allMatched ? pieces.join(' ') : null;
    }

    // Constant multiple: ∫c·f(x) dx = c·∫f(x) dx.
    final factors = _splitTopLevelProduct(s);
    if (factors != null) {
      final constFactors = <String>[];
      final varFactors = <String>[];
      for (final f in factors) {
        (_containsVar(f, variable) ? varFactors : constFactors).add(f);
      }
      if (constFactors.isNotEmpty && varFactors.isNotEmpty) {
        final constPart = constFactors.join('·');
        final varPart = varFactors.join('·');
        steps.add(MathStep(
          rule: 'Constant multiple',
          formula: r"\int c\,f(x)\,dx = c \int f(x)\,dx",
          before: '∫ $s d$variable',
          after: '$constPart · ∫ $varPart d$variable',
          note: 'Pull `$constPart` outside the integral — constants '
              'multiply through.',
          noteI18n: StepNote('integralPullConstantOut', {'const': constPart}),
        ));
        final inner = _traceIntegrate(varPart, variable, engine, steps);
        return inner == null ? null : '($constPart)·($inner)';
      }
    }

    // Power rule: ∫x^n dx = x^(n+1)/(n+1) for constant n ≠ -1, plus
    // the linear-u-sub generalization ∫(a·x+b)^n dx = (a·x+b)^(n+1)/(a·(n+1)).
    final powSplit = _splitTopLevelOnce(s, '^');
    if (powSplit != null) {
      final base = powSplit.lhs;
      final exp = powSplit.rhs;
      if (base == variable && !_containsVar(exp, variable)) {
        if (exp.trim() == '-1' || exp.trim() == '(-1)') {
          final result = 'ln|$variable|';
          steps.add(MathStep(
            rule: 'Logarithm rule',
            formula: r"\int \frac{1}{x} \, dx = \ln|x|",
            before: '∫ $s d$variable',
            after: result,
            note: 'The integral of 1/$variable is the natural log of '
                'its absolute value.',
            noteI18n: StepNote('integralReciprocalLog', {'var': variable}),
          ));
          return result;
        }
        final nPlusOne = engine.simplify('($exp) + 1');
        final newExp = nPlusOne.startsWith('Error') ? '$exp + 1' : nPlusOne;
        final result = '($variable)^($newExp)/($newExp)';
        steps.add(MathStep(
          rule: 'Power rule',
          formula: r"\int x^n \, dx = \frac{x^{n+1}}{n+1}",
          before: '∫ $s d$variable',
          after: result,
          note: 'Bump the exponent up by 1 and divide by the new '
              'exponent. Works for any constant n ≠ −1.',
          noteI18n: const StepNote('integralPowerRule'),
        ));
        return result;
      }
      // Linear u-substitution on the power rule.
      final slope = _linearSlope(base, variable);
      if (slope != null && !_containsVar(exp, variable)) {
        final baseStripped = _stripOuterParens(base);
        if (exp.trim() == '-1' || exp.trim() == '(-1)') {
          final result = 'ln|$baseStripped|/($slope)';
          steps.add(MathStep(
            rule: 'Linear u-substitution (logarithm rule)',
            formula: r"\int \frac{1}{ax+b} \, dx = \frac{\ln|ax+b|}{a}",
            before: '∫ $s d$variable',
            after: result,
            note: 'Let u = $baseStripped; then du = ($slope)·d$variable.',
            noteI18n: StepNote('uSubLinear',
                {'u': baseStripped, 'slope': slope, 'var': variable}),
          ));
          return result;
        }
        final nPlusOne = engine.simplify('($exp) + 1');
        final newExp = nPlusOne.startsWith('Error') ? '$exp + 1' : nPlusOne;
        final result = '($baseStripped)^($newExp)/(($slope)·($newExp))';
        steps.add(MathStep(
          rule: 'Linear u-substitution (power rule)',
          formula: r"\int (ax+b)^n \, dx = \frac{(ax+b)^{n+1}}{a(n+1)}",
          before: '∫ $s d$variable',
          after: result,
          note: 'Let u = $baseStripped; then du = ($slope)·d$variable.',
          noteI18n: StepNote('uSubLinear',
              {'u': baseStripped, 'slope': slope, 'var': variable}),
        ));
        return result;
      }
    }

    // Reciprocal: ∫(1/x) dx = ln|x|, plus ∫1/(linear) dx via linear u-sub.
    final divSplit = _splitTopLevelOnce(s, '/');
    if (divSplit != null) {
      final num = divSplit.lhs.trim();
      final den = divSplit.rhs.trim();
      if (num == '1' && den == variable) {
        final result = 'ln|$variable|';
        steps.add(MathStep(
          rule: 'Logarithm rule',
          formula: r"\int \frac{1}{x} \, dx = \ln|x|",
          before: '∫ $s d$variable',
          after: result,
          note: 'The integral of 1/$variable is the natural log of '
              'its absolute value.',
          noteI18n: StepNote('integralReciprocalLog', {'var': variable}),
        ));
        return result;
      }
      if (num == '1') {
        final denStripped = _stripOuterParens(den);
        final slope = _linearSlope(den, variable);
        if (slope != null) {
          final result = 'ln|$denStripped|/($slope)';
          steps.add(MathStep(
            rule: 'Linear u-substitution (logarithm rule)',
            formula: r"\int \frac{1}{ax+b} \, dx = \frac{\ln|ax+b|}{a}",
            before: '∫ $s d$variable',
            after: result,
            note: 'Let u = $denStripped; then du = ($slope)·d$variable.',
            noteI18n: StepNote('uSubLinear',
                {'u': denStripped, 'slope': slope, 'var': variable}),
          ));
          return result;
        }
      }
    }

    // Standard antiderivatives for f(var).
    final fc = _matchFunctionCall(s);
    if (fc != null &&
        fc.arg.trim() == variable &&
        _standardAntiderivatives.containsKey(fc.name)) {
      final rule = _standardAntiderivatives[fc.name]!;
      final result = rule.after(variable);
      steps.add(MathStep(
        rule: rule.ruleName,
        formula: rule.formula,
        before: '∫ $s d$variable',
        after: result,
        note: 'Use the standard antiderivative for ${fc.name}.',
        noteI18n: StepNote('integralStandardAntideriv', {'fn': fc.name}),
      ));
      return result;
    }

    // Linear u-substitution for f(ax+b) where f has a standard
    // antiderivative.
    if (fc != null && _standardAntiderivatives.containsKey(fc.name)) {
      final slope = _linearSlope(fc.arg, variable);
      if (slope != null) {
        final rule = _standardAntiderivatives[fc.name]!;
        // Substitute the linear arg into the standard antiderivative
        // template by reusing `rule.after()` on the arg directly.
        final F = rule.after(fc.arg);
        final result = '($F)/($slope)';
        steps.add(MathStep(
          rule: 'Linear u-substitution (${rule.ruleName.toLowerCase()})',
          formula: r"\int f(ax+b) \, dx = \frac{F(ax+b)}{a}",
          before: '∫ $s d$variable',
          after: result,
          note: 'Let u = ${fc.arg}; then du = ($slope)·d$variable. The '
              'antiderivative of ${fc.name} is the standard form, '
              'evaluated at u and divided by the slope.',
          noteI18n: StepNote('uSubLinearFn', {
            'u': fc.arg,
            'slope': slope,
            'var': variable,
            'fn': fc.name,
          }),
        ));
        return result;
      }
    }

    // V3: non-linear u-substitution. Detect ∫ c·g'(x)·f(g(x)) dx where
    //   * f has a standard antiderivative,
    //   * g(x) is non-linear in x (linear case already handled above),
    //   * the remaining factor matches a constant multiple of g'(x).
    // The check uses engine.simplify to verify that
    // remainingFactor / g'(x) is a constant — covers patterns like
    // 2x·cos(x²) (ratio = 1), x·exp(x²) (ratio = 1/2), 6x²·sin(x³)
    // (ratio = 2), etc.
    final nonlinearFactors = _splitTopLevelProduct(s);
    if (nonlinearFactors != null && nonlinearFactors.length == 2) {
      for (var i = 0; i < 2; i++) {
        final fnSide = _stripOuterParens(nonlinearFactors[i].trim());
        final other = _stripOuterParens(nonlinearFactors[1 - i].trim());
        final inner = _matchFunctionCall(fnSide);
        if (inner == null) continue;
        if (!_standardAntiderivatives.containsKey(inner.name)) continue;
        if (inner.arg.trim() == variable) continue; // handled by V1
        // Skip linear args — V2 already does those cleanly.
        if (_linearSlope(inner.arg, variable) != null) continue;
        // Compute g'(x). If the bridge can't (no native), bail.
        final gPrime = engine.differentiate(inner.arg, variable);
        if (gPrime.startsWith('Error')) continue;
        // The remaining factor must equal a constant times g'(x).
        // Use the bridge: simplify(other / g'(x)) should be variable-free.
        final ratio = engine.simplify('($other) / ($gPrime)');
        if (ratio.startsWith('Error')) continue;
        if (_containsVar(ratio, variable)) continue;
        final rule = _standardAntiderivatives[inner.name]!;
        final F = rule.after(inner.arg);
        final result = ratio == '1' ? F : '($ratio)·($F)';
        steps.add(MathStep(
          rule: 'u-substitution (${rule.ruleName.toLowerCase()})',
          formula: r"\int f(u(x))\,u'(x) \, dx = F(u(x))",
          before: '∫ $s d$variable',
          after: result,
          note: 'Let u = ${inner.arg}; then du = ($gPrime)·d$variable. '
              'The integrand has the form f(u)·du, so substitution turns '
              'it into ∫f(u) du = ${rule.ruleName.toLowerCase()} evaluated '
              'at u'
              '${ratio == '1' ? '.' : ', times the constant factor $ratio.'}',
          noteI18n: StepNote('uSubNonlinear', {
            'u': inner.arg,
            'du': gPrime,
            'var': variable,
            'fn': inner.name,
            'ratio': ratio,
          }),
        ));
        return result;
      }
    }

    // V3: ∫ f'(x)/f(x) dx = ln|f(x)|. Detect by splitting on division,
    // computing the numerator's expected match (= simplify of `den' / num`
    // — wait, we want num = (const)·den'). Same ratio test as above.
    final lnDivSplit = _splitTopLevelOnce(s, '/');
    if (lnDivSplit != null) {
      final num = lnDivSplit.lhs.trim();
      final den = lnDivSplit.rhs.trim();
      // The general 1/x and 1/(linear) cases already shipped earlier;
      // here we want the rule that catches 2x/(x²+1), cos(x)/sin(x), etc.
      if (num != '1' &&
          _containsVar(num, variable) &&
          _containsVar(den, variable)) {
        final denPrime = engine.differentiate(den, variable);
        if (!denPrime.startsWith('Error')) {
          final ratio = engine.simplify('($num) / ($denPrime)');
          if (!ratio.startsWith('Error') && !_containsVar(ratio, variable)) {
            final denStripped = _stripOuterParens(den);
            final result =
                ratio == '1' ? 'ln|$denStripped|' : '($ratio)·ln|$denStripped|';
            steps.add(MathStep(
              rule: 'Logarithm rule (general)',
              formula: r"\int \frac{f'(x)}{f(x)} \, dx = \ln|f(x)|",
              before: '∫ $s d$variable',
              after: result,
              note: 'The numerator is ($ratio)·(d/d$variable[$denStripped]), '
                  'so the integral is $ratio·ln|$denStripped|.',
              noteI18n: StepNote('integralLogDerivative', {
                'den': denStripped,
                'ratio': ratio,
                'var': variable,
              }),
            ));
            return result;
          }
        }
      }
    }

    // V4: two textbook trig-shaped antiderivatives. Match BEFORE the
    // partial-fractions rule below because ∫1/(x²+a²)dx has no real
    // roots (partial fractions would silently decline) but we want
    // the clean closed form `(1/a)·atan(x/a)` rather than dropping
    // through to the bridge.
    final trigSplit = _splitTopLevelOnce(s, '/');
    if (trigSplit != null) {
      final trigResult = _trigShapedAntiderivative(
          trigSplit.lhs, trigSplit.rhs, variable, engine, steps, s);
      if (trigResult != null) return trigResult;
    }

    // V5: trig substitution for integrands of the form √(a²−x²),
    // √(a²+x²), or √(x²−a²). These are whole-integrand patterns
    // (not 1/something) that reduce to standard results.
    final trigSubResult = _trigSubstitutionStep(s, variable, engine, steps);
    if (trigSubResult != null) return trigSubResult;

    // V4: partial fractions for ∫ P(x) / Q(x) dx when Q has distinct
    // small-integer roots. We don't try to factor general polynomials —
    // the cover-up method works as long as the roots are simple, and a
    // quick brute-force scan over [-20..20] finds the rational roots
    // that show up in textbook problems. For each integer root r_i,
    // A_i = P(r_i) / Q'(r_i) (the residue formula). Result is
    // Σ A_i · ln|x − r_i|.
    final pfSplit = _splitTopLevelOnce(s, '/');
    if (pfSplit != null) {
      final pfResult = _partialFractionsStep(
          pfSplit.lhs, pfSplit.rhs, variable, engine, steps, s);
      if (pfResult != null) return pfResult;
    }

    // Integration by parts: ∫ln(x) dx = x·ln(x) − x.
    if (fc != null &&
        (fc.name == 'ln' || fc.name == 'log') &&
        fc.arg.trim() == variable) {
      final result = '$variable·ln($variable) - $variable';
      steps.add(MathStep(
        rule: 'Integration by parts',
        formula: r"\int \ln(x) \, dx = x \ln(x) - x",
        before: '∫ $s d$variable',
        after: result,
        note: 'Let u = ln($variable), dv = d$variable. Then '
            'du = (1/$variable)·d$variable and v = $variable, so '
            '∫u·dv = u·v − ∫v·du = $variable·ln($variable) − ∫1 d$variable.',
        noteI18n: StepNote('ibpLnX', {'var': variable}),
      ));
      return result;
    }

    // Integration by parts for x^n · f(x) where f is standard. Picks
    // u = x^n (the algebraic factor), dv = f(x)·dx (the standard-antideriv
    // factor) — LIATE places Algebraic before Trig/Exponential. n = 1
    // is the V2 single-shot case; n > 1 recurses through V3's
    // [_repeatedIbpStep] for ∫x²·sin(x)dx, ∫x³·exp(x)dx, etc.
    final factorsForIbp = _splitTopLevelProduct(s);
    if (factorsForIbp != null && factorsForIbp.length == 2) {
      for (var i = 0; i < 2; i++) {
        final left = _stripOuterParens(factorsForIbp[i].trim());
        final right = _stripOuterParens(factorsForIbp[1 - i].trim());
        // Power-of-variable factor: just `variable` (n=1) or `var^N`
        // with integer N ≥ 1.
        final n = _smallIntegerPowerOfVar(left, variable);
        if (n == null) continue;
        final rightFc = _matchFunctionCall(right);
        if (rightFc == null || rightFc.arg.trim() != variable) continue;
        if (!_standardAntiderivatives.containsKey(rightFc.name)) continue;
        final vRule = _standardAntiderivatives[rightFc.name]!;
        final v = vRule.after(variable);

        if (n == 1) {
          // V2 single-shot path — emit the IBP step and recurse on v
          // (one more integration of the antiderivative).
          steps.add(MathStep(
            rule: 'Integration by parts',
            formula: r"\int u \, dv = u v - \int v \, du",
            before: '∫ $s d$variable',
            after: '$variable·($v) - ∫ ($v) d$variable',
            note: 'Let u = $variable (so du = d$variable) and '
                'dv = $right·d$variable, giving v = $v.',
            noteI18n: StepNote(
                'ibpXTimesF', {'var': variable, 'right': right, 'v': v}),
          ));
          final innerResult = _traceIntegrate(v, variable, engine, steps);
          if (innerResult == null) return null;
          return '($variable)·($v) - ($innerResult)';
        }

        // V3 repeated IBP: u = x^n, du = n·x^(n-1)·dx. The new
        // integrand is `n * x^(n-1) * v` which has the same shape
        // as the original with `n` decremented — so we just recurse.
        // Use `*` (not the middle-dot) here so the recursive
        // _splitTopLevelProduct can re-decompose the string.
        final uExpr = '$variable^$n';
        final duFactor = n == 2 ? variable : '$variable^${n - 1}';
        final newIntegrand = '$n*$duFactor*($v)';
        steps.add(MathStep(
          rule: 'Integration by parts',
          formula: r"\int u \, dv = u v - \int v \, du",
          before: '∫ $s d$variable',
          after: '($uExpr)·($v) - ∫ $newIntegrand d$variable',
          note: 'Let u = $uExpr and dv = $right·d$variable. Then '
              'du = $n·$duFactor·d$variable and v = $v, so the new '
              'integrand has one lower power of $variable — recursing.',
          noteI18n: StepNote('ibpRepeated', {
            'u': uExpr,
            'n': '$n',
            'right': right,
            'v': v,
            'var': variable,
          }),
        ));
        // Recurse via the simplified expression so the leading-minus
        // / constant-multiple rules can fire cleanly on the sub-integral.
        final simplified = engine.simplify(newIntegrand);
        final recurseOn =
            simplified.startsWith('Error') ? newIntegrand : simplified;
        final innerResult = _traceIntegrate(recurseOn, variable, engine, steps);
        if (innerResult == null) return null;
        return '($uExpr)·($v) - ($innerResult)';
      }
    }

    // Fall through — no textbook rule matched. Emit an "unevaluated" step
    // and return null so the caller knows we couldn't compute an answer.
    // (We must NOT call engine.integrate here: CalculatorEngine.integrate
    // now routes back into this walker, so that would recurse infinitely.)
    steps.add(MathStep(
      rule: 'Unevaluated',
      formula: '',
      before: '∫ $s d$variable',
      after: '∫ $s d$variable',
      note: 'No standard textbook rule matched this shape.',
      noteI18n: const StepNote('integralFallthroughSymbolic'),
    ));
    return null;
  }

  /// If [expr] is exactly `variable` or `variable^N` with `N` a
  /// small positive integer literal (1..9), returns N. Otherwise null.
  /// Used by the repeated-IBP rule to detect `x^n · f(x)` patterns
  /// without firing on `x^2.5`, `x^x`, or symbolic powers — for which
  /// IBP wouldn't terminate cleanly anyway.
  /// Two V4 textbook closed-form antiderivatives:
  ///   ∫ 1 / (x² + a²) dx = (1/a) · arctan(x/a)
  ///   ∫ 1 / √(a² − x²) dx = arcsin(x/a)
  /// Returns the symbolic antiderivative when one of these patterns
  /// matches, or null otherwise (caller continues with the rule walker).
  static String? _trigShapedAntiderivative(
    String num,
    String den,
    String variable,
    CalculatorEngine engine,
    List<MathStep> steps,
    String originalIntegrand,
  ) {
    if (_stripOuterParens(num.trim()) != '1') return null;
    final denStripped = _stripOuterParens(den.trim());

    // Pattern A: 1 / (x² + a²) where the `a²` term is a positive
    // constant. Split den on +; one term must be `x^2`, the other
    // must be variable-free with a `+` sign.
    final sumTerms = _splitTopLevelSum(denStripped);
    if (sumTerms != null && sumTerms.length == 2) {
      var idxX2 = -1;
      var idxConst = -1;
      for (var i = 0; i < 2; i++) {
        final body = _stripOuterParens(sumTerms[i].body).trim();
        if (body == '$variable^2' && sumTerms[i].sign == '+') {
          idxX2 = i;
        } else if (!_containsVar(body, variable) && sumTerms[i].sign == '+') {
          idxConst = i;
        }
      }
      if (idxX2 >= 0 && idxConst >= 0) {
        final aSq = _stripOuterParens(sumTerms[idxConst].body).trim();
        final a = engine.simplify('sqrt($aSq)');
        if (!a.startsWith('Error')) {
          final result = 'atan($variable/($a))/($a)';
          steps.add(MathStep(
            rule: 'Standard form: 1/(x²+a²)',
            formula:
                r"\int \frac{1}{x^2 + a^2} \, dx = \frac{1}{a}\arctan\!\left(\frac{x}{a}\right)",
            before: '∫ $originalIntegrand d$variable',
            after: result,
            note: 'Match a² = $aSq, so a = $a. The standard form gives '
                '(1/a)·arctan(x/a).',
            noteI18n: StepNote(
                'trigArctanForm', {'aSq': aSq, 'a': a, 'var': variable}),
          ));
          return result;
        }
      }
    }

    // Pattern B: 1 / √(a² − x²). Detect den = sqrt(…) where the
    // arg is a sum with `-x^2` and a positive constant.
    final fcDen = _matchFunctionCall(denStripped);
    if (fcDen != null && fcDen.name == 'sqrt') {
      final inner = _stripOuterParens(fcDen.arg.trim());
      final innerTerms = _splitTopLevelSum(inner);
      if (innerTerms != null && innerTerms.length == 2) {
        var idxX2 = -1;
        var idxConst = -1;
        for (var i = 0; i < 2; i++) {
          final body = _stripOuterParens(innerTerms[i].body).trim();
          if (body == '$variable^2' && innerTerms[i].sign == '-') {
            idxX2 = i;
          } else if (!_containsVar(body, variable) &&
              innerTerms[i].sign == '+') {
            idxConst = i;
          }
        }
        if (idxX2 >= 0 && idxConst >= 0) {
          final aSq = _stripOuterParens(innerTerms[idxConst].body).trim();
          final a = engine.simplify('sqrt($aSq)');
          if (!a.startsWith('Error')) {
            final result = 'asin($variable/($a))';
            steps.add(MathStep(
              rule: 'Standard form: 1/√(a²−x²)',
              formula:
                  r"\int \frac{1}{\sqrt{a^2 - x^2}} \, dx = \arcsin\!\left(\frac{x}{a}\right)",
              before: '∫ $originalIntegrand d$variable',
              after: result,
              note: 'Match a² = $aSq, so a = $a. The standard form '
                  'gives arcsin(x/a).',
              noteI18n: StepNote(
                  'trigArcsinForm', {'aSq': aSq, 'a': a, 'var': variable}),
            ));
            return result;
          }
        }
      }
    }

    return null;
  }

  /// Attempts the V4 partial-fractions integration rule. Returns the
  /// final symbolic antiderivative string when it fires, or null when
  /// the integrand isn't a rational function with distinct small-
  /// integer denominator roots. Bridge-dependent (uses [engine]
  /// substitution / differentiation / evaluation) so it silently
  /// declines when the native bridge isn't available — keeping the
  /// "falls through to Symbolic integration" behavior consistent in
  /// headless tests.
  static String? _partialFractionsStep(
    String num,
    String den,
    String variable,
    CalculatorEngine engine,
    List<MathStep> steps,
    String originalIntegrand,
  ) {
    final numStripped = _stripOuterParens(num.trim());
    final denStripped = _stripOuterParens(den.trim());
    // Both sides must depend on the variable for partial fractions to
    // apply. (Constant numerator over polynomial is fine; constant
    // denominator is the constant-multiple rule.)
    if (!_containsVar(denStripped, variable)) return null;
    // Linear-denominator and 1/x cases are already handled by earlier
    // rules. Quick out: require Q to have degree ≥ 2, which we proxy
    // by checking that d²Q/dx² isn't zero.
    final dDen = engine.differentiate(denStripped, variable);
    if (dDen.startsWith('Error')) return null;
    final d2Den = engine.differentiate(dDen, variable);
    if (d2Den.startsWith('Error')) return null;
    if (_looksLikeZero(d2Den)) return null;

    // Brute-force integer-root scan in [-20..20]. Real homework
    // problems live in this range; anything wider would need
    // SymEngine's roots() which the bridge doesn't expose yet.
    final roots = <int>{};
    for (var r = -20; r <= 20; r++) {
      final value = engine.evaluate(_substitute(denStripped, variable, '$r'));
      if (_looksLikeZero(value)) roots.add(r);
    }
    if (roots.isEmpty) return null;

    // V5: determine the multiplicity of each root by repeatedly
    // dividing Q by (x - r) and testing if the quotient still has r
    // as a root. Uses synthetic evaluation: Q(r)=0 means (x-r)|Q,
    // and we deflate via the engine's polynomial division.
    final rootMultiplicity = <int, int>{};
    for (final r in roots) {
      var q = denStripped;
      var mult = 0;
      for (var k = 0; k < 5; k++) {
        final val = engine.evaluate(_substitute(q, variable, '$r'));
        if (!_looksLikeZero(val)) break;
        mult++;
        // Deflate: Q = Q / (x - r).
        final factor = r == 0 ? variable : '($variable - $r)';
        final quotient = engine.simplify('($q) / ($factor)');
        if (quotient.startsWith('Error')) break;
        q = quotient;
      }
      if (mult > 0) rootMultiplicity[r] = mult;
    }

    // Need at least one root with a definite multiplicity.
    if (rootMultiplicity.isEmpty) return null;

    // Determine coefficients. For simple roots (m=1): A = P(r)/Q'(r).
    // For repeated roots (m>1): we compute the coefficients by
    // successively evaluating the "reduced" numerator.
    final decompositionParts = <String>[];
    final resultParts = <String>[];
    var hasRepeated = false;

    for (final entry in rootMultiplicity.entries) {
      final r = entry.key;
      final m = entry.value;
      final sign = r >= 0 ? '-' : '+';
      final absR = r.abs();
      final factorStr = '$variable $sign $absR';

      if (m == 1) {
        // Simple root: cover-up method.
        final dDenAtR = engine.evaluate(_substitute(dDen, variable, '$r'));
        if (_looksLikeZero(dDenAtR)) continue;
        final numAtR =
            engine.evaluate(_substitute(numStripped, variable, '$r'));
        if (numAtR.startsWith('Error') || dDenAtR.startsWith('Error')) {
          return null;
        }
        final a = engine.simplify('($numAtR) / ($dDenAtR)');
        if (a.startsWith('Error')) return null;
        // The factor is in the numerator too.
        if (_looksLikeZero(a)) continue;

        decompositionParts.add('($a)/($factorStr)');
        if (a == '1') {
          resultParts.add('ln|$factorStr|');
        } else if (a == '-1') {
          resultParts.add('-ln|$factorStr|');
        } else {
          resultParts.add('($a)·ln|$factorStr|');
        }
      } else {
        hasRepeated = true;
        // Repeated root: for each power k = 1..m, compute the
        // coefficient A_k via the k-th derivative of the reduced
        // numerator at r, divided by k!.
        // Reduced numerator = P(x) · (x-r)^m / Q(x), evaluated
        // via the engine's simplify.
        final reduced = engine
            .simplify('($numStripped) * ($factorStr)^$m / ($denStripped)');
        if (reduced.startsWith('Error')) return null;

        var deriv = reduced;
        for (var k = 0; k < m; k++) {
          final aRaw = engine.evaluate(_substitute(deriv, variable, '$r'));
          if (aRaw.startsWith('Error')) return null;

          // A_k = deriv^(k)(r) / k!
          var factorial = 1;
          for (var j = 2; j <= k; j++) {
            factorial *= j;
          }
          final a = engine.simplify('($aRaw) / $factorial');
          if (a.startsWith('Error')) return null;

          final power = m - k;
          if (!_looksLikeZero(a)) {
            if (power == 1) {
              decompositionParts.add('($a)/($factorStr)');
              if (a == '1') {
                resultParts.add('ln|$factorStr|');
              } else if (a == '-1') {
                resultParts.add('-ln|$factorStr|');
              } else {
                resultParts.add('($a)·ln|$factorStr|');
              }
            } else {
              decompositionParts.add('($a)/($factorStr)^$power');
              // ∫ A/(x-r)^n dx = A · (x-r)^(1-n) / (1-n)
              final exp = 1 - power;
              resultParts.add('($a)·($factorStr)^($exp)/($exp)');
            }
          }

          // Differentiate for the next coefficient.
          if (k < m - 1) {
            deriv = engine.differentiate(deriv, variable);
            if (deriv.startsWith('Error')) return null;
          }
        }
      }
    }

    if (decompositionParts.isEmpty) return null;

    final decomposition = decompositionParts.join(' + ');
    // Roots that are no small integers, a factor without real roots or a
    // numerator of high degree are not in it.
    if (!_agree(decomposition, '($numStripped)/($denStripped)', variable)) {
      return null;
    }
    final result = resultParts.join(' + ');
    final rootList = rootMultiplicity.entries
        .map((e) => e.value > 1 ? '${e.key} (×${e.value})' : '${e.key}')
        .toList()
      ..sort();

    steps.add(MathStep(
      rule: hasRepeated
          ? 'Partial-fraction decomposition (repeated roots)'
          : 'Partial-fraction decomposition',
      formula: hasRepeated
          ? r"\frac{P(x)}{(x-r)^m \dots} = \sum_{k=1}^{m} \frac{A_k}{(x-r)^k} + \dots"
          : r"\frac{P(x)}{(x-r_1)\dots(x-r_n)} = \sum \frac{A_i}{x-r_i}",
      before: '∫ $originalIntegrand d$variable',
      after: '∫ ($decomposition) d$variable',
      note: 'The denominator has integer roots $rootList. '
          '${hasRepeated ? "Repeated roots produce higher-power terms." : "Cover-up gives A_i = P(r_i) / Q'(r_i) for each root."}',
      noteI18n: StepNote('partialFractions', {
        'roots': rootList.join(', '),
      }),
    ));
    steps.add(MathStep(
      rule: 'Integrate each term',
      formula: hasRepeated
          ? r"\int \frac{A}{(x-r)^n} \, dx = \frac{A \cdot (x-r)^{1-n}}{1-n} \quad (n \geq 2)"
          : r"\int \frac{A}{x-r} \, dx = A \ln|x-r|",
      before: '∫ ($decomposition) d$variable',
      after: result,
      note: hasRepeated
          ? 'Simple-root terms give ln; repeated-root terms use the power rule.'
          : 'Each `A/(x-r)` piece integrates to A·ln|x-r|.',
      noteI18n: const StepNote('partialFractionsIntegrate'),
    ));
    return result;
  }

  /// Whether [a] and [b] have the same values wherever both can be computed.
  static bool _agree(String a, String b, String variable) {
    final left = NumericFallbackEvaluator.compile(a);
    final right = NumericFallbackEvaluator.compile(b);
    for (final x in const [0.371, -1.617, 2.713, -3.293, 7.519]) {
      final p = left?.evaluate({variable: x}), q = right?.evaluate({variable: x});
      if (p == null || q == null || !p.isFinite || !q.isFinite) continue;
      if ((p - q).abs() > 1e-7 * (1 + q.abs())) return false;
    }
    return true;
  }

  /// V5: trig substitution for integrands that are `sqrt(a² − x²)`,
  /// `sqrt(a² + x²)`, or `sqrt(x² − a²)`.
  static String? _trigSubstitutionStep(
    String integrand,
    String variable,
    CalculatorEngine engine,
    List<MathStep> steps,
  ) {
    final fc = _matchFunctionCall(integrand.trim());
    if (fc == null || fc.name != 'sqrt') return null;
    final inner = _stripOuterParens(fc.arg.trim());
    final terms = _splitTopLevelSum(inner);
    if (terms == null || terms.length != 2) return null;

    int? idxX2;
    int? idxConst;
    for (var i = 0; i < 2; i++) {
      final body = _stripOuterParens(terms[i].body).trim();
      if (body == '$variable^2') {
        idxX2 = i;
      } else if (!_containsVar(body, variable)) {
        idxConst = i;
      }
    }
    if (idxX2 == null || idxConst == null) return null;

    final aSq = _stripOuterParens(terms[idxConst].body).trim();
    final a = engine.simplify('sqrt($aSq)');
    if (a.startsWith('Error')) return null;

    final x2Sign = terms[idxX2].sign;
    final constSign = terms[idxConst].sign;

    // √(a² − x²): const is +, x² is −.
    if (constSign == '+' && x2Sign == '-') {
      final result =
          '($variable/2)*sqrt($aSq - $variable^2) + ($aSq/2)*asin($variable/($a))';
      steps.add(MathStep(
        rule: 'Trig substitution: sqrt(a^2 - x^2)',
        formula:
            r'\int \sqrt{a^2 - x^2} \, dx = \frac{x}{2}\sqrt{a^2-x^2} + \frac{a^2}{2}\arcsin\!\frac{x}{a}',
        before: '\u222b $integrand d$variable',
        after: result,
        note: 'Substitute x = a sin(t). With a^2 = $aSq (a = $a), the '
            'standard result follows.',
        noteI18n: StepNote('trigSubSqrtAMinusX', {'aSq': aSq, 'a': a}),
      ));
      return result;
    }

    // √(a² + x²): both +.
    if (constSign == '+' && x2Sign == '+') {
      final result =
          '($variable/2)*sqrt($aSq + $variable^2) + ($aSq/2)*ln(abs($variable + sqrt($aSq + $variable^2)))';
      steps.add(MathStep(
        rule: 'Trig substitution: sqrt(a^2 + x^2)',
        formula:
            r'\int \sqrt{a^2 + x^2} \, dx = \frac{x}{2}\sqrt{a^2+x^2} + \frac{a^2}{2}\ln\!\left|x+\sqrt{a^2+x^2}\right|',
        before: '\u222b $integrand d$variable',
        after: result,
        note: 'Substitute x = a tan(t). With a^2 = $aSq (a = $a), the '
            'standard result follows.',
        noteI18n: StepNote('trigSubSqrtAPlusX', {'aSq': aSq, 'a': a}),
      ));
      return result;
    }

    // √(x² − a²): x² is +, const is −.
    if (x2Sign == '+' && constSign == '-') {
      final result =
          '($variable/2)*sqrt($variable^2 - $aSq) - ($aSq/2)*ln(abs($variable + sqrt($variable^2 - $aSq)))';
      steps.add(MathStep(
        rule: 'Trig substitution: sqrt(x^2 - a^2)',
        formula:
            r'\int \sqrt{x^2 - a^2} \, dx = \frac{x}{2}\sqrt{x^2-a^2} - \frac{a^2}{2}\ln\!\left|x+\sqrt{x^2-a^2}\right|',
        before: '\u222b $integrand d$variable',
        after: result,
        note: 'Substitute x = a sec(t). With a^2 = $aSq (a = $a), the '
            'standard result follows.',
        noteI18n: StepNote('trigSubSqrtXMinusA', {'aSq': aSq, 'a': a}),
      ));
      return result;
    }

    return null;
  }

  static int? _smallIntegerPowerOfVar(String expr, String variable) {
    final s = _stripOuterParens(expr.trim());
    if (s == variable) return 1;
    final powSplit = _splitTopLevelOnce(s, '^');
    if (powSplit == null) return null;
    if (_stripOuterParens(powSplit.lhs).trim() != variable) return null;
    final rhs = _stripOuterParens(powSplit.rhs).trim();
    final n = int.tryParse(rhs);
    if (n == null || n < 1 || n > 9) return null;
    return n;
  }

  /// If [expr] is linear in [variable] with a non-zero slope and is NOT
  /// just `variable` alone (that case is handled by the basic power /
  /// standard-antideriv rules), return the slope as an expression string.
  /// Returns null when the expression is non-linear or constant in
  /// [variable].
  ///
  /// Linearity here means: a top-level sum of signed terms where each
  /// term is either a constant (no [variable]) or a product whose only
  /// [variable]-containing factor is exactly [variable] (so things like
  /// `x^2`, `sin(x)`, or `1/x` disqualify the term).
  static String? _linearSlope(String expr, String variable) {
    final s = _stripOuterParens(expr.trim());
    if (s == variable) return null; // trivial case — handled elsewhere
    if (!_containsVar(s, variable)) return null;

    final terms = _splitTopLevelSum(s) ?? [_SignedTerm('+', s)];
    String? slopeAccum;
    var hasVarTerm = false;

    for (final term in terms) {
      final body = _stripOuterParens(term.body);
      if (!_containsVar(body, variable)) continue; // pure constant term

      // The body must be a product where exactly one factor is `variable`
      // and the rest are variable-free constants.
      final factors = _splitTopLevelProduct(body) ?? [body];
      String? coeff;
      var seenVar = false;
      for (final f in factors) {
        final ft = _stripOuterParens(f);
        if (ft == variable) {
          if (seenVar) return null; // var twice → not linear
          seenVar = true;
        } else if (_containsVar(ft, variable)) {
          return null; // var inside something non-trivial
        } else {
          coeff = coeff == null ? ft : '($coeff)·($ft)';
        }
      }
      if (!seenVar) return null;

      var slope = coeff ?? '1';
      if (term.sign == '-') slope = '-($slope)';
      slopeAccum = slopeAccum == null ? slope : '($slopeAccum) + ($slope)';
      hasVarTerm = true;
    }

    return hasVarTerm ? slopeAccum : null;
  }

  /// Lookup table of antiderivatives for standard 1-arg functions when
  /// the argument is just the integration variable. Argument-is-variable
  /// is enforced by the caller; this only knows about names.
  static final Map<String, _StdAntiderivative> _standardAntiderivatives = {
    'sin': _StdAntiderivative(
      ruleName: 'Antiderivative of sin',
      formula: r"\int \sin x \, dx = -\cos x",
      after: (v) => '-cos($v)',
    ),
    'cos': _StdAntiderivative(
      ruleName: 'Antiderivative of cos',
      formula: r"\int \cos x \, dx = \sin x",
      after: (v) => 'sin($v)',
    ),
    'exp': _StdAntiderivative(
      ruleName: 'Antiderivative of exp',
      formula: r"\int e^x \, dx = e^x",
      after: (v) => 'exp($v)',
    ),
    'sinh': _StdAntiderivative(
      ruleName: 'Antiderivative of sinh',
      formula: r"\int \sinh x \, dx = \cosh x",
      after: (v) => 'cosh($v)',
    ),
    'cosh': _StdAntiderivative(
      ruleName: 'Antiderivative of cosh',
      formula: r"\int \cosh x \, dx = \sinh x",
      after: (v) => 'sinh($v)',
    ),
  };

  // === Recursive rule walker ==============================================

  static void _trace(String expr, String variable, CalculatorEngine engine,
      List<MathStep> steps) {
    final s = _stripOuterParens(expr.trim());

    // Constant rule
    if (!_containsVar(s, variable)) {
      steps.add(MathStep(
        rule: 'Constant rule',
        formula: r"\frac{d}{dx}[c] = 0",
        before: 'd/d$variable[$s]',
        after: '0',
        note: '$s does not depend on $variable.',
        noteI18n: StepNote('exprDoesNotDependOn', {'expr': s, 'var': variable}),
      ));
      return;
    }

    // Identity: d/dx[x] = 1
    if (s == variable) {
      steps.add(MathStep(
        rule: 'Identity',
        formula: r"\frac{d}{dx}[x] = 1",
        before: 'd/d$variable[$s]',
        after: '1',
        note: 'Differentiating $variable with respect to itself is 1.',
        noteI18n: StepNote('diffIdentity', {'var': variable}),
      ));
      return;
    }

    // Sum / difference rule — top-level + or -
    final sumTerms = _splitTopLevelSum(s);
    if (sumTerms != null && sumTerms.length >= 2) {
      final derivedTerms = <String>[];
      for (final term in sumTerms) {
        derivedTerms.add('${term.sign}d/d$variable[${term.body}]');
      }
      steps.add(MathStep(
        rule: 'Sum/difference rule',
        formula: r"\frac{d}{dx}[f \pm g] = f' \pm g'",
        before: 'd/d$variable[$s]',
        after: derivedTerms.join(' '),
        note: 'Differentiate each term on its own; the derivative '
            'distributes across `+` and `−`.',
        noteI18n: const StepNote('diffSumDifference'),
      ));
      for (final term in sumTerms) {
        _trace(term.body, variable, engine, steps);
      }
      return;
    }

    // Quotient rule — top-level division at depth 0
    final quotSplit = _splitTopLevelOnce(s, '/');
    if (quotSplit != null) {
      final f = quotSplit.lhs;
      final g = quotSplit.rhs;
      steps.add(MathStep(
        rule: 'Quotient rule',
        formula:
            r"\frac{d}{dx}\left[\frac{f}{g}\right] = \frac{f'g - fg'}{g^2}",
        before: 'd/d$variable[$s]',
        after: '(d/d$variable[$f]·$g - $f·d/d$variable[$g]) / ($g)^2',
        note: 'For a quotient, the numerator gets `f′g − fg′` and the '
            'denominator gets squared.',
        noteI18n: const StepNote('diffQuotient'),
      ));
      _trace(f, variable, engine, steps);
      _trace(g, variable, engine, steps);
      return;
    }

    // Product rule — top-level multiplication at depth 0
    final prodFactors = _splitTopLevelProduct(s);
    if (prodFactors != null && prodFactors.length >= 2) {
      // Pair up as (first) · (rest) so the rule reads naturally even
      // for 3+ factors. The recursion will fan out further.
      final first = prodFactors.first;
      final rest = prodFactors.skip(1).join('*');
      steps.add(MathStep(
        rule: 'Product rule',
        formula: r"\frac{d}{dx}[fg] = f'g + fg'",
        before: 'd/d$variable[$s]',
        after: 'd/d$variable[$first]·($rest) + $first·d/d$variable[$rest]',
        note: 'For a product, differentiate each factor and add the '
            'pieces — `(fg)′ = f′g + fg′`.',
        noteI18n: const StepNote('diffProduct'),
      ));
      _trace(first, variable, engine, steps);
      _trace(rest, variable, engine, steps);
      return;
    }

    // Power rule — only when the base contains the variable and the
    // exponent doesn't. base^var (exponential) is handled below.
    final powSplit = _splitTopLevelOnce(s, '^');
    if (powSplit != null) {
      final base = powSplit.lhs;
      final exp = powSplit.rhs;
      final baseHasVar = _containsVar(base, variable);
      final expHasVar = _containsVar(exp, variable);
      if (baseHasVar && !expHasVar) {
        steps.add(MathStep(
          rule: 'Power rule',
          formula: r"\frac{d}{dx}[x^n] = n x^{n-1}",
          before: 'd/d$variable[$s]',
          after: '$exp·($base)^($exp - 1)·d/d$variable[$base]',
          note: base == variable
              ? 'Bring the exponent down as a coefficient and reduce '
                  'the exponent by 1.'
              : 'Bring the exponent down and reduce it by 1, then '
                  'multiply by the derivative of the inner base — that '
                  '`d/d$variable[$base]` factor is the chain rule.',
          noteI18n: base == variable
              ? const StepNote('diffPowerSimple')
              : StepNote('diffPowerChain', {'base': base, 'var': variable}),
        ));
        if (base != variable) _trace(base, variable, engine, steps);
        return;
      }
      if (!baseHasVar && expHasVar) {
        steps.add(MathStep(
          rule: 'Exponential rule',
          formula: r"\frac{d}{dx}[a^{u(x)}] = a^{u(x)} \ln(a) \, u'(x)",
          before: 'd/d$variable[$s]',
          after: '($base)^($exp)·ln($base)·d/d$variable[$exp]',
          note: 'When the variable is in the exponent, the derivative '
              'is the same expression times `ln(base)` times the '
              'derivative of the exponent.',
          noteI18n: const StepNote('diffExponential'),
        ));
        _trace(exp, variable, engine, steps);
        return;
      }
      // Both contain the variable — fall through to generic step below.
    }

    // Known function calls — emit standard derivative + chain rule.
    final fc = _matchFunctionCall(s);
    if (fc != null && _standardDerivatives.containsKey(fc.name)) {
      final rule = _standardDerivatives[fc.name]!;
      final argIsVar = fc.arg.trim() == variable;
      steps.add(MathStep(
        rule: argIsVar
            ? rule.simpleRuleName
            : 'Chain rule (${rule.simpleRuleName})',
        formula: rule.formula,
        before: 'd/d$variable[$s]',
        after: argIsVar
            ? rule.simpleAfter(fc.arg)
            : rule.chainAfter(fc.arg, variable),
        note: argIsVar
            ? 'Apply the standard derivative for ${fc.name}.'
            : 'The argument depends on $variable, so multiply by its '
                'derivative (chain rule).',
        noteI18n: argIsVar
            ? StepNote('diffStandardSimple', {'fn': fc.name})
            : StepNote('diffStandardChain', {'var': variable}),
      ));
      if (!argIsVar) _trace(fc.arg, variable, engine, steps);
      return;
    }

    // Fallback — we don't know the structure well enough to elaborate.
    // Emit a single generic step and let SymEngine produce the result.
    steps.add(MathStep(
      rule: 'Differentiate',
      formula: '',
      before: 'd/d$variable[$s]',
      after: engine.differentiate(s, variable),
      note: 'No higher-level rule pattern recognized for this shape.',
      noteI18n: const StepNote('diffFallthrough'),
    ));
  }

  // === Pattern recognition helpers ========================================

  /// Strip balanced outermost parentheses, e.g. `(x + 1)` → `x + 1`. Only
  /// strips when the outermost pair really wraps the whole expression
  /// (so `(a)+(b)` is left alone).
  static String _stripOuterParens(String s) {
    var t = s.trim();
    while (t.length >= 2 && t.startsWith('(') && t.endsWith(')')) {
      var depth = 0;
      var fullySpans = true;
      for (var i = 0; i < t.length; i++) {
        final c = t[i];
        if (c == '(') depth++;
        if (c == ')') {
          depth--;
          if (depth == 0 && i != t.length - 1) {
            fullySpans = false;
            break;
          }
        }
      }
      if (!fullySpans) break;
      t = t.substring(1, t.length - 1).trim();
    }
    return t;
  }

  /// Whether [s] references [variable] as a standalone identifier (i.e.
  /// not as part of `exp` when looking for `e`, or `xy` when looking
  /// for `x`).
  static bool _containsVar(String s, String variable) {
    // Build a regex with negative lookbehind/lookahead on word chars.
    final escaped = RegExp.escape(variable);
    return RegExp('(?<![a-zA-Z_])$escaped(?![a-zA-Z_0-9])').hasMatch(s);
  }

  /// Split [s] on top-level `+` and `-`, returning a list of (sign, body)
  /// pairs. Returns null if there's no top-level additive split (i.e. the
  /// whole expression is a single term).
  static List<_SignedTerm>? _splitTopLevelSum(String s) {
    final terms = <_SignedTerm>[];
    var depth = 0;
    var start = 0;
    var sign = '+';
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      if (depth == 0 && i > 0 && (c == '+' || c == '-')) {
        // Skip if this is an exponent sign (e.g. 1e-5) or a unary minus
        // after another operator.
        final prev = s[i - 1];
        if (prev == '*' ||
            prev == '/' ||
            prev == '^' ||
            prev == '(' ||
            prev == 'e' ||
            prev == 'E') {
          continue;
        }
        final body = s.substring(start, i).trim();
        if (body.isNotEmpty) terms.add(_SignedTerm(sign, body));
        sign = c;
        start = i + 1;
      }
    }
    final body = s.substring(start).trim();
    if (body.isNotEmpty) terms.add(_SignedTerm(sign, body));
    return terms.length >= 2 ? terms : null;
  }

  /// Split [s] once on the first top-level occurrence of [op]. Returns
  /// null if no such occurrence exists.
  static _Binary? _splitTopLevelOnce(String s, String op) {
    var depth = 0;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      if (depth == 0 && c == op && i > 0) {
        return _Binary(s.substring(0, i).trim(), s.substring(i + 1).trim());
      }
    }
    return null;
  }

  /// Split [s] on all top-level `*` characters into factor strings.
  /// Returns null when there's only one factor.
  static List<String>? _splitTopLevelProduct(String s) {
    final factors = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(' || c == '[') depth++;
      if (c == ')' || c == ']') depth--;
      if (depth == 0 && c == '*') {
        final piece = s.substring(start, i).trim();
        if (piece.isNotEmpty) factors.add(piece);
        start = i + 1;
      }
    }
    final tail = s.substring(start).trim();
    if (tail.isNotEmpty) factors.add(tail);
    return factors.length >= 2 ? factors : null;
  }

  /// Match `funcname(arg)` where `arg` is paren-balanced. Returns the
  /// function name and the inner arg, else null.
  static _FunctionCall? _matchFunctionCall(String s) {
    final nameMatch = RegExp(r'^([a-zA-Z_][a-zA-Z0-9_]*)\(').matchAsPrefix(s);
    if (nameMatch == null) return null;
    final name = nameMatch.group(1)!;
    var depth = 1;
    var i = nameMatch.end;
    final start = i;
    while (i < s.length && depth > 0) {
      final c = s[i];
      if (c == '(') depth++;
      if (c == ')') depth--;
      i++;
    }
    if (depth != 0 || i != s.length) return null;
    return _FunctionCall(name, s.substring(start, i - 1));
  }

  /// Lookup table of known function derivatives. Each entry knows how to
  /// emit both the simple form (d/dx[sin(x)]) and the chain-rule form
  /// (d/dx[sin(u)] = cos(u)·u'(x)).
  static final Map<String, _StdDerivative> _standardDerivatives = {
    'sin': _StdDerivative(
      simpleRuleName: 'Derivative of sin',
      formula: r"\frac{d}{dx}[\sin x] = \cos x",
      simpleAfter: (arg) => 'cos($arg)',
      chainAfter: (arg, v) => 'cos($arg)·d/d$v[$arg]',
    ),
    'cos': _StdDerivative(
      simpleRuleName: 'Derivative of cos',
      formula: r"\frac{d}{dx}[\cos x] = -\sin x",
      simpleAfter: (arg) => '-sin($arg)',
      chainAfter: (arg, v) => '-sin($arg)·d/d$v[$arg]',
    ),
    'tan': _StdDerivative(
      simpleRuleName: 'Derivative of tan',
      formula: r"\frac{d}{dx}[\tan x] = \sec^2 x",
      simpleAfter: (arg) => '(1/cos($arg))^2',
      chainAfter: (arg, v) => '(1/cos($arg))^2·d/d$v[$arg]',
    ),
    'asin': _StdDerivative(
      simpleRuleName: 'Derivative of arcsin',
      formula: r"\frac{d}{dx}[\arcsin x] = \frac{1}{\sqrt{1-x^2}}",
      simpleAfter: (arg) => '1/sqrt(1 - ($arg)^2)',
      chainAfter: (arg, v) => '(1/sqrt(1 - ($arg)^2))·d/d$v[$arg]',
    ),
    'acos': _StdDerivative(
      simpleRuleName: 'Derivative of arccos',
      formula: r"\frac{d}{dx}[\arccos x] = -\frac{1}{\sqrt{1-x^2}}",
      simpleAfter: (arg) => '-1/sqrt(1 - ($arg)^2)',
      chainAfter: (arg, v) => '(-1/sqrt(1 - ($arg)^2))·d/d$v[$arg]',
    ),
    'atan': _StdDerivative(
      simpleRuleName: 'Derivative of arctan',
      formula: r"\frac{d}{dx}[\arctan x] = \frac{1}{1+x^2}",
      simpleAfter: (arg) => '1/(1 + ($arg)^2)',
      chainAfter: (arg, v) => '(1/(1 + ($arg)^2))·d/d$v[$arg]',
    ),
    'sinh': _StdDerivative(
      simpleRuleName: 'Derivative of sinh',
      formula: r"\frac{d}{dx}[\sinh x] = \cosh x",
      simpleAfter: (arg) => 'cosh($arg)',
      chainAfter: (arg, v) => 'cosh($arg)·d/d$v[$arg]',
    ),
    'cosh': _StdDerivative(
      simpleRuleName: 'Derivative of cosh',
      formula: r"\frac{d}{dx}[\cosh x] = \sinh x",
      simpleAfter: (arg) => 'sinh($arg)',
      chainAfter: (arg, v) => 'sinh($arg)·d/d$v[$arg]',
    ),
    'tanh': _StdDerivative(
      simpleRuleName: 'Derivative of tanh',
      formula: r"\frac{d}{dx}[\tanh x] = 1 - \tanh^2 x",
      simpleAfter: (arg) => '1 - tanh($arg)^2',
      chainAfter: (arg, v) => '(1 - tanh($arg)^2)·d/d$v[$arg]',
    ),
    'exp': _StdDerivative(
      simpleRuleName: 'Derivative of exp',
      formula: r"\frac{d}{dx}[e^x] = e^x",
      simpleAfter: (arg) => 'exp($arg)',
      chainAfter: (arg, v) => 'exp($arg)·d/d$v[$arg]',
    ),
    'log': _StdDerivative(
      simpleRuleName: 'Derivative of ln',
      formula: r"\frac{d}{dx}[\ln x] = \frac{1}{x}",
      simpleAfter: (arg) => '1/($arg)',
      chainAfter: (arg, v) => '(1/($arg))·d/d$v[$arg]',
    ),
    'ln': _StdDerivative(
      simpleRuleName: 'Derivative of ln',
      formula: r"\frac{d}{dx}[\ln x] = \frac{1}{x}",
      simpleAfter: (arg) => '1/($arg)',
      chainAfter: (arg, v) => '(1/($arg))·d/d$v[$arg]',
    ),
    'sqrt': _StdDerivative(
      simpleRuleName: 'Derivative of sqrt',
      formula: r"\frac{d}{dx}[\sqrt{x}] = \frac{1}{2\sqrt{x}}",
      simpleAfter: (arg) => '1/(2·sqrt($arg))',
      chainAfter: (arg, v) => '(1/(2·sqrt($arg)))·d/d$v[$arg]',
    ),
  };

  // === Partial fractions (standalone) ========================================

  /// Step-by-step partial fraction decomposition of `numerator / denominator`.
  /// Finds integer roots of the denominator, computes coefficients via
  /// the cover-up method, and shows each step.
  static List<MathStep> partialFractions(String numerator, String denominator,
      String variable, CalculatorEngine engine) {
    final steps = <MathStep>[];

    steps.add(MathStep(
      rule: 'Partial fraction decomposition',
      formula: r"\frac{P(x)}{Q(x)} = \sum \frac{A_i}{(x - r_i)^{k_i}}",
      before: '($numerator) / ($denominator)',
      after: 'Find roots of the denominator, then compute coefficients',
      note: 'Decompose into simpler fractions whose denominators are '
          'linear factors of Q($variable).',
    ));

    // Re-use the internal partial fractions machinery. It appends steps
    // for each root found and returns the decomposition string.
    final result = _partialFractionsStep(numerator, denominator, variable,
        engine, steps, '$numerator/$denominator');

    if (result == null) {
      steps.add(MathStep(
        rule: 'Cannot decompose',
        formula: '',
        before: '($numerator) / ($denominator)',
        after: 'No integer roots found in the denominator, or degree too low.',
        note: 'Partial fractions requires the denominator to have at '
            'least degree 2 with integer roots in [-20..20].',
      ));
    } else {
      // The internal method added integration steps — replace the last
      // step with just the decomposition result (no integral).
      // Find the decomposition from the steps that were added.
      final decomposition = steps
          .where((s) => s.rule.contains('Partial-fraction'))
          .map((s) => s.after)
          .lastOrNull;

      steps.add(MathStep(
        rule: 'Result',
        formula: '',
        before: '($numerator) / ($denominator)',
        after: decomposition ?? result,
      ));
    }

    return steps;
  }

  // === Polynomial long division =============================================

  /// Step-by-step polynomial long division: `dividend ÷ divisor`.
  /// Both are given as expression strings in a single variable.
  /// Returns steps showing each round of the division algorithm.
  static List<MathStep> polyDivide(String dividendStr, String divisorStr,
      String variable, CalculatorEngine engine) {
    final steps = <MathStep>[];

    final dividend = _parsePoly(dividendStr, variable, engine);
    final divisor = _parsePoly(divisorStr, variable, engine);

    if (dividend == null || divisor == null) {
      steps.add(MathStep(
        rule: 'Polynomial long division',
        formula: '',
        before: '($dividendStr) ÷ ($divisorStr)',
        after: 'Error: could not parse polynomials',
        note: 'Both dividend and divisor must be polynomials in $variable.',
      ));
      return steps;
    }

    if (divisor.isZero) {
      steps.add(MathStep(
        rule: 'Division by zero',
        formula: '',
        before: '($dividendStr) ÷ ($divisorStr)',
        after: 'Error: division by zero polynomial',
      ));
      return steps;
    }

    steps.add(MathStep(
      rule: 'Set up polynomial long division',
      formula: r"\frac{P(x)}{D(x)} = Q(x) + \frac{R(x)}{D(x)}",
      before: '($dividend) ÷ ($divisor)',
      after: 'Divide leading terms at each step',
      note: 'Divide the leading term of the remainder by the leading '
          'term of the divisor, multiply back, and subtract.',
      noteI18n: const StepNote('polyDivSetup'),
    ));

    if (dividend.degree < divisor.degree) {
      steps.add(MathStep(
        rule: 'Degree too low',
        formula: '',
        before:
            'deg($dividend) = ${dividend.degree} < deg($divisor) = ${divisor.degree}',
        after: 'Quotient = 0, Remainder = $dividend',
        note: 'The dividend has lower degree than the divisor, so the '
            'quotient is 0 and the remainder is the dividend itself.',
        noteI18n: const StepNote('polyDivDegreeTooLow'),
      ));
      steps.add(MathStep(
        rule: 'Result',
        formula: '',
        before: '($dividend) ÷ ($divisor)',
        after: '0 remainder $dividend',
      ));
      return steps;
    }

    // Perform long division step by step
    final a = List<Rational>.from(dividend.coeffs);
    final m = divisor.degree;
    final bLead = divisor.leading;
    final qCoeffs =
        List<Rational>.filled(dividend.degree - m + 1, Rational.zero);

    for (var k = dividend.degree; k >= m; k--) {
      final c = a[k];
      if (c.isZero) continue;

      final factor = c / bLead;
      qCoeffs[k - m] = factor;

      // Build the term string
      final termStr = _polyTermString(factor, k - m, variable);
      final remainder = Polynomial.fromCoeffs(List<Rational>.from(a), variable);

      steps.add(MathStep(
        rule: 'Divide leading terms',
        formula:
            r"\frac{\text{leading of remainder}}{\text{leading of divisor}}",
        before:
            'Leading: ${_polyTermString(c, k, variable)} ÷ ${_polyTermString(bLead, m, variable)}',
        after: 'Quotient term: $termStr',
        note: 'Dividing ${_polyTermString(c, k, variable)} by '
            '${_polyTermString(bLead, m, variable)} gives $termStr.',
      ));

      // Subtract
      for (var i = 0; i <= m; i++) {
        a[k - m + i] = a[k - m + i] - factor * divisor.coeffs[i];
      }

      final newRemainder =
          Polynomial.fromCoeffs(List<Rational>.from(a), variable);

      steps.add(MathStep(
        rule: 'Multiply and subtract',
        formula: '',
        before: '($remainder) − ($termStr)·($divisor)',
        after:
            'New remainder: ${newRemainder.isZero ? "0" : newRemainder.toString()}',
        note: 'Multiply $termStr by the divisor and subtract from the '
            'current remainder.',
      ));
    }

    final quotient = Polynomial.fromCoeffs(qCoeffs, variable);
    final remainder = Polynomial.fromCoeffs(a, variable);

    final resultStr =
        remainder.isZero ? '$quotient' : '$quotient remainder $remainder';

    steps.add(MathStep(
      rule: 'Result',
      formula: r"\frac{P(x)}{D(x)} = Q(x) + \frac{R(x)}{D(x)}",
      before: '($dividend) ÷ ($divisor)',
      after: resultStr,
      note: remainder.isZero
          ? 'The division is exact: $dividend = ($quotient)·($divisor).'
          : '$dividend = ($quotient)·($divisor) + ($remainder).',
    ));

    return steps;
  }

  static String _polyTermString(Rational coeff, int deg, String variable) {
    if (deg == 0) return coeff.toString();
    final cStr = coeff == Rational.one
        ? ''
        : (coeff == -Rational.one ? '-' : coeff.toString());
    if (deg == 1) return '$cStr$variable';
    return '$cStr$variable^$deg';
  }

  static Polynomial? _parsePoly(
      String expr, String variable, CalculatorEngine engine) {
    try {
      // Try to expand the expression first
      final expanded = engine.expand(expr);
      final src = expanded.startsWith('Error') ? expr : expanded;
      return Polynomial.tryParse(src);
    } catch (_) {
      return null;
    }
  }
}

class _SignedTerm {
  final String sign;
  final String body;
  const _SignedTerm(this.sign, this.body);
}

class _Binary {
  final String lhs;
  final String rhs;
  const _Binary(this.lhs, this.rhs);
}

class _FunctionCall {
  final String name;
  final String arg;
  const _FunctionCall(this.name, this.arg);
}

class _StdDerivative {
  final String simpleRuleName;
  final String formula;
  final String Function(String arg) simpleAfter;
  final String Function(String arg, String variable) chainAfter;
  const _StdDerivative({
    required this.simpleRuleName,
    required this.formula,
    required this.simpleAfter,
    required this.chainAfter,
  });
}

class _StdAntiderivative {
  final String ruleName;
  final String formula;
  final String Function(String variable) after;
  const _StdAntiderivative({
    required this.ruleName,
    required this.formula,
    required this.after,
  });
}
