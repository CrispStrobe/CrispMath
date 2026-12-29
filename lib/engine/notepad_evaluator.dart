import '../utils/brackets.dart';
import 'dart:math' as math;

import 'calc/calc_functions.dart' show calcFunctions;
import 'calc/calc_convert.dart' show hasMeaning;
import 'calc/calc_units.dart' show CalcUnits;
import 'currency_evaluator.dart';
import 'date_time_evaluator.dart';
import '../utils/logarithms.dart';
import 'result_evidence.dart';
// lib/engine/notepad_evaluator.dart
//
// Per-line classification + document-scope construction + scope
// substitution for the Notepad surface (Phase 2 of the notepad V1
// implementation plan).
//
// Pure Dart — no engine bridge. Phase 3 layers a dependency graph
// + `EngineService` dispatch on top of these primitives; Phase 6
// wires the `use` directive's resolved imports to AppState's
// global namespaces.

import 'notepad.dart';
import 'notepad_plot.dart';
import 'notepad_references.dart';
import 'matrix_operation_names.dart';
import 'numeric_fallback.dart';
import 'unit_expression.dart';
import 'symbolic_expr.dart';
import '../services/linear_system_arguments.dart';
import '../utils/input_notation.dart';
import '../utils/local_words.dart' show isUnitWord;
import '../utils/number_separators.dart' show readBareList, readLocalNumbers;
import '../utils/written_names.dart';
import 'curve_questions.dart';
import 'plot_request.dart';
import '../utils/spoken_math.dart' show factorBefore, plainValues, spellOutPi, withPercentages, withoutRemarks, withoutTermLabels;
import '../services/integral_arguments.dart';

part 'notepad_syntax.dart';
part 'notepad_totals.dart';

bool _isResultReferenceKind(ParsedNotepadLine parsed) =>
    parsed.kind == NotepadLineKind.expression ||
    parsed.kind == NotepadLineKind.aggregate ||
    (parsed.kind == NotepadLineKind.assignment && !parsed.isFunction);

/// Whether this row currently offers an ordinary mathematical result for reuse.
/// Function definitions remain callable by name; plots and solver reports are
/// displays, rather than expressions to inject into another calculation.
bool canReferenceNotepadLine(NotepadLine line) {
  final value = line.cachedResult;
  return line.id.isNotEmpty &&
      _isResultReferenceKind(classifyNotepadLine(line.source,
          lineIndex: 0, firstCodeLineIndex: 0)) &&
      line.cachedError == null &&
      value != null &&
      value.trim().isNotEmpty &&
      !value.startsWith(PlotSpec.prefix) &&
      !value.startsWith('Error');
}

Iterable<String> _resultReferenceSources(ParsedNotepadLine parsed) sync* {
  if (parsed.kind == NotepadLineKind.expression ||
      parsed.kind == NotepadLineKind.assignment ||
      parsed.kind == NotepadLineKind.plot) {
    yield parsed.body ?? '';
    if (parsed.kind == NotepadLineKind.plot) yield* parsed.imports;
  }
}

/// Per-document dependency graph keyed by line index.
/// `graph[i]` = set of line indices that line `i` depends on.
///
/// Built by mapping each in-scope name back to the line that
/// produced it (assignment name → its line; `lineN` alias → line
/// at index N-1). External-scope names (from `use` imports) are
/// not in the graph since they aren't doc-internal nodes.
///
/// Blank, comment, and `useDirective` lines have empty dependency
/// sets and never appear as targets of another line's edge.
class NotepadDependencyGraph {
  /// Edges keyed by source: `dependsOn[i]` = lines `i` depends on.
  final Map<int, Set<int>> dependsOn;

  /// Reverse edges keyed by target: `dependents[i]` = lines that
  /// depend on `i`. Used for downstream-only invalidation.
  final Map<int, Set<int>> dependents;

  /// The lines as they are meant in their note, by index.
  final Map<int, ParsedNotepadLine> lines;

  /// What [lines] were read from.
  final List<String> sources;

  /// Items of a total in a formula, `10% of total`: one that fails is left
  /// out, as in a line that shows the total.
  final Map<int, Set<int>> items;

  /// Totals that the formula of a line asks for.
  final Map<int, Set<String>> totals;

  const NotepadDependencyGraph({
    required this.dependsOn,
    required this.dependents,
    this.lines = const {},
    this.sources = const [],
    this.items = const {},
    this.totals = const {},
  });
}

NotepadDependencyGraph buildDependencyGraph(
  NotepadDocument doc, {
  Map<String, String> externalScope = const {},
}) {
  // Map each in-doc scope name to the line index that produced it.
  // Both the auto-alias and the explicit name (for assignments)
  // point at the same line, so a reference to either flows the
  // same edge.
  final nameToLine = <String, int>{};
  final lineIds = <String, List<int>>{};
  final note = _readNote(doc, externalScope.keys.toSet());
  final parsedLines = note.lines;
  final items = <int, Set<int>>{};
  for (var i = 0; i < doc.lines.length; i++) {
    (lineIds[doc.lines[i].id] ??= <int>[]).add(i);
    final parsed = parsedLines[i]!;
    switch (parsed.kind) {
      case NotepadLineKind.assignment:
        nameToLine[parsed.name!] = i;
        nameToLine['line${i + 1}'] = i;
        break;
      case NotepadLineKind.aggregate:
      case NotepadLineKind.expression:
        nameToLine['line${i + 1}'] = i;
        break;
      case NotepadLineKind.flatzinc:
        nameToLine['line${i + 1}'] = i;
        // Statically extract output_var names from the FlatZinc
        // source so downstream refs route correctly even before
        // the line has been evaluated for the first time.
        for (final name in flatzincOutputVarsIn(parsed.body ?? '')) {
          nameToLine[name] = i;
        }
        break;
      case NotepadLineKind.blank:
      case NotepadLineKind.comment:
      case NotepadLineKind.useDirective:
      case NotepadLineKind.heading:
      case NotepadLineKind.divider:
      case NotepadLineKind.plot:
        break;
    }
  }

  // External-scope names take precedence on lookup, but they aren't
  // in-doc nodes — references to them produce no graph edges.
  final inDocScopeKeys = nameToLine.keys.toSet();

  final dependsOn = <int, Set<int>>{
    for (var i = 0; i < doc.lines.length; i++) i: <int>{},
  };
  final dependents = <int, Set<int>>{
    for (var i = 0; i < doc.lines.length; i++) i: <int>{},
  };

  for (var i = 0; i < doc.lines.length; i++) {
    final parsed = parsedLines[i]!;
    void addDependency(int target) {
      dependsOn[i]!.add(target);
      dependents[target]!.add(i);
    }

    // Stable result identities are independent of scalar scope and row order.
    // Missing or ambiguous targets are diagnosed during preprocessing; never
    // choose one of several imported rows with the same identity.
    for (final source in _resultReferenceSources(parsed)) {
      for (final reference in resultReferencesIn(source)) {
        final targets = lineIds[reference.lineId];
        if (targets?.length == 1) addDependency(targets!.single);
      }
    }

    // These inputs are implicit in preprocessing and aggregate evaluation;
    // omitting them leaves stale answers after an incremental edit.
    final asked = parsed.kind == NotepadLineKind.aggregate
        ? {parsed.name!}
        : note.totals[i] ?? const <String>{};
    if (asked.isNotEmpty) {
      final start = asked.contains('total') ? 0 : _groupStart(parsedLines, i);
      for (var prior = start; prior < i; prior++) {
        if (!_isAnswer(parsedLines[prior]!)) continue;
        addDependency(prior);
        if (parsed.kind != NotepadLineKind.aggregate) {
          (items[i] ??= {}).add(prior);
        }
      }
    }
    if (parsed.kind != NotepadLineKind.aggregate &&
        parsed.kind != NotepadLineKind.flatzinc &&
        (_ansPattern.hasMatch(_maskResultReferenceTokens(parsed.body ?? '')) ||
            (parsed.kind == NotepadLineKind.plot &&
                parsed.imports.any((source) =>
                    _ansPattern.hasMatch(_maskResultReferenceTokens(source)))))) {
      for (var prior = i - 1; prior >= 0; prior--) {
        if (_isAnswerKind(parsedLines[prior]!.kind)) {
          addDependency(prior);
          break;
        }
      }
    }
    final refs = {
      ...dependenciesOfLine(parsed, inDocScopeKeys),
      ...?note.rates[i],
    };
    for (final name in refs) {
      // Ignore external-scope names (they have no in-doc node).
      if (externalScope.containsKey(name) && !inDocScopeKeys.contains(name)) {
        continue;
      }
      final target = nameToLine[name];
      if (target == null) continue;
      // A scalar named sec must not become a dependency of builtin sec(x).
      // A real local sec(t) definition still owns its call and its dependency.
      if (kKnownFunctions.containsKey(name) &&
          !parsedLines[target]!.isFunction &&
          !dependenciesOfLine(parsed, {name}, excludeKnownCallees: true)
              .contains(name)) {
        continue;
      }
      // A line referencing itself by its own auto-alias / name is
      // a self-loop. Surface it as a one-element cycle.
      dependsOn[i]!.add(target);
      dependents[target]!.add(i);
      items[i]?.remove(target);
    }
  }

  return NotepadDependencyGraph(
    dependsOn: dependsOn,
    dependents: dependents,
    lines: parsedLines,
    sources: [for (final line in doc.lines) line.source],
    items: items,
    totals: note.totals,
  );
}

/// Kahn's algorithm in pure functional form. Returns the line
/// indices in dependency order (every line appears after all the
/// lines it depends on). Lines that are part of a cycle are
/// excluded from the result — the caller pairs this with
/// [findCycleParticipants] to error those lines instead.
List<int> kahnTopologicalOrder(NotepadDependencyGraph graph) {
  final remainingDeps = {
    for (final entry in graph.dependsOn.entries)
      entry.key: Set<int>.from(entry.value),
  };
  final queue = <int>[
    for (final entry in remainingDeps.entries)
      if (entry.value.isEmpty) entry.key,
  ]..sort();
  final order = <int>[];
  var cursor = 0;
  while (cursor < queue.length) {
    final node = queue[cursor++];
    order.add(node);
    final children = graph.dependents[node] ?? const <int>{};
    final newlyReady = <int>[];
    for (final child in children) {
      remainingDeps[child]!.remove(node);
      if (remainingDeps[child]!.isEmpty) newlyReady.add(child);
    }
    newlyReady.sort();
    queue.addAll(newlyReady);
  }
  return order;
}

/// Indices of every line that is part of any cycle (including
/// self-loops). Computed as the complement of [kahnTopologicalOrder]:
/// anything Kahn can't drain is on a cycle.
Set<int> findCycleParticipants(NotepadDependencyGraph graph) {
  final ordered = kahnTopologicalOrder(graph).toSet();
  return {
    for (final i in graph.dependsOn.keys)
      if (!ordered.contains(i)) i,
  };
}

/// Transitive closure of [start]'s dependents in [graph], inclusive.
/// Used by `evaluateFrom` to limit recompute work to the subgraph
/// rooted at the edited line.
Set<int> downstreamFrom(int start, NotepadDependencyGraph graph) {
  final out = <int>{start};
  final stack = <int>[start];
  while (stack.isNotEmpty) {
    final node = stack.removeLast();
    for (final child in graph.dependents[node] ?? const <int>{}) {
      if (out.add(child)) stack.add(child);
    }
  }
  return out;
}

/// Resolve one plot from source, never from its possibly stale result cache.
/// Inline plots and linked graph slots share this path so both use the same
/// worksheet function captures, scalar bindings and numeric interval.
NotepadPlotResolution resolveNotepadPlot(
  NotepadDocument doc,
  int lineIndex, {
  Map<String, String> externalScope = const {},
}) {
  final first = firstCodeLineIndexOf(doc);
  final parsed = classifyNotepadLine(pageSource(doc, doc.lines[lineIndex].source),
      lineIndex: lineIndex, firstCodeLineIndex: first);
  if (parsed.kind != NotepadLineKind.plot) {
    throw const FormatException('Choose a plot line.');
  }
  final variable = parsed.name ?? 'x';
  if (!_identifierRegex.hasMatch(variable) ||
      kReservedNotepadNames.contains(variable)) {
    throw const FormatException('Use a variable name for the plot coordinate.');
  }
  if (parsed.imports.length != 2) {
    throw const FormatException('Provide both plot limits.');
  }

  final scope = buildNotepadScope(doc, externalScope: externalScope);
  final definitions = <String, ParsedNotepadLine>{};
  final owners = <String, NotepadLine>{};
  // Only the effective definition owns a name. An older failed definition
  // must not erase a later valid binding; a failed latest definition must not
  // silently fall back to an older value or an imported value of that name.
  for (var i = 0; i < doc.lines.length; i++) {
    final other = doc.lines[i];
    final source = classifyNotepadLine(pageSource(doc, other.source),
        lineIndex: i, firstCodeLineIndex: first);
    if (other.cachedError != null) scope.remove('line${i + 1}');
    if (source.kind != NotepadLineKind.assignment) continue;
    definitions[source.name!] = source;
    owners[source.name!] = other;
  }
  for (final owner in owners.entries) {
    if (owner.value.cachedError != null || owner.value.cachedResult == null) {
      scope.remove(owner.key);
    }
  }
  scope.remove('line${lineIndex + 1}');

  String bind(String source, {bool coordinate = false}) {
    final bindings = Map<String, String>.of(scope);
    if (coordinate) bindings.remove(variable);
    return preprocessNotepadLine(ParsedNotepadLine.expression(source),
        doc: doc, lineIndex: lineIndex, scope: bindings,
        externalScope: externalScope)!;
  }

  void validate(String source, {bool coordinate = false}) {
    final diagnosis = SymbolicExpressionEvaluator.diagnose(source);
    final error = engineErrorForDiagnosis(diagnosis);
    if (diagnosis.isIncomplete) {
      throw const FormatException('Complete the plot expression and limits.');
    }
    if (error != null) {
      throw FormatException(error.replaceFirst('Error: ', ''));
    }
    // Recognized callees are not scalar dependencies. Check each occurrence:
    // sec(x) is valid, while sec(x) + sec still needs a value for the latter.
    // Unknown calls remain errors above and are never silently exempted here.
    final missing = _unboundIdentifierWords(source,
            includeOutputVariables: true, excludeKnownCallees: true)
        .where((name) =>
            !(coordinate && name == variable) &&
            !kReservedNotepadNames.contains(name))
        .toList();
    if (missing.isNotEmpty) {
      throw FormatException(
          'Define ${missing.first} in this document or import it with use.');
    }
  }

  final expression = [
    for (final curve in (parsed.body ?? '').split(';'))
      bind(curve.trim(), coordinate: true),
  ]..forEach((curve) => validate(curve, coordinate: true));
  double limit(String source) {
    final bound = bind(source);
    validate(bound);
    final value = NumericFallbackEvaluator.evalNumeric(bound);
    if (value == null || !value.isFinite) {
      throw const FormatException('Plot limits must be finite real numbers.');
    }
    return value;
  }

  final spec = PlotSpec(
      expression: expression.join('; '),
      variable: variable,
      lo: limit(parsed.imports[0]),
      hi: limit(parsed.imports[1]));
  if (!spec.isValid) {
    throw const FormatException(
        'Use increasing plot limits between -1e12 and 1e12, with a range of at least 1e-9.');
  }

  // Retain direct and captured function bindings for the source inspector.
  final captured = <String, String>{};
  Set<String> referencedBindings(ParsedNotepadLine line) {
    final names = dependenciesOfLine(line, {...scope.keys, ...definitions.keys});
    names.removeWhere((name) =>
        kKnownFunctions.containsKey(name) &&
        definitions[name]?.isFunction != true &&
        !dependenciesOfLine(line, {name}, excludeKnownCallees: true)
            .contains(name));
    return names;
  }
  final pending = referencedBindings(parsed).toList();
  final visited = <String>{};
  while (pending.isNotEmpty) {
    final name = pending.removeLast();
    if (!visited.add(name)) continue;
    final value = scope[name];
    if (value != null) captured[name] = value;
    final definition = definitions[name];
    if (definition?.isFunction == true) {
      pending.addAll(referencedBindings(definition!));
    }
  }
  return NotepadPlotResolution(spec, captured);
}

// ---------------------------------------------------------------------------
// Phase 3: error encoding.
// ---------------------------------------------------------------------------

/// String prefixes used on `NotepadLine.cachedError` so the UI can
/// pattern-match on the error kind without a separate structured
/// type. Format is `<prefix>:<payload>`; payload format is per-kind.
class NotepadErrorPrefix {
  static const String blockedBy = 'blockedBy:';
  static const String circularReference = 'circularReference:';
  static const String evaluation = 'evaluation:';
  static const String useDirective = 'useDirective:';

  /// `blockedBy:<lineId>:<alias>` — dependent of an errored line.
  /// The UI parses alias (e.g. `line3`) for the chip label and
  /// uses lineId to scroll-to-line on tap.
  static String blocked(String lineId, String alias) =>
      '$blockedBy$lineId:$alias';

  /// The final separator belongs to the display alias. Imported persistent
  /// IDs may themselves contain colons and must remain intact for navigation.
  static ({String lineId, String alias})? parseBlocked(String error) {
    if (!error.startsWith(blockedBy)) return null;
    final payload = error.substring(blockedBy.length);
    final separator = payload.lastIndexOf(':');
    if (separator <= 0 || separator == payload.length - 1) return null;
    return (
      lineId: payload.substring(0, separator),
      alias: payload.substring(separator + 1),
    );
  }

  /// `circularReference:a→b→a` — cycle participants. Body is the
  /// cycle's name path joined with `→`; the UI renders verbatim.
  static String circular(List<String> namePath) =>
      '$circularReference${namePath.join('→')}';

  /// `evaluation:<engine error string>` — engine returned a raw
  /// error. The existing `EngineErrorFormatter` handles the
  /// payload presentation.
  static String fromEngine(String engineError) => '$evaluation$engineError';
}

// ---------------------------------------------------------------------------
// Phase 3: orchestrator.
// ---------------------------------------------------------------------------

/// Signature of the engine-dispatch callback the evaluator calls
/// for each non-blocked line. Tests inject a stub; production
/// wiring uses `EngineService.evaluateAsync`.
typedef NotepadEngineDispatcher = Future<String> Function(
    String preprocessedExpression);

/// Result of running a `fzn:` line: the standard FlatZinc output
/// text (for `cachedResult`) plus the scalar `output_var` bindings
/// extracted from the first solution (for `cachedExports`). Errors
/// from the FlatZinc parser / solver bubble up as a thrown
/// exception — the evaluator catches them and writes the message
/// into `cachedError`.
class NotepadFlatZincResult {
  final String formatted;
  final Map<String, String> scalarBindings;
  const NotepadFlatZincResult({
    required this.formatted,
    required this.scalarBindings,
  });
}

/// Signature of the FlatZinc dispatcher. Tests inject a stub that
/// returns canned bindings; production wires this to
/// `FlatZinc.solve(source)` + [parseFlatZincScalarOutputs].
typedef NotepadFlatZincDispatcher = Future<NotepadFlatZincResult> Function(
    String flatzincSource);

/// Orchestrates per-line evaluation across a `NotepadDocument`:
/// builds the dependency graph, processes lines in topological
/// order, propagates blocked-by errors downstream, flags cycle
/// participants, and updates each line's cached fields in place.
///
/// Engine calls are funnelled through [dispatcher] so the
/// evaluator stays testable without a real `SymEngine` bridge.
class NotepadEvaluationCancelled implements Exception {
  const NotepadEvaluationCancelled();
}

/// Stops a batch between rows and discards results returning after cancellation.
/// Does not kill the shared engine worker or race its next command.
class NotepadEvaluationCancellation {
  bool _cancelled = false;
  bool get isCancelled => _cancelled;
  void cancel() => _cancelled = true;
  void check() {
    if (_cancelled) throw const NotepadEvaluationCancelled();
  }
}

class NotepadEvaluator {
  final NotepadEvaluationCancellation? cancellation;
  final void Function(int completed, int total, String lineId)? onProgress;
  final NotepadEngineDispatcher dispatcher;
  final Future<ComputedResult> Function(String)? detailedDispatcher;

  /// Optional FlatZinc dispatcher. When null, `fzn:` lines fail
  /// with a "FlatZinc dispatcher not wired" error — useful in
  /// tests that don't care about FlatZinc support. Production
  /// wiring (NotepadScreen) always passes a real callback that
  /// hits dart_csp's FlatZinc.solve.
  final NotepadFlatZincDispatcher? flatzincDispatcher;

  /// Optional [externalScope] — populated by Phase 6 from the doc's
  /// `use` directive resolved against `AppState.userVariables` /
  /// `userFunctions`. Phase 3 just sees the map and uses it for
  /// scope lookup; the `use` directive line itself never gets
  /// dispatched.
  final Map<String, String> externalScope;

  NotepadEvaluator({
    required this.dispatcher,
    this.cancellation,
    this.onProgress,
    this.detailedDispatcher,
    this.flatzincDispatcher,
    this.externalScope = const {},
  });

  /// Recompute every line in [doc] in topological order. Mutates
  /// the lines' cache fields in place and returns the same doc.
  Future<NotepadDocument> evaluateAll(NotepadDocument doc) async {
    return _evaluateSubset(doc, indices: null);
  }

  /// Recompute the line at [startLineIndex] and every line
  /// transitively downstream of it. Lines outside that subgraph
  /// keep their current cache values.
  Future<NotepadDocument> evaluateFrom(
    NotepadDocument doc,
    int startLineIndex,
  ) async {
    return evaluateChanged(doc, {startLineIndex});
  }

  /// Recalculate the union of all edited rows and their dependents. Multiple
  /// edits in one debounce window must not drop the earlier edit's subgraph.
  Future<NotepadDocument> evaluateChanged(
      NotepadDocument doc, Set<int> changed) async {
    final graph = buildDependencyGraph(doc, externalScope: externalScope);
    final subset = <int>{};
    for (final index in changed) {
      if (index >= 0 && index < doc.lines.length) {
        subset.addAll(downstreamFrom(index, graph));
      }
    }
    return _evaluateSubset(doc, indices: subset, dependencyGraph: graph);
  }

  /// Core driver. If [indices] is null, every line is in scope;
  /// otherwise only the listed indices get re-evaluated (cache
  /// for the rest is reused as-is for blocked-by lookups).
  Future<NotepadDocument> _evaluateSubset(
    NotepadDocument doc, {
    required Set<int>? indices,
    NotepadDependencyGraph? dependencyGraph,
  }) async {
    cancellation?.check();
    final graph = dependencyGraph ??
        buildDependencyGraph(doc, externalScope: externalScope);
    final order = kahnTopologicalOrder(graph);
    final ordered = order.toSet();
    final cycleNodes = graph.dependsOn.keys.where((i) => !ordered.contains(i));
    final total = indices?.length ?? doc.lines.length;
    var completed = 0;
    final slice = Stopwatch()..start();
    onProgress?.call(0, total, '');
    void progress(int index) {
      onProgress?.call(++completed, total, doc.lines[index].id);
    }

    final firstCode = firstCodeLineIndexOf(doc);
    final parseCache = NotepadLineParseCache();

    // Cycle nodes first — they never get an engine call. Their
    // downstream gets blockedBy via the standard path below.
    for (final i in cycleNodes) {
      if (indices != null && !indices.contains(i)) continue;
      cancellation?.check();
      final cyclePath = _cycleNamePath(i, graph, doc, firstCode);
      doc.lines[i].cachedResult = null;
      doc.lines[i].cachedError = NotepadErrorPrefix.circular(cyclePath);
      doc.lines[i].resultEvidence = null;
      doc.lines[i].cachedFreeVars = [];
      progress(i);
    }

    // Process the Kahn-acyclic part in dependency order.
    _scopeKeysCache = null; // force rebuild on first blocked line
    var numericScope = _NumericScopeIndex.tryCreate(doc, externalScope);
    for (final i in order) {
      if (indices != null && !indices.contains(i)) continue;
      cancellation?.check();
      if (slice.elapsedMilliseconds >= 8) {
        await Future<void>.delayed(Duration.zero);
        cancellation?.check();
        slice.reset();
      }
      if (numericScope != null && !numericScope.matches(doc, externalScope)) {
        numericScope = _NumericScopeIndex.tryCreate(doc, externalScope);
      }
      await _evaluateLine(
          doc, i, graph, firstCode, parseCache, numericScope?.scope);
      if (numericScope != null &&
          !numericScope.recordResult(doc, i, externalScope)) {
        numericScope = _NumericScopeIndex.tryCreate(doc, externalScope);
      }
      progress(i);
    }
    // Formal output variables have no value dependency on a same-named scalar.
    // Refresh only their availability badges after all edited bindings settle;
    // symbolic results and evidence stay cached, without another engine call.
    Set<String>? availableNames;
    for (var i = 0; i < doc.lines.length; i++) {
      cancellation?.check();
      final line = doc.lines[i];
      if (line.cachedResult == null || line.cachedError != null ||
          (!line.source.contains('diff') &&
              !line.source.contains('integrate') &&
              !line.source.contains('d/dx') &&
              !line.source.contains('series') &&
              !line.source.contains('taylor'))) {
        continue;
      }
      final parsed = parseCache.parse(pageSource(doc, line.source),
          lineIndex: i, firstCodeLineIndex: firstCode);
      final body = parsed.body;
      if (body == null) continue;
      final formalNames =
          _unboundIdentifierWords(body, includeOutputVariables: true)
              .difference(_unboundIdentifierWords(body))
            ..removeAll(parsed.parameters ?? const <String>[])
            ..removeAll(kReservedNotepadNames)
            ..remove('Ans');
      if (formalNames.isEmpty) continue;
      availableNames ??= buildNotepadScope(doc,
          externalScope: externalScope, parseCache: parseCache).keys.toSet();
      final badges = line.cachedFreeVars.toSet();
      final outputNames = identifierWordsIn(line.cachedResult!);
      for (final name in formalNames) {
        if (!outputNames.contains(name) ||
            availableNames.contains(name) ||
            _understood(name, line.cachedResult!, line.source)) {
          badges.remove(name);
        } else {
          badges.add(name);
        }
      }
      line.cachedFreeVars = badges.toList()..sort();
    }
    return doc;
  }

  /// Evaluate (or skip + error) a single line. Mutates the line.
  Future<void> _evaluateLine(
    NotepadDocument doc,
    int lineIndex,
    NotepadDependencyGraph graph,
    int firstCode,
    NotepadLineParseCache parseCache,
    Map<String, String>? indexedScope,
  ) async {
    final line = doc.lines[lineIndex];
    line.resultEvidence = null;
    // A line that was edited during the run is read anew.
    final parsed = (graph.sources.elementAtOrNull(lineIndex) == line.source
            ? graph.lines[lineIndex]
            : null) ??
        classifyNotepadLine(pageSource(doc, line.source),
            lineIndex: lineIndex, firstCodeLineIndex: firstCode);

    // Skip non-evaluable kinds.
    switch (parsed.kind) {
      case NotepadLineKind.blank:
      case NotepadLineKind.comment:
      case NotepadLineKind.heading:
      case NotepadLineKind.divider:
        line.cachedResult = null;
        line.cachedError = null;
        line.cachedFreeVars = [];
        return;
      case NotepadLineKind.useDirective:
        line.cachedResult = null;
        // Preserve a pre-existing useDirective: error so callers
        // (Phase 6's screen-level `use` resolver) can set
        // `unknownImport:<name>` against AppState BEFORE the
        // evaluator runs without losing it on the way through.
        // Parse-level errors (invalidImport, emptyImportList) still
        // win because we set them unconditionally here when the
        // pre-existing cachedError isn't already one of ours.
        if (line.cachedError == null ||
            !line.cachedError!.startsWith(NotepadErrorPrefix.useDirective)) {
          line.cachedError = parsed.directiveError == null
              ? null
              : '${NotepadErrorPrefix.useDirective}${parsed.directiveError}';
        }
        line.cachedFreeVars = [];
        return;
      case NotepadLineKind.flatzinc:
        await _evaluateFlatZincLine(line, parsed);
        return;
      case NotepadLineKind.aggregate:
        final total =
            await _totalAbove(doc, lineIndex, parsed.name!, graph.lines);
        cancellation?.check();
        final failed = total.startsWith('Error');
        line.cachedResult = failed ? null : total;
        line.cachedError = !failed || total.contains('to average')
            ? (failed ? total : null)
            : NotepadErrorPrefix.fromEngine(total);
        line.cachedFreeVars = [];
        return;
      case NotepadLineKind.assignment:
      case NotepadLineKind.expression:
      case NotepadLineKind.plot:
        break;
    }

    // Blocked-by upstream propagation. Pick the lowest-index
    // errored dependency as the canonical "blame" line — UI shows
    // its alias on the chip.
    final upstreamErrored = (graph.dependsOn[lineIndex] ?? const <int>{})
        .where((idx) =>
            doc.lines[idx].cachedError != null &&
            !(graph.items[lineIndex]?.contains(idx) ?? false))
        .toList()
      ..sort();
    if (upstreamErrored.isNotEmpty) {
      final blameIdx = upstreamErrored.first;
      final blame = doc.lines[blameIdx];
      line.cachedResult = null;
      line.cachedError =
          NotepadErrorPrefix.blocked(blame.id, 'line${blameIdx + 1}');
      // Free-var tracking is still useful even when blocked — the
      // user might be debugging via the tag.
      line.cachedFreeVars = freeVariablesOfLine(
        parsed,
        _scopeKeysFor(doc, firstCode),
      ).toList();
      return;
    }

    if (parsed.kind == NotepadLineKind.plot) {
      try {
        final plot = resolveNotepadPlot(doc, lineIndex,
            externalScope: externalScope);
        line.cachedResult = plot.spec.toSentinel();
        line.cachedError = null;
        line.cachedFreeVars = [];
      } on FormatException catch (error) {
        line.cachedResult = null;
        line.cachedError =
            NotepadErrorPrefix.fromEngine('Error: ${error.message}');
        line.cachedFreeVars = freeVariablesOfLine(
            parsed, _scopeKeysFor(doc, firstCode)).toList()..sort();
      }
      return;
    }

    // Build the line's scope view + free vars.
    final body = parsed.body ?? '';
    final referencedNames =
        _unboundIdentifierWords(body, isDefined: _everyName);
    var scope = indexedScope == null
        ? buildNotepadScope(doc,
            externalScope: externalScope,
            parseCache: parseCache,
            names: referencedNames)
        : {
            for (final name in referencedNames)
              if (indexedScope.containsKey(name)) name: indexedScope[name]!,
          };
    // Numeric replacements cannot introduce more identifiers. Symbolic values
    // retain the complete scope and the existing ordered substitution behavior.
    if (scope.values.any((value) => !_scalarScopeValue.hasMatch(value))) {
      scope = buildNotepadScope(doc,
          externalScope: externalScope, parseCache: parseCache);
    }
    for (final kind in graph.totals[lineIndex] ?? const <String>{}) {
      final total = await _totalAbove(doc, lineIndex, kind, graph.lines);
      cancellation?.check();
      if (total.startsWith('Error')) {
        line.cachedResult = null;
        line.cachedError = NotepadErrorPrefix.fromEngine(total);
        line.cachedFreeVars = [];
        return;
      }
      scope = {...scope, kind: total};
    }
    final scopeKeys = {...scope.keys};
    // Formal output variables are protected from input substitution, but a
    // successfully available global still means the name is not unbound.
    final formalOutputNames =
        _unboundIdentifierWords(body, includeOutputVariables: true)
            .difference(referencedNames);
    if (formalOutputNames.isNotEmpty) {
      if (indexedScope != null) {
        scopeKeys.addAll(formalOutputNames.where(indexedScope.containsKey));
      } else {
        scopeKeys.addAll(buildNotepadScope(doc,
                externalScope: externalScope,
                parseCache: parseCache,
                names: formalOutputNames)
            .keys);
      }
    }
    if (parsed.isFunction || _mayCallNotepadFunction(body)) {
      scopeKeys.addAll(_scopeKeysFor(doc, firstCode));
    }
    final freeVars = freeVariablesOfLine(parsed, scopeKeys).toList()..sort();

    // Strip this line's own contributions to avoid self-substitution
    // (`x = x + 1` shouldn't see its own previous result). Cycle
    // detection above already errored true cycles; this guards the
    // single-step self-reference case where the line writes its
    // own alias.
    scope.remove('line${lineIndex + 1}');
    if (parsed.kind == NotepadLineKind.assignment) {
      scope.remove(parsed.name!);
    }

    for (final parameter in parsed.parameters ?? const <String>[]) {
      scope.remove(parameter);
    }
    final inputAccuracy =
        _dependencyAccuracy(doc, lineIndex, graph, scope, referencedNames, firstCode);
    String? preprocessed;
    final resolvedReferenceVariables = <String>{};
    try {
      preprocessed = preprocessNotepadLine(parsed,
          doc: doc, lineIndex: lineIndex, scope: scope,
          externalScope: externalScope,
          resolvedReferenceVariables: resolvedReferenceVariables);
    } on FormatException catch (error) {
      line.cachedResult = null;
      line.cachedError =
          NotepadErrorPrefix.fromEngine('Error: ${error.message}');
      line.cachedFreeVars = freeVars;
      return;
    }
    freeVars.addAll(resolvedReferenceVariables.difference(freeVars.toSet()));
    freeVars.sort();
    if (parsed.isFunction) {
      final diagnosis = SymbolicExpressionEvaluator.diagnose(preprocessed!);
      final error = engineErrorForDiagnosis(diagnosis);
      if (diagnosis.isIncomplete || error != null) {
        line.cachedResult = null;
        line.cachedError =
            error == null ? null : NotepadErrorPrefix.fromEngine(error);
        line.cachedFreeVars = freeVars;
        return;
      }
      line.cachedResult = preprocessed;
      line.cachedError = null;
      line.cachedFreeVars = freeVars;
      line.resultEvidence = ResultEvidence(
          inputAccuracy ?? ResultAccuracy.symbolic,
          ComputationMethod.symbolicEvaluation);
      return;
    }
    if (preprocessed == null) {
      // Shouldn't happen for assignment/expression, but be defensive.
      line.cachedResult = null;
      line.cachedError = null;
      line.cachedFreeVars = freeVars;
      return;
    }

    // A half-typed line is a valid *prefix*, not a mistake. Recalc runs
    // 300 ms after every keystroke, so on the way to `2 + 3` the
    // evaluator sees `2`, `2 `, `2 +` — and dispatching `2 +` is what
    // used to paint "Error: evaluate failed: [object Object]" under the
    // cursor while the user was still typing. Leave the line blank
    // instead and let the result appear when the expression is
    // finished. Only genuine prefixes are silenced; anything actually
    // wrong (`foo(1)`, `2+3)`) still goes to the dispatcher and errors
    // as before.
    if (SymbolicExpressionEvaluator.isIncomplete(preprocessed)) {
      line.cachedResult = null;
      line.cachedError = null;
      line.cachedFreeVars = freeVars;
      return;
    }

    final dispatchedSource = line.source;
    Future<(String, ResultEvidence?)> compute(String input) async {
      try {
        if (detailedDispatcher != null) {
          final computed = await detailedDispatcher!(input);
          return (computed.value, computed.evidence);
        }
        return (await dispatcher(input), null);
      } catch (e) {
        return ('Error: dispatcher threw: $e', null);
      }
    }

    var (result, evidence) = await compute(preprocessed);
    if (result.startsWith('Error') && _anyWord.hasMatch(preprocessed)) {
      // `2 weeks after start`, now that start is a date
      final values = plainValues(preprocessed);
      final read = readNotation(values);
      if (read != values && line.source == dispatchedSource) {
        cancellation?.check();
        final (value, how) = await compute(read);
        if (!value.startsWith('Error')) {
          (result, evidence) = (value, how);
          final names = _unboundIdentifierWords(read);
          freeVars.removeWhere((name) => !names.contains(name));
        }
      }
    }
    if (result.startsWith('Error') || _labelledDebit.hasMatch(line.source)) {
      // `Lunch 12.50 €`: the words are what the amount is for.
      final amount = _withoutLabel(
          preprocessed, line.source, (w) => scopeKeys.contains(w) || kReservedNotepadNames.contains(w));
      if (amount != null && line.source == dispatchedSource) {
        cancellation?.check();
        final read = readNotation(amount);
        final (value, how) = await compute(read);
        if (!value.startsWith('Error') || result.contains('unknown words')) {
          (result, evidence) = (value, how);
          // `Lunch` is no variable.
          final names = _unboundIdentifierWords(read);
          freeVars.removeWhere((name) => !names.contains(name));
        }
      }
    }

    cancellation?.check();
    if (line.source != dispatchedSource) {
      throw const NotepadEvaluationCancelled();
    }
    if (!result.startsWith('Error') && inputAccuracy != null) {
      // Substituting a rounded upstream decimal into exact arithmetic does
      // not recover its lost precision. Keep that uncertainty through aliases
      // and captured functions, rather than labelling a decimal-derived
      // rational as an exact answer.
      final accuracy = inputAccuracy == ResultAccuracy.approximate ||
              evidence?.accuracy == ResultAccuracy.approximate
          ? ResultAccuracy.approximate
          : ResultAccuracy.unknown;
      evidence = ResultEvidence(
          accuracy,
          evidence?.method == ComputationMethod.integerArithmetic
              ? ComputationMethod.numericFallback
              : evidence?.method ?? ComputationMethod.symbolicEvaluation,
          unchanged: evidence?.unchanged ?? false,
          sourceDomain: evidence?.sourceDomain);
      if (_cachedNumericValue(result)) {
        final numeric = NumericFallbackEvaluator.evalNumeric(result);
        if (numeric != null && numeric.isFinite) {
          // toString keeps enough digits to round-trip a double. Display
          // rounding belongs to the UI; downstream caches keep those digits.
          result = numeric.toString();
          if (result.endsWith('.0')) {
            result = result.substring(0, result.length - 2);
          }
        }
      }
    }
    line.resultEvidence = evidence;
    if ((result.startsWith('Error: unknown words') ||
            // `length of rope`
            result.startsWith('Error: unknown function') &&
                RegExp(r'\s(?:of|von|de)\s').hasMatch(line.source)) &&
        !RegExp(r'[\d+*/^=(){}\[\]<>%$€£]').hasMatch(line.source)) {
      // `buy milk and bread` is a note, not a mistake.
      line.cachedResult = null;
      line.cachedError = null;
      line.cachedFreeVars = [];
    } else if (result.startsWith('Error')) {
      line.cachedResult = null;
      line.cachedError = NotepadErrorPrefix.fromEngine(result);
      line.cachedFreeVars = freeVars;
    } else {
      line.cachedResult = result;
      line.cachedError = null;
      // A formal calculus variable belongs to the output only when the
      // computed expression still uses it. Ordinary input names remain
      // dependencies, even when an operation cancels their contribution.
      final outputNames = identifierWordsIn(result);
      line.cachedFreeVars = freeVars
          .where((name) =>
              !_understood(name, result, line.source) &&
              // `x = 4` has found it.
              !RegExp('(?<![A-Za-z_])$name [=<>≤≥≠∈]').hasMatch(result) &&
              (!formalOutputNames.contains(name) ||
                  outputNames.contains(name)))
          .toList();
    }
  }

  static final _anyWord = RegExp(r'[A-Za-zÀ-ÿ]{3}');
  static final _valueWithUnit =
      RegExp(r'^-?[\d.]+(?:e[+-]?\d+)?(?:$|:\d| (?![-+*/=<>])(?!.* [-+*=<>] ))|^\d{4}-\d\d-\d\d(?: \d|$)');

  /// Whether [name] was read as a word or unit, `of`, `hour`, `EUR`: the
  /// line has a value.
  static bool _understood(String name, String result, String source) =>
      _valueWithUnit.hasMatch(result) &&
      // `1 cup flour in grams` is worked out `to 3 digits`: not a word of the
      // person who wrote the line.
      // `moles in 18 g H2O`
      (RegExp('\\d (?:[kmµ]?g|mol) (?:of )?(?:[A-Z][a-z]?\\d*|\\((?:[A-Z][a-z]?\\d*)+\\)\\d*)+\$')
                  .stringMatch(source)
                  ?.split(RegExp('[ ()]'))
                  .contains(name) ==
              true ||
          !RegExp('(?<!\\w)${RegExp.escape(name)}(?!\\w)').hasMatch(source) ||
          (name.length > 1
          ? hasMeaning(name) || name == 'now' || CurrencyEvaluator.knownCodes.contains(name)
          // A letter only as in `32 °F in K` with its `273.15 K`
          // or right after a number or another unit, `85 €/h`, `5 K`
          : CalcUnits.byName(name) != null &&
                  RegExp('(?:\\d ?|[A-Za-z€£\$²³] ?[/*·] ?|\\d [A-Za-z]{1,3} )$name(?![\\w(])')
                      .hasMatch(source) ||
              result.endsWith(' $name') || source.contains('°$name')));

  static bool _cachedNumericValue(String value) => RegExp(
          r'^[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?(?:/[+-]?\d+)?$')
      .hasMatch(value.replaceAll(RegExp(r'\s+'), ''));

  ResultAccuracy? _dependencyAccuracy(
      NotepadDocument doc,
      int index,
      NotepadDependencyGraph graph,
      Map<String, String> scope,
      Set<String> referencedNames,
      int firstCode) {
    ResultAccuracy? uncertainty;
    final localNames = <String>{};
    for (final dependency in graph.dependsOn[index] ?? const <int>{}) {
      final upstream = doc.lines[dependency];
      final parsed = classifyNotepadLine(pageSource(doc, upstream.source),
          lineIndex: dependency, firstCodeLineIndex: firstCode);
      localNames.add('line${dependency + 1}');
      if (parsed.name != null) localNames.add(parsed.name!);
      localNames.addAll(upstream.cachedExports.keys);
      final accuracy = upstream.resultEvidence?.accuracy;
      if (accuracy == ResultAccuracy.approximate) {
        return ResultAccuracy.approximate;
      }
      if (accuracy == ResultAccuracy.unknown ||
          (accuracy == null && upstream.cachedResult != null) ||
          (accuracy == ResultAccuracy.symbolic &&
              !parsed.isFunction &&
              upstream.cachedResult != null &&
              _cachedNumericValue(upstream.cachedResult!))) {
        uncertainty = ResultAccuracy.unknown;
      }
    }
    // Imported values have no precision metadata. A numerical import cannot
    // become exact solely because its cached spelling is a decimal literal.
    for (final name in referencedNames) {
      if (!localNames.contains(name) &&
          externalScope.containsKey(name) &&
          scope.containsKey(name) &&
          _cachedNumericValue(scope[name]!)) {
        uncertainty = ResultAccuracy.unknown;
      }
    }
    return uncertainty;
  }

  static String _formatAggregate(double v) {
    if ((v - v.roundToDouble()).abs() < 1e-9 && v.abs() < 1e15) {
      return v.round().toString();
    }
    final s = v.toStringAsPrecision(10);
    return s.contains('.')
        ? s.replaceAll(_trailingZeros, '').replaceAll(_trailingDot, '')
        : s;
  }

  /// Dispatch a `fzn:` line to the FlatZinc backend. On success the
  /// formatted FlatZinc output goes to `cachedResult` and the
  /// parsed scalar bindings populate `cachedExports`. Without a
  /// `flatzincDispatcher` wired, surfaces a friendly error so the
  /// missing-dispatcher case isn't silent.
  Future<void> _evaluateFlatZincLine(
    NotepadLine line,
    ParsedNotepadLine parsed,
  ) async {
    final body = parsed.body ?? '';
    final dispatchedSource = line.source;
    if (body.trim().isEmpty) {
      line.cachedResult = null;
      line.cachedError =
          '${NotepadErrorPrefix.evaluation}Error: empty FlatZinc body';
      line.cachedFreeVars = [];
      line.cachedExports = {};
      return;
    }
    final dispatch = flatzincDispatcher;
    if (dispatch == null) {
      line.cachedResult = null;
      line.cachedError =
          '${NotepadErrorPrefix.evaluation}Error: FlatZinc dispatcher not wired';
      line.cachedFreeVars = [];
      line.cachedExports = {};
      return;
    }
    try {
      final result = await dispatch(body);
      cancellation?.check();
      if (line.source != dispatchedSource) {
        throw const NotepadEvaluationCancelled();
      }
      // Treat a UNSATISFIABLE marker as an error so dependents
      // block correctly — there is no value to substitute.
      if (result.formatted.contains('=====UNSATISFIABLE=====')) {
        line.cachedResult = null;
        line.cachedError = '${NotepadErrorPrefix.evaluation}Error: '
            'unsatisfiable FlatZinc model';
        line.cachedFreeVars = [];
        line.cachedExports = {};
        return;
      }
      line.cachedResult = result.formatted;
      line.cachedError = null;
      line.cachedFreeVars = [];
      line.cachedExports = Map<String, String>.from(result.scalarBindings);
    } on NotepadEvaluationCancelled {
      rethrow;
    } catch (e) {
      cancellation?.check();
      line.cachedResult = null;
      line.cachedError = '${NotepadErrorPrefix.evaluation}Error: $e';
      line.cachedFreeVars = [];
      line.cachedExports = {};
    }
  }

  /// Build a name path through a cycle for display. Picks the line
  /// names along one back-edge walk; if no name exists for a node
  /// (a plain expression with no assignment), falls back to its
  /// `lineN` alias.
  List<String> _cycleNamePath(
    int start,
    NotepadDependencyGraph graph,
    NotepadDocument doc,
    int firstCode,
  ) {
    final path = <String>[];
    final visited = <int>{};
    var current = start;
    while (true) {
      path.add(_displayNameFor(current, doc, firstCode));
      if (visited.contains(current)) break;
      visited.add(current);
      final deps = graph.dependsOn[current] ?? const <int>{};
      // Walk into the first dependency that's also a cycle node;
      // if none, break (shouldn't happen for cycle participants
      // but guards against malformed input).
      final cycleDeps =
          deps.where((idx) => visited.contains(idx) || idx == start).toList();
      if (cycleDeps.isEmpty) {
        // Fall back to any dependency to surface SOMETHING in the
        // error path — this branch is mostly defensive.
        if (deps.isEmpty) break;
        current = deps.first;
      } else {
        current = cycleDeps.first;
      }
      if (path.length > doc.lines.length + 2) break; // safety bound
    }
    return path;
  }

  String _displayNameFor(int index, NotepadDocument doc, int firstCode) {
    final parsed = classifyNotepadLine(pageSource(doc, doc.lines[index].source),
        lineIndex: index, firstCodeLineIndex: firstCode);
    if (parsed.kind == NotepadLineKind.assignment) return asWritten(parsed.name!);
    return 'line${index + 1}';
  }

  /// Scope keys (variable names) are stable across a single eval pass —
  /// they depend on line source text, not cached results. Cache them to
  /// avoid O(N) buildNotepadScope per blocked line.
  Set<String>? _scopeKeysCache;

  Set<String> _scopeKeysFor(NotepadDocument doc, int firstCode) {
    return _scopeKeysCache ??=
        notepadScopeNames(doc, externalScope: externalScope);
  }
}
