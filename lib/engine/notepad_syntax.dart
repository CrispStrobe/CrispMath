part of 'notepad_evaluator.dart';

/// Reuses classification while observing source edits during asynchronous runs.
/// Each entry is keyed by position, source and first-code position so directive
/// changes and document edits invalidate the relevant classification.
class NotepadLineParseCache {
  final _entries =
      <int, ({String source, int firstCode, ParsedNotepadLine parsed})>{};
  ParsedNotepadLine parse(String source,
      {required int lineIndex, required int firstCodeLineIndex}) {
    final entry = _entries[lineIndex];
    if (entry != null &&
        entry.source == source &&
        entry.firstCode == firstCodeLineIndex) {
      return entry.parsed;
    }
    final parsed = classifyNotepadLine(source,
        lineIndex: lineIndex, firstCodeLineIndex: firstCodeLineIndex);
    _entries[lineIndex] =
        (source: source, firstCode: firstCodeLineIndex, parsed: parsed);
    return parsed;
  }
}

// Consume numbers before looking for names: the e/E in a scientific literal
// belongs to that number, including decimal mantissas and signed exponents.
const _notepadNumberToken = r'(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?';
final _scopeIdentifierRegex = RegExp('$_notepadNumberToken|'
    // `2a` is twice a; the number has been read by then.
    r'(?<![A-Za-z_])[A-Za-z_][A-Za-z0-9_]*(?![A-Za-z0-9_])');
final _scalarScopeValue = RegExp(r'^[+-]?\d+(?:\.\d+)?$');

bool _isKnownNotepadCallee(String source, Match token) =>
    kKnownFunctions.containsKey(token[0]) &&
    source.substring(token.end).trimLeft().startsWith('(');

/// Incremental bindings only for documents with unambiguous numeric ownership.
/// Checks source, identity and cached values between rows, so external edits
/// disable the index rather than allowing it to serve stale bindings.
class _NumericScopeIndex {
  _NumericScopeIndex(
      NotepadDocument doc, Map<String, String> externalScope, this.names)
      : lines = List.of(doc.lines),
        sources = doc.lines.map((line) => line.source).toList(),
        results = doc.lines.map((line) => line.cachedResult).toList(),
        external = Map.of(externalScope),
        scope = buildNotepadScope(doc, externalScope: externalScope),
        revision = doc.scopeRevision;

  int revision;
  final List<NotepadLine> lines;
  final List<String> sources;
  final List<String?> results;
  final List<String?> names;
  final Map<String, String> external;
  final Map<String, String> scope;

  static _NumericScopeIndex? tryCreate(
      NotepadDocument doc, Map<String, String> external) {
    if (external.values.any((value) => !_scalarScopeValue.hasMatch(value))) {
      return null;
    }
    final names = <String?>[];
    final seen = <String>{};
    final firstCode = firstCodeLineIndexOf(doc);
    for (var i = 0; i < doc.lines.length; i++) {
      final line = doc.lines[i];
      final parsed = classifyNotepadLine(pageSource(doc, line.source),
          lineIndex: i, firstCodeLineIndex: firstCode);
      if (parsed.isFunction ||
          parsed.kind == NotepadLineKind.flatzinc ||
          parsed.kind == NotepadLineKind.plot ||
          (line.cachedResult != null &&
              !_scalarScopeValue.hasMatch(line.cachedResult!))) {
        return null;
      }
      final name =
          parsed.kind == NotepadLineKind.assignment ? parsed.name : null;
      if (name != null &&
          (!seen.add(name) || RegExp(r'^line\d+$').hasMatch(name))) {
        return null;
      }
      names.add(name);
    }
    return _NumericScopeIndex(doc, external, names);
  }

  bool matches(NotepadDocument doc, Map<String, String> externalScope) {
    if (doc.lines.length != lines.length ||
        externalScope.length != external.length) {
      return false;
    }
    if (doc.scopeRevision != revision) return false;
    for (final entry in external.entries) {
      if (externalScope[entry.key] != entry.value) return false;
    }
    return true;
  }

  bool recordResult(
      NotepadDocument doc, int index, Map<String, String> externalScope) {
    if (doc.lines.length != lines.length ||
        !identical(doc.lines[index], lines[index])) {
      return false;
    }
    final result = doc.lines[index].cachedResult;
    final ownChanges = result == results[index] ? 0 : 1;
    if (doc.scopeRevision != revision + ownChanges) return false;
    revision = doc.scopeRevision;
    results[index] = result;
    if (!matches(doc, externalScope) ||
        (result != null && !_scalarScopeValue.hasMatch(result))) {
      return false;
    }
    void update(String key) {
      final value = result ?? external[key];
      if (value == null) {
        scope.remove(key);
      } else {
        scope[key] = value;
      }
    }

    // Non-code rows never contribute an alias to buildNotepadScope.
    final parsed = classifyNotepadLine(pageSource(doc, sources[index]),
        lineIndex: index, firstCodeLineIndex: firstCodeLineIndexOf(doc));
    if (parsed.kind != NotepadLineKind.blank &&
        parsed.kind != NotepadLineKind.comment &&
        parsed.kind != NotepadLineKind.useDirective) {
      update('line${index + 1}');
    }
    final name = names[index];
    if (name != null) update(name);
    return true;
  }
}

final _ansPattern = RegExp(r'(?<![A-Za-z0-9_])Ans(?![A-Za-z0-9_])');
final _dividerRegex = RegExp(r'^-{3,}\s*$');
final _trailingZeros = RegExp(r'0+$');
final _trailingDot = RegExp(r'\.$');

/// Kind of a single notepad line, surfaced to Phase 3 so the
/// dependency walker knows how to treat it.
enum NotepadLineKind {
  /// Empty / whitespace-only.
  blank,

  /// `//` or `#` to EOL — entire line was a comment.
  comment,

  /// `use name1, name2, ...` directive — only valid as the first
  /// non-blank, non-comment line of the document (decision #20).
  useDirective,

  /// `<name> = <expr>` with LHS matching a single identifier that
  /// isn't a reserved CAS keyword (decision #14).
  assignment,

  /// `fzn: <FlatZinc source>` — the body (possibly multi-line via
  /// the textarea's `maxLines: null`) is sent to dart_csp's
  /// FlatZinc frontend. Round E.4 inline directive variant.
  flatzinc,

  /// Aggregate keyword — `total`, `subtotal`, `average`, `count`.
  /// Resolved by the evaluator without an engine call by scanning
  /// the cached results of preceding lines.
  aggregate,

  /// Section heading — line starts with `## `. Rendered as styled
  /// text; no engine dispatch, no result, no scope contribution.
  heading,

  /// Horizontal divider — line is exactly `---` (3+ hyphens).
  /// Rendered as a visual separator; same semantics as heading.
  divider,

  /// Inline plot — `plot(expr)` or `plot(expr, var, lo, hi)`.
  /// Rendered as a compact chart widget instead of a text result.
  plot,

  /// Anything else — passed verbatim to the engine.
  expression,
}

/// Parse-once result for a line.
class ParsedNotepadLine {
  final NotepadLineKind kind;

  /// For `assignment`: the LHS identifier (case-sensitive).
  final String? name;

  /// Lexical parameters; null denotes an ordinary scalar assignment.
  final List<String>? parameters;
  bool get isFunction => parameters != null;

  /// For `assignment` and `expression`: the post-comment-strip
  /// body. `null` for blank, comment, and useDirective.
  final String? body;

  /// For `useDirective`: deduped, non-empty identifier list.
  final List<String> imports;

  /// For `useDirective`: structured error code if the directive
  /// is malformed (e.g. an invalid identifier in the import list,
  /// or an empty list). Phase 6 maps this to an
  /// `AppLocalizations` string.
  final String? directiveError;

  const ParsedNotepadLine._({
    required this.kind,
    this.name,
    this.parameters,
    this.body,
    this.imports = const [],
    this.directiveError,
  });

  factory ParsedNotepadLine.blank() =>
      const ParsedNotepadLine._(kind: NotepadLineKind.blank);

  factory ParsedNotepadLine.comment() =>
      const ParsedNotepadLine._(kind: NotepadLineKind.comment);

  factory ParsedNotepadLine.useDirective(List<String> imports,
          {String? error}) =>
      ParsedNotepadLine._(
        kind: NotepadLineKind.useDirective,
        imports: imports,
        directiveError: error,
      );

  factory ParsedNotepadLine.assignment(String name, String body,
          {List<String>? parameters}) =>
      ParsedNotepadLine._(
        kind: NotepadLineKind.assignment,
        parameters: parameters,
        name: name,
        body: body,
      );

  factory ParsedNotepadLine.flatzinc(String body) => ParsedNotepadLine._(
        kind: NotepadLineKind.flatzinc,
        body: body,
      );

  /// [word] is what the line says, `Summe`.
  factory ParsedNotepadLine.aggregate(String aggregateKind, {String? word}) =>
      ParsedNotepadLine._(
        kind: NotepadLineKind.aggregate,
        name: aggregateKind,
        imports: [word ?? aggregateKind],
      );

  factory ParsedNotepadLine.heading(String text) => ParsedNotepadLine._(
        kind: NotepadLineKind.heading,
        body: text,
      );

  factory ParsedNotepadLine.divider() =>
      const ParsedNotepadLine._(kind: NotepadLineKind.divider);

  /// [body] carries the expression; [name] carries the variable
  /// (default 'x'); [imports] carries [lo, hi] as strings.
  factory ParsedNotepadLine.plot({
    required String expression,
    String variable = 'x',
    String lo = '-10',
    String hi = '10',
  }) =>
      ParsedNotepadLine._(
        kind: NotepadLineKind.plot,
        body: expression,
        name: variable,
        imports: [lo, hi],
      );

  factory ParsedNotepadLine.expression(String body) => ParsedNotepadLine._(
        kind: NotepadLineKind.expression,
        body: body,
      );
}

/// Builtin / CAS-reserved identifiers that can't be reused as an
/// assignment LHS. Deliberately a superset — a false positive just
/// forces the user to pick a less-collision-y name; a false
/// negative would let them shadow a CAS function.
const Set<String> kReservedNotepadNames = {
  // Magic / notepad
  'Ans', 'ans', 'use', 'line',
  // Trig + inverse + hyperbolic
  'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'atan2',
  'sinh', 'cosh', 'tanh', 'asinh', 'acosh', 'atanh',
  // Logs & exp
  'exp', 'log', 'ln', 'log10', 'log2',
  // Roots, abs, rounding
  'sqrt', 'cbrt', 'abs', 'floor', 'ceil', 'ceiling', 'round', 'sign',
  // Complex conjugation is a builtin, not an unresolved worksheet symbol.
  'conjugate',
  // Number theory
  'gcd', 'lcm', 'factorial', 'fibonacci', 'isprime', 'nextprime',
  'prevprime', 'factorint', 'divisors', 'totient', 'modinv', 'modpow',
  'jacobi', 'factor', 'prime', 'nCr', 'nPr', 'binomial',
  // Precision arc Group B — continued fractions + polynomial arithmetic
  'cfrac', 'convergent', 'polygcd', 'polydiv', 'polyresultant',
  'polydiscriminant', 'polyfactor',
  // Special functions (SymEngine + MPFR, via basic_evalf)
  'zeta', 'erf', 'erfc', 'loggamma', 'lambertw', 'dirichlet_eta',
  'beta', 'lowergamma', 'uppergamma', 'polygamma',
  // Calculus / CAS ops
  'integrate', 'diff', 'limit', 'solve', 'expand', 'simplify', 'subst',
  'apart', 'dsolve',
  ...curveFunctions,
  'series', 'taylor', 'linsolve',
  'besselj', 'bessely', 'plot',
  // Matrix / linear algebra
  'Matrix', ...kMatrixUnaryOperationNames,
  // Constants (commonly typed)
  'pi', 'Pi', 'PI', 'e', 'E', 'I', 'inf', 'oo', 'euler', 'EulerGamma', 'gamma',
  // Stats-ish
  'min', 'max', 'mean', 'median', 'sum', 'mod',
  // Notepad aggregates
  'total', 'subtotal', 'average', 'count',
};

/// Classify a single line.
///
/// [lineIndex] — position of this line in the document (0-based).
/// [firstCodeLineIndex] — index of the first non-blank, non-comment
/// line in the doc (-1 if the doc has no code lines). A `use` line
/// is only legal when `lineIndex == firstCodeLineIndex`; everywhere
/// else, `use ...` is reclassified as an expression so the engine
/// surfaces a single, consistent "name `use` not defined" error.
final _joinedName = RegExp(r'^\s*([A-Za-z]+(?:_[A-Za-z]+)+)\s*=(?!=)');
final _pageNames = Expando<({int revision, Set<String> names})>();

/// The identifiers of names such as `monthly rent` and `Größe` on this page.
/// The label of an amount is one where another line has it, `Food per day: 40`.
Set<String> writtenNamesOf(NotepadDocument doc) {
  final kept = _pageNames[doc];
  if (kept != null && kept.revision == doc.sourceRevision) return kept.names;
  final names = <String>{}, labels = <String>{};
  for (final line in doc.lines) {
    final source = line.source;
    if (source.contains('=')) {
      if (writtenDefinition(source) case final defined?) {
        final id = rememberName(defined.name);
        if (!kReservedNotepadNames.contains(id)) names.add(id);
        continue;
      }
      // `monthly_rent = 950` can be read out as well.
      if (_joinedName.firstMatch(source) case final joined?) {
        names.add(rememberName(joined[1]!));
        continue;
      }
    }
    if (source.contains(':')) {
      final label = _labelOf(_stripComment(source).trim());
      if (label != null && label.body.isNotEmpty && isWrittenName(label.label)) {
        labels.add(rememberName(label.label));
      }
    }
  }
  if (labels.isNotEmpty) {
    for (final line in doc.lines) {
      if (labels.isEmpty) break;
      final label = _labelOf(_stripComment(line.source).trim());
      final text = label?.body ?? line.source;
      final read = withIdentifiers(text, labels);
      if (read == text) continue;
      final used = identifierWordsIn(read);
      names.addAll(labels.where(used.contains));
      labels.removeAll(names);
    }
  }
  _pageNames[doc] = (revision: doc.sourceRevision, names: names);
  return names;
}

/// [source], a line of [doc], with identifiers for the names of the page.
String pageSource(NotepadDocument doc, String source) =>
    withIdentifiers(source, writtenNamesOf(doc));

ParsedNotepadLine classifyNotepadLine(
  String source, {
  required int lineIndex,
  required int firstCodeLineIndex,
}) {
  if (source.contains('@{') && !source.trimLeft().startsWith('fzn:')) {
    // The random identity of a line, `@{h5x3log…}`, is no formula to read.
    final references = _HiddenReferences(source);
    final parsed = classifyNotepadLine(references.text,
        lineIndex: lineIndex, firstCodeLineIndex: firstCodeLineIndex);
    return ParsedNotepadLine._(
        kind: parsed.kind,
        name: parsed.name,
        parameters: parsed.parameters,
        body: parsed.body == null ? null : references.restore(parsed.body!),
        imports: [for (final part in parsed.imports) references.restore(part)],
        directiveError: parsed.directiveError);
  }
  if (source.trim().isEmpty) {
    return ParsedNotepadLine.blank();
  }
  // Section headings (`## text`) and dividers (`---`). Checked before
  // comment stripping because `#` is a comment marker and `## heading`
  // would otherwise be stripped to empty.
  final trimmed = source.trim();
  if (trimmed.startsWith('## ')) {
    return ParsedNotepadLine.heading(trimmed.substring(3).trim());
  }
  // `# Trip to Rome` is a title as in Markdown, `# python style` a comment.
  if (isNotepadTitle(trimmed)) {
    return ParsedNotepadLine.heading(trimmed.substring(2).trim());
  }
  if (_dividerRegex.hasMatch(trimmed)) {
    return ParsedNotepadLine.divider();
  }

  // Inline plot: `plot(expr)` or `plot(expr, var, lo, hi)`.
  final plotMatch = _plotRegex.firstMatch(_stripComment(trimmed).trim());
  if (plotMatch != null) {
    final args = plotMatch.group(1)!;
    final parts = _splitTopLevelCommas(args);
    if (parts.length == 1) {
      return ParsedNotepadLine.plot(expression: parts[0].trim());
    } else if (parts.length == 4) {
      return ParsedNotepadLine.plot(
        expression: parts[0].trim(),
        variable: parts[1].trim(),
        lo: parts[2].trim(),
        hi: parts[3].trim(),
      );
    }
    // Wrong arg count — fall through to expression so the engine errors.
  } else if (_plotted(_stripComment(trimmed)) case final plot?) {
    return plot;
  }

  // FlatZinc detection runs BEFORE comment stripping because the
  // body may contain `//` inside string literals or as part of a
  // future spec extension; FlatZinc itself uses `%` for comments,
  // so leaving the body verbatim is safe for the dart_csp parser.
  final fznMatch = _flatzincDirectiveRegex.firstMatch(source);
  if (fznMatch != null) {
    final body = fznMatch.group(1) ?? '';
    return ParsedNotepadLine.flatzinc(body);
  }
  final asked = _stripComment(source).trim();
  final code =
      readBareList(asked) ?? closePlainBrackets(readLocalNumbers(asked));
  // `solve for r: A = pi r^2`
  final label = asksToSolve(code) ? null : _labelOf(code);
  if (label != null && !_totalWords.containsKey(label.label.toLowerCase())) {
    if (label.body.isEmpty) return ParsedNotepadLine.comment();
    // The label names the value, `Rent * 12`.
    final named = _identifierRegex.hasMatch(label.label) &&
        !kReservedNotepadNames.contains(label.label) &&
        !label.body.contains('=');
    return classifyNotepadLine(
        named ? '${label.label} = ${label.body}' : label.body,
        lineIndex: lineIndex,
        firstCodeLineIndex: firstCodeLineIndex);
  }
  final stripped = spellOutPi(readLogarithms(readNotation(
      label != null && label.body.isNotEmpty
          ? '${label.label.toLowerCase()} = ${label.body}'
          : code,
      anyFunction: true)));
  if (stripped.isEmpty) {
    // Entire line was a comment.
    return ParsedNotepadLine.comment();
  }

  final useMatch = _useDirectiveRegex.firstMatch(stripped);
  if (useMatch != null) {
    if (lineIndex != firstCodeLineIndex) {
      return ParsedNotepadLine.expression(stripped);
    }
    final raw = useMatch.group(1)!.trimLeft();
    // Quick sanity: the import list must start with an
    // identifier-ish char (letter / digit / underscore) or a comma
    // (which signals an attempted-but-empty import). Anything else
    // (`= 5`, `+ 5`, `(foo)`) means the user didn't intend a use
    // directive, so fall through to expression.
    if (raw.isEmpty || !_importListStartRegex.hasMatch(raw[0])) {
      return ParsedNotepadLine.expression(stripped);
    }
    final names = <String>[];
    for (final part in raw.split(',')) {
      final n = part.trim();
      if (n.isEmpty) continue;
      if (!_identifierRegex.hasMatch(n)) {
        return ParsedNotepadLine.useDirective(
          names,
          error: 'invalidImport:$n',
        );
      }
      if (!names.contains(n)) names.add(n);
    }
    if (names.isEmpty) {
      return ParsedNotepadLine.useDirective(names, error: 'emptyImportList');
    }
    return ParsedNotepadLine.useDirective(names);
  }

  // Bare total words, `total`, `Subtotal:`, `Summe`.
  final word = stripped.replaceFirst(RegExp(r'\s*[:=]$'), '').toLowerCase();
  if (_totalWords[word] ?? (_totalOf.hasMatch(word) ? 'total' : null) case final kind?) {
    return ParsedNotepadLine.aggregate(kind,
        word: stripped.replaceFirst(RegExp(r'\s*[:=]$'), ''));
  }

  final function =
      RegExp(r'^([A-Za-z_][A-Za-z0-9_]*)\s*\(([^()]*)\)\s*=(?!=)\s*(.+)$')
          .firstMatch(stripped);
  if (function != null && !kReservedNotepadNames.contains(function[1])) {
    final parameters = function[2]!.trim().isEmpty
        ? <String>[]
        : function[2]!.split(',').map((p) => p.trim()).toList();
    if (parameters.toSet().length == parameters.length &&
        parameters.every((p) =>
            RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(p) &&
            !kReservedNotepadNames.contains(p))) {
      return ParsedNotepadLine.assignment(function[1]!, function[3]!.trim(),
          parameters: List.unmodifiable(parameters));
    }
  }
  final asgMatch = _assignmentRegex.firstMatch(stripped);
  if (asgMatch != null) {
    final name = asgMatch.group(1)!;
    final body = asgMatch.group(2)!.trim();
    if ((!kReservedNotepadNames.contains(name) ||
            _definableNames.contains(name) || name == 'E' || name == 'I') &&
        body.isNotEmpty) {
      return ParsedNotepadLine.assignment(name, body);
    }
    // Reserved LHS or empty body — fall through to expression. The
    // engine will then complain about `Ans = 5` etc. with a clear
    // error rather than us silently shadowing a builtin.
  }

  return ParsedNotepadLine.expression(stripped);
}

/// Index of the first non-blank, non-comment line in [doc]. Returns
/// -1 if the doc is entirely empty / comments.
int firstCodeLineIndexOf(NotepadDocument doc) {
  for (var i = 0; i < doc.lines.length; i++) {
    final stripped = _stripComment(doc.lines[i].source).trim();
    if (stripped.isNotEmpty) return i;
  }
  return -1;
}

/// Build the document's name → cached-result scope.
///
/// Every line that produced a result contributes its 1-based
/// auto-alias (`line1`, `line2`, …); assignment lines additionally
/// contribute their explicit LHS. [externalScope] (typically
/// populated by Phase 6 from the doc's `use` imports) is seeded
/// first, so any in-doc assignment of the same name shadows it.
/// [names] limits the returned bindings without changing precedence. Callers
/// substituting symbolic values must retain the full scope because replacement
/// can introduce identifiers that weren't present in the original expression.
///
/// Callers that need to preprocess a *specific* line should remove
/// that line's own contributions from the returned scope before
/// calling [preprocessNotepadLine] — otherwise `x = x + 1` would
/// substitute its own previous result into itself. Cycle detection
/// proper lives in Phase 3.
Map<String, String> buildNotepadScope(
  NotepadDocument doc, {
  Map<String, String> externalScope = const {},
  NotepadLineParseCache? parseCache,
  Set<String>? names,
}) {
  final scope = <String, String>{};
  if (names != null && names.isEmpty) return scope;
  bool wanted(String name) => names == null || names.contains(name);
  for (final entry in externalScope.entries) {
    if (wanted(entry.key)) scope[entry.key] = entry.value;
  }
  final includeAliases =
      names == null || names.any((name) => RegExp(r'^line\d+$').hasMatch(name));

  final firstCode = firstCodeLineIndexOf(doc);
  for (var i = 0; i < doc.lines.length; i++) {
    final line = doc.lines[i];
    final parsed = parseCache?.parse(pageSource(doc, line.source),
            lineIndex: i, firstCodeLineIndex: firstCode) ??
        classifyNotepadLine(pageSource(doc, line.source),
            lineIndex: i, firstCodeLineIndex: firstCode);
    if (parsed.isFunction) {
      scope.remove(parsed.name);
      continue;
    }
    if (parsed.kind == NotepadLineKind.blank ||
        parsed.kind == NotepadLineKind.comment ||
        parsed.kind == NotepadLineKind.useDirective ||
        parsed.kind == NotepadLineKind.heading ||
        parsed.kind == NotepadLineKind.divider ||
        parsed.kind == NotepadLineKind.plot) {
      continue;
    }
    // FlatZinc lines contribute multiple scalar exports (one per
    // `:: output_var` annotation) plus their own `lineN` alias
    // bound to the formatted output text. Each export wins over a
    // pre-seeded external import.
    if (parsed.kind == NotepadLineKind.flatzinc) {
      final cached = line.cachedResult;
      if (cached != null && includeAliases && wanted('line${i + 1}')) {
        scope['line${i + 1}'] = cached;
      }
      for (final entry in line.cachedExports.entries) {
        if (wanted(entry.key)) scope[entry.key] = entry.value;
      }
      continue;
    }
    if (line.cachedResult == null) continue;
    final cached = DateTimeEvaluator.reusable(line.cachedResult!);
    if (includeAliases && wanted('line${i + 1}')) {
      scope['line${i + 1}'] = cached;
    }
    if (parsed.kind == NotepadLineKind.assignment && wanted(parsed.name!)) {
      scope[parsed.name!] = cached;
    }
  }
  return scope;
}

/// Substitute scope names + `Ans` into [parsed]'s body, producing
/// the string Phase 3 will pass to the engine.
///
/// Returns `null` for line kinds that aren't sent to the engine
/// (blank, comment, useDirective).
///
/// Scope names are matched longest-first with word-boundary
/// anchors so e.g. `total2` substitutes before `total`, and a
/// name like `pi` doesn't accidentally splice into `epigraph`.
/// The substitution wraps the value in parens (`(value)`) so
/// surrounding operators bind correctly.
/// Resolve cross-document references of the form `{doc:name}.varName`
/// or `{doc:name}.lineN`. [allDocs] is the full set of notepad
/// documents keyed by id. Returns the input with all resolvable
/// cross-refs replaced by their cached values.
String resolveCrossDocRefs(String input, Map<String, NotepadDocument> allDocs) {
  return input.replaceAllMapped(_crossDocRefRegex, (match) {
    final docName = match.group(1)!;
    final varName = match.group(2)!;

    // Find the target document by name (case-insensitive).
    final targetDoc = allDocs.values.firstWhere(
      (d) => d.name.toLowerCase() == docName.toLowerCase(),
      orElse: () => NotepadDocument(
        id: '',
        name: '',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        lines: [],
      ),
    );
    if (targetDoc.id.isEmpty) return match.group(0)!; // Not found.

    // Build the target doc's scope and look up the variable.
    final scope = buildNotepadScope(targetDoc);
    final value = scope[varName];
    if (value != null) return '($value)';

    return match.group(0)!; // Unresolved — leave as-is.
  });
}

/// Pattern: `{doc:name}.variable` where name can contain spaces.
final RegExp _crossDocRefRegex =
    RegExp(r'\{doc:([^}]+)\}\.([A-Za-z_][A-Za-z0-9_]*)');

String? preprocessNotepadLine(
  ParsedNotepadLine parsed, {
  required NotepadDocument doc,
  required int lineIndex,
  required Map<String, String> scope,
  Map<String, NotepadDocument>? allDocs,
  Map<String, String> externalScope = const {},
  Set<String>? resolvedReferenceVariables,
}) {
  if (parsed.body == null) return null;
  final references = _ProtectedResultReferences(doc, externalScope,
      extraSources: [parsed.body!, ...scope.values]);
  final out = _preprocessNotepadBody(parsed.body!,
      doc: doc,
      lineIndex: lineIndex,
      scope: scope,
      references: references,
      parameterOwner: parsed.isFunction ? lineIndex : null,
      expand: (source) => _expandNotepadFunctionCalls(source, doc, references),
      allDocs: allDocs);
  final resolved = references.restore(out);
  if (resolvedReferenceVariables != null && references._values.isNotEmpty) {
    final captured = <String>{
      for (final value in references._values.values)
        ...identifierWordsIn(references.restore(value.expression)),
    };
    final free = freeVariablesOfLine(
        ParsedNotepadLine.expression(resolved), const {});
    resolvedReferenceVariables.addAll(free.intersection(captured)
      ..removeAll(parsed.parameters ?? const <String>[]));
  }
  return resolved;
}

String _preprocessNotepadBody(
  String source, {
  required NotepadDocument doc,
  required int lineIndex,
  required Map<String, String> scope,
  required _ProtectedResultReferences references,
  required String Function(String) expand,
  int? parameterOwner,
  Map<String, NotepadDocument>? allDocs,
}) {
  // An answer in words, `"A = 36.87°"`, keeps its letters.
  if (_quotedAnswer.hasMatch(source)) return source;
  // Result values enter only after scalar substitution. A symbolic x produced
  // by a different row must not pick up an unrelated document scalar x here.
  var out = references.protect(source, parameterOwner: parameterOwner,
      sourceLineIndex: lineIndex);
  // Calculus dummy variables and recognized unit tokens own their syntax.
  // Protect them before function expansion and scalar substitution; bounds,
  // limit points and quantity magnitudes still use document scope.
  out = references.protectSyntax(out, scope);
  out = expand(out);

  // Resolve cross-document references before anything else.
  if (allDocs != null && out.contains('{doc:')) {
    out = resolveCrossDocRefs(out, allDocs);
  }

  if (out.contains('Ans')) {
    final ansValue = _resolveAns(doc, lineIndex);
    if (ansValue != null) {
      out = out.replaceAll(_ansPattern, '($ansValue)');
    }
  }

  // Numeric bindings cannot introduce another scope identifier. Substitute
  // them in one scan instead of sorting and visiting the entire document scope.
  // Symbolic bindings retain the original ordered replacement semantics.
  final matches = _scopeIdentifierRegex.allMatches(out).toList();
  if (matches.every((match) =>
      scope[match[0]] == null ||
      _scalarScopeValue.hasMatch(scope[match[0]]!) ||
      // The m of `9.81 m/s^2` is no name.
      UnitExpressionEvaluator.quantity.hasMatch(scope[match[0]]!))) {
    final substituted = out.replaceAllMapped(_scopeIdentifierRegex, (match) {
      if (_isKnownNotepadCallee(out, match)) return match[0]!;
      final value = scope[match[0]];
      return value == null
          ? match[0]!
          : '${factorBefore(out, match.start)}($value)';
    });
    return substituted;
  }
  final names = scope.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final name in names) {
    if (!out.contains(name)) continue;
    out = out.replaceAllMapped(_scopeIdentifierRegex,
        (match) => match[0] == name && !_isKnownNotepadCallee(out, match)
            ? '${factorBefore(out, match.start)}(${scope[name]!})'
            : match[0]!);
  }
  return out;
}

class _ProtectedResultValue {
  const _ProtectedResultValue(this.expression, this.parameterOwner);
  final String expression;
  final int? parameterOwner;
}

/// One synchronous preprocessing pass shares its markers through local calls.
/// Markers never reach caches, persistence, the mathematical engine or exports.
class _ProtectedResultReferences {
  _ProtectedResultReferences(this.doc, this.externalScope,
      {Iterable<String> extraSources = const []}) : _extraSources = extraSources;

  final NotepadDocument doc;
  final Map<String, String> externalScope;
  final Iterable<String> _extraSources;
  final _values = <String, _ProtectedResultValue>{};
  final _syntax = <String, String>{};
  Map<String, List<int>>? _lineIds;
  var _prefix = '\uE002';
  var _prefixReady = false;

  String _store(String value, int? parameterOwner) {
    if (!_prefixReady) {
      bool occupied(String token) =>
          _extraSources.any((source) => source.contains(token)) ||
          externalScope.values.any((source) => source.contains(token)) ||
          doc.lines.any((line) => line.source.contains(token) ||
              (line.cachedResult?.contains(token) ?? false));
      while (occupied(_prefix)) {
        _prefix += '\uE002';
      }
      _prefixReady = true;
    }
    final token = '$_prefix${_values.length}\uE003';
    _values[token] = _ProtectedResultValue(value, parameterOwner);
    return token;
  }

  String protect(String source, {int? parameterOwner, int? sourceLineIndex}) {
    final references = resultReferencesIn(source, strict: true);
    if (references.isEmpty) return source;
    _lineIds ??= <String, List<int>>{};
    if (_lineIds!.isEmpty) {
      for (var i = 0; i < doc.lines.length; i++) {
        (_lineIds![doc.lines[i].id] ??= <int>[]).add(i);
      }
    }
    final out = StringBuffer();
    var cursor = 0;
    for (final reference in references) {
      final targets = _lineIds![reference.lineId];
      if (targets == null) {
        throw const FormatException(
            'The referenced result is missing from this document.');
      }
      if (targets.length != 1) {
        throw const FormatException(
            'The referenced row ID is duplicated in this document.');
      }
      final targetIndex = targets.single;
      if (targetIndex == sourceLineIndex) {
        throw const FormatException('A row cannot use its own result.');
      }
      final target = doc.lines[targetIndex];
      final parsed = classifyNotepadLine(pageSource(doc, target.source),
          lineIndex: targetIndex, firstCodeLineIndex: firstCodeLineIndexOf(doc));
      if (!_isResultReferenceKind(parsed) ||
          (target.cachedResult?.startsWith(PlotSpec.prefix) ?? false)) {
        throw const FormatException(
            'This source row has no reusable mathematical result.');
      }
      if (target.cachedError != null ||
          (target.cachedResult?.startsWith('Error') ?? false)) {
        throw const FormatException(
            'Fix the referenced row before using its result.');
      }
      final value = target.cachedResult;
      if (value == null || value.trim().isEmpty) {
        throw const FormatException(
            'The referenced result is not ready. Recalculate its source row.');
      }
      out.write(source.substring(cursor, reference.start));
      out.write(_store(DateTimeEvaluator.reusable(value), parameterOwner));
      cursor = reference.end;
    }
    out.write(source.substring(cursor));
    return out.toString();
  }

  String protectSyntax(String source, Map<String, String> scope) {
    final protected = _protectLexicalSyntaxBindings(source, scope,
        excludedTokens: _syntax.keys.toSet());
    _syntax.addAll(protected.replacements);
    return protected.source;
  }

  /// A function may bind its own formal variables within a referenced formula.
  /// A caller's parameters cannot capture symbols belonging to a nested call.
  String bindParameters(
      String template, int owner, Map<String, String> parameters) {
    for (final entry in _values.entries.toList()) {
      if (entry.value.parameterOwner != owner ||
          !template.contains(entry.key)) {
        continue;
      }
      final value = entry.value.expression.replaceAllMapped(
          _identifierWordRegex, (match) {
        if (_isKnownNotepadCallee(entry.value.expression, match)) {
          return match[0]!;
        }
        final argument = parameters[match[0]];
        return argument == null ? match[0]! : '($argument)';
      });
      template = template.replaceAll(entry.key, _store(value, null));
    }
    return template;
  }

  String restore(String source) {
    // A derived function argument can contain an earlier marker. Expanding in
    // reverse creation order resolves that nesting without interpreting values
    // as new worksheet source or rebinding their free mathematical symbols.
    for (final entry in _values.entries.toList().reversed) {
      source = source.replaceAll(entry.key, '(${entry.value.expression})');
    }
    for (final entry in _syntax.entries) {
      source = source.replaceAll(entry.key, entry.value);
    }
    return source;
  }
}

/// Walk backward from [lineIndex] to the first answer-producing line above.
/// Plot displays and document structure never become the previous answer.
/// Return its `cachedResult` if it has
/// one; otherwise null (the engine will then see the literal
/// `Ans` and error, which Phase 3 turns into a "blocked by
/// line N" badge on dependents).
String? _resolveAns(NotepadDocument doc, int lineIndex) {
  final firstCode = firstCodeLineIndexOf(doc);
  for (var i = lineIndex - 1; i >= 0; i--) {
    final line = doc.lines[i];
    final parsed = classifyNotepadLine(pageSource(doc, line.source),
        lineIndex: i, firstCodeLineIndex: firstCode);
    if (!_isAnswerKind(parsed.kind)) continue;
    final value = line.cachedResult;
    return value == null ? null : DateTimeEvaluator.reusable(value);
  }
  return null;
}

bool _isAnswerKind(NotepadLineKind kind) =>
    kind == NotepadLineKind.assignment ||
    kind == NotepadLineKind.expression ||
    kind == NotepadLineKind.aggregate ||
    kind == NotepadLineKind.flatzinc;

String _stripComment(String source) {
  final m = _commentRegex.firstMatch(source);
  if (m == null) return source;
  return source.substring(0, m.start);
}

/// `//` or `#` anywhere in a line. We don't currently have string
/// literals in expressions, so the simple first-match heuristic is
/// correct for V1. If string literals ever appear, this needs to
/// skip matches that fall inside quoted text.
final RegExp _commentRegex = RegExp(r'(//|#)');
final RegExp _useDirectiveRegex = RegExp(r'^use\s+(.+)$');
// `=(?!=)` keeps `name == value` out of the assignment route — that's
// a relational predicate (round 110) the engine handles via the
// preprocessor's `Eq(...)` rewrite.
final RegExp _assignmentRegex = RegExp(
  r'^([A-Za-z_][A-Za-z0-9_]*)\s*=(?!=)\s*(.+)$',
);
final RegExp _identifierRegex = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
final RegExp _importListStartRegex = RegExp(r'[A-Za-z_0-9,]');
final RegExp _identifierWordRegex =
    RegExp('$_notepadNumberToken|([A-Za-z_][A-Za-z0-9_]*)');

Iterable<RegExpMatch> _identifierWordMatches(String source) =>
    _identifierWordRegex.allMatches(source).where((match) => match[1] != null);

/// `fzn:` directive — must be the first non-whitespace token on the
/// notepad line. Body captures everything after the colon and any
/// immediately following whitespace, including embedded newlines
/// (the screen's TextField uses `maxLines: null` so a single
/// NotepadLine.source can carry multi-line FlatZinc).
/// `plot sin(x) and cos(x) from 0 to 5`, as the calculator reads it
ParsedNotepadLine? _plotted(String line) {
  final request = readPlotRequest(line);
  if (request == null || request.plots.isEmpty || request.plots.length > 4) {
    return null;
  }
  // `plot f(x)`: the page knows f.
  final called = RegExp(r'^[A-Za-z]\w*\(x\)$');
  bool isPlot(String curve) =>
      called.hasMatch(curve) || isCurve(curve, letters: true);
  if (!request.plots.every(isPlot)) {
    return null;
  }
  return ParsedNotepadLine.plot(
      expression: request.plots.join('; '),
      lo: '${request.from ?? -10}',
      hi: '${request.to ?? 10}');
}

final RegExp _plotRegex = RegExp(r'^plot\((.+)\)\s*$');

/// Split a string by top-level commas (depth-0 only).
List<String> _splitTopLevelCommas(String s) {
  final parts = <String>[];
  int depth = 0;
  int start = 0;
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (c == '(' || c == '[') depth++;
    if (c == ')' || c == ']') depth--;
    if (c == ',' && depth == 0) {
      parts.add(s.substring(start, i));
      start = i + 1;
    }
  }
  parts.add(s.substring(start));
  return parts;
}

final RegExp _flatzincDirectiveRegex = RegExp(
  r'^\s*fzn:\s*([\s\S]*)$',
  caseSensitive: true,
);

/// Names declared with a `:: output_var` annotation in a FlatZinc
/// source. Matched statically so the dependency graph can be built
/// before any evaluation runs. Only scalar output_var names are
/// surfaced; array outputs (`output_array(...)`) stay in the
/// formatted result text but don't enter the document scope, since
/// a single FlatZinc array doesn't map cleanly to a scalar scope
/// value.
Set<String> flatzincOutputVarsIn(String source) {
  final out = <String>{};
  for (final m in _flatzincOutputVarRegex.allMatches(source)) {
    out.add(m.group(1)!);
  }
  return out;
}

/// Parse the standard FlatZinc output format into `name → value`
/// pairs for scalar (non-array) assignments. Array lines (`name =
/// array1d(...);`) are skipped — see [flatzincOutputVarsIn] for the
/// rationale. Anything between `=====UNSATISFIABLE=====` or after
/// the first `----------` separator is also ignored, so multi-
/// solution outputs only contribute the first solution's bindings.
Map<String, String> parseFlatZincScalarOutputs(String output) {
  final out = <String, String>{};
  final firstSolution = output.split('\n----------').first;
  if (firstSolution.contains('=====UNSATISFIABLE=====')) return out;
  for (final line in firstSolution.split('\n')) {
    final m = _flatzincScalarLineRegex.firstMatch(line);
    if (m == null) continue;
    out[m.group(1)!] = m.group(2)!.trim();
  }
  return out;
}

final RegExp _flatzincOutputVarRegex = RegExp(
  r'\b([A-Za-z_][A-Za-z0-9_]*)\b\s*::\s*output_var\b',
);
final RegExp _flatzincScalarLineRegex = RegExp(
  // Value disallows `(` so array1d(...) / array2d(...) lines fall
  // through. A scalar value is a number, a sign-prefixed number,
  // or `true`/`false` — no parens.
  r'^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*([^;(]+?)\s*;\s*$',
);

// ---------------------------------------------------------------------------
// Phase 3: dependency graph + topological evaluation.
// ---------------------------------------------------------------------------

/// Every identifier-like word in [source]. Stable ordering of first
/// appearance; duplicates collapsed. Used by both the dependency
/// graph (filter against scope keys) and the free-var tag (filter
/// against scope keys + reserved CAS names).
Set<String> identifierWordsIn(String source) {
  final out = <String>{};
  for (final m in _identifierWordMatches(_maskResultReferenceTokens(source))) {
    out.add(m.group(0)!);
  }
  return out;
}

/// Word spans owned by calculus operations, solve and inline unit syntax.
final _equationLine = RegExp(r'^[^=<>!:,;"]+=[^=<>!:,;"]+$');
final _singleLetter =
    RegExp(r'(?<![A-Za-z_])(?![eEIi](?![A-Za-z_]))[A-Za-z](?![A-Za-z_\d(])');

final _timesDigit = RegExp(r'(?<=(?<![A-Za-z_.\d])\d+(?:\.\d+)?)(?<!(?<![\w.])0)x(\d)(?![\w.])');
final _quotedAnswer = RegExp(r'^\s*"[^"]*"\s*$');

final _afterNumber = RegExp(r'(?<=(?<![A-Za-z_\d.])[\d.]+ )([A-Za-z]+)(?![A-Za-z_\d(])');
final _perTime = RegExp(
    r'(?<=\d\s?)(nm|µm|mm|cm|dm|km|m|mi|ft|kg|g|mg|L|l|kWh|J|N)/(h|s|min)(?![A-Za-z_\d(])');

/// Whether the letter from [start] is one of several in a row that all have
/// a value: `m g h`, `1/2 m v^2`.
bool _besideName(
    String source, int start, int end, bool Function(String) isDefined) {
  final word = source.substring(start, end);
  if (word.length > 1 || !isDefined(word) || identical(isDefined, _everyName)) return false;
  final before = RegExp(r'(?<![\w.])([A-Za-z])(?:\^\d+)?\s+$')
      .firstMatch(source.substring(0, start))?[1];
  final after = RegExp(r'^\s+([A-Za-z])(?!\w)').firstMatch(source.substring(end))?[1];
  return [before, after].any((n) => n != null && n != word && isDefined(n));
}

/// Takes every name for a defined one, to learn which ones a line may need.
bool _everyName(String name) => true;

/// Formal output variables stay visible to free-variable analysis. Positions let
/// same name remain free in bounds, limit points or quantity magnitudes.
Map<int, ({int end, String name, bool outputVariable})> _lexicalSyntaxBindings(
    String source, bool Function(String) isDefined,
    {Map<String, String> values = const {}}) {
  // `3 g` is three times g where the page has a g. `3 g + 1 kg` and
  // `5 m to cm` stay lengths and weights.
  if (_quotedAnswer.hasMatch(source)) {
    return {
      for (final m in _identifierWordMatches(source))
        m.start: (end: m.end, name: m[0]!, outputVariable: false)
    };
  }
  final lone = UnitExpressionEvaluator.loneQuantity.firstMatch(source);
  if (lone != null &&
      isDefined(lone[1]!) &&
      !UnitExpressionEvaluator.staysUnit(source, values[lone[1]])) {
    return const {};
  }
  if (_timesDigit.hasMatch(source)) {
    // `3x4` is a product, unless there is an x4.
    final times = [
      for (final m in _timesDigit.allMatches(source))
        if (!isDefined(m[0]!)) m
    ];
    if (times.isNotEmpty) {
      var rest = source;
      for (final m in times.reversed) {
        rest = rest.replaceRange(m.start, m.start + 1, '*');
      }
      return {
        for (final e in _lexicalSyntaxBindings(rest, isDefined).entries)
          e.key: e.value,
        for (final m in times)
          m.start: (end: m.end, name: '*${m[1]}', outputVariable: false),
      };
    }
  }
  // `x^2 = 4` asks for x, whatever the page says of x. Another letter without
  // a value would be the one in question.
  if (_equationLine.hasMatch(source) && !identical(isDefined, _everyName)) {
    final letters = _singleLetter.allMatches(source).toList();
    final wanted = [
      for (final l in const ['x', 'y', 'z', 't', 'n', 'a', 'b', 'c'])
        if (letters.any((m) => m[0] == l)) l,
      for (final m in letters) m[0]!,
    ].firstOrNull;
    if (wanted != null && letters.every((m) => isDefined(m[0]!))) {
      return {
        for (final m in letters)
          if (m[0] == wanted)
            m.start: (end: m.end, name: wanted, outputVariable: false)
      };
    }
  }
  final bindings = <int, ({int end, String name, bool outputVariable})>{
    for (final span in UnitExpressionEvaluator.syntaxIdentifierSpans(
        source.replaceFirst(RegExp(r'\sto\s(?=\s*\S+\s*$)'), ' in ')))
      if (!_besideName(source, span.start, span.end, isDefined))
        span.start: (
        end: span.end,
        name: source.substring(span.start, span.end),
        outputVariable: false,
      ),
  };
  // `density in kg/m^3`: a unit, whatever the page says of m
  if (_targetUnit.firstMatch(source) case final target?) {
    final words = RegExp('[A-Za-zµ]+').allMatches(target[1]!).toList();
    if (words.every((w) => CalcUnits.byName(w[0]!) != null)) {
      final from = target.end - target[1]!.length;
      for (final w in words) {
        bindings.putIfAbsent(from + w.start,
            () => (end: from + w.end, name: w[0]!, outputVariable: false));
      }
    }
  }
  // `50 km/h * 90 min` and `5 m/s^2`: hours and seconds, right after a unit
  for (final m in _perTime.allMatches(source)) {
    for (final (group, start) in [(1, m.start), (2, m.end - m[2]!.length)]) {
      bindings.putIfAbsent(start,
          () => (end: start + m[group]!.length, name: m[group]!, outputVariable: false));
    }
  }
  // `5 m/s * 3 s`, where `s = 100 m`: as `3 s` alone
  for (final m in _afterNumber.allMatches(source)) {
    if (!UnitExpressionEvaluator.staysUnit('1 ${m[1]}', values[m[1]]) ||
        _besideName(source, m.start, m.end, isDefined)) {
      continue;
    }
    bindings.putIfAbsent(
        m.start, () => (end: m.end, name: m[1]!, outputVariable: false));
  }
  if (!source.contains('integrate') && !source.contains('limit') &&
      !source.contains('solve') && !source.contains('diff') &&
      !source.contains('d/dx') && !source.contains('series') &&
      !source.contains('taylor') && !source.contains('sum') &&
      !source.contains('product') && !source.contains('subst') &&
      !source.contains('poly') &&
      !_curveCall.hasMatch(source)) {
    return bindings;
  }
  final syntaxCalls = RegExp(r'(d/dx|[A-Za-z_][A-Za-z0-9_]*)\s*\(');
  for (final call in syntaxCalls.allMatches(source)) {
    final name = call[1];
    if (curveFunctions.contains(name) || _ofPolynomials.contains(name)) {
      // Their x is the axis, whatever the page says of x.
      final end = _closingBracket(source, call.end - 1);
      final both = name == 'implicitdiff' || name == 'gradient';
      for (final x in RegExp('(?<![A-Za-z_])${both ? '[xy]' : 'x'}(?![A-Za-z_0-9])')
          .allMatches(source.substring(0, end), call.end)) {
        bindings[x.start] = (end: x.end, name: x[0]!, outputVariable: false);
      }
      continue;
    }
    if (name != 'integrate' && name != 'limit' && name != 'solve' &&
        name != 'diff' && name != 'd/dx' && name != 'series' &&
        name != 'taylor' && name != 'linsolve' && name != 'sum' &&
        name != 'product' && name != 'subst') {
      continue;
    }
    final open = call.end - 1;
    var depth = 1;
    var end = open + 1;
    for (; end < source.length; end++) {
      if (source[end] == '(') depth++;
      if (source[end] == ')') depth--;
      if (depth == 0) break;
    }
    if (depth != 0) continue;
    final input = '$name${source.substring(open, end + 1)}';
    if (name == 'linsolve') {
      final system = parseLinearSystemArguments(input);
      for (final word in _identifierWordMatches(source.substring(open, end))) {
        if (system == null || !system.symbols.contains(word[0])) continue;
        bindings[open + word.start] =
            (end: open + word.end, name: word[0]!, outputVariable: false);
      }
      continue;
    }
    final args = switch (name) {
      'integrate' => parseIntegralArguments(input),
      'limit' => parseLimitArguments(input),
      'solve' => parseSolveArguments(input),
      'series' || 'taylor' => parseSeriesArguments(input),
      'sum' || 'product' => _indexedArguments(input, 4),
      'subst' => _indexedArguments(input, 3),
      _ => parseDifferentiationArguments(input),
    };
    if (args == null) {
      continue;
    }
    if (name == 'd/dx') {
      // The supported operator spelling owns only these callee fragments;
      // ordinary variables named d or dx elsewhere remain mathematical names.
      bindings[call.start] =
          (end: call.start + 1, name: 'd', outputVariable: false);
      bindings[call.start + 2] =
          (end: call.start + 4, name: 'dx', outputVariable: false);
    }
    final outputVariable = name == 'diff' || name == 'd/dx' ||
        name == 'series' || name == 'taylor' ||
        (name == 'integrate' && args.length == 2);
    List<({int start, int end})> ranges(int start, int finish) {
      var position = start;
      final result = <({int start, int end})>[];
      var nesting = 0;
      for (var i = start; i < finish; i++) {
        if ('([{'.contains(source[i])) nesting++;
        if (')]}'.contains(source[i])) nesting--;
        if (source[i] == ',' && nesting == 0) {
          result.add((start: position, end: i));
          position = i + 1;
        }
      }
      result.add((start: position, end: finish));
      return result;
    }

    final callRanges = ranges(open + 1, end);
    final integrand = callRanges.first;
    var declaration = callRanges[1];
    if (name == 'integrate' && args.length == 4 && callRanges.length == 2) {
      var start = declaration.start;
      var finish = declaration.end;
      while (source[start].trim().isEmpty) {
        start++;
      }
      while (source[finish - 1].trim().isEmpty) {
        finish--;
      }
      declaration = ranges(start + 1, finish - 1).first;
    }
    final tokens = RegExp(
        r'[A-Za-z_][A-Za-z_0-9]*|(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?');
    for (final range in [integrand, declaration]) {
      for (final token
          in tokens.allMatches(source.substring(range.start, range.end))) {
        if (token[0] != args[1]) continue;
        final position = range.start + token.start;
        bindings[position] = (
          end: range.start + token.end,
          name: args[1],
          // A nested formal output cannot escape an enclosing bound scope.
          outputVariable: outputVariable &&
              (bindings[position]?.outputVariable ?? true),
        );
      }
    }
  }
  return bindings;
}

Set<String> _unboundIdentifierWords(String source,
    {bool Function(String)? isDefined,
    bool includeOutputVariables = false,
    bool excludeKnownCallees = false}) {
  source = _maskResultReferenceTokens(source);
  final bindings = _lexicalSyntaxBindings(source, isDefined ?? (_) => false);
  return {
    for (final word in _identifierWordMatches(source))
      if ((!bindings.containsKey(word.start) ||
              (includeOutputVariables && bindings[word.start]!.outputVariable)) &&
          (!excludeKnownCallees || !_isKnownNotepadCallee(source, word))) word[0]!
  };
}

/// [text] is a source with names in place of its result references.
class _HiddenReferences {
  _HiddenReferences(String source) {
    // An unfinished `@{` stays as it is.
    text = source.replaceAllMapped(RegExp(r'@\{([^{}\r\n]*)(\}?)'), (m) {
      final name = 'Zqv${String.fromCharCode(97 + _tokens.length ~/ 26 % 26)}'
          '${String.fromCharCode(97 + _tokens.length % 26)}';
      _tokens[name] = m[0]!;
      return name;
    });
  }

  late final String text;
  final _tokens = <String, String>{};

  String restore(String value) => _tokens.isEmpty
      ? value
      : value.replaceAllMapped(
          RegExp('Zqv[a-z]{2}'), (m) => _tokens[m[0]] ?? m[0]!);
}

/// Keep source offsets stable for lexical analysis while treating each result
/// reference as one atomic value. Row identities are never mathematical names.
String _maskResultReferenceTokens(String source) {
  if (!source.contains('@{')) return source;
  // Invalid and half-typed references are still not mathematical identifiers.
  // Strict preprocessing diagnoses them; dependency discovery must not first
  // block on an accidental scalar whose name happens to occur in the payload.
  return source.replaceAllMapped(
      RegExp(r'@\{[^}\r\n]*(?:\}|(?=[\r\n]|$))'),
      (match) => '0'.padRight(match.end - match.start));
}

class _ProtectedSyntaxBindings {
  const _ProtectedSyntaxBindings(this.source, this.replacements);
  final String source;
  final Map<String, String> replacements;
  String restore(String value) {
    for (final replacement in replacements.entries) {
      value = value.replaceAll(replacement.key, replacement.value);
    }
    return value;
  }
}

_ProtectedSyntaxBindings _protectLexicalSyntaxBindings(
    String source, Map<String, String> scope,
    {Set<String> excludedTokens = const {}}) {
  final bindings = _lexicalSyntaxBindings(source, scope.containsKey, values: scope);
  if (bindings.isEmpty) return _ProtectedSyntaxBindings(source, const {});
  final starts = bindings.keys.toList()..sort();
  final output = StringBuffer();
  final replacements = <String, String>{};
  var cursor = 0;
  var sequence = 0;
  for (final start in starts) {
    final binding = bindings[start]!;
    String token;
    do {
      // Private-use characters cannot be a scalar/function identifier, so
      // these markers cannot pick up a document binding during expansion.
      token = '\uE000${sequence++}\uE001';
    } while (excludedTokens.contains(token) || source.contains(token) ||
        scope.values.any((value) => value.contains(token)));
    output.write(source.substring(cursor, start));
    output.write(token);
    replacements[token] = binding.name;
    cursor = binding.end;
  }
  output.write(source.substring(cursor));
  return _ProtectedSyntaxBindings(output.toString(), replacements);
}

/// In-document dependencies for a parsed line: the subset of
/// [scopeKeys] that appears as an identifier in [parsed]'s body.
/// `Ans` is handled separately by the evaluator and isn't a scope
/// key, so it doesn't show up here.
///
/// FlatZinc lines are independent — the body uses FlatZinc's own
/// variable namespace, which is unrelated to the document scope —
/// so they never produce dependency edges.
Set<String> dependenciesOfLine(
  ParsedNotepadLine parsed,
  Set<String> scopeKeys, {
  bool excludeKnownCallees = false,
}) {
  if (parsed.kind == NotepadLineKind.flatzinc) return const {};
  final body = parsed.body;
  if (body == null) return const {};
  final words = _unboundIdentifierWords(body,
      isDefined: scopeKeys.contains,
      excludeKnownCallees: excludeKnownCallees);
  if (parsed.kind == NotepadLineKind.plot) {
    // A plot's coordinate is lexical in its body, but range bounds are normal
    // document expressions (x=2; plot(x,x,-x,x) deliberately uses both roles).
    words.remove(parsed.name);
    for (final bound in parsed.imports) {
      words.addAll(_unboundIdentifierWords(bound,
          isDefined: scopeKeys.contains,
          excludeKnownCallees: excludeKnownCallees));
    }
  }
  return words
      .where((word) =>
          scopeKeys.contains(word) &&
          !(parsed.parameters?.contains(word) ?? false))
      .toSet();
}

/// Identifiers in [parsed]'s body that don't resolve to anything —
/// neither a scope name nor a reserved CAS function / constant.
/// Surfaced by the UI as the `free: x, y` tag (decision #15).
///
/// Fully bound calculus variables and unit syntax are excluded. Differentiation
/// and indefinite integration retain their formal variable in symbolic output.
Set<String> freeVariablesOfLine(
  ParsedNotepadLine parsed,
  Set<String> scopeKeys,
) {
  // FlatZinc identifiers live in their own namespace; surfacing
  // them as "free vars" in the doc would be misleading noise.
  if (parsed.kind == NotepadLineKind.flatzinc) return const {};
  final body = parsed.body;
  // `"3 R 2"` is an answer in words.
  if (body == null || RegExp(r'^"[^"]*"$').hasMatch(body.trim())) return const {};
  final words = _unboundIdentifierWords(body,
      isDefined: scopeKeys.contains,
      includeOutputVariables: true, excludeKnownCallees: true);
  if (parsed.kind == NotepadLineKind.plot) {
    words.remove(parsed.name);
    for (final bound in parsed.imports) {
      words.addAll(_unboundIdentifierWords(bound,
          isDefined: scopeKeys.contains,
          includeOutputVariables: true, excludeKnownCallees: true));
    }
  }
  // `3/4 to %`, `0.5 to fraction`: what a result is to look like
  final form = _toForm.firstMatch(body);
  if (form != null) {
    final value = body.substring(0, form.start);
    words.removeWhere((id) =>
        RegExp('\\b$id\\b').hasMatch(form[0]!) &&
        !RegExp('\\b$id\\b').hasMatch(value));
  }
  return words
      .where((id) =>
          !scopeKeys.contains(id) &&
          !kReservedNotepadNames.contains(id) &&
          id != 'Ans' &&
          !(_spanWords.contains(id) &&
              RegExp('\\d\\s+$id(?!\\w)').hasMatch(body)) &&
          // `unit([3, 4])`
          !(calcFunctions.containsKey(id) && RegExp('\\b$id\\(').hasMatch(body)) &&
          // `1.75 m to ft + in`, `5.5 h to h and min`
          !(_toSeveralUnits.hasMatch(body) &&
              (const {'to', 'and'}.contains(id) || hasMeaning(id))) &&
          // `2 pi r with r = 3`
          !(id == 'where' && body.contains(RegExp(r'\swhere\s+\w+\s*='))) &&
          !RegExp('\\S(?:\\s+(?:with|where|when|for|and|mit|für|und|avec|pour|et|con|para|y)\\s+|\\s*,\\s*)$id\\s*=(?!=)')
              .hasMatch(body) &&
          // `10 apples / 4` counts apples.
          !(id.length > 2 &&
              !body.contains(RegExp(r'[=^(]')) &&
              RegExp('\\d\\s+$id(?!\\w)').hasMatch(body)) &&
          // The imaginary unit, unless the note defines it
          id != 'i' &&
          !(parsed.parameters?.contains(id) ?? false))
      .toSet();
}

final _toForm = RegExp(
    r'\s(?:to|in|as)\s+(?:%|‰|percent|permille|(?:simple\s+|improper\s+)?fraction|frac|improper|rational|rat|mixed|'
    r'(?:bin|binary|oct|octal|hex|hexadecimal|duo|duodecimal|dec|decimal)\s*\d*|base\s*\d+|bases|'
    r'\d+\s+(?:decimals?|digits?|places?|decimal\s+places)|sci|scientific|eng|engineering|simple|optimal|'
    r'roman|bijective|unicode|time|dms|sexa(?:gesimal)?|(?:prime\s+)?factors?|rect(?:angular)?|complex|'
    r'polar|cis|phasor|unix|timestamp|date|words)\s*$');
final _toSeveralUnits = RegExp(
    r'\d.*\s(?:to|in|as)\s+[A-Za-z]+(?:(?:\s*\+\s*|\s+and\s+)[A-Za-z]+)+\s*$');

/// `# Trip to Rome` and `## Hotels` begin a section, `# a comment` does not.
bool isNotepadTitle(String line) =>
    line.startsWith('## ') ||
    RegExp(r'^# +[A-ZÀ-ÖØ-Þ0-9][^=;{}]*$').hasMatch(line);

final _targetUnit = RegExp(
    r'\s(?:in|to)\s+([A-Za-zµ]+(?:\^?[23²³])?(?:\s?[/*·]\s?[A-Za-zµ]+(?:\^?[23²³])?)+)$');
const _ofPolynomials = {'polydiv', 'polygcd', 'polyresultant', 'polydiscriminant'};
final _curveCall = RegExp('\\b(?:${curveFunctions.join('|')})\\(');

int _closingBracket(String s, int open) {
  var depth = 0;
  for (var i = open; i < s.length; i++) {
    if (s[i] == '(') depth++;
    if (s[i] == ')' && --depth == 0) return i;
  }
  return s.length;
}

const _spanWords = {
  'day', 'days', 'week', 'weeks', 'month', 'months', 'year', 'years' //
};

/// The [count] arguments of `sum(k^2, k, 1, 10)` or `subst(x^2, x, 3)`, or null
/// if the second is no name, `sum(1, 2, 3)`.
List<String>? _indexedArguments(String call, int count) {
  final args = <String>[];
  var depth = 0, from = 0;
  for (var i = 0; i < call.length; i++) {
    if (')]}'.contains(call[i])) depth--;
    if (depth == 1 && call[i] == ',' || depth == 0 && call[i] == ')') {
      args.add(call.substring(from, i).trim());
      from = i + 1;
    }
    if ('([{'.contains(call[i]) && depth++ == 0) from = i + 1;
  }
  return args.length == count && RegExp(r'^[A-Za-z]\w*$').hasMatch(args[1])
      ? args
      : null;
}

/// Expand balanced calls with simultaneous lexical substitution. Definitions
/// already have their captured document bindings resolved by the dependency
/// walker. A function is never entered into the scalar substitution scope.
final _notepadCallPattern = RegExp(r'([A-Za-z_][A-Za-z0-9_]*)\s*\(');
bool _mayCallNotepadFunction(String input) => _notepadCallPattern
    .allMatches(input)
    .any((m) => !kReservedNotepadNames.contains(m[1]));

String expandNotepadFunctionCalls(String input, NotepadDocument doc) {
  final references =
      _ProtectedResultReferences(doc, const {}, extraSources: [input]);
  return references.restore(_expandNotepadFunctionCalls(
      references.protect(input), doc, references));
}

String _expandNotepadFunctionCalls(String input, NotepadDocument doc,
    _ProtectedResultReferences references) {
  if (!_mayCallNotepadFunction(input)) return input;
  final definitions =
      <String, ({ParsedNotepadLine parsed, NotepadLine line, int index})>{};
  final first = firstCodeLineIndexOf(doc);
  for (var i = 0; i < doc.lines.length; i++) {
    final parsed = classifyNotepadLine(pageSource(doc, doc.lines[i].source),
        lineIndex: i, firstCodeLineIndex: first);
    if (parsed.isFunction) {
      definitions[parsed.name!] = (parsed: parsed, line: doc.lines[i], index: i);
    } else if (parsed.kind == NotepadLineKind.assignment) {
      definitions.remove(parsed.name);
    }
  }
  final referenceTemplates = <String, bool>{};
  bool hasReferences(String name, Set<String> visiting) {
    final cached = referenceTemplates[name];
    if (cached != null) return cached;
    final definition = definitions[name];
    if (definition == null || !visiting.add(name)) return false;
    final source = definition.parsed.body ?? '';
    final found = resultReferencesIn(source).isNotEmpty ||
        _notepadCallPattern.allMatches(_maskResultReferenceTokens(source))
            .any((call) => hasReferences(call[1]!, visiting));
    visiting.remove(name);
    return referenceTemplates[name] = found;
  }

  String expand(String source, int depth) {
    if (depth > 32 || source.length > 100000) {
      throw const FormatException('Function expansion exceeds its limit');
    }
    final output = StringBuffer();
    var cursor = 0;
    for (final match in _scopeIdentifierRegex.allMatches(source)) {
      if (match.start < cursor) continue;
      final definition = definitions[match[0]];
      if (definition == null) continue;
      var open = match.end;
      while (open < source.length && source[open].trim().isEmpty) {
        open++;
      }
      if (open >= source.length || source[open] != '(') continue;
      var nesting = 1;
      var start = open + 1;
      var end = start;
      final arguments = <String>[];
      for (; end < source.length; end++) {
        final char = source[end];
        if (char == '(' || char == '[') nesting++;
        if (char == ')' || char == ']') nesting--;
        if (nesting == 0) {
          if (source.substring(start, end).trim().isNotEmpty ||
              arguments.isNotEmpty) {
            arguments.add(source.substring(start, end));
          }
          break;
        }
        if (char == ',' && nesting == 1) {
          arguments.add(source.substring(start, end));
          start = end + 1;
        }
      }
      if (nesting != 0) throw FormatException('Unclosed call to ${match[0]}');
      final parameters = definition.parsed.parameters!;
      if (arguments.length != parameters.length ||
          arguments.any((a) => a.trim().isEmpty)) {
        throw FormatException(
            '${match[0]} expects ${parameters.length} arguments');
      }
      final cachedTemplate = definition.line.cachedResult;
      if (cachedTemplate == null || definition.line.cachedError != null) {
        throw FormatException('Function ${match[0]} is unavailable');
      }
      final bindings = <String, String>{
        for (var i = 0; i < parameters.length; i++)
          parameters[i]: expand(arguments[i], depth + 1),
      };
      var template = cachedTemplate;
      if (hasReferences(match[0]!, <String>{})) {
        // The ordinary cache is a displayable expression. Rebuild only the
        // reference-bearing templates so captured symbolic values retain their
        // boundaries through nested calls, without persisting private markers.
        final scope = buildNotepadScope(doc,
            externalScope: references.externalScope)
          ..remove('line${definition.index + 1}')
          ..remove(definition.parsed.name);
        for (final parameter in parameters) {
          scope.remove(parameter);
        }
        template = _preprocessNotepadBody(definition.parsed.body!,
            doc: doc,
            lineIndex: definition.index,
            scope: scope,
            references: references,
            parameterOwner: definition.index,
            expand: (body) => expand(body, depth + 1));
      }
      template = references.bindParameters(template, definition.index, bindings);
      var expandedLength = template.length;
      final body = template.replaceAllMapped(_scopeIdentifierRegex, (m) {
        final value = bindings[m[0]];
        if (value == null) return m[0]!;
        expandedLength += value.length + 2 - m[0]!.length;
        if (expandedLength > 100000) {
          throw const FormatException('Function expansion exceeds its limit');
        }
        return '($value)';
      });
      output.write(source.substring(cursor, match.start));
      output.write('(${expand(body, depth + 1)})');
      if (output.length > 100000) {
        throw const FormatException('Function expansion exceeds its limit');
      }
      cursor = end + 1;
    }
    output.write(source.substring(cursor));
    final result = output.toString();
    if (result.length > 100000) {
      throw const FormatException('Function expansion exceeds its limit');
    }
    return result;
  }

  return expand(input, 0);
}

/// Scalar and function names available to dependency/free-variable UI helpers.
Set<String> notepadScopeNames(NotepadDocument doc,
    {Map<String, String> externalScope = const {}}) {
  final names =
      buildNotepadScope(doc, externalScope: externalScope).keys.toSet();
  final firstCode = firstCodeLineIndexOf(doc);
  for (var i = 0; i < doc.lines.length; i++) {
    final parsed = classifyNotepadLine(pageSource(doc, doc.lines[i].source),
        lineIndex: i, firstCodeLineIndex: firstCode);
    if (parsed.isFunction) names.add(parsed.name!);
  }
  return names;
}
