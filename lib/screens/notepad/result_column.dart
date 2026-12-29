// lib/screens/notepad/result_column.dart
//
// The result column beside each worksheet line.

part of '../notepad_screen.dart';

/// What was probably meant by [source], which has a result: `1000` by `1.000`
/// where the comma is decimal, `sin(30°)` by `sin(30)` in radians.
String? _meantInstead(String source, String? result) =>
    pointedThousandsMeant(source) ??
    bytesMeant(source) ??
    rateMeant(source, result ?? '') ??
    (AppState().angleMode == CalcAngleMode.radians
        ? degreesMeant(source)
        : null);

/// Words such as `rnet` that have no value: perhaps a slip. A result like
/// `c + 5` says by itself that c is open, and an unfinished line says nothing.
List<String> _namesWithoutValue(NotepadLine line) =>
    (line.cachedResult ?? '').isEmpty
        ? const []
        : [
            for (final name in line.cachedFreeVars)
              // `Friday` has been found without a value for `weekday`, and in
              // `13.2 in` it is a unit.
              if (name.length > 1 &&
                  RegExp('(?<!\\w|\\d )${RegExp.escape(name)}(?!\\w)')
                      .hasMatch(line.cachedResult!))
                name
          ];

class _NotepadResultColumn extends StatelessWidget {
  final NotepadLine line;
  final bool isPending;
  final void Function(String lineId) onScrollToLineId;
  final bool alignStart;
  final VoidCallback? onFormatCycle;
  final CalculatorEngine engine;
  final VoidCallback? onOpenGraph;
  final VoidCallback? onUseResult;
  final ValueChanged<String>? onCorrect;

  /// What has a value on this page
  final Set<String> scopeNames;

  const _NotepadResultColumn({
    required this.line,
    required this.isPending,
    required this.onScrollToLineId,
    required this.engine,
    this.onOpenGraph,
    this.onUseResult,
    this.onCorrect,
    this.scopeNames = const {},
    this.alignStart = false,
    this.onFormatCycle,
  });

  @override
  Widget build(BuildContext context) {
    if (line.source.trim().isEmpty) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    final align = alignStart ? Alignment.centerLeft : Alignment.centerRight;
    final textAlign = alignStart ? TextAlign.left : TextAlign.right;

    // Phase 5 pending state: greyed-out previous value (or a small
    // spinner if no previous value to grey) + progress dot.
    if (isPending) {
      return Align(
        alignment: align,
        child: _buildPendingWidget(context, textAlign),
      );
    }

    if (line.cachedError != null) {
      return Align(
        alignment: align,
        child: _buildErrorWidget(context, line.cachedError!, textAlign),
      );
    }

    final rawRes = line.cachedResult;
    // Apply per-line format override if set.
    final own = rawRes != null && line.resultFormat != LineResultFormat.auto
        ? formatLineResult(rawRes, line.resultFormat)
        : null;
    final res = own ??
        (rawRes == null || rawRes.startsWith(PlotSpec.prefix)
            ? rawRes
            : AppState().formatNumber(
                // `f(x) = a*x^2` with `a = 2` is `(2)*x^2`.
                rawRes.contains(')*') ? withoutIdleBrackets(rawRes) : rawRes));
    final children = <Widget>[];
    if (res != null && res.isNotEmpty) {
      children.add(_buildResult(context, res, textAlign));
    }
    // Show a small format indicator when a non-auto format is active.
    if (rawRes != null &&
        rawRes.isNotEmpty &&
        line.resultFormat != LineResultFormat.auto) {
      children.add(GestureDetector(
        onTap: onFormatCycle,
        child: Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text(
            _formatLabel(line.resultFormat),
            style: TextStyle(
              fontSize: 10,
              color: cs.primary.withValues(alpha: 0.7),
              fontWeight: FontWeight.w500,
            ),
            textAlign: textAlign,
          ),
        ),
      ));
    }
    final missing = _namesWithoutValue(line);
    final ownMeant = onCorrect == null
        ? null
        : ownNameMeant(line.source, missing, scopeNames);
    if (ownMeant != null) {
      children.add(_didYouMean(context, ownMeant));
    } else if (missing.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          AppLocalizations.of(context)
              .notepadFreeVars(missing.join(', ')),
          style: TextStyle(
            fontSize: 12,
            color: cs.onSurfaceVariant,
          ),
          textAlign: textAlign,
        ),
      ));
    }

    if (children.isEmpty) return const SizedBox.shrink();
    if (_meantInstead(line.source, line.cachedResult) case final meant?
        when onCorrect != null && ownMeant == null) {
      children.add(_didYouMean(context, meant));
    }

    return Align(
      alignment: align,
      child: Column(
        crossAxisAlignment:
            alignStart ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }

  /// Puts [meant] into the line.
  Widget _didYouMean(BuildContext context, String meant) {
    final cs = Theme.of(context).colorScheme;
    return ActionChip(
      key: ValueKey('notepad-did-you-mean:${line.id}'),
      label: Text(AppLocalizations.of(context).didYouMean(meant),
          overflow: TextOverflow.ellipsis),
      labelStyle: TextStyle(fontSize: 13, color: cs.primary),
      side: BorderSide.none,
      backgroundColor: cs.surfaceContainer,
      visualDensity: VisualDensity.compact,
      onPressed: () => onCorrect!(meant),
    );
  }

  Widget _buildPendingWidget(BuildContext context, TextAlign textAlign) {
    final cs = Theme.of(context).colorScheme;
    final res =
        line.cachedResult == null || line.cachedResult!.startsWith('__plot__:')
            ? line.cachedResult
            : AppState()
                .showResult(AppState().formatNumber(line.cachedResult!));
    final style =
        TextStyle(fontSize: 16, color: cs.onSurface.withValues(alpha: 0.4));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (res != null && res.isNotEmpty)
          Flexible(child: Text(res.startsWith('__plot__:')
              ? AppLocalizations.of(context).graphSampling : res,
              style: style, textAlign: textAlign)),
        if (res != null && res.isNotEmpty) const SizedBox(width: 6),
        SizedBox(
          width: 12,
          height: 12,
          // Not merged into the row, see [NotepadActivity]
          child: Semantics(
            container: true,
            child: CircularProgressIndicator(
              strokeWidth: 1.5,
              color: cs.primary.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }

  /// The unrounded value behind [shown], unless the line has its own format.
  String _exact(String shown) => line.resultFormat == LineResultFormat.auto
      ? line.cachedResult ?? shown
      : shown;

  /// The sides and angles of a triangle: as text they take a second line.
  // Also `5:00/km` and `750 g, 8.3% cheaper`
  static final _anglesInRow = RegExp(r'°, .*°, |^\d+:\d\d/|\d% [a-zäöü]+$');

  static final _plainDate = RegExp(r'^\d{4}-\d\d-\d\d$');
  static final _amount = RegExp(r'^(?:-?\d+(?:\.\d+)?%|-?\d+(?:\.\d+)?(?:\s+[^\d\s=+*/^(-][^=+*^(]*)?|'
      r'-?\d+:\d\d(?::\d\d)?(?: \([\d-]+\))?|\d{4}-\d\d-\d\d(?:[T ][\d:]+)?)$');

  Widget _buildResult(BuildContext context, String res, TextAlign textAlign) {
    final scheme = Theme.of(context).colorScheme;
    // Inline plot: the evaluator stores a `__plot__:` sentinel.
    final plotSpec = PlotSpec.tryParse(res);
    if (plotSpec != null) {
      return MiniPlotWidget(
          key: ValueKey('notepad-plot:${line.id}'),
          spec: plotSpec, engine: engine, onOpenGraph: onOpenGraph);
    }
    // FlatZinc lines (Round E.4) produce multi-line `name = value;`
    // output blocks plus separator markers — Math.tex can't render
    // that, so route them to a monospace SelectableText block. Use
    // the raw line source for detection so we don't have to re-
    // classify (the dispatcher already ran).
    if (line.source.trimLeft().startsWith('fzn:')) {
      return _buildFlatZincResult(context, res);
    }
    // Round 113 (P7): boolean predicates render as the same chip the
    // calculator history uses. `normalizeBooleanResult` lowercases
    // SymEngine's `True`/`False` before they reach the cache, so a
    // simple string match suffices.
    final trimmedRes = res.trim();
    if (trimmedRes == 'true' || trimmedRes == 'false') {
      return GestureDetector(
        onLongPress: () => _showResultActions(context, res, res),
        onSecondaryTap: () => _showResultActions(context, res, res),
        child: BooleanChip(value: trimmedRes == 'true', fontSize: 16),
      );
    }
    final color = scheme.primary;
    final style = TextStyle(fontSize: 16, color: color);
    // `Saturday, 26 December 2026` in the language of the app
    final day = DateTimeEvaluator.reusable(res);
    final date = day == res && !_plainDate.hasMatch(res)
        ? null
        : DateTime.tryParse(day);
    final english = Localizations.localeOf(context).languageCode == 'en';
    final shown = date == null || english && day != res
        ? AppState().showResult(res)
        : MaterialLocalizations.of(context).formatFullDate(date);
    // Algebra as in a book, the same as in the calculator.
    final cells = matrixResultCells(res);
    final drawn = cells != null
        ? matrixLatex(cells, show: AppState().showResult)
        : resultLatex(res, show: AppState().showResult);
    final latex = drawn ?? MathDisplayUtils.toHistoryDisplayLatex(res);
    Widget body;
    try {
      // Digit groups and `× 10⁶` are typeset already, and an amount such as
      // `900 EUR` is no formula.
      body = drawn == null && (date != null || shown != res || isPlainText(res) || _amount.hasMatch(res) || _anglesInRow.hasMatch(res))
          ? Text(shown, style: style, textAlign: textAlign)
          : Math.tex(
              latex,
              textStyle: style,
              onErrorFallback: (_) =>
                  Text(res, style: style, textAlign: textAlign),
            );
    } catch (_) {
      body = Text(shown, style: style, textAlign: textAlign);
    }
    // A typeset expression cannot wrap like ordinary text. Give it its full
    // intrinsic width and let the user scroll to every term on narrow screens.
    if (body is Math) {
      body = SingleChildScrollView(
        key: ValueKey('notepad-result-scroll:${line.id}'),
        scrollDirection: Axis.horizontal,
        child: body,
      );
    }
    // Speak the complete computed value, including multi-digit math rendered
    // as separate glyph widgets. The label describes the same visible body.
    body = Semantics(
      key: ValueKey('notepad-result:${line.id}'),
      container: true, label: shown, excludeSemantics: true, child: body);
    return LongPressDraggable<String>(
      // What lands in another line is calculated with.
      data: _exact(res),
      feedback: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Text(
            shown.length > 30 ? '${shown.substring(0, 30)}…' : shown,
            style: style.copyWith(fontSize: 14),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: body),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: () => _showResultActions(context, res, latex),
        onSecondaryTap: () => _showResultActions(context, res, latex),
        child: body,
      ),
    );
  }

  Widget _buildFlatZincResult(BuildContext context, String res) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _showResultActions(context, res, res),
      onSecondaryTap: () => _showResultActions(context, res, res),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: SelectableText(
          res,
          style: TextStyle(
            fontSize: 12,
            fontFamily: 'monospace',
            color: scheme.onSurface,
          ),
        ),
      ),
    );
  }

  static String _formatLabel(LineResultFormat f) {
    switch (f) {
      case LineResultFormat.auto:
        return '';
      case LineResultFormat.decimal:
        return 'dec';
      case LineResultFormat.fraction:
        return 'frac';
      case LineResultFormat.scientific:
        return 'sci';
      case LineResultFormat.hex:
        return 'hex';
      case LineResultFormat.binary:
        return 'bin';
    }
  }

  void _showResultActions(BuildContext context, String plain, String latex) {
    final t = AppLocalizations.of(context);
    // Round 91: when the line is an assignment (`f = x^2 + 1`), Store
    // as function should bind on the RHS, not the entire source. Parse
    // once so both menu items see the same canonical body.
    final parsed = classifyNotepadLine(
      line.source,
      lineIndex: 0,
      firstCodeLineIndex: 0,
    );
    final functionBody = parsed.kind == NotepadLineKind.assignment
        ? (parsed.body ?? line.source)
        : line.source;
    final freeVars =
        ExpressionPreprocessingUtils.extractFreeVariables(functionBody);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          key: const ValueKey('notepad-result-actions-scroll'),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.content_copy, semanticLabel: t.notepadCopy),
              title: Text(t.notepadCopyResult),
              onTap: () {
                Clipboard.setData(ClipboardData(text: AppState().resultStyle.copy(plain)));
                Navigator.of(sheetContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(t.notepadCopiedResult),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            if (onUseResult != null)
              ListTile(
                leading: const Icon(Icons.link),
                title: Text(WorkflowLocalizations.of(context)
                    .text(WorkflowLabel.useResult)),
                onTap: () async {
                  final route = ModalRoute.of(sheetContext);
                  Navigator.of(sheetContext).pop();
                  // The popped future resolves before the closing sheet's
                  // focus scope and overlay are removed. Inserting sooner can
                  // let that scope steal focus back from the new web editor.
                  if (route != null) {
                    await route.completed;
                  }
                  if (context.mounted) {
                    onUseResult?.call();
                  }
                },
              ),
            ListTile(
              leading: Icon(Icons.code, semanticLabel: t.notepadCopyAsLatex),
              title: Text(t.notepadCopyAsLatex),
              onTap: () {
                Clipboard.setData(ClipboardData(text: latex));
                Navigator.of(sheetContext).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(t.notepadCopiedAsLatex),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
            if (line.resultEvidence != null)
              ListTile(
                leading: Icon(Icons.info_outline,
                    semanticLabel: WorkflowLocalizations.of(context)
                        .text(WorkflowLabel.resultDetails)),
                title: Text(WorkflowLocalizations.of(context)
                    .text(WorkflowLabel.resultDetails)),
                onTap: () {
                  final evidence = line.resultEvidence!;
                  Navigator.of(sheetContext).pop();
                  showResultEvidenceDialog(context, evidence);
                },
              ),
            const Divider(height: 1),
            ListTile(
              leading: Icon(Icons.save_alt,
                  semanticLabel: t.storeAsVariable),
              title: Text(t.storeAsVariable),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final saved = await StoreResultDialogs.promptStoreAsVariable(
                  context: context,
                  value: _exact(plain),
                );
                if (saved != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(t.storeSavedAs(saved)),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
            ),
            if (AppState().crispAssistEnabled)
              ListTile(
                leading: Icon(Icons.auto_awesome,
                    semanticLabel: t.notepadExplainWithAi),
                title: Text(t.notepadExplainWithAi),
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  showCrispAssistExplainDialog(
                    context,
                    expression: line.source,
                    result: plain,
                  );
                },
              ),
            if (freeVars.isNotEmpty)
              ListTile(
                leading: Icon(Icons.functions,
                    semanticLabel: t.storeAsFunction),
                title: Text(t.storeAsFunction),
                onTap: () async {
                  Navigator.of(sheetContext).pop();
                  final saved = await StoreResultDialogs.promptStoreAsFunction(
                    context: context,
                    expression: functionBody,
                  );
                  if (saved != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(t.storeSavedAs(saved)),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
          ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorWidget(
      BuildContext context, String rawError, TextAlign textAlign) {
    final cs = Theme.of(context).colorScheme;
    final t = AppLocalizations.of(context);

    if (rawError.startsWith(NotepadErrorPrefix.blockedBy)) {
      final blocked = NotepadErrorPrefix.parseBlocked(rawError);
      final alias = blocked?.alias ?? WorkflowLocalizations.of(context)
          .text(WorkflowLabel.missingResult);
      return ActionChip(
        avatar: Icon(Icons.block,
            size: 16, semanticLabel: t.notepadBlocked, color: cs.error),
        label: Text(
          t.notepadBlockedBy(alias),
          style: TextStyle(color: cs.error, fontSize: 12),
        ),
        onPressed: blocked == null
            ? null : () => onScrollToLineId(blocked.lineId),
      );
    }

    if (rawError.startsWith(NotepadErrorPrefix.circularReference)) {
      final path =
          rawError.substring(NotepadErrorPrefix.circularReference.length);
      return Chip(
        avatar: Icon(Icons.sync_problem,
            size: 16,
            semanticLabel: t.notepadCircularReference,
            color: cs.error),
        label: Text(
          t.notepadCycle(path),
          style: TextStyle(color: cs.error, fontSize: 12),
        ),
        backgroundColor: cs.errorContainer.withValues(alpha: 0.3),
      );
    }

    if (rawError.startsWith(NotepadErrorPrefix.useDirective)) {
      final code = rawError.substring(NotepadErrorPrefix.useDirective.length);
      String label;
      if (code.startsWith('unknownImport:')) {
        label = t.notepadUnknownImport(code.substring('unknownImport:'.length));
      } else if (code.startsWith('invalidImport:')) {
        label = t.notepadInvalidImport(code.substring('invalidImport:'.length));
      } else if (code == 'emptyImportList') {
        label = t.notepadEmptyImportList;
      } else {
        label = t.notepadUseDirective(code);
      }
      return Text(
        label,
        style: TextStyle(color: cs.error, fontSize: 12),
        textAlign: textAlign,
      );
    }

    if (rawError.startsWith(NotepadErrorPrefix.evaluation)) {
      final engine = rawError.substring(NotepadErrorPrefix.evaluation.length);
      final meant = correctedInput(line.source, engine,
          decimalComma: AppState().resultStyle.decimalComma);
      if (meant != null && onCorrect != null) {
        return _didYouMean(context, meant);
      }
      final formatted = EngineErrorFormatter.format(engine, t);
      return Text(
        formatted,
        style: TextStyle(color: cs.error, fontSize: 12),
        textAlign: textAlign,
      );
    }

    // Unknown prefix — render verbatim.
    return Text(
      rawError,
      style: TextStyle(color: cs.error, fontSize: 12),
      textAlign: textAlign,
    );
  }
}

// ---------------------------------------------------------------------------
// Phase 6: use-directive resolution result
// ---------------------------------------------------------------------------
