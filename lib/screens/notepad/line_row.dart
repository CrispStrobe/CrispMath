// lib/screens/notepad/line_row.dart
//
// One worksheet line: source editor row, drag handle and delete button.

part of '../notepad_screen.dart';

final _dividerPattern = RegExp(r'^-{3,}\s*$');

class _NotepadLineRow extends StatelessWidget {
  final NotepadDocument document;
  final NotepadLine line;
  final int index;
  final bool sideBySide;
  final bool isPending;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onDelete;

  /// Plain Enter in this row's editor (Shift+Enter keeps the line break).
  final VoidCallback? onEnter;
  final VoidCallback? onPlot;
  final VoidCallback? onUseResult;
  final ValueChanged<String>? onCorrect;
  final void Function(String lineId) onScrollToLineId;

  /// Round 104b (P6): used by [_showLineHelp] to wire the Show-steps
  /// button on solve / diff / integrate rows. The notepad row didn't
  /// originally carry an engine reference; Round 104 deferred this
  /// wiring, Round 104b threads it through so help mode reaches the
  /// same [StepEngine] trace the Calculator history popover does.
  final CalculatorEngine engine;
  final AppState appState;

  final VoidCallback? onFormatCycle;
  final Set<String> scopeNames;
  final bool isCollapsedHeading;
  final int hiddenLineCount;
  final VoidCallback? onToggleCollapse;
  final bool highlightSearch;
  final bool useLatexInput;

  const _NotepadLineRow({
    required this.document,
    required this.line,
    required this.index,
    required this.sideBySide,
    required this.isPending,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onDelete,
    this.onEnter,
    this.onPlot,
    this.onUseResult,
    this.onCorrect,
    required this.onScrollToLineId,
    required this.engine,
    required this.appState,
    this.onFormatCycle,
    this.scopeNames = const {},
    this.isCollapsedHeading = false,
    this.hiddenLineCount = 0,
    this.onToggleCollapse,
    this.highlightSearch = false,
    this.useLatexInput = false,
  });

  bool get _isBlank => line.source.trim().isEmpty;
  Set<String> get _scopeNames => scopeNames;

  NotepadLineKind get _lineKind {
    // Lightweight classification for rendering — only checks heading
    // and divider patterns (the full classify needs firstCodeLineIndex
    // which we don't carry here).
    final t = line.source.trim();
    if (isNotepadTitle(t)) return NotepadLineKind.heading;
    if (_dividerPattern.hasMatch(t)) return NotepadLineKind.divider;
    return NotepadLineKind.expression; // generic fallback
  }

  Widget _maybeHighlight(Widget child, BuildContext context) {
    if (!highlightSearch) return child;
    return Container(
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Flutter 3.44's RawTooltip portal can reactivate during a row's layout
    // when insertion, deletion, Undo or reordering changes its list index.
    // Keep this workaround local to movable worksheet rows; each action
    // below supplies its own accessible label without a floating tooltip.
    return TooltipVisibility(
        visible: false,
        child: _ActiveRow(
            focusNode: focusNode,
            builder: (context, active) => _buildContent(context, active)));
  }

  /// Whether a graph of this line would show more than a constant.
  bool get _plottable {
    final source = line.source.trim();
    if (line.cachedError != null || onPlot == null) return false;
    final parsed = classifyNotepadLine(pageSource(document, source),
        lineIndex: index, firstCodeLineIndex: firstCodeLineIndexOf(document));
    return switch (parsed.kind) {
      NotepadLineKind.plot => true,
      NotepadLineKind.expression ||
      NotepadLineKind.assignment =>
        line.cachedFreeVars.isNotEmpty ||
            _functionPattern.hasMatch(source) ||
            // Not calculated yet, as in a document that was just opened.
            line.cachedResult == null &&
                unknownWords(source, hasMeaning).isEmpty &&
                freeVariablesOfLine(parsed, scopeNames).isNotEmpty,
      _ => false,
    };
  }

  static final _functionPattern =
      RegExp(r'^[A-Za-z_]\w*\s*\([^()]*[A-Za-z][^()]*\)\s*:?=(?!=)');

  bool get _showsResult =>
      !_isBlank &&
      (isPending ||
          line.cachedError != null ||
          (line.cachedResult ?? '').isNotEmpty);

  Widget _plotButton(BuildContext context) {
    final label = AppLocalizations.of(context).notepadLinkToGraph;
    return IconButton(
        tooltip: label,
        visualDensity: VisualDensity.compact,
        icon: Icon(Icons.show_chart,
            size: 20,
            semanticLabel: label,
            color: Theme.of(context).colorScheme.onSurfaceVariant),
        onPressed: onPlot);
  }

  /// A short result stands beside a short input. The measure is generous: a
  /// result that does not fit goes below, where it can take the whole width.
  bool _fitsBeside(BuildContext context, double width) {
    final result = line.cachedResult;
    if (result == null ||
        line.cachedError != null ||
        _namesWithoutValue(line).isNotEmpty ||
        // It has a question below it.
        _meantInstead(controller.text, result) != null ||
        line.resultFormat != LineResultFormat.auto ||
        // A fraction is drawn, `85 EUR/h` is text.
        result.contains(RegExp(r'\n|__')) ||
        result.contains('/') &&
            !RegExp(r'^-?[\d.]+ [^\s\d]+/[^\s\d]+$').hasMatch(result) ||
        controller.text.contains('\n') ||
        useLatexInput ||
        resultReferencesIn(controller.text).isNotEmpty) {
      return false;
    }
    final shown = appState.showResult(appState.formatNumber(result));
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context))
        ..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    return measure(controller.text,
                const TextStyle(fontFamily: 'monospace', fontSize: 14)) +
            measure(shown, const TextStyle(fontSize: 18)) +
            40 <
        width;
  }

  Widget _buildContent(BuildContext context, bool active) {
    // Empty and expression rows keep the same editor ancestry. Reparenting
    // the editor can reset the browser editing element during the input event.
    // Section headings: `## text` — larger, bold, theme-colored.
    // Fold/unfold toggle + hidden-line-count chip when collapsed.
    if (_lineKind == NotepadLineKind.heading) {
      return _maybeHighlight(
          Padding(
            key: ValueKey('row-${line.id}'),
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _Quiet(visible: active, child: _DragHandle(index: index)),
                if (onToggleCollapse != null)
                  IconButton(
                    icon: Icon(
                      isCollapsedHeading
                          ? Icons.expand_more
                          : Icons.expand_less,
                      size: 20,
                      semanticLabel: isCollapsedHeading
                          ? AppLocalizations.of(context).notepadExpandSection
                          : AppLocalizations.of(context).notepadCollapseSection,
                    ),
                    onPressed: onToggleCollapse,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 28,
                      minHeight: 28,
                    ),
                    tooltip: isCollapsedHeading
                        ? AppLocalizations.of(context).notepadExpand
                        : AppLocalizations.of(context).notepadCollapse,
                  ),
                Expanded(child: _buildInputField(context, heading: true)),
                if (isCollapsedHeading && hiddenLineCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Chip(
                      label: Text(AppLocalizations.of(context)
                          .notepadHiddenLines(hiddenLineCount)),
                      labelStyle: const TextStyle(fontSize: 11),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                _Quiet(
                    visible: active, child: _DeleteButton(onPressed: onDelete)),
              ],
            ),
          ),
          context);
    }

    // Horizontal dividers: `---` — render a line instead of result.
    if (_lineKind == NotepadLineKind.divider) {
      return Padding(
        key: ValueKey('row-${line.id}'),
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _Quiet(visible: active, child: _DragHandle(index: index)),
            Expanded(
              child: Column(
                children: [
                  _buildInputField(context, dense: true),
                  const Divider(height: 1, thickness: 1),
                ],
              ),
            ),
            _Quiet(visible: active, child: _DeleteButton(onPressed: onDelete)),
          ],
        ),
      );
    }

    if (sideBySide) {
      return _maybeHighlight(
          Padding(
            key: ValueKey('row-${line.id}'),
            padding:
                EdgeInsets.symmetric(vertical: _isBlank ? 2 : 4, horizontal: 8),
            child: HelpTarget(
              onHelpTap: () => _showLineHelp(context),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _Quiet(visible: active, child: _DragHandle(index: index)),
                  Expanded(
                    flex: 3,
                    child: _buildInputField(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: _NotepadResultColumn(
                      line: line,
                      isPending: isPending,
                      onScrollToLineId: onScrollToLineId,
                      onFormatCycle: onFormatCycle,
                      engine: engine,
                      onOpenGraph: onPlot,
                      onUseResult: onUseResult,
                      onCorrect: onCorrect,
                      scopeNames: scopeNames,
                    ),
                  ),
                  // Always the same width, so that the results stay in line.
                  SizedBox(
                    width: 88,
                    child: _Quiet(
                      visible: active,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (active && _plottable) _plotButton(context),
                          _DeleteButton(onPressed: onDelete),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          context);
    }

    // Narrow screens: a short result beside the input, a long one below; there
    // it stays while the line is edited. The buttons of that line are below
    // it, so that nothing moves aside for them. Not for the mouse alone, or
    // the lines would jump under it.
    final editing =
        focusNode.hasFocus || SemanticsBinding.instance.semanticsEnabled;
    final result = _NotepadResultColumn(
      line: line,
      isPending: isPending,
      onScrollToLineId: onScrollToLineId,
      alignStart: true,
      onFormatCycle: onFormatCycle,
      engine: engine,
      onOpenGraph: onPlot,
      onUseResult: onUseResult,
      onCorrect: onCorrect,
      scopeNames: scopeNames,
    );
    return _maybeHighlight(
        Padding(
          key: ValueKey('row-${line.id}'),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: HelpTarget(
            onHelpTap: () => _showLineHelp(context),
            child: LayoutBuilder(builder: (context, constraints) {
              final beside = _fitsBeside(context, constraints.maxWidth);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    children: [
                      _buildInputField(context),
                      if (beside)
                        Positioned(
                            right: 0,
                            top: 0,
                            bottom: 0,
                            child: Center(child: result)),
                    ],
                  ),
                  if (editing || !beside && _showsResult)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: beside || !_showsResult
                              ? const SizedBox.shrink()
                              : Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: result,
                                ),
                        ),
                        if (editing) ...[
                          if (_plottable) _plotButton(context),
                          _DragHandle(index: index),
                          _DeleteButton(onPressed: onDelete),
                        ],
                      ],
                    ),
                ],
              );
            }),
          ),
        ),
        context);
  }

  /// Round 104 (P6): help-mode tap on a notepad line opens the shared
  /// [HistoryRowHelpModal]. Reuses the calculator-history routing
  /// table; the line's `source` is the expression, and the modal
  /// surfaces `cachedError` ahead of `cachedResult` so error lines
  /// still display sensibly. Round 104b wires Show-steps via the
  /// shared [runHistoryStepTrace] runner — solve / diff / integrate
  /// rows now re-render the same step-by-step dialog the Calculator
  /// uses.
  void _showLineHelp(BuildContext context) {
    final source = line.source.trim();
    if (source.isEmpty) return;
    final displayed = line.cachedError ??
        (line.cachedResult == null
            ? ''
            : appState.formatNumber(line.cachedResult!));
    final entry = CalculationEntry(
      expression: source,
      result: displayed,
    );
    final info = detectHistoryHelp(source);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => HistoryRowHelpModal(
        entry: entry,
        info: info,
        onShowSteps: info.hasSteps
            ? () {
                Navigator.of(dialogContext).pop();
                runHistoryStepTrace(
                  context: context,
                  info: info,
                  engine: engine,
                  appState: appState,
                );
              }
            : null,
        onLearnMore: info.refId == null
            ? null
            : () {
                Navigator.of(dialogContext).pop();
                showDialog<void>(
                  context: context,
                  builder: (_) =>
                      FunctionReferenceDialog(initialSearch: info.refId),
                );
              },
      ),
    );
  }

  Widget _enterStartsNewRow(Widget child) {
    final onEnter = this.onEnter;
    if (onEnter == null) return child;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is! KeyDownEvent ||
            (event.logicalKey != LogicalKeyboardKey.enter &&
                event.logicalKey != LogicalKeyboardKey.numpadEnter)) {
          return KeyEventResult.ignored;
        }
        final hw = HardwareKeyboard.instance;
        // Modified Enter keeps its meaning (Shift: line break in the row;
        // Cmd/Ctrl: screen shortcuts), and IME composition needs Enter.
        if (hw.isShiftPressed ||
            hw.isMetaPressed ||
            hw.isControlPressed ||
            hw.isAltPressed ||
            controller.value.composing.isValid) {
          return KeyEventResult.ignored;
        }
        onEnter();
        return KeyEventResult.handled;
      },
      child: child,
    );
  }

  Widget _buildInputField(BuildContext context,
      {bool dense = false, bool heading = false}) {
    final textField = TextField(
      // Blank, normal and heading rows place the editor under different
      // parents. Keep its editing connection and focus through those changes.
      key: GlobalObjectKey(controller),
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      minLines: 1,
      maxLines: null,
      style: heading
          ? TextStyle(
              fontFamily: 'monospace',
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            )
          : const TextStyle(fontFamily: 'monospace', fontSize: 14),
      decoration: InputDecoration(
        isDense: dense,
        border: InputBorder.none,
        // Rows are named for assistive technology. On the screen that would be
        // noise, but an empty document shows where to type.
        hintText: SemanticsBinding.instance.semanticsEnabled
            ? AppLocalizations.of(context).notepadLineHint(index + 1)
            : document.lines.length == 1
                ? AppLocalizations.of(context).dialogExpression
                : null,
        hintStyle: TextStyle(
          color: Theme.of(context).colorScheme.outline,
        ),
      ),
    );
    // Skip autocomplete for dense/heading/divider rows.
    if (dense || heading) return _enterStartsNewRow(textField);
    // The autocomplete sits inside, so it sees Enter first and consumes it
    // when accepting a suggestion; only an unused Enter starts a new row.
    final withAutocomplete = _enterStartsNewRow(CalcSuggestions(
      controller: controller,
      focusNode: focusNode,
      scopeNames: _scopeNames,
      scope: () => CalcScope(
          variables: buildNotepadScope(document),
          angleMode: appState.angleMode),
      onAccepted: onChanged,
      child: textField,
    ));
    // Wrap in DragTarget so dragged results can be dropped into this line.
    final dragTarget = DragTarget<String>(
      onAcceptWithDetails: (details) {
        final value = details.data;
        final text = controller.text;
        final sel = controller.selection;
        final pos = sel.isValid ? sel.start : text.length;
        final before = text.substring(0, pos);
        final after = text.substring(pos);
        final newText = '$before$value$after';
        controller.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(offset: pos + value.length),
        );
        onChanged(newText);
      },
      builder: (context, candidateData, rejectedData) {
        if (candidateData.isNotEmpty) {
          return Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              ),
              borderRadius: BorderRadius.circular(4),
            ),
            child: withAutocomplete,
          );
        }
        return withAutocomplete;
      },
    );

    final references = resultReferencesIn(controller.text)
        .map((reference) => reference.lineId)
        .toSet();
    // References use source chips below the editor in either input mode. Do
    // not pass their literal @{id} syntax through the LaTeX preview formatter.
    Widget? preview;
    final src = controller.text.trim();
    if (useLatexInput &&
        references.isEmpty &&
        src.isNotEmpty &&
        RegExp(r'[\\{}\^_]').hasMatch(src)) {
      try {
        preview = Math.tex(
          MathDisplayUtils.toHistoryDisplayLatex(src),
          textStyle: TextStyle(
            fontSize: 16,
            color:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
          ),
          onErrorFallback: (_) => const SizedBox.shrink(),
        );
      } catch (_) {
        // The ordinary source editor remains available for incomplete input.
      }
    }
    // Keep this ancestry stable as the user adds or removes a reference; the
    // browser editing element must not be recreated during its input event.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        dragTarget,
        if (references.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final sourceId in references)
                  _buildReferenceChip(context, sourceId),
              ],
            ),
          ),
        if (preview != null)
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 4),
            child: preview,
          ),
      ],
    );
  }

  Widget _buildReferenceChip(BuildContext context, String sourceId) {
    final labels = WorkflowLocalizations.of(context);
    final sourceIndex = document.lines.indexWhere((row) => row.id == sourceId);
    final label = sourceIndex < 0
        ? labels.text(WorkflowLabel.missingResult)
        : labels.text(WorkflowLabel.resultOfLine, '${sourceIndex + 1}');
    final hint = sourceIndex < 0
        ? label
        : labels.text(
            WorkflowLabel.referenceOpenSource,
            _readableReferenceSource(
                document, document.lines[sourceIndex].source, labels));
    final VoidCallback? open =
        sourceIndex < 0 ? null : () => onScrollToLineId(sourceId);
    return Semantics(
      key: ValueKey('notepad-reference:${line.id}:$sourceId'),
      // Keep this action separate from the reorderable row. Otherwise its
      // button role can merge into the editor's ancestor while a result is
      // pending, then replace that ancestor when the result arrives on web.
      container: true,
      button: open != null,
      label: label,
      hint: hint,
      onTap: open,
      excludeSemantics: true,
      // Keep the source hint in semantics. Flutter 3.44 tooltip overlays can
      // assert when this row is reparented (flutter/flutter#187162).
      child: ActionChip(
        avatar: Icon(sourceIndex < 0 ? Icons.link_off : Icons.link, size: 16),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        visualDensity: VisualDensity.compact,
        onPressed: open,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Drag handle / delete button
// ---------------------------------------------------------------------------

/// Tells a row whether it is pointed at or edited. Only then does it show its
/// buttons. For assistive technology every row has them, always.
class _ActiveRow extends StatefulWidget {
  final FocusNode focusNode;
  final Widget Function(BuildContext context, bool active) builder;
  const _ActiveRow({required this.focusNode, required this.builder});

  @override
  State<_ActiveRow> createState() => _ActiveRowState();
}

class _ActiveRowState extends State<_ActiveRow> {
  bool _pointed = false;

  void _setPointed(bool value) {
    if (mounted && _pointed != value) setState(() => _pointed = value);
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
        opaque: false,
        onEnter: (event) =>
            _setPointed(event.kind != ui.PointerDeviceKind.touch),
        onExit: (_) => _setPointed(false),
        child: ListenableBuilder(
          listenable: widget.focusNode,
          builder: (context, _) => widget.builder(
              context,
              _pointed ||
                  widget.focusNode.hasFocus ||
                  SemanticsBinding.instance.semanticsEnabled),
        ),
      );
}

/// Keeps its place while it is not shown.
class _Quiet extends StatelessWidget {
  final bool visible;
  final Widget child;
  const _Quiet({required this.visible, required this.child});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        ignoring: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: const Duration(milliseconds: 100),
          child: child,
        ),
      );
}

class _DragHandle extends StatelessWidget {
  final int index;
  const _DragHandle({required this.index});

  @override
  Widget build(BuildContext context) {
    // Six-dot grip, not the two-bar `drag_handle`: next to math the bars
    // read as an equals sign. The grab cursor signals "draggable" on desktop.
    return ReorderableDragStartListener(
      index: index,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Icon(
            Icons.drag_indicator,
            size: 20,
            semanticLabel: AppLocalizations.of(context).notepadDragToReorder,
            color: Colors.grey[600],
          ),
        ),
      ),
    );
  }
}

class _DeleteButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _DeleteButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(Icons.close,
          size: 18,
          semanticLabel: AppLocalizations.of(context).notepadDeleteLine,
          color: Colors.grey[600]),
      tooltip: AppLocalizations.of(context).notepadDeleteLine,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
    );
  }
}

// ---------------------------------------------------------------------------
// Result column
// ---------------------------------------------------------------------------
