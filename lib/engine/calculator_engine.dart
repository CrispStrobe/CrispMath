import 'dart:math' as math;

import '../utils/logarithms.dart';
import '../utils/number_separators.dart';
import 'result_evidence.dart';
// lib/engine/calculator_engine.dart
//
// Dart-side facade for the native symbolic-math bridge. The UI calls these
// methods without caring whether the native library is actually loaded —
// when it isn't, every call returns a string starting with "Error" so the
// UI can route it into the history just like any other failure.

import 'engine_signals_worker.dart'
    if (dart.library.ui) 'engine_signals_flutter.dart';
import 'package:symbolic_math_bridge/symbolic_math_bridge.dart';

import 'calc/high_precision.dart';
import 'matrix_evaluator.dart';
import 'linear_system_solver.dart';
import 'rational_equation_solver.dart';
import 'elementary_equation_solver.dart';
import 'improper_exponential_integral.dart';
import 'improper_integral.dart';
import 'multivariate_poly.dart';
import 'inequality_solver.dart';
import 'rational_integrator.dart';
import 'rational_integral_domain.dart';
import 'polynomial_quotient_cancellation.dart';
import 'real_calculus_proofs.dart';
import 'exact_constant.dart';
import 'exact_complex_constant.dart';
import 'complex_quadratic_solver.dart';
import 'definite_antiderivative.dart';
import 'function_reference.dart';
import 'numeric_fallback.dart';
import 'ode_question.dart';
import 'numerical.dart';
import 'polynomial.dart';
import 'polynomial_mod.dart';
import 'step_engine.dart';
import 'comparison_evaluator.dart';
import 'equation_isolation.dart';
import 'equation_system_solver.dart';
import 'polynomial_roots.dart';
import 'scene_3d/equation_object.dart' show explicitProducts;
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart';
import 'symbolic_integral.dart';
import 'symbolic_limit.dart';
import 'symbolic_taylor.dart';
import 'symbolic_web.dart';
import 'unit_expression.dart';

/// Lifecycle of the native / WASM symbolic bridge, for UI that wants to
/// distinguish "still loading" from "gave up".
///   - [loading]     — no bridge yet; on web the WASM module may still be
///                     fetching. Engines run in the pure-Dart fallback.
///   - [ready]       — the bridge is live; full CAS is available.
///   - [unavailable] — the bridge never came up (e.g. web WASM failed to
///                     load within the poll window). Permanent fallback.
enum NativeBridgeStatus { loading, ready, unavailable }

/// Process-wide signal for the native / WASM bridge lifecycle.
///
/// On native platforms the bridge is ready the moment the first engine is
/// constructed, so this flips to [NativeBridgeStatus.ready] immediately. On
/// web the SymEngine WASM module loads *asynchronously* (the `<script>` +
/// `SymEngineModule()` promise in `web/index.html`), so at app start
/// `SymbolicMathBridge()` throws and engines come up in the pure-Dart
/// fallback. Once the module finishes loading, [pollForNativeBridge] flips
/// this notifier and every [CalculatorEngine] lazily re-acquires its bridge
/// on the next call. UI surfaces (e.g. the web banner) can listen to react.
final ValueNotifier<NativeBridgeStatus> nativeBridgeStatus =
    ValueNotifier<NativeBridgeStatus>(NativeBridgeStatus.loading);

/// True once the bridge is live. Hot-path convenience over reading the enum.
bool get nativeBridgeReady =>
    nativeBridgeStatus.value == NativeBridgeStatus.ready;

/// Drive the asynchronous web-WASM handshake: repeatedly attempt to
/// construct a [SymbolicMathBridge] until one succeeds, then flip
/// [nativeBridgeStatus] to [NativeBridgeStatus.ready]. On native the very
/// first attempt succeeds and the loop exits immediately; on web it spins on
/// a short interval while the WASM module loads. After [timeout] it settles
/// on [NativeBridgeStatus.unavailable] so a genuinely native-less web build
/// (WASM failed to fetch) lands in the Dart fallback instead of polling
/// forever.
Future<void> pollForNativeBridge({
  Duration interval = const Duration(milliseconds: 100),
  Duration timeout = const Duration(seconds: 20),
}) async {
  if (nativeBridgeReady) return;
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    try {
      // Construction succeeds only when the bridge (FFI symbols / WASM
      // module) is actually live. A throw means "not ready yet".
      SymbolicMathBridge();
      nativeBridgeStatus.value = NativeBridgeStatus.ready;
      return;
    } catch (_) {
      await Future<void>.delayed(interval);
    }
  }
  if (!nativeBridgeReady) {
    nativeBridgeStatus.value = NativeBridgeStatus.unavailable;
  }
}

class CalculatorEngine {
  ResultEvidence? lastResultEvidence;

  CalculatorEngine() {
    _acquireBridge();
  }

  // Mutable (not `late final`): on web the bridge is unavailable at
  // construction and re-acquired later once the WASM module loads, so the
  // field has to be reassignable. Internal callers read it via [_liveBridge]
  // (which re-acquires opportunistically) and capture a local so Dart can
  // promote it to non-null.
  SymbolicMathBridge? _bridge;
  bool _nativeAvailable = false;

  /// Attempt to (re)acquire the native/WASM bridge. Idempotent once
  /// available. Returns whether the bridge is now usable.
  bool _acquireBridge() {
    if (_nativeAvailable) return true;
    try {
      _bridge = SymbolicMathBridge();
      _nativeAvailable = true;
      if (!nativeBridgeReady) {
        nativeBridgeStatus.value = NativeBridgeStatus.ready;
      }
      _log('SymbolicMathBridge loaded');
    } catch (e) {
      _bridge = null;
      _nativeAvailable = false;
      // Quiet on the common web "not ready yet" path — only log the first
      // (constructor-time) attempt would be noise on every retry.
    }
    return _nativeAvailable;
  }

  /// The live bridge, re-acquiring it if the global ready-signal has flipped
  /// since this engine last looked. Returns `null` when still unavailable.
  SymbolicMathBridge? get _liveBridge {
    if (!_nativeAvailable && nativeBridgeReady) _acquireBridge();
    return _bridge;
  }

  bool get isNativeAvailable {
    if (!_nativeAvailable && nativeBridgeReady) _acquireBridge();
    return _nativeAvailable;
  }

  static void _log(String msg) {
    if (kDebugMode) {
      // ignore: avoid_print
      print('ENGINE: $msg');
    }
  }

  /// True when [msg] carries no information about what went wrong —
  /// an Emscripten `{excPtr}` object, or an empty/`null` stringification.
  static bool _isOpaqueJsError(String msg) {
    final m = msg.trim();
    return m.isEmpty ||
        m == 'null' ||
        m == '[object Object]' ||
        m.startsWith('[object ') ||
        RegExp(r'^\{\s*"?excPtr"?\s*:').hasMatch(m);
  }

  String _bridgeCall(String op, String Function(SymbolicMathBridge b) fn) {
    final bridge = _liveBridge;
    if (bridge == null) {
      return 'Error: $op requires native library';
    }
    try {
      return fn(bridge);
    } catch (e) {
      _log('$op error: $e');
      final msg = e.toString().replaceAll(RegExp(r'^Exception:\s*'), '');
      // WASM RuntimeError: Aborted — give a user-friendly message
      // instead of the raw JS error.
      if (msg.contains('RuntimeError') || msg.contains('Aborted')) {
        return 'Error: expression not supported in web mode';
      }
      // Emscripten surfaces a C++ exception to Dart as a bare
      // `{excPtr: <int>}` JS object; its `toString()` is the useless
      // `[object Object]`, and this WASM build exports no
      // `getExceptionMessage` helper to decode it. Pasting that into
      // the UI is what produced "evaluate failed: [object Object]" for
      // every symbolic or half-typed expression on web. There is no
      // message to recover, so say something true instead: the caller
      // (see `evaluate`) re-runs the input through the pure-Dart
      // parser, which *can* explain what is wrong.
      if (_isOpaqueJsError(msg)) return 'Error: $op failed';
      return 'Error: $op failed: $msg';
    }
  }

  static final _reCall = RegExp(r'[A-Za-z_]\w*\(');

  String evaluate(String expression) {
    expression = _plainSigns(expression);
    final truth = ComparisonEvaluator.evaluate(expression);
    if (truth != null) {
      lastResultEvidence = null;
      return '$truth';
    }
    // Preserve arbitrary-size integer arithmetic before the bridge converts
    // numeric expressions to floating point. The bounded rational parser
    // preserves precedence and never labels a floating-point fallback exact.
    final exact =
        ExactConstantEvaluator.evaluate(expression, decimalInput: true);
    if (exact != null) {
      lastResultEvidence = ResultEvidence(
          ResultAccuracy.exact,
          exact.contains('/') || RegExp(r'\bsqrt\s*\(').hasMatch(expression)
              ? ComputationMethod.symbolicEvaluation
              : ComputationMethod.integerArithmetic);
      return exact;
    }
    if (_atPole(expression)) {
      lastResultEvidence = null;
      return 'Error: argument is outside the domain';
    }
    // With infinity as a symbol, `oo - oo` would be 0.
    if (!expression.contains('Matrix(') &&
        RegExp(r'\boo\b').hasMatch(expression)) {
      final value = NumericFallbackEvaluator.compile(expression)
          ?.evaluate(const {'oo': double.infinity});
      if (value != null) {
        lastResultEvidence = null;
        return value.isNaN
            ? 'Error: argument is outside the domain'
            : _formatLimit(value);
      }
    }
    final conjugated = ExactComplexConstant.conjugation(expression);
    if (conjugated != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.exact, ComputationMethod.symbolicEvaluation);
      return conjugated;
    }
    final principal = ExactComplexConstant.principalPower(expression);
    if (principal != null) return evaluate(principal);
    // The complex logarithm is known as `ln` alone.
    if (RegExp(r'(?<![\w])I(?!\w)').hasMatch(expression)) {
      expression = naturalLogarithms(expression);
    }
    // Native evaluation can crash on composed logarithm/absolute-value
    // constants. Only this bounded, supported real grammar bypasses the CAS;
    // free symbols and complex expressions retain their normal routing.
    if (expression.length <= 512 &&
        RegExp(r'\b(?:ln|log|log2|log10|lg)\s*\(').hasMatch(expression) &&
        RegExp(r'\babs\s*\(').hasMatch(expression)) {
      const realConstants = {'pi', 'PI', 'e', 'E', 'tau'};
      final names = RegExp(
          r'[A-Za-z_][A-Za-z_0-9]*|(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?');
      final hasFreeSymbol = names.allMatches(expression).any((token) {
        final name = token[0]!;
        if (!RegExp(r'^[A-Za-z_]').hasMatch(name)) return false;
        return !realConstants.contains(name) &&
            !expression.substring(token.end).trimLeft().startsWith('(');
      });
      final compiled = hasFreeSymbol
          ? null
          : NumericFallbackEvaluator.compile(expression);
      if (compiled != null) {
        final value = compiled.evaluate(const {});
        if (value == null || !value.isFinite) {
          lastResultEvidence = null;
          return 'Error: logarithm/absolute-value expression is undefined '
              'or nonfinite';
        }
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.approximate, ComputationMethod.numericFallback);
        return NumericFallbackEvaluator.tryEvaluate(expression)!;
      }
    }
    // Matrix expressions can't go through SymEngine's text parser — it
    // doesn't recognize `Matrix([[...]])` literals. Route them through the
    // dedicated matrix FFI bindings first; fall back to the scalar parser
    // when the expression doesn't look matrix-shaped.
    if (expression.contains('Matrix(')) {
      final matrixResult = MatrixEvaluator.tryEvaluate(expression, this);
      // Without the bridge some of it cannot be computed, which is no fault of
      // the matrix.
      if (matrixResult != null &&
          (isNativeAvailable ||
              !matrixResult.contains('invalid matrix literal'))) {
        return matrixResult;
      }
    }
    // No native bridge (notably the web build): SymEngine is unavailable,
    // so resolve the *numeric* subset in pure Dart instead of returning
    // "requires native library" for everything. Symbolic input (free
    // variables, matrices, unknown functions) yields null here and falls
    // through to the native-only path below, which surfaces the proper
    // "needs the native app" message.
    if (!isNativeAvailable) {
      final numeric = NumericFallbackEvaluator.tryEvaluate(expression);
      if (numeric != null) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.approximate, ComputationMethod.numericFallback);
        return numeric;
      }
    }
    // The bridge writes some real numbers as `3.0769 + 0.0*I`.
    final result = _bridgeCall('evaluate', (b) => b.evaluate(expression))
        .replaceFirstMapped(_reRealWithZeroI, (m) => m[1]!)
        .replaceFirstMapped(
            RegExp(r'^(-?)(?:oo|inf|Infinity)$'), (m) => '${m[1]}∞');
    if (result == 'zoo' || result == 'nan') {
      lastResultEvidence = null;
      const outside = 'Error: argument is outside the domain';
      if (!expression.contains('/')) return outside;
      final problem = SymbolicExpressionEvaluator.diagnose(expression);
      return problem.problem == ExpressionProblem.divisionByZero
          ? engineErrorForDiagnosis(problem)!
          : outside;
    }
    // The bridge returns a function that it does not know, `log10(100)` or
    // `cbrt(27)`, as it was written.
    if (_reCall.hasMatch(result)) {
      final numeric = NumericFallbackEvaluator.tryEvaluate(expression);
      if (numeric != null) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.approximate, ComputationMethod.numericFallback);
        return numeric;
      }
    }
    // If the WASM bridge crashed (RuntimeError / Aborted), try the
    // pure-Dart fallback before surfacing the error. Common on web
    // when the WASM module hits an assertion on certain inputs.
    if (result.startsWith('Error:')) {
      final numeric = NumericFallbackEvaluator.tryEvaluate(expression);
      if (numeric != null) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.approximate, ComputationMethod.numericFallback);
        return numeric;
      }
      // `ln(0)` is written correctly, it only has no value.
      final value = NumericFallbackEvaluator.evalNumeric(expression);
      if (value != null && !value.isFinite && !expression.contains('/')) {
        return 'Error: argument is outside the domain';
      }
      // Try pure-Dart symbolic evaluation for polynomial expressions
      final symbolic = SymbolicWeb.expand(expression);
      if (symbolic != null) return symbolic;
      // General symbolic fallback. On web the bridge throws on *any*
      // free symbol, so this is the path that makes `sin(x)`, `x*y`,
      // `1/x` and `abc` work in the browser at all.
      final general = SymbolicExpressionEvaluator.tryEvaluate(expression);
      if (general != null) return general;
      // Nothing could evaluate it — replace an opaque bridge error with
      // the pure-Dart parser's actual diagnosis (`division by zero`,
      // `unknown function foo`, …) so the user learns what to fix.
      final diagnosed = engineErrorForDiagnosis(
          SymbolicExpressionEvaluator.diagnose(expression));
      if (diagnosed != null) return diagnosed;
    }
    return result;
  }

  /// Whether a tangent and its like are asked where they have no value,
  /// `tan(pi/2)`. With doubles that is a large number instead.
  static bool _atPole(String expression) {
    for (final m in RegExp(r'(?<![A-Za-z_])(tan|sec|cot|csc)\s*\(')
        .allMatches(expression)) {
      var depth = 1, i = m.end;
      while (i < expression.length && depth > 0) {
        if (expression[i] == '(') depth++;
        if (expression[i] == ')') depth--;
        i++;
      }
      if (depth > 0) return false;
      final x = NumericFallbackEvaluator.evalNumeric(
          expression.substring(m.end, i - 1));
      if (x == null || !x.isFinite || x.abs() > 1e6) continue;
      final divisor = m[1] == 'tan' || m[1] == 'sec' ? math.cos(x) : math.sin(x);
      if (divisor.abs() < 1e-15 * math.max(1, x.abs())) return true;
    }
    return false;
  }

  /// Calculator-screen entry point. Tries the inline-unit evaluator on
  /// the raw user input first (so `5 km + 3 m` and `100 km in mph`
  /// work before the implicit-multiplication preprocessor mangles
  /// them), then falls through to the normal preprocessed pipeline.
  /// Returns the rendered result string ready for history.
  String evaluateRaw(String rawExpression, String Function(String) preprocess) {
    final unitResult = UnitExpressionEvaluator.tryEvaluate(rawExpression);
    if (unitResult != null) return unitResult;
    return evaluate(preprocess(rawExpression));
  }

  String evaluateForGraphing(String expression) {
    final bridge = _liveBridge;
    if (bridge == null) {
      return 'Error';
    }
    // Bessel functions can't go through SymEngine; intercept a standalone
    // besselj/bessely(n, <number>) here, before the comma→dot
    // normalisation below would mangle the argument comma.
    final bessel = _besselForGraphing(expression);
    if (bessel != null) return bessel;
    try {
      final numbers = readNumbers(expression.trim());
      if (numbers.problem != null) return 'Error';
      var clean = numbers.text.replaceAll(',', '.').replaceAll(' ', '');
      final result = bridge.evaluate(clean);
      return _extractRealPartForGraphing(result);
    } catch (e) {
      return 'Error';
    }
  }

  static final _reRealWithZeroI = RegExp(
      r'^\s*([+-]?\d+(?:\.\d*)?(?:[eE][+-]?\d+)?)\s*[+-]\s*-?0(?:\.0*)?\s*\*\s*I\s*$');
  static final _reZeroI = RegExp(r'\s*[+\-]\s*0(\.0*)?\s*\*?\s*I\b');
  static final _reImag = RegExp(r'\s*[+\-]\s*[^+\-]*I[^+\-]*');
  static final _reSpace = RegExp(r'\s+');
  static final _reEmptyOp = RegExp(r'^[\+\-\*\s]*$');
  static final _reNumberExtract = RegExp(r'([+\-]?\d*\.?\d+)');

  String _extractRealPartForGraphing(String complexResult) {
    if (complexResult.isEmpty) return complexResult;

    var result = complexResult.trim();
    result = result.replaceAll(_reZeroI, '');
    result = result.replaceAll(_reImag, '');
    result = result.replaceAll(_reSpace, ' ').trim();

    if (result.isEmpty || _reEmptyOp.hasMatch(result)) {
      final match = _reNumberExtract.firstMatch(complexResult);
      result = match?.group(1) ?? '0';
    }
    return result;
  }

  String solve(String expression, String symbol) {
    lastResultEvidence = null;
    final complex = ComplexQuadraticSolver.solve(expression, symbol);
    if (complex != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.exact, ComputationMethod.symbolicEvaluation);
      if (complex.isEmpty) return '$symbol = (no solutions)';
      return complex.length == 1
          ? '$symbol = ${complex.single}'
          : '$symbol = {${complex.join(', ')}}';
    }
    final rational = RationalEquationSolver.solve(expression, symbol);
    if (rational != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.exact, ComputationMethod.symbolicEvaluation);
      if (rational.isEmpty) return '$symbol = (no solutions)';
      return rational.length == 1
          ? '$symbol = ${rational.single}'
          : '$symbol = {${rational.join(', ')}}';
    }
    final candidates = RationalEquationSolver.candidateEquation(expression, symbol)
        ?? expression;
    final elementary = ElementaryEquationSolver.solve(expression, symbol);
    final polynomial = elementary ?? SymbolicWeb.solveList(candidates, symbol);
    if (polynomial != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.exact, ComputationMethod.symbolicEvaluation);
      if (polynomial.isEmpty) return '$symbol = (no solutions)';
      return polynomial.length == 1
          ? '$symbol = ${polynomial.single}'
          : '$symbol = {${polynomial.join(', ')}}';
    }
    final isolated = EquationIsolation.solve(candidates, symbol);
    if (isolated != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.exact, ComputationMethod.symbolicEvaluation);
      if (isolated.isEmpty) return '$symbol = (no real solutions)';
      // `17.4576 + 360*n`: nobody reads degrees from `180*asin(3/10)/pi`.
      final degrees = isolated.map(EquationIsolation.inDegrees).toList();
      if (!degrees.contains(null)) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.approximate, ComputationMethod.symbolicEvaluation);
        return degrees.length == 1
            ? '$symbol ≈ ${degrees.single}'
            : '$symbol ≈ {${degrees.join(', ')}}';
      }
      return isolated.length == 1
          ? '$symbol = ${isolated.single}'
          : '$symbol = {${isolated.join(', ')}}';
    }
    final exact = _solveOnBridge(candidates, symbol);
    // Cardano's formula fills a page; nobody can read a value from it.
    if (!exact.startsWith('Error') && exact.length < 200) return exact;
    final all = PolynomialRoots.solve(candidates, symbol);
    if (all != null) {
      lastResultEvidence = ResultEvidence(
          all.exact ? ResultAccuracy.exact : ResultAccuracy.approximate,
          all.exact
              ? ComputationMethod.symbolicEvaluation
              : ComputationMethod.numericFallback);
      final sign = all.exact ? '=' : '≈';
      return all.roots.length == 1
          ? '$symbol $sign ${all.roots.single}'
          : '$symbol $sign {${all.roots.join(', ')}}';
    }
    return _searchRoots(candidates, symbol) ?? exact;
  }

  /// Roots found by sampling. Their digits are rounded, so `≈` stands before
  /// them; `…` says that there are more.
  String? _searchRoots(String equation, String symbol) {
    final found = EquationIsolation.search(equation, symbol);
    if (found == null) return null;
    if (found.roots.isEmpty) return 'Error: no real solution found';
    lastResultEvidence = ResultEvidence(
        found.exact ? ResultAccuracy.exact : ResultAccuracy.approximate,
        ComputationMethod.numericFallback);
    final sign = found.exact ? '=' : '≈';
    final list = [...found.roots, if (found.more) '…'];
    return list.length == 1
        ? '$symbol $sign ${list.single}'
        : '$symbol $sign {${list.join(', ')}}';
  }

  String _solveOnBridge(String candidates, String symbol) {
    final bridge = _liveBridge;
    if (bridge == null) {
      // Web / native-less: solve linear & quadratic polynomials in pure
      // Dart so the browser build isn't limited to "requires native
      // library" for the most common cases. Higher-degree / non-
      // polynomial equations return null and fall through.
      final web = SymbolicWeb.solveList(candidates, symbol);
      if (web != null) {
        if (web.isEmpty) return '$symbol = (no solutions)';
        if (web.length > 1) return '$symbol = {${web.join(', ')}}';
        return '$symbol = ${web.single}';
      }
      return 'Error: solve requires native library';
    }
    try {
      final result = bridge.solve(candidates, symbol);
      if (result.startsWith('Error')) return result;
      if (result.startsWith('[') && result.endsWith(']')) {
        final inner = result.substring(1, result.length - 1);
        if (inner.isEmpty) return '$symbol = (no solutions)';
        if (inner.contains(',')) return '$symbol = {$inner}';
        return '$symbol = $inner';
      }
      return '$symbol = $result';
    } catch (e) {
      _log('solve error: $e');
      return 'Error: solve failed';
    }
  }

  String factor(String expression) {
    final integer = _factorInteger(expression.trim());
    if (integer != null) return integer;
    final multivariate = MultivariateFactoring.factor(expression);
    if (multivariate != null) return multivariate;
    // Native builds (bridge ≥ the FLINT-factor release) do COMPLETE
    // univariate-over-ℤ factorization via FLINT — it splits irreducible
    // quadratics (x⁴+4) and non-monic integer factors that the Dart
    // fallback can't — so prefer it. The bridge gracefully returns the
    // expanded form for multivariate/non-polynomial input (no worse than
    // before). On web / native-less builds the FLINT path is unavailable,
    // so fall back to the pure-Dart univariate-over-ℚ factorer (rational
    // linear factors + irreducible remainder).
    if (isNativeAvailable) {
      final r = _bridgeCall('factor', (b) => b.factor(expression));
      if (!r.startsWith('Error')) return r;
    }
    final web = SymbolicWeb.factor(expression);
    if (web != null) return web;
    return _bridgeCall('factor', (b) => b.factor(expression));
  }

  /// `360` as `2^3*3^2*5`. Null for what is no integer or takes too long.
  static String? _factorInteger(String text) {
    if (!RegExp(r'^\d{1,13}$').hasMatch(text)) return null;
    var rest = int.parse(text);
    if (rest < 2) return null;
    final parts = <String>[];
    for (var p = 2; p * p <= rest; p += p == 2 ? 1 : 2) {
      var power = 0;
      while (rest % p == 0) {
        rest ~/= p;
        power++;
      }
      if (power > 0) parts.add(power == 1 ? '$p' : '$p^$power');
    }
    if (rest > 1) parts.add('$rest');
    return parts.join('*');
  }

  String expand(String expression) {
    // Web / native-less: expand single-variable polynomials in pure Dart.
    if (!isNativeAvailable) {
      final web = SymbolicWeb.expand(expression);
      if (web != null) return web;
    }
    return _bridgeCall('expand', (b) => b.expand(expression));
  }

  String simplify(String expression) {
    expression = _plainSigns(expression);
    final cancelled = PolynomialQuotientCancellation.simplify(expression);
    if (cancelled != null) {
      lastResultEvidence = ResultEvidence(ResultAccuracy.symbolic,
          ComputationMethod.simplification, sourceDomain: cancelled.condition);
      return cancelled.expression;
    }
    // Native simplify is real since bridge 59ba08c: SymEngine simplify()
    // plus univariate rational cancellation ((x^2-1)/(x-1) -> x+1). It
    // still has no trig/log identity rewriting — that stays visible to the
    // user (roadmap C3). Before the WASM bridge loads, the web fallback
    // can only expand the polynomial subset in Dart.
    if (!isNativeAvailable) {
      final web = SymbolicWeb.expand(expression);
      if (web != null) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.symbolic, ComputationMethod.polynomialExpansion);
        return web;
      }
    }
    return _bridgeCall('simplify', (b) => b.simplify(expression));
  }

  String differentiate(String expression, String variable) {
    expression = _plainSigns(expression);
    // Web / native-less: differentiate polynomials in pure Dart;
    // transcendental input falls through to the native-only path.
    if (!isNativeAvailable) {
      final web = SymbolicWeb.differentiate(expression, variable);
      if (web != null) return web;
    }
    // The bridge of the browser fails on quotients and roots.
    final own = SymbolicCalculus.differentiate(expression, variable);
    if (own != null) return own;
    return _bridgeCall(
      'differentiate',
      (b) => b.differentiate(expression, variable),
    );
  }

  /// Point-aware real differentiation validates cusp domains before evaluating
  /// a symbolic formula that may be undefined or misleading at that point.
  String differentiateAt(String expression, String variable, String point) {
    lastResultEvidence = null;
    final cusp = RealCalculusProofs.absoluteDerivative(expression, variable, point);
    if (cusp != null) {
      if (!cusp.startsWith('Error')) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
      }
      return cusp;
    }
    final derivative = differentiate(expression, variable);
    return derivative.startsWith('Error')
        ? derivative
        : evaluate(substitute(derivative, variable, point));
  }

  String substitute(String expression, String variable, String value) {
    // Some native builds crash inside substitute() for antiderivatives. A
    // scalar symbol replacement needs no FFI: preserve whole identifier and
    // numeric tokens, then let the usual evaluator handle the resulting math.
    if (!RegExp(r'^[A-Za-z_][A-Za-z_0-9]*$').hasMatch(variable) ||
        value.trim().isEmpty) {
      return 'Error: invalid substitution variable or value';
    }
    // `2x` would become `2((3))`, which the bridge cannot read.
    expression = explicitProducts(expression);
    final tokens = RegExp(
        r'[A-Za-z_][A-Za-z_0-9]*|(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?');
    return expression.replaceAllMapped(tokens, (match) {
      if (match[0] != variable ||
          (expression.substring(match.end).trimLeft().startsWith('(') &&
              FunctionReferences.all.any((function) =>
                  function.id == variable ||
                  function.signature.startsWith('$variable(')))) {
        return match[0]!;
      }
      return '($value)';
    });
  }

  String callUnary(String funcName, String expression) =>
      _bridgeCall(funcName, (b) => b.callUnary(funcName, expression));

  String getPi() => _liveBridge?.getPi() ?? '3.141592653589793';
  String getE() => _liveBridge?.getE() ?? '2.718281828459045';
  String getEulerGamma() =>
      _liveBridge?.getEulerGamma() ?? '0.5772156649015329';

  /// Round 85 (precision arc): π to [decimalDigits] decimal places via
  /// MPFR through SymEngine's `basic_evalf`. Routes through the bridge's
  /// `mpfrHighPrecisionPi`. Returns the standard double-precision π if
  /// the native bridge isn't available — useful for `flutter test`
  /// headless mode on Linux CI where the macOS xcframework doesn't
  /// load. Throws when [decimalDigits] is out of 1..10000.
  String getPiWithPrecision(int decimalDigits) => _precisionConstant('pi',
      decimalDigits, '3.141592653589793', (b, n) => b.mpfrHighPrecisionPi(n));

  /// Round 86: e to [decimalDigits] places. Wraps the bridge's
  /// `mpfrHighPrecisionE` with the same fallback / validation as
  /// [getPiWithPrecision].
  String getEWithPrecision(int decimalDigits) => _precisionConstant('e',
      decimalDigits, '2.718281828459045', (b, n) => b.mpfrHighPrecisionE(n));

  /// Round 86: Euler–Mascheroni γ to [decimalDigits] places.
  String getEulerGammaWithPrecision(int decimalDigits) => _precisionConstant(
      'euler_gamma',
      decimalDigits,
      '0.5772156649015329',
      (b, n) => b.mpfrHighPrecisionEulerGamma(n));

  /// Round 86: √2 to [decimalDigits] places.
  String getSqrt2WithPrecision(int decimalDigits) => _precisionConstant(
      'sqrt2',
      decimalDigits,
      '1.4142135623730951',
      (b, n) => b.mpfrHighPrecisionSqrt2(n));

  /// Validation + dispatch shared by the round-85/86 precision
  /// getters. [fallback] is the standard double-precision value
  /// returned when the bridge isn't loaded (Linux CI headless mode).
  String _precisionConstant(
    String label,
    int decimalDigits,
    String fallback,
    String Function(SymbolicMathBridge, int) call,
  ) {
    if (decimalDigits < 1 || decimalDigits > 10000) {
      throw ArgumentError(
          'decimalDigits must be in 1..10000 (got $decimalDigits)');
    }
    if (!isNativeAvailable) {
      return fallback;
    }
    return _bridgeCall(
        '${label}_with_precision', (b) => call(b, decimalDigits));
  }

  /// Round 89 (precision arc): primality test via GMP's Miller-Rabin
  /// (25 reps, false-positive probability < 4^-25). Returns `true`
  /// for prime, `false` otherwise. Falls back to a pure-Dart sieve
  /// for n ≤ 2^31 when the bridge isn't loaded.
  bool isprime(String n) {
    final bridge = _liveBridge;
    if (bridge == null) return _fallbackIsprime(n);
    try {
      return bridge.ntheoryIsprime(n);
    } catch (e) {
      _log('isprime error: $e');
      return _fallbackIsprime(n);
    }
  }

  /// Round 89: smallest prime > n. Throws or returns error string
  /// when the bridge isn't loaded (the pure-Dart fallback would
  /// overflow on bigints; precision-arc functions live on native).
  String nextprime(String n) =>
      _bridgeCall('nextprime', (b) => b.ntheoryNextprime(n));

  /// Round 89: largest prime < n. Errors when n ≤ 2.
  String prevprime(String n) =>
      _bridgeCall('prevprime', (b) => b.ntheoryPrevprime(n));

  /// Round 90: integer factorization via FLINT's `fmpz_factor`.
  /// Returns a structured list of `(prime, exponent)` pairs sorted
  /// by prime. Throws `StateError` when the native bridge isn't
  /// loaded (the headless CI doesn't get a pure-Dart fallback for
  /// arbitrary-precision factoring). The raw wrapper string format
  /// is `p1^e1*p2^e2*...` with `^1` omitted; this method parses
  /// it into the structured form.
  ///
  /// Special cases: `factorint(0) = []` (empty),
  /// `factorint(1) = []`, `factorint(-1)` errors (no positive prime
  /// factor). Negative composites lose their sign and return the
  /// factors of `|n|` — same convention as SymPy.
  ///
  /// The wrapper rejects inputs over ~90 bits (27 digits) to keep
  /// each call under a second. For larger numbers, raw wrapper
  /// usage via `_bridge!.ntheoryFactorint(...)` still surfaces
  /// the "input too large" error string.
  List<({int prime, int exponent})> factorint(String n) {
    final bridge = _liveBridge;
    if (bridge == null) {
      throw StateError('factorint requires native library');
    }
    final raw = bridge.ntheoryFactorint(n);
    // Bridge swallowed an "Error in ..." prefix already — check
    // for "0" / "1" / "-1" trivial cases. The wrapper-side string
    // for negatives prefixes "-1*" but we strip it (factorint is
    // defined on |n| in classroom usage).
    if (raw == '0' || raw == '1' || raw == '-1') return const [];
    final body = raw.startsWith('-1*') ? raw.substring(3) : raw;
    final out = <({int prime, int exponent})>[];
    for (final token in body.split('*')) {
      final caret = token.indexOf('^');
      if (caret < 0) {
        out.add((prime: int.parse(token), exponent: 1));
      } else {
        out.add((
          prime: int.parse(token.substring(0, caret)),
          exponent: int.parse(token.substring(caret + 1)),
        ));
      }
    }
    return out;
  }

  /// Round 4 (precision arc): a^e mod m via GMP's `mpz_powm`. A
  /// negative exponent is honoured when `gcd(a, m) = 1` (the wrapper
  /// inverts the base first). Native-only — bigint modular
  /// exponentiation has no pure-Dart fallback that wouldn't overflow.
  String modpow(String a, String e, String m) =>
      _bridgeCall('modpow', (b) => b.ntheoryModpow(a, e, m));

  /// Round 4: modular inverse `a^-1 mod m` via GMP's `mpz_invert`.
  /// Surfaces the wrapper's "no inverse" error when `gcd(a, m) != 1`.
  String modinv(String a, String m) =>
      _bridgeCall('modinv', (b) => b.ntheoryModinv(a, m));

  /// Round 4: Euler's totient φ(n) via FLINT's `fmpz_euler_phi`.
  /// Capped at ~90 bits wrapper-side (φ needs n's factorization).
  String totient(String n) =>
      _bridgeCall('totient', (b) => b.ntheoryTotient(n));

  /// Round 4: the Jacobi symbol (a/n) as the string `-1` / `0` / `1`.
  /// `n` must be odd and positive (the wrapper errors otherwise).
  String jacobi(String a, String n) =>
      _bridgeCall('jacobi', (b) => b.ntheoryJacobi(a, n));

  /// Round 4: all positive divisors of `n`, sorted ascending. Pure-Dart
  /// derivation from [factorint] — enumerates every product of
  /// `prime^k` for `0 ≤ k ≤ exponent`. Requires the native bridge
  /// (via [factorint]). `divisors(1) = [1]`; negative `n` uses `|n|`;
  /// `divisors(0)` throws (every integer divides 0).
  ///
  /// Bounded by [factorint]'s ~90-bit input cap, but note the
  /// individual divisors are returned as Dart `int`s — for inputs
  /// whose factors exceed 2^63 the underlying [factorint] parse throws
  /// first, so this never silently overflows.
  List<int> divisors(String n) {
    final magnitude = n.startsWith('-') ? n.substring(1) : n;
    if (magnitude == '0') {
      throw StateError('divisors(0) is undefined (every integer divides 0)');
    }
    if (magnitude == '1') return const [1];
    return divisorsFromFactors(factorint(magnitude));
  }

  /// Pure-Dart divisor enumeration from a prime factorization. Returns
  /// the sorted list of every product `∏ pᵢ^kᵢ` with `0 ≤ kᵢ ≤ eᵢ`.
  /// An empty factorization (n = 1) yields `[1]`. Split out from
  /// [divisors] so the enumeration is unit-testable without the native
  /// bridge that [factorint] needs.
  static List<int> divisorsFromFactors(
      List<({int prime, int exponent})> factors) {
    var divs = <int>[1];
    for (final f in factors) {
      final extended = <int>[];
      var power = 1;
      for (var k = 0; k <= f.exponent; k++) {
        for (final d in divs) {
          extended.add(d * power);
        }
        power *= f.prime;
      }
      divs = extended;
    }
    divs.sort();
    return divs;
  }

  // ===== Continued fractions (precision arc, Group B) =====================
  //
  // Pure-Dart, exact BigInt arithmetic. Irrational constants reuse the
  // round-85/86 MPFR precision strings; everything else is an exact
  // rational, so the whole feature runs headlessly (no FFI-runtime
  // dependency beyond the constant getters, which already fall back to
  // double precision when the bridge is absent).

  /// Continued-fraction expansion of [arg]: the first [terms] partial
  /// quotients rendered as `[a₀; a₁, a₂, …]`. [arg] is one of the named
  /// irrational constants (`pi`, `e`, `EulerGamma`, `sqrt(2)`), an
  /// integer, a rational `p/q`, or a decimal literal. For an irrational
  /// constant the expansion comes from a high-precision approximation
  /// (≈ 4·terms + 40 guard digits) so the requested terms are reliable;
  /// an exact rational yields its finite expansion, which may be shorter
  /// than [terms]. Returns an `Error: …` string for an unsupported
  /// argument or an out-of-range count.
  String cfrac(String arg, int terms) {
    if (terms < 1 || terms > 100) {
      return 'Error: cfrac term count must be in 1..100';
    }
    final r = _resolveToRational(arg.trim(), terms * 4 + 40);
    if (r == null) {
      return 'Error: cfrac argument must be pi, e, EulerGamma, sqrt(2), '
          'an integer, a rational p/q, or a decimal';
    }
    return _formatContinuedFraction(
        continuedFractionOfRational(r.numerator, r.denominator, terms));
  }

  /// The k-th convergent (a rational `p/q`) of [arg]'s continued
  /// fraction. `convergent(x, 0)` is `⌊x⌋ / 1`. Argument forms are the
  /// same as [cfrac].
  String convergent(String arg, int k) {
    if (k < 0 || k > 100) {
      return 'Error: convergent index must be in 0..100';
    }
    final r = _resolveToRational(arg.trim(), (k + 1) * 4 + 40);
    if (r == null) {
      return 'Error: convergent argument must be pi, e, EulerGamma, '
          'sqrt(2), an integer, a rational p/q, or a decimal';
    }
    final c = convergentFromTerms(
        continuedFractionOfRational(r.numerator, r.denominator, k + 1));
    return c.denominator == BigInt.one
        ? '${c.numerator}'
        : '${c.numerator}/${c.denominator}';
  }

  /// Resolve a cfrac/convergent argument to an exact rational. For the
  /// irrational constants [guardDigits] sets the MPFR precision of the
  /// decimal approximation that is then read back as a rational. Returns
  /// null for an unrecognised form.
  ({BigInt numerator, BigInt denominator})? _resolveToRational(
      String arg, int guardDigits) {
    if (RegExp(r'^-?\d+$').hasMatch(arg)) {
      return (numerator: BigInt.parse(arg), denominator: BigInt.one);
    }
    final frac = RegExp(r'^(-?\d+)\s*/\s*(-?\d+)$').firstMatch(arg);
    if (frac != null) {
      final q = BigInt.parse(frac.group(2)!);
      if (q == BigInt.zero) return null;
      return (numerator: BigInt.parse(frac.group(1)!), denominator: q);
    }
    if (RegExp(r'^-?\d+\.\d+$').hasMatch(arg)) {
      return _decimalStringToRational(arg);
    }
    String? dec;
    if (arg == 'pi') {
      dec = getPiWithPrecision(guardDigits);
    } else if (arg == 'e') {
      dec = getEWithPrecision(guardDigits);
    } else if (arg == 'EulerGamma') {
      dec = getEulerGammaWithPrecision(guardDigits);
    } else if (RegExp(r'^sqrt\(\s*2\s*\)$').hasMatch(arg)) {
      dec = getSqrt2WithPrecision(guardDigits);
    }
    if (dec == null) return null;
    return _decimalStringToRational(dec);
  }

  static ({BigInt numerator, BigInt denominator})? _decimalStringToRational(
      String s) {
    final neg = s.startsWith('-');
    final body = neg ? s.substring(1) : s;
    final dot = body.indexOf('.');
    if (dot < 0) {
      final v = BigInt.tryParse(body);
      return v == null
          ? null
          : (numerator: neg ? -v : v, denominator: BigInt.one);
    }
    final digits = BigInt.tryParse(body.replaceFirst('.', ''));
    if (digits == null) return null;
    final den = BigInt.from(10).pow(body.length - dot - 1);
    return (numerator: neg ? -digits : digits, denominator: den);
  }

  /// Pure-Dart continued-fraction expansion of `num / den` (den ≠ 0).
  /// Returns up to [maxTerms] partial quotients `[a₀, a₁, …]`; a
  /// terminating rational yields its exact (possibly shorter)
  /// expansion. Uses floor division so every quotient after `a₀` is
  /// positive. Split out for headless unit testing.
  static List<BigInt> continuedFractionOfRational(
      BigInt numerator, BigInt denominator, int maxTerms) {
    if (denominator == BigInt.zero) {
      throw ArgumentError('continued fraction needs a non-zero denominator');
    }
    var a = numerator;
    var b = denominator;
    if (b < BigInt.zero) {
      a = -a;
      b = -b;
    }
    final out = <BigInt>[];
    for (var i = 0; i < maxTerms && b != BigInt.zero; i++) {
      var q = a ~/ b;
      var r = a - q * b;
      if (r < BigInt.zero) {
        q -= BigInt.one;
        r += b;
      }
      out.add(q);
      a = b;
      b = r;
    }
    return out;
  }

  /// Fold continued-fraction partial quotients into their final
  /// convergent `p/q` (already in lowest terms by construction). Empty
  /// input is treated as `0/1`. The denominator is normalised positive.
  static ({BigInt numerator, BigInt denominator}) convergentFromTerms(
      List<BigInt> terms) {
    if (terms.isEmpty) {
      return (numerator: BigInt.zero, denominator: BigInt.one);
    }
    var hPrev = BigInt.one, hPrev2 = BigInt.zero; // numerators p
    var kPrev = BigInt.zero, kPrev2 = BigInt.one; // denominators q
    for (final t in terms) {
      final h = t * hPrev + hPrev2;
      final k = t * kPrev + kPrev2;
      hPrev2 = hPrev;
      hPrev = h;
      kPrev2 = kPrev;
      kPrev = k;
    }
    if (kPrev < BigInt.zero) {
      return (numerator: -hPrev, denominator: -kPrev);
    }
    return (numerator: hPrev, denominator: kPrev);
  }

  static String _formatContinuedFraction(List<BigInt> cf) {
    if (cf.isEmpty) return '[]';
    if (cf.length == 1) return '[${cf.first}]';
    return '[${cf.first}; ${cf.skip(1).join(', ')}]';
  }

  // ===== Polynomial arithmetic (precision arc, Group B) ===================
  //
  // Pure-Dart, exact rational coefficients — see lib/engine/polynomial.dart.
  // Univariate, already-expanded form (no parentheses). Factorisation
  // over Q is the existing `factor`; these add gcd / resultant /
  // discriminant.

  /// Group B: monic GCD of two univariate polynomials over Q.
  String polygcd(String p, String q) {
    final a = Polynomial.tryParse(p);
    final b = Polynomial.tryParse(q);
    if (a == null || b == null) {
      return 'Error: polygcd needs two univariate polynomials';
    }
    if (a.degree >= 1 && b.degree >= 1 && a.variable != b.variable) {
      return 'Error: polygcd arguments use different variables';
    }
    return Polynomial.gcd(a, b).toString();
  }

  /// Polynomial long division: returns "quotient remainder remainder"
  /// or just "quotient" when exact.
  String polydiv(String p, String q) {
    final a = Polynomial.tryParse(p);
    final b = Polynomial.tryParse(q);
    if (a == null || b == null) {
      return 'Error: polydiv needs two univariate polynomials';
    }
    if (b.isZero) return 'Error: division by zero polynomial';
    if (a.degree >= 1 && b.degree >= 1 && a.variable != b.variable) {
      return 'Error: polydiv arguments use different variables';
    }
    final result = a.divmod(b);
    if (result.remainder.isZero) {
      return result.quotient.toString();
    }
    return '${result.quotient} remainder ${result.remainder}';
  }

  /// Group B: the resultant Res(p, q) — zero iff `p` and `q` share a
  /// non-constant common factor.
  String polyresultant(String p, String q) {
    final a = Polynomial.tryParse(p);
    final b = Polynomial.tryParse(q);
    if (a == null || b == null) {
      return 'Error: polyresultant needs two univariate polynomials';
    }
    if (a.degree >= 1 && b.degree >= 1 && a.variable != b.variable) {
      return 'Error: polyresultant arguments use different variables';
    }
    return Polynomial.resultant(a, b).toString();
  }

  /// Group B: the discriminant of a univariate polynomial (degree ≥ 1).
  /// Zero iff `p` has a repeated root.
  String polydiscriminant(String p) {
    final a = Polynomial.tryParse(p);
    if (a == null) {
      return 'Error: polydiscriminant needs a univariate polynomial';
    }
    if (a.degree < 1) {
      return 'Error: polydiscriminant needs degree ≥ 1';
    }
    return Polynomial.discriminant(a).toString();
  }

  /// Group B: factor a univariate polynomial over F_[prime] (prime
  /// modulus) into monic irreducibles. Pure-Dart (square-free
  /// factorisation + Berlekamp). Factorisation over Q is the existing
  /// [factor]; this is the modular case.
  String polyfactor(String poly, int prime) {
    final f = Polynomial.tryParse(poly);
    if (f == null) {
      return 'Error: polyfactor needs a univariate polynomial';
    }
    if (!_isProbablePrimeSmall(prime)) {
      return 'Error: polyfactor modulus must be a prime';
    }
    final z = factorModP(f, prime);
    if (z == null) {
      return 'Error: polyfactor could not reduce the polynomial mod $prime '
          '(a coefficient denominator is divisible by $prime)';
    }
    return formatModFactorization(z);
  }

  static bool _isProbablePrimeSmall(int n) {
    if (n < 2) return false;
    if (n % 2 == 0) return n == 2;
    for (var i = 3; i * i <= n; i += 2) {
      if (n % i == 0) return false;
    }
    return true;
  }

  /// Group B: arbitrary-precision numeric evaluation of any parseable
  /// expression to [decimalDigits] digits via MPFR (real-valued).
  /// `evalf(ln(10), 100)`, `evalf(zeta(2), 50)`, `evalf(sqrt(2)+sqrt(3),
  /// 80)`. Native-only (the generic high-precision path has no pure-Dart
  /// fallback); a non-real result surfaces the wrapper's error.
  String evalfPrecision(String expression, int decimalDigits) {
    if (decimalDigits < 1 || decimalDigits > 10000) {
      return 'Error: precision must be in 1..10000';
    }
    final result =
        _bridgeCall('evalf', (b) => b.mpfrEvalf(expression, decimalDigits));
    return result.startsWith('Error')
        ? HighPrecision.evaluateText(expression, decimalDigits) ?? result
        : result;
  }

  /// Group B: complex arbitrary-precision numeric evaluation of any
  /// expression to [decimalDigits] digits via MPC (the `basic_evalf`
  /// real=0 path). Returns SymEngine's `a + b*I` string. For complex
  /// values — `cevalf((1+I)^10, 30)`, `cevalf(sqrt(-2), 50)`. Native-only.
  String cevalfPrecision(String expression, int decimalDigits) {
    if (decimalDigits < 1 || decimalDigits > 10000) {
      return 'Error: precision must be in 1..10000';
    }
    return _bridgeCall(
        'cevalf', (b) => b.mpfrCevalf(expression, decimalDigits));
  }

  /// Group B: Bessel function of the first kind Jₙ(x) — integer [order]
  /// `n`, real [x] — via MPFR's `mpfr_jn`. Native-only (SymEngine has no
  /// Bessel functions, so there is no symbolic / fallback path).
  String besselJ(int order, String x) =>
      _bridgeCall('besselj', (b) => b.mpfrBesselJ(order, x));

  /// Group B: Bessel function of the second kind Yₙ(x), via `mpfr_yn`.
  String besselY(int order, String x) =>
      _bridgeCall('bessely', (b) => b.mpfrBesselY(order, x));

  /// Intercept a standalone `besselj(n, <number>)` / `bessely(n, <number>)`
  /// for the graphing path. Bessel cannot go through SymEngine, and
  /// [evaluateForGraphing]'s comma→dot normalisation would mangle the
  /// argument separator — so this runs first, on the raw (already
  /// x-substituted) expression. The numeric argument may be wrapped in
  /// parentheses (the grapher brackets negatives). Returns the value
  /// string, `'Error'` on failure, or null if not a Bessel call.
  String? _besselForGraphing(String expression) {
    final m = RegExp(
            r'^(besselj|bessely)\s*\(\s*(-?\d+)\s*,\s*\(?\s*(-?\d*\.?\d+(?:[eE][+-]?\d+)?)\s*\)?\s*\)$')
        .firstMatch(expression.trim());
    if (m == null) return null;
    final order = int.tryParse(m.group(2)!);
    if (order == null) return null;
    try {
      final v = m.group(1)! == 'besselj'
          ? besselJ(order, m.group(3)!)
          : besselY(order, m.group(3)!);
      return v.startsWith('Error') ? 'Error' : v;
    } catch (_) {
      return 'Error';
    }
  }

  /// Round 91 (P6): top-level pre-pass that intercepts precision-arc
  /// calls before SymEngine sees them. Returns the result string when
  /// [input] is a recognized standalone precision-arc call, or null
  /// otherwise — caller falls through to the normal evaluation path.
  ///
  /// Recognized shapes (whitespace-tolerant, case-sensitive):
  ///
  ///   pi(N) / e(N) / EulerGamma(N) → constant to N decimal digits
  ///                                   via the round-85/86 MPFR getters.
  ///   sqrt(2, N)                   → √2 to N digits via round 86.
  ///   isprime(n)                   → 'true' / 'false' via round 89.
  ///   nextprime(n) / prevprime(n)  → next/previous prime (round 89).
  ///   factorint(n)                 → formatted as `p^e · p^e · ...`
  ///                                   with Unicode superscripts
  ///                                   (round 90).
  ///   modpow(a, e, m)              → a^e mod m (round 4).
  ///   modinv(a, m)                 → a^-1 mod m (round 4).
  ///   totient(n)                   → Euler's φ(n) (round 4).
  ///   jacobi(a, n)                 → Jacobi symbol -1/0/1 (round 4).
  ///   divisors(n)                  → comma-separated divisor list
  ///                                   (round 4, pure-Dart from
  ///                                   factorint).
  ///   cfrac(x, n)                  → continued fraction `[a₀; a₁, …]`
  ///                                   (Group B, pure-Dart).
  ///   convergent(x, k)             → k-th rational convergent p/q
  ///                                   (Group B, pure-Dart).
  ///   polygcd(p, q)                → monic GCD of two polynomials
  ///                                   (Group B, pure-Dart).
  ///   polyresultant(p, q)          → resultant Res(p, q) (Group B).
  ///   polydiscriminant(p)          → discriminant of p (Group B).
  ///   polyfactor(p, mod=k)         → factor p over F_k (Group B,
  ///                                   pure-Dart Berlekamp).
  ///   evalf(expr, N)               → expr to N digits via MPFR
  ///                                   (Group B, native).
  ///   cevalf(expr, N)              → complex expr to N digits via MPC
  ///                                   (Group B, native).
  ///   besselj(n, x) / bessely(n, x)→ Bessel J/Y, integer order n,
  ///                                   real x (Group B, MPFR).
  ///
  /// Only matches when the call is the **entire** input (after
  /// trimming whitespace). In-expression calls like `pi(50) + 1` are
  /// deliberately left for the existing `expression_preprocessing_utils`
  /// path; substituting `'true'` or a superscript-formatted string
  /// mid-expression would not make algebraic sense.
  String? tryEvaluatePrecisionCall(String input) {
    final trimmed = input.trim();

    // pi(N) / e(N) / EulerGamma(N).
    var m =
        RegExp(r'^(pi|e|EulerGamma)\s*\(\s*(\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      final n = int.tryParse(m.group(2)!);
      if (n == null || n < 1 || n > 10000) {
        return 'Error: precision must be in 1..10000';
      }
      switch (m.group(1)!) {
        case 'pi':
          return getPiWithPrecision(n);
        case 'e':
          return getEWithPrecision(n);
        case 'EulerGamma':
          return getEulerGammaWithPrecision(n);
      }
    }

    // sqrt(2, N). One-arg `sqrt(x)` falls through to SymEngine.
    m = RegExp(r'^sqrt\s*\(\s*2\s*,\s*(\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      final n = int.tryParse(m.group(1)!);
      if (n == null || n < 1 || n > 10000) {
        return 'Error: precision must be in 1..10000';
      }
      return getSqrt2WithPrecision(n);
    }

    // sqrt(3, N)
    m = RegExp(r'^sqrt\s*\(\s*(\d+)\s*,\s*(\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      return evalfPrecision('sqrt(${m[1]})', int.tryParse(m[2]!) ?? 0);
    }

    // isprime / nextprime / prevprime: single arbitrary-precision
    // integer argument (sign allowed, though prevprime errors on
    // small / negative input).
    m = RegExp(r'^(isprime|nextprime|prevprime)\s*\(\s*(-?\d+)\s*\)$')
        .firstMatch(trimmed);
    if (m != null) {
      final name = m.group(1)!;
      final n = m.group(2)!;
      switch (name) {
        case 'isprime':
          return isprime(n) ? 'true' : 'false';
        case 'nextprime':
          return nextprime(n);
        case 'prevprime':
          return prevprime(n);
      }
    }

    // factorint(n) → Unicode-superscript formatted product.
    m = RegExp(r'^factorint\s*\(\s*(-?\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      final n = m.group(1)!;
      try {
        final factors = factorint(n);
        return formatFactorint(factors, originalInput: n);
      } catch (e) {
        return 'Error: factorint failed: $e';
      }
    }

    // Round 4: modpow(a, e, m) — three integer args.
    m = RegExp(r'^modpow\s*\(\s*(-?\d+)\s*,\s*(-?\d+)\s*,\s*(-?\d+)\s*\)$')
        .firstMatch(trimmed);
    if (m != null) {
      try {
        return modpow(m.group(1)!, m.group(2)!, m.group(3)!);
      } catch (e) {
        return 'Error: modpow failed: $e';
      }
    }

    // Round 4: modinv(a, m) / jacobi(a, n) — two integer args.
    m = RegExp(r'^(modinv|jacobi)\s*\(\s*(-?\d+)\s*,\s*(-?\d+)\s*\)$')
        .firstMatch(trimmed);
    if (m != null) {
      final name = m.group(1)!;
      try {
        return name == 'modinv'
            ? modinv(m.group(2)!, m.group(3)!)
            : jacobi(m.group(2)!, m.group(3)!);
      } catch (e) {
        return 'Error: $name failed: $e';
      }
    }

    // Round 4: totient(n) — single integer arg.
    m = RegExp(r'^totient\s*\(\s*(-?\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      try {
        return totient(m.group(1)!);
      } catch (e) {
        return 'Error: totient failed: $e';
      }
    }

    // Round 4: divisors(n) — single integer arg, comma-separated list.
    m = RegExp(r'^divisors\s*\(\s*(-?\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      try {
        return divisors(m.group(1)!).join(', ');
      } catch (e) {
        return 'Error: divisors failed: $e';
      }
    }

    // Group B: cfrac(x, n) — continued-fraction expansion. The first
    // argument is captured loosely (constant name / rational / decimal)
    // and validated inside [cfrac].
    m = RegExp(r'^cfrac\s*\(\s*(.+?)\s*,\s*(\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      final n = int.tryParse(m.group(2)!);
      if (n == null) return 'Error: cfrac term count must be in 1..100';
      return cfrac(m.group(1)!, n);
    }

    // Group B: convergent(x, k) — the k-th rational convergent.
    m = RegExp(r'^convergent\s*\(\s*(.+?)\s*,\s*(\d+)\s*\)$')
        .firstMatch(trimmed);
    if (m != null) {
      final k = int.tryParse(m.group(2)!);
      if (k == null) return 'Error: convergent index must be in 0..100';
      return convergent(m.group(1)!, k);
    }

    // Group B: polygcd/polyresultant/polydiv(p, q) — two polynomials.
    m = RegExp(
            r'^(polygcd|polyresultant|polydiv)\s*\(\s*(.+?)\s*,\s*(.+?)\s*\)$')
        .firstMatch(trimmed);
    if (m != null) {
      final op = m.group(1)!;
      if (op == 'polygcd') return polygcd(m.group(2)!, m.group(3)!);
      if (op == 'polydiv') return polydiv(m.group(2)!, m.group(3)!);
      return polyresultant(m.group(2)!, m.group(3)!);
    }

    // Group B: polydiscriminant(p) — one polynomial.
    m = RegExp(r'^polydiscriminant\s*\(\s*(.+?)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      return polydiscriminant(m.group(1)!);
    }

    // Group B: evalf(expr, N) — arbitrary-precision numeric evaluation
    // of any expression. The expression (group 1) may itself contain
    // commas (e.g. evalf(beta(2,3), 50)); the trailing `, <digits>)`
    // anchors the precision argument.
    m = RegExp(r'^evalf\s*\(\s*(.+?)\s*,\s*(\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      final n = int.tryParse(m.group(2)!);
      if (n == null || n < 1 || n > 10000) {
        return 'Error: precision must be in 1..10000';
      }
      return evalfPrecision(m.group(1)!, n);
    }

    // Group B: cevalf(expr, N) — complex arbitrary-precision evaluation.
    m = RegExp(r'^cevalf\s*\(\s*(.+?)\s*,\s*(\d+)\s*\)$').firstMatch(trimmed);
    if (m != null) {
      final n = int.tryParse(m.group(2)!);
      if (n == null || n < 1 || n > 10000) {
        return 'Error: precision must be in 1..10000';
      }
      return cevalfPrecision(m.group(1)!, n);
    }

    // Group B: polyfactor(p, mod=k) / polyfactor(p, k) — factor over F_k.
    m = RegExp(r'^polyfactor\s*\(\s*(.+?)\s*,\s*(?:mod\s*=\s*)?(\d+)\s*\)$')
        .firstMatch(trimmed);
    if (m != null) {
      final prime = int.tryParse(m.group(2)!);
      if (prime == null) return 'Error: polyfactor modulus must be an integer';
      return polyfactor(m.group(1)!, prime);
    }

    // Group B: besselj(n, x) / bessely(n, x) — integer order, real arg.
    m = RegExp(
            r'^(besselj|bessely)\s*\(\s*(-?\d+)\s*,\s*(-?\d*\.?\d+(?:[eE][+-]?\d+)?)\s*\)$')
        .firstMatch(trimmed);
    if (m != null) {
      final order = int.tryParse(m.group(2)!);
      if (order == null) return 'Error: bessel order must be an integer';
      return m.group(1)! == 'besselj'
          ? besselJ(order, m.group(3)!)
          : besselY(order, m.group(3)!);
    }

    return null;
  }

  /// Format a `factorint` result as a Unicode-superscript product
  /// (`2³ · 3² · 5`). Exponents of 1 are omitted; the middle dot
  /// separates factors. Empty input (0 / ±1) returns `originalInput`
  /// verbatim so the user sees `factorint(0) = 0`, `factorint(1) = 1`.
  String formatFactorint(
    List<({int prime, int exponent})> factors, {
    required String originalInput,
  }) {
    if (factors.isEmpty) return originalInput;
    return factors.map((f) {
      if (f.exponent == 1) return '${f.prime}';
      return '${f.prime}${_superscriptDigits(f.exponent)}';
    }).join(' · ');
  }

  static const Map<String, String> _superscriptMap = {
    '0': '⁰',
    '1': '¹',
    '2': '²',
    '3': '³',
    '4': '⁴',
    '5': '⁵',
    '6': '⁶',
    '7': '⁷',
    '8': '⁸',
    '9': '⁹',
    '-': '⁻',
  };

  static String _superscriptDigits(int n) {
    return n.toString().split('').map((d) => _superscriptMap[d] ?? d).join();
  }

  /// Headless-CI fallback for `isprime`. Only correct for inputs
  /// that parse as a regular `int` (≤ 2^31 - 1 on this engine);
  /// large bigints fall back to false, which is wrong but at least
  /// doesn't crash a Linux test runner.
  static bool _fallbackIsprime(String n) {
    final v = int.tryParse(n);
    if (v == null || v < 2) return false;
    if (v < 4) return true;
    if (v % 2 == 0) return false;
    for (var i = 3; i * i <= v; i += 2) {
      if (v % i == 0) return false;
    }
    return true;
  }

  String factorial(int n) {
    if (n < 0) return 'Error: factorial requires non-negative integer';
    return _bridgeCall('factorial', (b) => b.factorial(n));
  }

  String fibonacci(int n) {
    if (n < 0) return 'Error: fibonacci requires non-negative integer';
    return _bridgeCall('fibonacci', (b) => b.fibonacci(n));
  }

  /// Linear constant-coefficient ODE solving (roadmap C3):
  /// `solveOde("y'' + 3*y' + 2*y = 0")` -> `y = C1*exp(-x) + C2*exp(-2*x)`.
  /// Pure Dart, exact; polynomial/exp/trig right-hand sides via
  /// undetermined coefficients.
  /// `1/(x^2 - 1)` as `1/(2*(x - 1)) - 1/(2*(x + 1))`.
  String partialFractions(String expression, String variable) {
    lastResultEvidence = null;
    final found = RationalIntegrator.partialFractions(this, expression, variable);
    if (found == null) {
      return 'Error: partial fractions need a quotient of polynomials';
    }
    lastResultEvidence = const ResultEvidence(
        ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
    return found;
  }

  String solveOde(String equation) => OdeQuestion.solve(this, equation);

  /// Polynomial inequality solving (roadmap C3):
  /// `solveInequality('x^2 - 4 > 0', 'x')` -> `x < -2 ∨ x > 2`.
  /// Pure Dart (sign sampling over exact roots); works on all platforms.
  String solveInequality(String inequality, String variable) =>
      InequalitySolver.solve(this, inequality, variable);

  /// Taylor/Maclaurin series of [expression] in [variable] about [point],
  /// truncated at [order] terms. Uses SymEngine series() where available;
  /// older native libraries compute exact coefficients by differentiation.
  String series(String expression, String variable,
      {String point = '0', int order = 6}) {
    lastResultEvidence = null;
    if (order < 1 || order > 64) return 'Error: order must be in 1..64';
    final natural = naturalLogarithms(expression);
    if (natural != expression) {
      expression = natural;
      // The bridge stumbles over the constant `ln(10)`.
      final own = SymbolicCalculus.taylor(expression, variable, point, order);
      if (own != null) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
        return own;
      }
    }
    // Taylor coefficients require derivatives at the center, not merely
    // symbolic derivative formulas whose domains may exclude that center.
    final cusp = RealCalculusProofs.cuspDerivative(
        expression, variable, point, order: order - 1);
    if (cusp != null) {
      if (!cusp.startsWith('Error')) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
      }
      return cusp;
    }
    final localPolynomial =
        RealCalculusProofs.absoluteLocalPolynomial(expression, variable, point);
    if (localPolynomial != null) {
      return series(localPolynomial, variable, point: point, order: order);
    }
    // A polynomial in a different symbol is an exact coefficient, constant in
    // this Taylor variable. Some native series implementations require the
    // requested variable to occur and otherwise fail. Prove this bounded case
    // directly, retaining the coefficient's actual variable and a real center.
    if (expression.length <= 512 &&
        RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(variable) &&
        ExactConstantEvaluator.evaluate(point) != null) {
      final expanded = SymbolicWeb.expand(expression);
      final coefficient = expanded == null ? null : Polynomial.tryParse(expanded);
      if (coefficient != null &&
          (coefficient.degree <= 0 || coefficient.variable != variable)) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
        return coefficient.toString();
      }
    }
    final bridge = _liveBridge;
    if (bridge == null) return 'Error: series requires native library';
    try {
      if (!bridge.hasSeries) {
        return symbolicTaylorSeries(expression, variable,
            point: point,
            order: order,
            simplify: bridge.simplify,
            differentiate: bridge.differentiate,
            substitute: substitute);
      }
      final result = bridge.series(expression, variable, point: point, order: order);
      return invalidSymbolicTaylorValue(result)
          ? 'Error: series failed: not expandable at this point'
          : normalizePolynomialTaylorValue(result, variable);
    } catch (e) {
      _log('series error: $e');
      return 'Error: series failed';
    }
  }

  /// The [times]-th derivative.
  String differentiateTimes(String expression, String variable, int times) {
    var result = expression;
    for (var i = 0; i < times; i++) {
      result = differentiate(result, variable);
      if (result.startsWith('Error') || result.length > 4000) break;
    }
    return result.length > 4000 ? 'Error: the derivative is too long' : result;
  }

  /// Symbolic linear-system solve (roadmap C2): SymEngine linsolve() via
  /// bridge >= 1.4.0. Returns "x = v1, y = v2" in [symbols] order, or an
  /// error for non-linear input / no unique solution. Older libraries and
  /// native-less platforms use bounded exact rational Gaussian elimination.
  String solveLinearSystem(List<String> equations, List<String> symbols) {
    lastResultEvidence = null;
    // A rational linear proof also handles redundant/overdetermined rows.
    // Some capable bridges reject these valid systems, so do not make the
    // bounded exact grammar depend on backend matrix-shape restrictions.
    final exact = LinearSystemSolver.solve(equations, symbols);
    if (exact != null) {
      if (!exact.startsWith('Error')) {
        lastResultEvidence = const ResultEvidence(
            ResultAccuracy.exact, ComputationMethod.symbolicEvaluation);
      }
      return exact;
    }
    final system = EquationSystemSolver.solve(equations, symbols, solve);
    lastResultEvidence = null;
    if (system != null) {
      final (:solutions, exact: isExact) = system;
      lastResultEvidence = ResultEvidence(
          isExact ? ResultAccuracy.exact : ResultAccuracy.approximate,
          isExact
              ? ComputationMethod.symbolicEvaluation
              : ComputationMethod.numericFallback);
      final sign = isExact ? '=' : '≈';
      if (solutions.length == 1) {
        return [
          for (var i = 0; i < symbols.length; i++)
            '${symbols[i]} $sign ${solutions.single[i]}'
        ].join(', ');
      }
      final names = '(${symbols.join(', ')})';
      return solutions.isEmpty
          ? '$names = (no real solutions)'
          : '$names $sign {${solutions.map((v) => '(${v.join(', ')})').join(', ')}}';
    }
    // The bundled Linux bridge can dereference a null symbolic result for
    // rectangular input. A Dart exception handler cannot recover that crash.
    // Preserve square symbolic CAS support; rectangular systems must first
    // have a certified result from the bounded exact solver above.
    if (equations.length != symbols.length) {
      return 'Error: linsolve requires a certified exact proof for '
          'rectangular systems';
    }
    final bridge = _liveBridge;
    if (bridge == null || !bridge.hasLinsolve) {
      return 'Error: linsolve requires a newer native library for this syntax';
    }
    try {
      final raw = bridge.linsolve(equations, symbols); // "[v1, v2, ...]"
      var inner = raw.trim();
      if (inner.startsWith('[') && inner.endsWith(']')) {
        inner = inner.substring(1, inner.length - 1);
      }
      final values = _splitTopLevelCommas(inner);
      if (values.length != symbols.length) return raw; // surface as-is
      final pairs = <String>[];
      for (var i = 0; i < symbols.length; i++) {
        pairs.add('${symbols[i]} = ${values[i].trim()}');
      }
      return pairs.join(', ');
    } catch (e) {
      _log('linsolve error: $e');
      return 'Error: linsolve failed (system not linear or no unique '
          'solution)';
    }
  }

  /// Split on commas not nested inside parentheses/brackets.
  static List<String> _splitTopLevelCommas(String s) {
    final parts = <String>[];
    var depth = 0, start = 0;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(' || ch == '[') depth++;
      if (ch == ')' || ch == ']') depth--;
      if (ch == ',' && depth == 0) {
        parts.add(s.substring(start, i));
        start = i + 1;
      }
    }
    parts.add(s.substring(start));
    return parts;
  }

  String gcd(String a, String b) => _bridgeCall('gcd', (br) => br.gcd(a, b));

  String lcm(String a, String b) => _bridgeCall('lcm', (br) => br.lcm(a, b));

  /// Symbolic + numerical limit.
  ///
  /// Tier 1 (symbolic): direct substitution via the bridge.
  /// Tier 2 (symbolic): L'Hôpital's rule for 0/0 indeterminate forms.
  /// Tier 3 (numerical): [limitFromAbove], from both sides of a point.
  ///
  /// Pass `oo` / `inf` / `\infty` for +∞; `-oo` / `-inf` for −∞.
  String limit(String expression, String variable, String point) {
    lastResultEvidence = null;
    expression = naturalLogarithms(expression);

    final radical = RealCalculusProofs.quadraticRadicalLimit(expression, variable, point);
    if (radical != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
      return radical;
    }

    if (RealCalculusProofs.squeezedZero(expression, variable, point)) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
      return '0';
    }

    // Tier 1+2: try the symbolic limit engine.
    final nonsmooth = RegExp(r'\b(?:abs|sign|floor|ceil|Piecewise|Heaviside)\s*\(')
        .hasMatch(expression);
    final symbolic = nonsmooth ? null : SymbolicLimit.compute(
      engine: this,
      expression: expression,
      variable: variable,
      point: point,
    );
    if (symbolic != null && !RegExp(
        r'\b(?:Derivative|Subs|undefined|nan|zoo|Error)\b', caseSensitive: false)
        .hasMatch(symbolic.value) &&
        (!RegExp(r'\b(?:oo|inf|infinity)\b', caseSensitive: false).hasMatch(symbolic.value) ||
            RegExp(r'^[+-]?(?:oo|inf|infinity)$', caseSensitive: false).hasMatch(symbolic.value.trim())) &&
        _agreesFarOut(expression, variable, point, symbolic.value)) {
      // Nested evaluations describe intermediate numerator/denominator
      // arithmetic. They are not the provenance of the completed limit.
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.symbolic, ComputationMethod.symbolicEvaluation);
      return symbolic.value;
    }

    lastResultEvidence = null;
    final bridge = _liveBridge;
    final compiled = NumericFallbackEvaluator.compile(expression);
    if (bridge == null && compiled == null) {
      return 'Error: limit requires native library';
    }

    // Tier 3: numerical fallback.
    double evalAt(double x) {
      try {
        if (compiled != null) {
          return compiled.evaluate({variable: x}) ?? double.nan;
        }
        final substituted =
            substitute(expression, variable, _formatReal(x));
        final result = bridge!.evaluate(substituted);
        return _parseReal(result) ?? double.nan;
      } catch (_) {
        return double.nan;
      }
    }

    String found(double v) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.approximate, ComputationMethod.numericFallback);
      return _formatLimit(v);
    }

    final pt = point.trim();
    final sign = _infinitySign(pt);
    if (sign != null) {
      final v = _limitFarOut(expression, variable, sign, evalAt);
      return v == null || v.isNaN
          ? 'Error: no limit found: the values do not settle'
          : found(v);
    }

    final pointValue = NumericFallbackEvaluator.evalNumeric(pt);
    if (pointValue == null) {
      return 'Error: limit point must be a real number or ±oo';
    }
    // As near as the digits of a double allow.
    final unit = pointValue.abs() > 1 ? pointValue.abs() : 1.0;
    final left = limitFromAbove((t) => evalAt(pointValue - t * unit));
    final right = limitFromAbove((t) => evalAt(pointValue + t * unit));
    if (left == null || right == null || (left.isNaN && right.isNaN)) {
      return 'Error: no limit found: the values near $point do not settle';
    }
    // `x*ln(x)` is defined on one side of 0 only.
    if (left.isNaN) return found(right);
    if (right.isNaN) return found(left);
    if (left.isInfinite || right.isInfinite
        ? left != right
        : (left - right).abs() / (1 + left.abs()) > 1e-6) {
      return 'Error: left and right limits differ '
          '(left=${_formatLimit(left)}, right=${_formatLimit(right)})';
    }
    return found(left.isInfinite ? left : (left + right) / 2);
  }

  static const _infinite = {'oo', 'inf', 'infinity', r'\infty', '∞'};

  /// The sign of an infinite [point], or null.
  static int? _infinitySign(String point) {
    final text = point.trim();
    if (_infinite.contains(text)) return 1;
    return text.startsWith('-') && _infinite.contains(text.substring(1).trim())
        ? -1
        : null;
  }

  /// The limit of [f], the values of [expression], at infinity times [sign].
  static double? _limitFarOut(String expression, String variable, int sign,
      double Function(double x) f) {
    final value = limitFromAbove((t) => f(sign / t));
    if (value != null && !value.isNaN) return value;
    // `2^x/3^x`: both are too large for a number long before the quotient
    // has a problem. What comes before that decides.
    final ratio = SymbolicLimit.ratioOf(expression);
    if (ratio == null) return value;
    final over = NumericFallbackEvaluator.compile(ratio.numerator);
    final under = NumericFallbackEvaluator.compile(ratio.denominator);
    bool infinite(CompiledNumericExpression? e, double x) =>
        e?.evaluate({variable: sign * x})?.isInfinite == true;
    bool tooLarge(double x) => infinite(over, x) || infinite(under, x);
    var low = 1.0, high = 1e9;
    if (!infinite(over, high) || !infinite(under, high) || tooLarge(low)) {
      return value;
    }
    while (high - low > 1e-3 * low) {
      final middle = math.sqrt(low * high);
      tooLarge(middle) ? high = middle : low = middle;
    }
    // Even steps out to there.
    return limitFromAbove((t) {
      final part = math.log(0.0617 / t) / math.ln2 / 35;
      return f(sign * low * (0.03 + 0.96 * part));
    });
  }

  /// Whether the values of [expression] go to [limit] at an infinite [point].
  /// Infinity put into `(1 + 1/x)^x` gives 1, and into `sin(x)` anything.
  static bool _agreesFarOut(
      String expression, String variable, String point, String limit) {
    final sign = _infinitySign(point);
    final compiled =
        sign == null ? null : NumericFallbackEvaluator.compile(expression);
    if (compiled == null || compiled.evaluate({variable: sign! * 9.7}) == null) {
      return true;
    }
    final expected = switch (limit.replaceFirst('+', '').trim()) {
      '∞' || 'oo' || 'inf' => double.infinity,
      '-∞' || '-oo' || '-inf' => double.negativeInfinity,
      final text => NumericFallbackEvaluator.evalNumeric(text),
    };
    if (expected == null) return true;
    final value = _limitFarOut(expression, variable, sign,
        (x) => compiled.evaluate({variable: x}) ?? double.nan);
    if (value == null || value.isNaN) return false;
    return expected.isInfinite || value.isInfinite
        ? expected == value
        : (expected - value).abs() <= 1e-6 * (1 + value.abs());
  }

  /// The bridge reads neither `·`, which the steps of a solution are written
  /// with, nor `∞`, which a limit may be.
  static String _plainSigns(String expression) =>
      expression.replaceAll('·', '*').replaceAll('∞', 'oo');

  static String _formatLimit(double v) =>
      v.isInfinite ? (v > 0 ? '∞' : '-∞') : _formatReal(v);

  /// Integration. Two paths:
  ///   - Indefinite (`lower == null && upper == null`): asks the native
  ///     bridge for a symbolic antiderivative. Requires the wrapper to
  ///     export `flutter_symengine_integrate`. Falls back to a clear
  ///     "not available" message if it's missing.
  ///   - Definite: tries the fundamental theorem of calculus via the
  ///     symbolic path (antiderivative evaluated at both bounds, returns
  ///     a clean exact result like `1/3` for `∫₀¹ x² dx`). If symbolic
  ///     integration fails or isn't available, falls back to Simpson's
  ///     rule with 200 subintervals.
  String integrate(String expression, String variable,
      [String? lower, String? upper]) {
    lastResultEvidence = null;
    final bridge = _liveBridge;
    final indefinite = lower == null || upper == null;

    // SymEngine has NO symbolic integration (neither the C API nor the C++
    // core — the wrapper stubs integrate() on every platform). The real
    // integrator is therefore the pure-Dart StepEngine rule walker
    // (manualintegrate-style: power / u-sub / IBP / partial-fractions /
    // trig), which only needs differentiate/simplify/evaluate — all of
    // which work on native (bridge) and partially on web (SymbolicWeb).

    if (indefinite) return _indefinite(expression, variable);

    // Definite integration.
    final improper = ImproperExponentialIntegral.definite(
        expression, variable, lower, upper);
    if (improper != null) {
      if (improper.startsWith('Error')) return improper;
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.exact, ComputationMethod.fundamentalTheorem);
      return improper;
    }
    if (ImproperIntegral.infinity(lower) != 0 ||
        ImproperIntegral.infinity(upper) != 0) {
      return _improper(expression, variable, lower, upper);
    }
    // Endpoint subtraction is valid only across an interval without poles.
    // Cancel exact common factors first: removable holes may still have a
    // convergent improper integral, unlike a genuine rational pole.
    final poles = RationalIntegralDomain.polesWithin(
        expression, variable, lower, upper);
    if (poles != null && poles.isNotEmpty) {
      return 'Error: integration interval contains a divergent pole '
          'at $variable = ${poles.join(', ')}';
    }
    final polynomialPole = RationalIntegralDomain.containsPole(
        expression, variable, lower, upper);
    if (polynomialPole == true) {
      return 'Error: integration interval contains a divergent pole';
    }
    if (poles == null && polynomialPole == null &&
        RationalIntegralDomain.isSupportedQuotient(expression, variable)) {
      return 'Error: cannot certify the rational integration interval domain';
    }
    final elementary = RealCalculusProofs.definite(
        expression, variable, lower, upper);
    if (elementary != null) {
      if (elementary.error != null) return elementary.error!;
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.approximate, ComputationMethod.fundamentalTheorem);
      return _formatReal(elementary.value!);
    }
    // Integrate the exact continuous extension, rather than sampling an
    // original 0/0 hole. Genuine poles were checked before this substitution.
    final integrand =
        RationalIntegralDomain.reducedExpression(expression, variable) ??
            expression;
    // 1. Exact Dart polynomial definite integral.
    final polyDef =
        SymbolicWeb.definiteIntegral(integrand, variable, lower, upper);
    if (polyDef != null) {
      lastResultEvidence = ResultEvidence(
          RegExp(r'^[+-]?\d+(?:/\d+)?$').hasMatch(polyDef.trim())
              ? ResultAccuracy.exact
              : ResultAccuracy.unknown,
          ComputationMethod.polynomialIntegration);
      return polyDef;
    }
    // 2. FTC via a StepEngine antiderivative evaluated at the bounds.
    //    Finite real endpoints use Dart arithmetic to avoid native crashes
    //    evaluating composed logarithm/absolute-value antiderivatives.
    if (bridge != null) {
      final anti = StepEngine.antiderivative(integrand, variable, this);
      if (anti != null) {
        final ftc =
            _definiteFromAntiderivativeString(anti, variable, lower, upper);
        if (ftc != null) {
          lastResultEvidence = const ResultEvidence(
              ResultAccuracy.approximate, ComputationMethod.fundamentalTheorem);
          return ftc;
        }
      }
      // 3. Numerical Simpson fallback.
      return _definiteNumerical(bridge, integrand, variable, lower, upper);
    }
    return 'Error: integrate requires native library';
  }

  /// An integral with an infinite bound.
  String _improper(
      String expression, String variable, String lower, String upper) {
    // Beyond every root of the denominator nothing can happen.
    final edge = RationalIntegralDomain.beyondRoots(expression, variable);
    if (edge != null) {
      String finite(String bound) => switch (ImproperIntegral.infinity(bound)) {
            0 => bound,
            final side => '${side * edge}',
          };
      final poles = RationalIntegralDomain.polesWithin(
          expression, variable, finite(lower), finite(upper));
      if (poles != null && poles.isNotEmpty) {
        return 'Error: integration interval contains a divergent pole '
            'at $variable = ${poles.join(', ')}';
      }
    }
    final anti = _indefinite(expression, variable);
    final found = ImproperIntegral.evaluate(expression, variable, lower, upper,
        antiderivative: anti.startsWith('Error')
            ? null
            : anti.replaceFirst(RegExp(r' \+ C$'), ''));
    lastResultEvidence = null;
    if (found == null || found.error != null) {
      return found?.error ?? ImproperIntegral.undecided;
    }
    lastResultEvidence = const ResultEvidence(
        ResultAccuracy.approximate, ComputationMethod.numericFallback);
    return _formatReal(found.value!);
  }

  /// An antiderivative in the raw form of the rules, `2*log(x) + C`, that the
  /// solver of differential equations takes apart.
  String integrateForOde(String expression, String variable) {
    final raw = _indefinite(expression, variable, tidy: false);
    return raw.startsWith('Error')
        ? _indefinite(expression, variable).replaceAll('ln(', 'log(')
        : raw;
  }

  String _indefinite(String expression, String variable, {bool tidy = true}) {
    // 1. Exact polynomial antiderivative (consistent format, no engine
    //    round-trips) — reliable on every platform.
    final poly = SymbolicWeb.integrate(expression, variable);
    if (poly != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.symbolic, ComputationMethod.polynomialIntegration);
      return '$poly + C';
    }
    // 2. Complete rational-function integrator (roadmap C3): polynomial
    //    part + Hermite-style power reduction + exact log/atan terms
    //    over linear and quadratic irreducible factors. Pure Dart,
    //    exact ℚ arithmetic; uses native FLINT factoring when loaded.
    final rational = RationalIntegrator.integrate(this, expression, variable);
    if (rational != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.symbolic, ComputationMethod.rationalIntegration);
      final shown = tidy
          ? SymbolicCalculus.tidyAntiderivative(rational, expression, variable)
          : null;
      return '${shown ?? rational} + C';
    }
    // Table, parts, substitution; each answer checked by its derivative.
    final textbook = tidy
        ? SymbolicIntegral.integrate(expression, variable,
            rational: (source, x) =>
                RationalIntegrator.integrate(this, source, x))
        : null;
    if (textbook != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.symbolic, ComputationMethod.integrationRules);
      return '$textbook + C';
    }
    // 3. Broad textbook integrator (trig/exp/IBP/u-sub/partial fractions).
    //    Resolves on native; on web it handles only what SymbolicWeb can
    //    back its differentiate/simplify checks with.
    final anti = StepEngine.antiderivative(expression, variable, this);
    if (anti != null) {
      lastResultEvidence = const ResultEvidence(
          ResultAccuracy.symbolic, ComputationMethod.integrationRules);
      return '$anti + C';
    }
    return _liveBridge == null
        ? 'Error: integrate requires native library'
        : 'Error: could not integrate (no matching rule)';
  }

  /// FTC for a known antiderivative string: finite real F(upper) − F(lower).
  /// Returns null on unsupported grammar or nonfinite values so the caller
  /// can fall back to numerical integration.
  String? _definiteFromAntiderivativeString(
      String antiderivative, String variable, String lower, String upper) {
    final difference =
        DefiniteAntiderivative.evaluate(antiderivative, variable, lower, upper);
    return difference == null ? null : _formatReal(difference);
  }

  String _definiteNumerical(SymbolicMathBridge bridge, String expression,
      String variable, String lower, String upper) {
    double? evalNumeric(String expr) {
      final numeric = NumericFallbackEvaluator.evalNumeric(expr);
      if (numeric != null && numeric.isFinite) return numeric;
      try {
        return _parseReal(bridge.evaluate(expr));
      } catch (_) {
        return null;
      }
    }

    final a = evalNumeric(lower);
    final b = evalNumeric(upper);
    if (a == null || b == null) {
      return 'Error: integration bounds must evaluate to numbers';
    }

    final compiled = NumericFallbackEvaluator.compile(expression);
    double fAt(double x) {
      if (compiled != null) {
        final value = compiled.evaluate({variable: x});
        return value != null && value.isFinite ? value : double.nan;
      }
      try {
        final substituted =
            substitute(expression, variable, _formatReal(x));
        return _parseReal(bridge.evaluate(substituted)) ?? double.nan;
      } catch (_) {
        return double.nan;
      }
    }

    final result = simpson(fAt, a, b);
    if (result == null) {
      return 'Error: integrand evaluation failed at some sample point';
    }
    lastResultEvidence = const ResultEvidence(
        ResultAccuracy.approximate, ComputationMethod.simpsonIntegration);
    return _formatReal(result);
  }

  /// Parses a SymEngine result like `5`, `-2.3`, `5 + 0.0*I` into a double.
  /// Returns null if the value isn't (effectively) real.
  static double? _parseReal(String result) {
    var s = result.trim();
    // Strip trailing zero imaginary parts.
    s = s.replaceAll(RegExp(r'\s*\+\s*-?0(\.0*)?\s*\*?\s*I\b'), '');
    s = s.replaceAll(RegExp(r'\bI\b'), '');
    final d = double.tryParse(s);
    if (d == null) return null;
    if (d.isNaN || d.isInfinite) return null;
    return d;
  }

  static String _formatReal(double v) {
    // Integer if very close to one; otherwise compact decimal.
    if ((v - v.roundToDouble()).abs() < 1e-9 && v.abs() < 1e15) {
      return v.round().toString();
    }
    final s = v.toStringAsPrecision(10);
    // Trim trailing zeros after the decimal point.
    return s.contains('.')
        ? s.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '')
        : s;
  }

  SymEngineMatrix? createMatrix(int rows, int cols) {
    final bridge = _liveBridge;
    if (bridge == null) return null;
    try {
      return bridge.createMatrix(rows, cols);
    } catch (e) {
      _log('matrix create error: $e');
      return null;
    }
  }
}
