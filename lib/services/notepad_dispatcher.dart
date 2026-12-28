import '../engine/inequality_solver.dart';
import '../engine/calc/calc_convert.dart' show hasMeaning, mixesTimes;
import '../utils/input_notation.dart' show isPlainComplex, isPolarForm;
import '../utils/spoken_math.dart';
import '../utils/logarithms.dart';
import '../engine/result_evidence.dart';
import 'package:dart_csp/dart_csp.dart';
import '../engine/calc/calc_evaluator.dart';
import '../engine/calculator_engine.dart';
import '../engine/curve_questions.dart';
import '../engine/currency_evaluator.dart';
import '../engine/date_time_evaluator.dart';
import '../engine/notepad_evaluator.dart';
import '../engine/numeric_fallback.dart';
import '../engine/unit_expression.dart';
import '../engine/usual_units.dart';
import '../utils/expression_preprocessing_utils.dart';
import '../utils/latex_conversion_utils.dart';
import '../utils/number_separators.dart';
import 'engine_service.dart';
import 'integral_arguments.dart';
import 'linear_system_arguments.dart';

/// Shared routing/formatting for document evaluation, independent of screen UI.
/// Worker callbacks are injectable so CAS routing is testable without native FFI.
class NotepadDispatcher {
  NotepadDispatcher(
      {required this.formatNumber,
      this.angleMode,
      this.yieldLocalWork = true,
      CalculatorEngine? engine,
      Future<String> Function(String)? evaluateExpression,
      Future<String> Function(EngineOp)? runOperation,
      Future<ComputedResult> Function(EngineOp)? runDetailedOperation,
      Future<ComputedResult> Function(String)? evaluateDetailedExpression})
      : _engine = engine ?? CalculatorEngine(),
        evaluateExpression = evaluateExpression ?? EngineService.evaluateAsync,
        runOperation = runOperation ?? EngineService.runOpAsync,
        runDetailedOperation = runDetailedOperation ??
            (runOperation == null ? EngineService.runOpDetailedAsync : null),
        evaluateDetailedExpression = evaluateDetailedExpression ??
            (evaluateExpression == null
                ? (source) => EngineService.runOpDetailedAsync(
                    EngineOp('evaluate', source))
                : null);
  final CalculatorEngine _engine;
  final String Function(String) formatNumber;
  final CalcAngleMode Function()? angleMode;
  final Future<String> Function(String) evaluateExpression;
  final Future<String> Function(EngineOp) runOperation;
  final Future<ComputedResult> Function(EngineOp)? runDetailedOperation;
  final Future<ComputedResult> Function(String)? evaluateDetailedExpression;

  /// Disable when a batch evaluator already owns cooperative scheduling.
  final bool yieldLocalWork;
  final Stopwatch _localWorkBudget = Stopwatch();

  /// Engine dispatcher injected into [NotepadEvaluator]. Receives a
  /// notepad-preprocessed body (scope names + Ans already
  /// substituted by Phase 2) and returns either a formatted result
  /// string or an `Error: ...` string the evaluator wraps with
  /// [NotepadErrorPrefix.fromEngine].
  ///
  /// Phase 6 wiring:
  ///   - Try [UnitExpressionEvaluator.tryEvaluate] first so
  ///     `5 km + 3 m`, `100 km/h in mph` etc. parse inline, mirroring
  ///     `calculator_screen.dart:745-753`.
  ///   - Otherwise route through `EngineService.evaluateAsync` after
  ///     `preprocessNativeExpression` (same native-format step the
  ///     calculator uses).
  ///   - Pass the resulting string through `AppState.formatNumber`
  ///     so the global `NumberDisplayFormat` setting (decision #19)
  ///     applies consistently — same display semantics as the
  ///     calculator's history rows.
  Future<String> evaluate(String preprocessed) async =>
      (await evaluateDetailed(preprocessed)).value;

  Future<ComputedResult> evaluateDetailed(String preprocessed) async {
    if (preprocessed.trim().isEmpty) return const ComputedResult('', null);

    // `"5:00 (2026-12-26)"`, the time in another city tomorrow
    if (RegExp(r'^\s*"([^"]*)"\s*$').firstMatch(preprocessed) case final text?) {
      return ComputedResult(text[1]!, null);
    }

    // Calendar operators depend on whitespace that LaTeX normalization
    // removes. Recognize them before interpreting digit/minus-only input.
    final calendar = DateTimeEvaluator.tryEvaluate(preprocessed);
    if (calendar != null) {
      return ComputedResult(
          calendar,
          const ResultEvidence(
              ResultAccuracy.unknown, ComputationMethod.calendar));
    }

    final numbers = readNumbers(preprocessed);
    if (numbers.problem case final String problem) {
      return ComputedResult('Error: $problem', null);
    }
    preprocessed = numbers.text;

    final integerSum = _smallIntegerSum(preprocessed);
    if (integerSum != null) {
      // Bound main-thread work while avoiding a browser timer per cheap row.
      // The budget includes scope construction between dispatcher calls.
      if (yieldLocalWork &&
          (!_localWorkBudget.isRunning ||
              _localWorkBudget.elapsedMilliseconds >= 8)) {
        await Future<void>.delayed(Duration.zero);
        _localWorkBudget
          ..reset()
          ..start();
      }
      return ComputedResult(
          formatNumber(integerSum),
          const ResultEvidence(
              ResultAccuracy.exact, ComputationMethod.integerArithmetic));
    }

    // LaTeX-friendly input — convert `x^{3}`, `\cdot`, `\frac{a}{b}`,
    // etc. into engine syntax. The calculator screen runs the same
    // pass before evaluating; without it, anyone pasting or typing
    // LaTeX (e.g. `diff(x^{3} - 4\cdot x + 7, x)`) gets a parse
    // failure that SymEngine can't recover from.
    // Also collapse whitespace between a function name and its
    // `(` so `solve (x, y)` matches the CAS dispatch the same as
    // `solve(x, y)`.
    final normalized = _normalize(preprocessed);
    // Preserve spaces in selected calendar branches. Only the condition needs
    // math normalization before folding; normalize the chosen branch afterward.
    final rawCall = preprocessed
        .trim()
        .replaceAllMapped(RegExp(r'\b([a-zA-Z/]+)\s+\('), (m) => '${m[1]}(');
    final ifFolded = await ExpressionPreprocessingUtils.tryFoldIfConditional(
      rawCall.startsWith('if(') ? rawCall : normalized,
      evaluateExpression,
      preprocessCondition: rawCall.startsWith('if(') ? _normalize : null,
    );
    if (ifFolded != null) {
      final calendarBranch = DateTimeEvaluator.tryEvaluate(ifFolded);
      if (calendarBranch != null) {
        return ComputedResult(
            calendarBranch,
            const ResultEvidence(
                ResultAccuracy.unknown, ComputationMethod.calendar));
      }
    }
    var preNative = ifFolded == null ? normalized : _normalize(ifFolded);

    // Round 91 (P6): precision-arc top-level calls — `pi(100)`,
    // `factorint(360)`, `isprime(2027)`, etc. Runs before the unit
    // evaluator since `e(50)` would tokenize as the symbol `e`
    // followed by `(50)` and unit eval would refuse it. Also
    // before the CAS dispatcher since `factorint` isn't a CAS
    // function name. Bypasses SymEngine entirely.
    final precisionResult = _engine.tryEvaluatePrecisionCall(preNative);
    if (precisionResult != null) {
      if (precisionResult.startsWith('Error')) {
        // Without the native library `besselj(0, 1)` still has an answer.
        final own = ExtendedCalculator.evaluate(preNative);
        if (!own.isError) {
          return ComputedResult(formatNumber(own.text), own.evidence);
        }
      }
      return ComputedResult(formatNumber(precisionResult), null);
    }

    // Notepad V2: date/time arithmetic.
    final dateResult = DateTimeEvaluator.tryEvaluate(preNative);
    if (dateResult != null) {
      return ComputedResult(
          dateResult,
          const ResultEvidence(
              ResultAccuracy.unknown, ComputationMethod.calendar));
    }

    // Notepad V2 Tier C: currency conversion.
    final currencyResult = CurrencyEvaluator.tryEvaluate(preNative);
    if (currencyResult != null) return ComputedResult(currencyResult, null);

    // Try the unit evaluator first against the LaTeX-stripped
    // body and again without the parens around a quantity — Phase 2's Ans
    // substitution wraps the previous-line result in parens (so
    // `Ans + 1` binds correctly for arithmetic), but the unit
    // tokenizer doesn't grok parens (PLAN V6 deferred), so
    // `(8 km) in miles` would otherwise fail. Those of `(1.8 m)^2` and
    // `(3 km + 200 m) * 2` have a meaning and are left to the calculator.
    final times = mixesTimes(preNative);
    var unitResult =
        times ? null : UnitExpressionEvaluator.tryEvaluate(preNative);
    if (unitResult == null && !times && preNative.contains('(')) {
      final stripped = preNative.replaceAllMapped(
          RegExp(r'(?<![\w)])\(\s*([\d.]+(?:[eE][+-]?\d+)?[^-+*/()=<>,]*)\)(?!\s*[\^²³!(\d])'),
          // `(2) kPa` is a stored number with a unit.
          (m) => RegExp(r'^\s*[A-Za-zµ°]').hasMatch(preNative.substring(m.end)) &&
                  double.tryParse(m[1]!.trim()) == null
              ? m[0]!
              : m[1]!);
      if (!stripped.contains('(')) {
        unitResult = UnitExpressionEvaluator.tryEvaluate(stripped);
      }
    }
    // An angle comes back as a number without a unit and with few digits.
    if (unitResult != null &&
        unitResult.endsWith(' ') &&
        RegExp(r'°|\bdeg').hasMatch(preNative)) {
      unitResult = null;
    }
    // Everything the unit route cannot read: constants with units, statistics,
    // number bases, `where`, `to` conversions, …
    final extended = unitResult == null || unitResult.startsWith('Error')
        ? ExtendedCalculator.tryEvaluate(ifFolded ?? preprocessed,
            scope: CalcScope(angleMode: angleMode?.call() ?? CalcAngleMode.radians))
        : null;
    if (extended != null && (unitResult == null || !extended.isError)) {
      return ComputedResult(
          formatNumber(rateAsTyped(preNative, extended.text) ?? extended.text),
          extended.evidence);
    }
    // `[3, 5, 8, 1]`, also times two
    if (unitResult == null && preNative.contains('[')) {
      final list = ExtendedCalculator.listOf(ifFolded ?? preprocessed);
      if (list != null) return ComputedResult(list, null);
    }
    if (unitResult != null) {
      return ComputedResult(
          formatNumber(inUsualUnit(preNative, unitResult)),
          const ResultEvidence(
              ResultAccuracy.unknown, ComputationMethod.unitConversion));
    }

    final strange = unknownWords(
        preNative, (w) => hasMeaning(w) || kReservedNotepadNames.contains(w));
    if (strange.isNotEmpty) {
      return ComputedResult('Error: unknown words: ${strange.join(', ')}', null);
    }
    if (numbersSideBySide(preNative) case (final a, final b)) {
      return ComputedResult('Error: no operator between $a and $b', null);
    }
    // A line that ends in a sign is still being typed.
    if (operatorProblem(preNative) case final problem?
        when !problem.startsWith('nothing after')) {
      return ComputedResult('Error: $problem', null);
    }
    preNative = readImaginary(preNative);

    // CAS function calls — route to the dedicated specialized
    // handlers in the worker isolate (engine_service.dart's
    // `runOpAsync`) rather than the generic evaluate. Mirrors the
    // calculator's dispatch table at calculator_screen.dart:756-795
    // so `diff(x^3, x)`, `integrate(x^2, x)`, `solve(2x+3, x)`,
    // `factor(x^2-1)`, `expand((x+1)^2)`, `simplify(...)`,
    // `limit(...)` all produce the same result the calculator would.
    final casResult = await _maybeDispatchCas(preNative);
    if (casResult != null) return casResult;

    final native =
        ExpressionPreprocessingUtils.preprocessNativeExpression(preNative);

    // If preprocessing already produced a bare integer literal
    // (typical case: `100!` → 158-digit BigInt string), don't
    // round-trip through SymEngine — the parser converts integers
    // past ~15 digits to RealDouble and returns scientific notation.
    // Return the literal as-is; exact-integer-mode display picks it
    // up via the digit-count guard in `AppState.formatNumber`.
    if (RegExp(r'^[+-]?\d+$').hasMatch(native.trim())) {
      return ComputedResult(
          formatNumber(native.trim()),
          const ResultEvidence(
              ResultAccuracy.exact, ComputationMethod.integerArithmetic));
    }

    try {
      final computed = evaluateDetailedExpression != null
          ? await evaluateDetailedExpression!(native)
          : ComputedResult(await evaluateExpression(native), null);
      final raw = computed.value;
      if (raw.startsWith('Error')) return computed;
      if (isPolarForm(raw)) {
        final own = ExtendedCalculator.evaluate(preNative);
        if (!own.isError && isPlainComplex(own.text)) {
          return ComputedResult(formatNumber(own.text), own.evidence);
        }
      }
      var normalized = ExpressionPreprocessingUtils.normalizeBooleanResult(
          ExpressionPreprocessingUtils.normalizeComplexResult(raw));
      // normalizeComplexResult inserts spaces around `-` for binary
      // operands, but for a unary-minus result like `-5` that turns
      // it into `- 5` which `double.tryParse` can't read — and
      // `formatNumber` then silently bails, so the NumberDisplayFormat
      // setting goes ignored on negative results. Compact a leading
      // "- " back into "-" before formatting.
      if (normalized.startsWith('- ') &&
          normalized.length > 2 &&
          (normalized[2] == '.' ||
              (normalized.codeUnitAt(2) >= 0x30 &&
                  normalized.codeUnitAt(2) <= 0x39))) {
        normalized = '-${normalized.substring(2)}';
      }
      return ComputedResult(formatNumber(normalized), computed.evidence);
    } on EngineCancelled {
      return const ComputedResult('Error: cancelled', null);
    } catch (e) {
      return ComputedResult('Error: $e', null);
    }
  }

  static String _normalize(String source) {
    final text = readLogarithms(LatexConversionUtils.fromLatex(source))
        .replaceAll(RegExp(r'\bpi\s+(?=\()'), 'pi*')
        .replaceAllMapped(
            RegExp(r'\b([a-zA-Z/]+)\s+\('), (m) => '${m[1]}(');
    // The limits in `solvewithin(…, x > 0)` stay as they are.
    return readCurveCall(text, (_) => 'x') != null ||
            InequalitySolver.isOpen(text) ||
            RegExp(r'^\s*solve\s*\(').hasMatch(text)
        ? text
        : ExpressionPreprocessingUtils.preprocessLogicalOperators(text);
  }

  /// Reuse the numeric parser only where IEEE doubles are provably exact.
  /// At most 40 operands fit in 80 characters; each is <= 2^31 - 1.
  /// Addition/subtraction intermediate results therefore stay well below 2^53.
  /// All other arithmetic continues through the existing engine dispatcher.
  static String? _smallIntegerSum(String source) {
    if (source.length > 80 ||
        !RegExp(r'^[\d\s()+-]+$').hasMatch(source) ||
        RegExp(r'\d\s+\d|\)\s*[\d(]|\d\s*\(').hasMatch(source)) {
      return null;
    }
    for (final token in RegExp(r'\d+').allMatches(source)) {
      final value = int.tryParse(token.group(0)!);
      if (value == null || value > 2147483647) return null;
    }
    final value = NumericFallbackEvaluator.evalNumeric(source);
    if (value == null || !value.isFinite) return null;
    return value.toInt().toString();
  }

  /// FlatZinc dispatcher for `fzn:` lines (Round E.4). Calls
  /// dart_csp's FlatZinc frontend directly. The returned
  /// [NotepadFlatZincResult.formatted] is the standard FlatZinc
  /// output (suitable for the result-column render) and the
  /// scalar bindings populate `cachedExports` so downstream
  /// notepad lines can reference the solved values by name.
  Future<NotepadFlatZincResult> solveFlatZinc(String source) async {
    final formatted = await FlatZinc.solve(source);
    return NotepadFlatZincResult(
      formatted: formatted,
      scalarBindings: parseFlatZincScalarOutputs(formatted),
    );
  }

  /// Detect a single CAS function call like `diff(x^3, x)` or
  /// `integrate(sin(x), x)` and route it to the corresponding
  /// `runOperation(EngineOp(...))` path. Returns null
  /// when [src] isn't a recognized CAS function so the dispatcher
  /// can fall through to generic `evaluate`. Mirrors the dispatch
  /// table in `calculator_screen.dart:756-795`.
  /// With [plain] the result is for the next calculation and not for the page.
  Future<ComputedResult?> _maybeDispatchCas(String src,
      {bool plain = false}) async {
    final trimmed = src.trim();
    EngineOp? op;
    String? number;

    if (_isCasCall(trimmed, 'diff') || _isCasCall(trimmed, 'd/dx')) {
      final args = parseDifferentiationArguments(trimmed);
      if (args == null) {
        return const ComputedResult('Error: invalid differentiation arguments', null);
      }
      op = EngineOp('differentiate', _native(args[0]), args[1].trim(),
          args.length > 2 ? args[2] : null);
    } else if (_isCasCall(trimmed, 'integrate')) {
      final args = parseIntegralArguments(trimmed);
      if (args == null) {
        return const ComputedResult('Error: invalid integrate arguments', null);
      }
      op = EngineOp(
        'integrate',
        _native(args[0]),
        args[1].trim(),
        args.length > 2 ? args[2].trim() : null,
        args.length > 3 ? args[3].trim() : null,
      );
    } else if (_isCasCall(trimmed, 'solve')) {
      final args = _splitCasArgs(trimmed);
      if (args.isEmpty || args.length > 2) return null;
      final explicit = args.length == 2 ? parseSolveArguments(trimmed) : null;
      if (args.length == 2 && explicit == null) {
        return const ComputedResult('Error: invalid solve arguments', null);
      }
      if (explicit != null) {
        op = EngineOp('solve', _native(explicit[0]), explicit[1]);
      } else {
        var equation = args[0].trim();
        final variable = ExpressionPreprocessingUtils.detectVariable(equation);
        // One-argument solve retains its existing variable inference and
        // equation folding; explicit declarations use the shared parser above.
        if (equation.contains('=') &&
            !InequalitySolver.looksLikeInequality(equation)) {
          final eqParts = equation.split('=');
          if (eqParts.length == 2) {
            final leftSide = eqParts[0].trim();
            final rightSide = eqParts[1].trim();
            equation = rightSide == '0' || rightSide.isEmpty
                ? leftSide
                : '$leftSide - ($rightSide)';
          }
        }
        op = EngineOp('solve', _native(equation), variable);
      }
    } else if (InequalitySolver.isOpen(trimmed)) {
      // `x^2 - 4 > 0`, `2 < x + 1 < 7`
      op = EngineOp('solve', _native(trimmed),
          ExpressionPreprocessingUtils.detectVariable(trimmed));
    } else if (_equation.firstMatch(trimmed) case final equation?
        when !trimmed.startsWith('"') &&
            !trimmed.startsWith('implicitdiff(')) {
      // `2x + 3 = 11` asks for x; without a letter it is right or wrong.
      return _hasLetter.hasMatch(trimmed) || _hasName(trimmed)
          ? await _maybeDispatchCas('solve($trimmed)', plain: plain)
          : ComputedResult(
              await evaluateExpression(
                  'Eq(${_native(equation[1]!)}, ${_native(equation[2]!)})'),
              null);
    } else if (_isCasCall(trimmed, 'limit')) {
      final args = _splitCasArgs(trimmed);
      if (args.length != 3) return null;
      op = EngineOp('limit', _native(args[0]), args[1].trim(), args[2].trim());
    } else if (_isCasCall(trimmed, 'series') || _isCasCall(trimmed, 'taylor')) {
      final args = parseSeriesArguments(trimmed);
      if (args == null) {
        return const ComputedResult('Error: invalid series arguments', null);
      }
      final order = parseSeriesOrder(args[3]);
      if (order == null) {
        return const ComputedResult('Error: series order must be an integer in 1..64', null);
      }
      op = EngineOp('series', _native(args[0]), args[1], args[2], '$order');
    } else if (_isCasCall(trimmed, 'factor')) {
      final args = _splitCasArgs(trimmed);
      if (args.length != 1) return null;
      op = EngineOp('factor', _native(args[0]));
    } else if (_isCasCall(trimmed, 'apart')) {
      final args = _splitCasArgs(trimmed);
      if (args.isEmpty || args.length > 2) return null;
      op = EngineOp(
          'apart',
          _native(args[0]),
          args.length == 2
              ? args[1].trim()
              : ExpressionPreprocessingUtils.detectVariable(args[0]));
    } else if (readCurveCall(trimmed, ExpressionPreprocessingUtils.detectVariable)
        case final asked?) {
      op = EngineOp('curve', _native(asked.function), asked.what,
          asked.variable, asked.at);
    } else if (_isCasCall(trimmed, 'dsolve')) {
      op = EngineOp('dsolve', trimmed.substring(7, trimmed.length - 1));
    } else if (_isCasCall(trimmed, 'expand')) {
      final args = _splitCasArgs(trimmed);
      if (args.length != 1) return null;
      op = EngineOp('expand', _native(args[0]));
    } else if (_isCasCall(trimmed, 'simplify')) {
      final args = _splitCasArgs(trimmed);
      if (args.length != 1) return null;
      op = EngineOp('simplify', _native(args[0]));
    }

    if (_isCasCall(trimmed, 'subst')) {
      final args = _splitCasArgs(trimmed);
      if (args.length != 3) return null;
      final inner = await _maybeDispatchCas(args[0], plain: true);
      if (inner != null && inner.value.startsWith('Error')) return inner;
      final put = _native(expandSubstitutions(
          'subst(${inner?.value ?? args[0]}, ${args[1]}, ${args[2]})'));
      number = put;
      op = EngineOp('simplify', put);
    }

    if (_isCasCall(trimmed, 'linsolve')) {
      final args = parseLinearSystemArguments(trimmed);
      if (args == null) {
        return const ComputedResult(
            'Error: linsolve([eq1,eq2],[x,y]) or linsolve(eq1;eq2,x,y) expected',
            null);
      }
      op = EngineOp('linsolve', args.equations.map(_native).join('; '),
          args.symbols.join(', '));
    }

    if (op == null) return null;
    try {
      final computed = runDetailedOperation != null
          ? await runDetailedOperation!(op)
          : ComputedResult(await runOperation(op), null);
      final raw = computed.value;
      // `derivative of sin(x)^2 at x = 1` needs no algebra once x is put in.
      if (raw.startsWith('Error') &&
          number != null &&
          !_hasLetter.hasMatch(number) &&
          !_hasName(number)) {
        final value = await evaluateExpression(number);
        if (!value.startsWith('Error')) {
          return ComputedResult(plain ? value : formatNumber(value), null);
        }
      }
      if (plain || raw.startsWith('Error')) return computed;
      final normalized =
          ExpressionPreprocessingUtils.normalizeComplexResult(raw);
      return ComputedResult(formatNumber(normalized), computed.evidence);
    } on EngineCancelled {
      return const ComputedResult('Error: cancelled', null);
    } catch (e) {
      return ComputedResult('Error: $e', null);
    }
  }

  static final _equation = RegExp(r'^([^=<>!:,;]+)=([^=<>!:,;]+)$');
  static final _hasLetter =
      RegExp(r'(?<![A-Za-z_])(?![eEIi](?![A-Za-z_]))[A-Za-z](?![A-Za-z_\d(])');

  /// `width * 2 = 8` has a name nobody has defined.
  static bool _hasName(String text) => RegExp(r'[A-Za-z_]\w+(?!\w|\s*\()')
      .allMatches(text)
      .any((m) => !ExpressionPreprocessingUtils.isReservedName(m[0]!));

  bool _isCasCall(String src, String name) {
    return src.startsWith('$name(') && src.endsWith(')');
  }

  /// Comma-split with paren/bracket-depth awareness so
  /// `integrate(f(x), x)` splits into `[f(x), x]` rather than
  /// `[f(x, x)]`.
  List<String> _splitCasArgs(String src) {
    final open = src.indexOf('(');
    if (open < 0) return const [];
    final body = src.substring(open + 1, src.length - 1);
    final out = <String>[];
    var depth = 0;
    var start = 0;
    for (var i = 0; i < body.length; i++) {
      final ch = body[i];
      if (ch == '(' || ch == '[') {
        depth++;
      } else if (ch == ')' || ch == ']') {
        depth--;
      } else if (ch == ',' && depth == 0) {
        out.add(body.substring(start, i));
        start = i + 1;
      }
    }
    if (start <= body.length) {
      out.add(body.substring(start));
    }
    return out;
  }

  String _native(String s) =>
      ExpressionPreprocessingUtils.preprocessNativeExpression(s);
}
