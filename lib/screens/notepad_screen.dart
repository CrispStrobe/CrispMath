import '../utils/spoken_math.dart';
import '../engine/date_time_evaluator.dart';
import '../engine/calc/calc_convert.dart' show hasMeaning;
import '../widgets/calculator_input_bar.dart' show typesOnKeyboard;
import '../widgets/result_evidence_badge.dart';
// lib/screens/notepad_screen.dart
//
// Phases 4 + 5 of the Notepad V1 plan: UI skeleton (Phase 4) +
// live recalc pipeline (Phase 5) over the data model (Phase 1),
// parser/scope (Phase 2), and dependency-graph evaluator (Phase 3).
//
// Phase 5: every edit schedules a 300 ms-debounced
// `evaluateFrom(doc, lineIndex)`. New edits cancel any in-flight
// engine call via `EngineService.cancelInFlight()` so the worker
// isolate's monotonic run-id drops the stale result. Per-row
// state surfaces a pending indicator while the dispatcher is mid-
// flight. The dispatcher itself wraps `EngineService.evaluateAsync`
// after passing the notepad-preprocessed body through the same
// native-format step the calculator uses
// (`preprocessNativeExpression`) — no global-AppState reach-in
// (those imports land in Phase 6 via the `use` directive).
//
// Strings are intentionally hardcoded English. Phase 8 will pull
// them into `AppLocalizations` across en/de/fr/es with the locale
// non-emptiness test as the guardrail.

import '../widgets/notepad_activity.dart';
import '../widgets/selected_listenable_builder.dart';
import '../services/notepad_dispatcher.dart';
import '../services/worksheet_file.dart';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show setEquals;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:printing/printing.dart';

import '../engine/app_state.dart';
import '../engine/calc/calc_evaluator.dart';
import '../engine/linked_graph.dart';
import '../engine/calculator_engine.dart';
import '../widgets/native_bridge_status_listenable.dart';
import '../engine/notepad.dart';
import '../localization/workflow_localizations.dart';
import '../engine/notepad_evaluator.dart';
import '../engine/notepad_plot.dart' show withoutIdleBrackets;
import '../engine/notepad_references.dart';
import '../engine/notepad_export.dart';
import '../engine/worksheet_bundle.dart';
import '../widgets/worksheet_export_dialog.dart';
import '../widgets/document_history_dialog.dart';
import '../services/crisp_assist_service_stub.dart'
    if (dart.library.io) '../services/crisp_assist_service.dart';
import '../widgets/crisp_assist_dialog.dart';
import '../widgets/ai_content_notice.dart';
import '../engine/ai_output_attribution.dart';
import '../widgets/handwriting_input_dialog.dart';
import '../widgets/math_key_row.dart';
import '../widgets/module_help_dialog.dart';
import '../engine/ocr_provider.dart';
import '../engine/scan_cleanup.dart';
import '../widgets/ocr_capture_dialog.dart';
import 'package:image_picker/image_picker.dart';
import '../engine/notepad_templates.dart';
import '../engine/notepad_undo.dart' as undo;
import '../localization/app_localizations.dart';
import '../utils/maths_questions.dart' show definitionsOnly;
import '../utils/pasted_rows.dart';
import '../utils/result_latex.dart';
import '../utils/result_style.dart';
import '../utils/error_formatter.dart';
import '../utils/spelling.dart';
import '../utils/expression_preprocessing_utils.dart';
import '../utils/math_display_utils.dart';
import '../utils/typed_units.dart';
import '../widgets/boolean_chip.dart';
import '../widgets/mini_plot_widget.dart';
import '../widgets/calc_suggestions.dart';
import '../widgets/calculator_library_dialog.dart';
import '../widgets/syntax_highlighting_controller.dart';
import '../widgets/function_reference_dialog.dart';
import '../widgets/help_target.dart';
import '../widgets/history_help_modal.dart';
import '../widgets/notepad_manager_dialog.dart';
import '../widgets/start_examples.dart';
import '../widgets/store_result_dialogs.dart';
import '../widgets/worked_examples_dialog.dart';

part 'notepad/line_row.dart';
part 'notepad/result_column.dart';

/// Layout breakpoint matching the app shell's nav-rail switch
/// (decision #17). At or above this width the input + result render
/// side-by-side; below, the result stacks under the input.
const double _kSideBySideBreakpoint = 720;

/// Keep saved tokens intact in the editor, but use readable labels in source
/// previews and navigation controls. Offsets in the editor remain ordinary
/// TextSelection offsets, including while using an IME.
String _readableReferenceSource(NotepadDocument doc, String source,
    WorkflowLocalizations labels) {
  final references = resultReferencesIn(source);
  if (references.isEmpty) return source;
  final buffer = StringBuffer();
  var end = 0;
  for (final reference in references) {
    buffer.write(source.substring(end, reference.start));
    final index = doc.lines.indexWhere((line) => line.id == reference.lineId);
    buffer.write(index < 0
        ? labels.text(WorkflowLabel.missingResult)
        : labels.text(WorkflowLabel.resultOfLine, '${index + 1}'));
    end = reference.end;
  }
  buffer.write(source.substring(end));
  return buffer.toString();
}

class NotepadScreen extends StatefulWidget {
  const NotepadScreen({super.key, this.onOpenCommands});

  /// Optional: open the shell's command palette, so command search is
  /// reachable by touch from this tab too.
  final VoidCallback? onOpenCommands;

  @override
  State<NotepadScreen> createState() => NotepadScreenState();
}

class NotepadScreenState extends State<NotepadScreen> {
  final AppState _appState = AppState();
  // Round 91: a main-isolate CalculatorEngine purely for the
  // precision-arc pre-pass (pi/e/EulerGamma/sqrt2 with precision,
  // isprime/nextprime/prevprime, factorint). The heavy
  // CAS calls still route through EngineService's worker isolate;
  // this instance is only invoked for short standalone calls that
  // would otherwise hit SymEngine without a precision-arc binding.
  final CalculatorEngine _engine = CalculatorEngine();

  /// Per-line text controllers, keyed by `NotepadLine.id`. Created
  /// lazily on first build and disposed when the line goes away (or
  /// the active doc changes). Holding them in state — rather than
  /// `controller: TextEditingController(text: line.source)` inline —
  /// is required for `ReorderableListView`: reordering rebuilds the
  /// children and an inline controller would lose focus + cursor
  /// position on every keystroke.
  final Map<String, TextEditingController> _controllers = {};

  /// Focus nodes per line.id. Used by the "blocked by line N" chip
  /// to scroll-to and focus the upstream errored line.
  final Map<String, FocusNode> _focusNodes = {};

  /// Tracks the document id whose controllers are currently in
  /// [_controllers] — switching docs disposes the old map and
  /// rebuilds for the new one.
  String? _activeControllerDocId;

  /// Inline rename state. When non-null, the AppBar title swaps to
  /// a TextField pre-filled with the current doc name.
  TextEditingController? _renameController;
  FocusNode? _renameFocus;

  /// Snackbar-undo slot (decision #18). The just-deleted doc or
  /// line lives here until the 5-second snackbar dismisses; the
  /// Undo action restores it.
  _PendingDeletion? _pendingDeletion;

  /// Notepad V2: collapsed heading line IDs. Transient — not persisted.
  final Set<String> _collapsedHeadings = {};

  /// Notepad V2: per-document undo history, keyed by doc id.
  final Map<String, undo.UndoHistory> _undoHistories = {};
  undo.UndoHistory _undoFor(NotepadDocument doc) =>
      _undoHistories.putIfAbsent(doc.id, () => undo.UndoHistory());

  void _dismissPendingLineUndo(NotepadDocument doc) {
    final pending = _pendingDeletion;
    if (pending == null ||
        pending.kind != _PendingDeletionKind.line ||
        pending.doc.id != doc.id) {
      return;
    }
    _pendingDeletion = null;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  /// Scroll controller for the line list so blocked-by chips can
  /// scroll the upstream line into view on tap.
  final ScrollController _listScrollController = ScrollController();
  final GlobalKey _lineListKey = GlobalKey();
  int _lineRevealGeneration = 0;

  ({String documentId, String lineId, TextSelection selection})?
      _referenceInsertionTarget;
  // Web semantics can blur the native editor before a menu activation reaches
  // Flutter. Keep the last valid editing position separately from the current
  // menu transaction, which is cleared when that menu is cancelled.
  ({String documentId, String lineId, TextSelection selection})?
      _recentReferenceEditor;
  bool _documentMenuPointerDown = false;

  // --- Phase 5: live recalc ------------------------------------------------

  /// Debounce timer for per-edit recalc (decision #9, 300 ms).
  Timer? _recalcTimer;

  /// Line ids currently being (re-)evaluated — drives the per-row
  /// "pending" visual.
  final Set<String> _pendingLineIds = {};

  // Serialize individual engine commands, but cancel obsolete row batches.
  Future<void>? _activeRecalc;
  NotepadEvaluationCancellation? _recalcCancellation;
  final Map<String, Set<String>> _dirtyLineIds = {};
  int _recalcGeneration = 0;
  int _recalcCompleted = 0, _recalcTotal = 0;
  final ValueNotifier<int> _recalcProgress = ValueNotifier(0);
  bool _recalcFailed = false;
  bool _recalcCancelled = false;

  void _interruptRecalc(NotepadDocument? doc) {
    _recalcGeneration++;
    _recalcCancellation?.cancel();
    if (doc != null) {
      _dirtyLineIds.putIfAbsent(doc.id, () => {}).addAll(_pendingLineIds);
      if (_pendingLineIds.isNotEmpty) {
        for (final line in doc.lines) {
          if (!_pendingLineIds.contains(line.id)) continue;
          line.cachedResult = null;
          line.cachedError = null;
          line.resultEvidence = null;
          line.cachedExports = {};
        }
      }
    }
  }

  void _cancelRecalc() {
    final doc = _currentDoc;
    _recalcTimer?.cancel();
    _interruptRecalc(doc);
    if (doc != null) {
      _persistDoc(doc);
    }
    setState(() {
      _pendingLineIds.clear();
      _recalcFailed = false;
      _recalcCancelled = true;
    });
  }

  /// What the results were last calculated with. The result format only
  /// applies when a line is drawn, but worksheets saved by earlier versions
  /// hold rounded values, which another number of decimals must replace.
  int? _lastDecimalPlaces;
  CalcAngleMode? _lastAngleMode;

  /// Evaluator is rebuilt per recalc so the `externalScope` reflects
  /// the doc's current `use` directive resolved against
  /// `AppState.userVariables` (Phase 6).

  @override
  void initState() {
    super.initState();
    _lastDecimalPlaces = _appState.decimalPlaces;
    _lastAngleMode = _appState.angleMode;
    _appState.notepadChanges.addListener(_onAppStateChanged);
    // On web the SymEngine WASM bridge loads asynchronously; recompute the
    // whole doc once it becomes available so lines that fell back to the
    // pure-Dart subset (or errored) pick up the full CAS.
    nativeBridgeStatusListenable.addListener(_onBridgeStatusChanged);
  }

  @override
  void dispose() {
    _appState.notepadChanges.removeListener(_onAppStateChanged);
    nativeBridgeStatusListenable.removeListener(_onBridgeStatusChanged);
    _recalcTimer?.cancel();
    _interruptRecalc(_currentDoc);
    unawaited(_appState.persistNotepadNow());
    for (final c in _controllers.values) {
      c.dispose();
    }
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    _renameController?.dispose();
    _renameFocus?.dispose();
    _listScrollController.dispose();
    _recalcProgress.dispose();
    super.dispose();
  }

  /// The WASM/native bridge flipped state (typically loading → ready on
  /// web). Recompute the active document so stale "requires native" /
  /// pure-Dart-fallback results are replaced by the real CAS answer.
  void _onBridgeStatusChanged() {
    if (!mounted || !nativeBridgeReady) return;
    final doc = _currentDoc;
    if (doc != null) _runRecalc(doc, startIndex: null);
  }

  String _shownResult(String? cached) =>
      cached == null ? '' : _appState.showResult(_appState.formatNumber(cached));

  void _onAppStateChanged() {
    if (!mounted) return;
    // Other notifications (variable edits, document updates we triggered
    // ourselves) only need a repaint.
    if (_lastDecimalPlaces != _appState.decimalPlaces ||
        _lastAngleMode != _appState.angleMode) {
      _lastDecimalPlaces = _appState.decimalPlaces;
      _lastAngleMode = _appState.angleMode;
      final doc = _currentDoc;
      if (doc != null) {
        _runRecalc(doc, startIndex: null);
      }
    }
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Controller lifecycle
  // ---------------------------------------------------------------------------

  /// Rebuild [_controllers] / [_focusNodes] for the doc currently
  /// in focus. Called at the top of build() so the maps always
  /// match the active doc's line set.
  void _syncControllersFor(NotepadDocument? doc,
      {bool overwriteFocused = false}) {
    final docId = doc?.id;
    if (_activeControllerDocId != docId) {
      // Doc switched — dispose everything and start fresh.
      for (final c in _controllers.values) {
        c.dispose();
      }
      for (final f in _focusNodes.values) {
        f.dispose();
      }
      _controllers.clear();
      _focusNodes.clear();
      _referenceInsertionTarget = null;
      _recentReferenceEditor = null;
      _documentMenuPointerDown = false;
      _lineRevealGeneration++;
      final previousDoc = _appState.notepadDocuments[_activeControllerDocId];
      _interruptRecalc(previousDoc);
      _activeControllerDocId = docId;
      // Phase 5: drop any in-flight recalc tied to the old doc, and
      // re-arm the "initial full-eval on open" trigger for the new doc.
      _recalcTimer?.cancel();
      _pendingLineIds.clear();
      _recalcCancelled = false;
    }
    if (doc == null) return;

    final liveIds = doc.lines.map((l) => l.id).toSet();
    // Prune controllers for lines that have been deleted.
    final stale = _controllers.keys.where((k) => !liveIds.contains(k)).toList();
    for (final id in stale) {
      _forgetReferenceEditor(id);
      _controllers.remove(id)?.dispose();
      _focusNodes.remove(id)?.dispose();
    }
    // Create controllers for newly-appeared lines.
    for (final line in doc.lines) {
      if (!_controllers.containsKey(line.id)) {
        final c = SyntaxHighlightingController(text: line.source);
        c.addListener(() => _trackReferenceEditor(doc.id, line.id));
        _controllers[line.id] = c;
      }
      if (!_focusNodes.containsKey(line.id)) {
        final focus = FocusNode();
        focus.addListener(() => _trackReferenceEditor(doc.id, line.id));
        _focusNodes[line.id] = focus;
      }
      // Update the controller text if the source changed
      // out-of-band (e.g. undo restored a previous value) and the
      // user isn't actively editing. We compare strings rather
      // than replacing wholesale to avoid clobbering cursor state.
      final c = _controllers[line.id]!;
      if (c.text != line.source &&
          (overwriteFocused || !_focusNodes[line.id]!.hasFocus)) {
        // An undo, restore or other out-of-band replacement invalidates the
        // remembered offsets. A focused editor records its new position below.
        _forgetReferenceEditor(line.id);
        final offset = c.selection.isValid
            ? c.selection.extentOffset.clamp(0, line.source.length)
            : line.source.length;
        c.value = TextEditingValue(
          text: line.source,
          selection: TextSelection.collapsed(offset: offset),
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Doc lookup helpers
  // ---------------------------------------------------------------------------

  NotepadDocument? get _currentDoc {
    final id = _appState.currentNotepadDocId;
    if (id == null) return null;
    return _appState.notepadDocuments[id];
  }

  /// Other docs sorted alphabetically by name for the ⋮ → Open
  /// submenu. Welcome and the current doc are excluded — Welcome
  /// gets its own menu entry, current is disabled-via-omission.
  List<NotepadDocument> _otherDocsForMenu() {
    final current = _appState.currentNotepadDocId;
    final out = _appState.notepadDocuments.values
        .where((d) => d.id != current && d.id != kWelcomeNotepadDocId)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  /// Compute the next "Untitled N" name that isn't already in use.
  /// `Untitled` (no suffix) is preferred when free; otherwise we go
  /// `Untitled 2`, `Untitled 3`, …
  String _nextUntitledName(String base) {
    final used = _appState.notepadDocuments.values.map((d) => d.name).toSet();
    if (!used.contains(base)) return base;
    var n = 2;
    while (used.contains('$base $n')) {
      n++;
    }
    return '$base $n';
  }

  // ---------------------------------------------------------------------------
  // Mutations
  // ---------------------------------------------------------------------------

  void _persistDoc(NotepadDocument doc) {
    doc.updatedAt = DateTime.now().toUtc();
    _appState.setNotepadDocument(doc);
  }

  /// Lightweight in-memory update without disk I/O or global rebuild.
  /// Persistence is deferred to the debounced recalc timer.
  void _persistDocLazy(NotepadDocument doc) {
    doc.updatedAt = DateTime.now().toUtc();
    _appState.setNotepadDocument(doc, notify: false);
  }

  void _onLineEdited(NotepadDocument doc, NotepadLine line, String value,
      [int? knownIndex]) {
    if (line.source == value) return;
    // A line break is in the text after Shift+Enter, after Enter of a keyboard
    // on the screen, and in a pasted list.
    if (rowsOf(value, before: line.source) case final rows?) {
      final enter = value.replaceFirst('\n', '') == line.source;
      if (!enter) {
        final at = _controllers[line.id]?.selection.extentOffset ?? -1;
        _toRows(doc, line, rows, behind: at < 0 ? 0 : value.length - at);
        return;
      }
      if (!HardwareKeyboard.instance.isShiftPressed) {
        // As with the key: whatever stands behind the cursor stays.
        _syncControllersFor(doc, overwriteFocused: true);
        _insertLineAfter(doc, knownIndex ?? doc.lines.indexOf(line));
        return;
      }
    }
    _dismissPendingLineUndo(doc);
    final prev = line.source;
    final index = knownIndex ?? doc.lines.indexOf(line);
    final firstCode = firstCodeLineIndexOf(doc);
    final oldParsed = classifyNotepadLine(pageSource(doc, prev),
        lineIndex: index, firstCodeLineIndex: firstCode);
    final newParsed = classifyNotepadLine(pageSource(doc, value),
        lineIndex: index, firstCodeLineIndex: firstCode);
    if (oldParsed.name != newParsed.name || oldParsed.kind != newParsed.kind) {
      final graph = buildDependencyGraph(doc);
      _dirtyLineIds
          .putIfAbsent(doc.id, () => {})
          .addAll(downstreamFrom(index, graph).map((i) => doc.lines[i].id));
    }
    final names = writtenNamesOf(doc);
    line.source = value;
    // `monthly rent` is read differently in every line from now on.
    final renamed = !setEquals(names, writtenNamesOf(doc));
    _undoFor(doc).record(undo.UndoOp(
      kind: undo.UndoOpKind.edit,
      index: index,
      lineId: line.id,
      previousValue: prev,
      newValue: value,
    ));
    // Drop stale cache immediately so the row stops showing a wrong
    // value during the 300 ms debounce window. The recalc below
    // re-populates it.
    line.cachedResult = null;
    line.resultEvidence = null;
    line.cachedError = null;
    line.cachedFreeVars = [];
    // In-memory only — disk persist deferred to recalc timer.
    _persistDocLazy(doc);
    _recalcProgress.value++;
    if (renamed ||
        oldParsed.kind == NotepadLineKind.useDirective ||
        newParsed.kind == NotepadLineKind.useDirective) {
      _scheduleFullRecalc(doc);
    } else {
      _scheduleRecalc(doc, index);
    }
  }

  void _appendLine(NotepadDocument doc, {String source = '', int? cursor}) {
    _dismissPendingLineUndo(doc);
    final line = NotepadLine.fresh(source: source);
    doc.lines.add(line);
    _undoFor(doc).record(undo.UndoOp(
      kind: undo.UndoOpKind.insert,
      index: doc.lines.length - 1,
      lineId: line.id,
      newValue: source,
    ));
    _persistDoc(doc);
    if (source.isNotEmpty) _scheduleRecalc(doc, doc.lines.length - 1);
    // Focus the new line on the next frame so the user can type.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _currentDoc?.id != doc.id) return;
      _controllers[line.id]?.selection =
          TextSelection.collapsed(offset: cursor ?? source.length);
      _focusNodes[line.id]?.requestFocus();
      _scrollToLineId(line.id);
    });
  }

  /// [line] becomes [rows], in one step of undo. The cursor goes into the last
  /// one, before the [behind] characters that stood behind it.
  void _toRows(NotepadDocument doc, NotepadLine line, List<String> rows,
      {int behind = 0}) {
    _dismissPendingLineUndo(doc);
    final index = doc.lines.indexOf(line);
    if (index < 0) return;
    final steps = [
      if (line.source != rows.first)
        undo.UndoOp(
          kind: undo.UndoOpKind.edit,
          index: index,
          lineId: line.id,
          previousValue: line.source,
          newValue: rows.first,
        ),
    ];
    line
      ..source = rows.first
      ..cachedResult = null
      ..resultEvidence = null
      ..cachedError = null
      ..cachedFreeVars = [];
    for (final (i, row) in rows.skip(1).indexed) {
      final added = NotepadLine.fresh(source: row);
      doc.lines.insert(index + 1 + i, added);
      steps.add(undo.UndoOp(
        kind: undo.UndoOpKind.insert,
        index: index + 1 + i,
        lineId: added.id,
        newValue: row,
      ));
    }
    if (steps.isNotEmpty) {
      _undoFor(doc).record(undo.UndoOp(
          kind: undo.UndoOpKind.group, index: index, steps: steps));
    }
    _syncControllersFor(doc, overwriteFocused: true);
    _persistDoc(doc);
    _scheduleFullRecalc(doc);
    final last = doc.lines[index + rows.length - 1];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _currentDoc?.id != doc.id) return;
      _controllers[last.id]?.selection = TextSelection.collapsed(
          offset: (last.source.length - behind).clamp(0, last.source.length));
      _focusNodes[last.id]?.requestFocus();
      _scrollToLineId(last.id);
    });
  }

  /// Enter in a row: insert an empty row directly below [index] and move the
  /// keyboard focus into it. `a = 5; b = 6` gets a row for each value.
  void _insertLineAfter(NotepadDocument doc, int index) {
    if (index >= 0 && index < doc.lines.length) {
      final rows = definitionsOnly(doc.lines[index].source);
      if (rows != null) return _toRows(doc, doc.lines[index], [...rows, '']);
    }
    _dismissPendingLineUndo(doc);
    final at = (index + 1).clamp(0, doc.lines.length);
    final line = NotepadLine.fresh(source: '');
    doc.lines.insert(at, line);
    _undoFor(doc).record(undo.UndoOp(
      kind: undo.UndoOpKind.insert,
      index: at,
      lineId: line.id,
      newValue: '',
    ));
    _persistDoc(doc);
    // Rows below moved: legacy positional `lineN` references must re-resolve.
    if (at < doc.lines.length - 1) _scheduleFullRecalc(doc);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _currentDoc?.id != doc.id) return;
      _focusNodes[line.id]?.requestFocus();
      _scrollToLineId(line.id);
    });
  }

  void _useResult(NotepadDocument doc, NotepadLine source) {
    if (!identical(_currentDoc, doc)) return;
    final sourceIndex = doc.lines.indexWhere((line) => line.id == source.id);
    if (sourceIndex < 0 ||
        _pendingLineIds.contains(source.id) ||
        !canReferenceNotepadLine(doc.lines[sourceIndex])) {
      return;
    }
    // Appending preserves the meaning of legacy positional lineN expressions.
    _appendLine(doc, source: resultReferenceToken(source.id));
  }

  void _rememberReferenceInsertionTarget() {
    _referenceInsertionTarget = null;
    final doc = _currentDoc;
    if (doc == null) return;
    for (final line in doc.lines) {
      if (_focusNodes[line.id]?.hasFocus != true) continue;
      final controller = _controllers[line.id];
      if (controller != null) {
        var selection = controller.selection;
        if (!selection.isValid || selection.end > controller.text.length) {
          final recent = _recentReferenceEditor;
          selection = recent != null && recent.documentId == doc.id &&
                  recent.lineId == line.id && recent.selection.isValid &&
                  recent.selection.end <= controller.text.length
              ? recent.selection
              : TextSelection.collapsed(offset: controller.text.length);
        }
        _referenceInsertionTarget = (
          documentId: doc.id,
          lineId: line.id,
          selection: selection,
        );
      }
      return;
    }
    final recent = _recentReferenceEditor;
    if (recent != null && recent.documentId == doc.id &&
        doc.lines.any((line) => line.id == recent.lineId)) {
      _referenceInsertionTarget = recent;
    }
  }

  void _trackReferenceEditor(String documentId, String lineId) {
    if (_currentDoc?.id != documentId ||
        _focusNodes[lineId]?.hasFocus != true) {
      return;
    }
    final controller = _controllers[lineId];
    if (controller == null || !controller.selection.isValid ||
        controller.selection.end > controller.text.length) {
      return;
    }
    _recentReferenceEditor = (
      documentId: documentId,
      lineId: lineId,
      selection: controller.selection,
    );
  }

  void _forgetReferenceEditor(String lineId) {
    if (_recentReferenceEditor?.lineId == lineId) {
      _recentReferenceEditor = null;
    }
    if (_referenceInsertionTarget?.lineId == lineId) {
      _referenceInsertionTarget = null;
    }
  }

  Future<void> _showReferences(
      ({String documentId, String lineId, TextSelection selection})?
          destination) async {
    final doc = _currentDoc;
    if (doc == null) return;
    final labels = WorkflowLocalizations.of(context);
    final candidates = doc.lines.indexed.where((entry) =>
        entry.$2.id != destination?.lineId &&
        !_pendingLineIds.contains(entry.$2.id) &&
        canReferenceNotepadLine(entry.$2)).toList();
    Future<String?>? pickerDismissed;
    final chosen = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const ValueKey('notepad-reference-picker'),
        title: Text(labels.text(WorkflowLabel.references)),
        content: candidates.isEmpty
            ? Text(labels.text(WorkflowLabel.referencesEmpty))
            : SizedBox(
                width: 480,
                height: (MediaQuery.sizeOf(dialogContext).height * .5)
                    .clamp(120.0, 420.0).toDouble(),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: candidates.length,
                  itemBuilder: (context, index) {
                    final candidate = candidates[index];
                    final label = labels.text(
                        WorkflowLabel.resultOfLine, '${candidate.$1 + 1}');
                    final source = _readableReferenceSource(
                        doc, candidate.$2.source, labels);
                    final preview =
                        '$source = ${_shownResult(candidate.$2.cachedResult)}';
                    void choose() {
                      pickerDismissed =
                          ModalRoute.of<String>(dialogContext)?.completed;
                      Navigator.of(dialogContext).pop(candidate.$2.id);
                    }
                    return Semantics(
                      key: ValueKey(
                          'notepad-reference-choice:${candidate.$2.id}'),
                      button: true,
                      label: label,
                      hint: preview,
                      excludeSemantics: true,
                      onTap: choose,
                      child: ListTile(
                        title: Text(label),
                        subtitle: Text(preview,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        onTap: choose,
                      ),
                    );
                  },
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(labels.text(WorkflowLabel.cancel)),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    // A chosen result resumes editing only after the dialog has released its
    // overlay and focus scope, just like the result action sheet handoff.
    final dismissal = pickerDismissed;
    if (dismissal != null) {
      await dismissal;
    }
    if (!mounted || !identical(_currentDoc, doc)) return;
    final sourceIndex = doc.lines.indexWhere((line) => line.id == chosen);
    if (sourceIndex < 0 ||
        _pendingLineIds.contains(chosen) ||
        !canReferenceNotepadLine(doc.lines[sourceIndex])) {
      return;
    }
    _insertAt(doc, destination, resultReferenceToken(chosen));
  }

  /// Opens the calculator library; a chosen entry goes to the cursor.
  Future<void> openLibrary() async {
    // Called without a menu, which would have remembered the cursor already.
    if (_referenceInsertionTarget == null) _rememberReferenceInsertionTarget();
    final destination = _referenceInsertionTarget;
    _referenceInsertionTarget = null;
    await _pickFromLibrary(destination);
  }

  Future<void> _pickFromLibrary(
      ({String documentId, String lineId, TextSelection selection})?
          destination) async {
    final doc = _currentDoc;
    if (doc == null) return;
    String? chosen;
    await showDialog<void>(
      context: context,
      builder: (_) =>
          CalculatorLibraryDialog(onInsert: (snippet) => chosen = snippet),
    );
    // Resume editing only after the dialog has released its focus scope.
    await WidgetsBinding.instance.endOfFrame;
    if (chosen == null || !mounted || !identical(_currentDoc, doc)) return;
    _insertAt(doc, destination, chosen!, snippet: true);
  }

  /// Signs above the keyboard of a phone, while a line is edited.
  Widget _mathKeys(NotepadDocument doc) => ListenableBuilder(
        listenable: Listenable.merge(_focusNodes.values),
        builder: (context, _) {
          final index = doc.lines
              .indexWhere((line) => _focusNodes[line.id]?.hasFocus ?? false);
          if (index < 0 || doc.useLatexInput) return const SizedBox.shrink();
          final line = doc.lines[index];
          return MathKeyRow(
            onKey: (key) {
              final controller = _controllers[line.id];
              if (controller == null) return;
              controller.value = MathKeyRow.apply(controller.value, key);
              _onLineEdited(doc, line, controller.text, index);
            },
            onLibrary: openLibrary,
          );
        },
      );

  /// Puts [text] at [destination], or on a new line when that is gone. A
  /// [snippet] marks the new cursor position with `|`.
  void _insertAt(
      NotepadDocument doc,
      ({String documentId, String lineId, TextSelection selection})?
          destination,
      String text,
      {bool snippet = false}) {
    final destinationIndex = destination?.documentId == doc.id
        ? doc.lines.indexWhere((line) => line.id == destination!.lineId)
        : -1;
    if (destinationIndex < 0) {
      final value = insertSnippet(TextEditingValue.empty, text);
      snippet
          ? _appendLine(doc, source: value.text, cursor: value.selection.start)
          : _appendLine(doc, source: text);
      return;
    }
    final line = doc.lines[destinationIndex];
    final controller = _controllers[line.id];
    if (controller == null) return;
    final selection = destination!.selection;
    final start = selection.isValid
        ? selection.start.clamp(0, controller.text.length)
        : controller.text.length;
    final end = selection.isValid
        ? selection.end.clamp(start, controller.text.length)
        : start;
    final value = snippet
        ? insertSnippet(
            TextEditingValue(
                text: controller.text,
                selection: TextSelection(baseOffset: start, extentOffset: end)),
            text)
        : TextEditingValue(
            text: controller.text.replaceRange(start, end, text),
            selection: TextSelection.collapsed(offset: start + text.length),
          );
    controller.value = value;
    _onLineEdited(doc, line, value.text, destinationIndex);
    _scrollToLineId(line.id);
  }

  void _performUndo(NotepadDocument doc, {bool dismissSnackbar = true}) {
    if (dismissSnackbar) _dismissPendingLineUndo(doc);
    final op = _undoFor(doc).undo();
    if (op == null) return;
    final modified = undo.applyUndo(doc, op);
    if (modified) {
      _syncControllersFor(doc, overwriteFocused: true);
      _persistDoc(doc);
      setState(() {});
      _scheduleFullRecalc(doc);
    }
  }

  void _performRedo(NotepadDocument doc) {
    _dismissPendingLineUndo(doc);
    final op = _undoFor(doc).redo();
    if (op == null) return;
    final modified = undo.applyRedo(doc, op);
    if (modified) {
      _syncControllersFor(doc, overwriteFocused: true);
      _persistDoc(doc);
      setState(() {});
      _scheduleFullRecalc(doc);
    }
  }

  // --- Item 15: Search within document ---

  bool _searchOpen = false;
  String _searchQuery = '';

  void _toggleSearch() {
    setState(() {
      _searchOpen = !_searchOpen;
      if (!_searchOpen) _searchQuery = '';
    });
  }

  Widget _buildDocSidebar() {
    final docs = _appState.notepadDocuments.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final currentId = _appState.currentNotepadDocId;
    final t = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Text(
            t.navNotepad,
            style: TextStyle(
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final doc = docs[index];
              final selected = doc.id == currentId;
              return ListTile(
                dense: true,
                selected: selected,
                selectedTileColor: Theme.of(context)
                    .colorScheme
                    .primary
                    .withValues(alpha: 0.1),
                title: Text(
                  t.notepadDisplayDocName(doc.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => _openDocument(doc.id),
                trailing: doc.id == kWelcomeNotepadDocId
                    ? Icon(Icons.menu_book,
                        size: 16, semanticLabel: t.notepadWelcomeSample)
                    : null,
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: TextButton.icon(
            icon: Icon(Icons.add, size: 18, semanticLabel: t.notepadAdd),
            label: Text(t.notepadNewDocument),
            onPressed: _newDocument,
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar(NotepadDocument doc) {
    // Count only rows the user can actually see: a match inside a
    // collapsed section was reported but never highlighted.
    final visible = _visibleLineIndices(doc);
    final matchCount = _searchQuery.isEmpty
        ? 0
        : visible
            .where((i) => _lineMatchesSearch(doc.lines[i]))
            .length;
    final hiddenMatches = _searchQuery.isEmpty
        ? 0
        : doc.lines
                .where((l) => _lineMatchesSearch(l))
                .length -
            matchCount;
    final t = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Row(
        children: [
          Expanded(
            child: TextField(
              autofocus: true,
              decoration: InputDecoration(
                isDense: true,
                hintText: t.notepadSearchHint,
                border: InputBorder.none,
                suffixText: _searchQuery.isEmpty
                    ? ''
                    : hiddenMatches > 0
                        ? t.notepadSearchShownHidden(matchCount, hiddenMatches)
                        : t.notepadSearchMatches(matchCount),
              ),
              style: const TextStyle(fontSize: 14),
              onChanged: (v) => setState(() => _searchQuery = v),
            ),
          ),
          IconButton(
            icon: Icon(Icons.close,
                size: 18, semanticLabel: t.notepadCloseSearch),
            onPressed: _toggleSearch,
          ),
        ],
      ),
    );
  }

  /// Whether a line matches the current search query.
  bool _lineMatchesSearch(NotepadLine line) {
    if (_searchQuery.isEmpty) return false;
    return line.source.toLowerCase().contains(_searchQuery.toLowerCase());
  }

  void _toggleCollapse(String lineId) {
    setState(() {
      if (_collapsedHeadings.contains(lineId)) {
        _collapsedHeadings.remove(lineId);
      } else {
        _collapsedHeadings.add(lineId);
      }
    });
  }

  /// Build the list of line indices that are currently visible
  /// (not hidden under a collapsed heading).
  List<int> _visibleLineIndices(NotepadDocument doc) {
    final visible = <int>[];
    String? collapsedUntilNextHeading;
    for (var i = 0; i < doc.lines.length; i++) {
      final line = doc.lines[i];
      final isHeading = isNotepadTitle(line.source.trim());
      if (isHeading) {
        // A heading always shows; it also ends any prior collapse.
        collapsedUntilNextHeading = null;
        visible.add(i);
        if (_collapsedHeadings.contains(line.id)) {
          collapsedUntilNextHeading = line.id;
        }
      } else if (collapsedUntilNextHeading != null) {
        // Hidden under a collapsed heading — skip.
        continue;
      } else {
        visible.add(i);
      }
    }
    return visible;
  }

  int _hiddenLinesUnder(NotepadDocument doc, int headingIndex) {
    var count = 0;
    for (var i = headingIndex + 1; i < doc.lines.length; i++) {
      if (isNotepadTitle(doc.lines[i].source.trim())) break;
      count++;
    }
    return count;
  }

  String? _scopeNamesCacheDocId;
  Set<String>? _cachedScopeNames;

  Set<String> _docScopeNames(NotepadDocument doc) {
    if (_scopeNamesCacheDocId == doc.id && _cachedScopeNames != null) {
      return _cachedScopeNames!;
    }
    _scopeNamesCacheDocId = doc.id;
    _cachedScopeNames = notepadScopeNames(doc);
    return _cachedScopeNames!;
  }

  void _invalidateScopeCache() {
    _cachedScopeNames = null;
  }

  void _cycleLineFormat(NotepadDocument doc, NotepadLine line) {
    const formats = LineResultFormat.values;
    final next = formats[(line.resultFormat.index + 1) % formats.length];
    setState(() {
      line.resultFormat = next;
    });
    _persistDoc(doc);
  }

  void _deleteLine(NotepadDocument doc, int index) {
    if (index < 0 || index >= doc.lines.length) return;
    final removed = doc.lines.removeAt(index);
    final deleteOp = undo.UndoOp(
      kind: undo.UndoOpKind.delete,
      index: index,
      lineId: removed.id,
      previousValue: removed.source,
      deletedLine: removed,
    );
    _undoFor(doc).record(deleteOp);
    _persistDoc(doc);
    _pendingDeletion =
        _PendingDeletion.line(doc: doc, line: removed, index: index);
    // Deleting a line that other lines reference invalidates those
    // downstream — recompute from the spot where the line used to live.
    // No-op when the doc is now empty (no recalc target).
    if (doc.lines.isNotEmpty) {
      _scheduleFullRecalc(doc);
    }
    _showUndoSnackbar(
      label: AppLocalizations.of(context).notepadLineDeleted,
      onUndo: () {
        final pending = _pendingDeletion;
        if (pending == null || pending.kind != _PendingDeletionKind.line ||
            !identical(_undoFor(doc).nextUndo, deleteOp)) {
          return;
        }
        _pendingDeletion = null;
        _performUndo(doc, dismissSnackbar: false);
      },
    );
  }

  void _reorderLines(NotepadDocument doc, int oldIndex, int newIndex) {
    _dismissPendingLineUndo(doc);
    // onReorderItem already adjusts newIndex for the removed item.
    final moved = doc.lines.removeAt(oldIndex);
    doc.lines.insert(newIndex, moved);
    _undoFor(doc).record(undo.UndoOp(
      kind: undo.UndoOpKind.reorder,
      index: oldIndex,
      newIndex: newIndex,
      lineId: moved.id,
    ));
    _persistDoc(doc);
    // Positional aliases (`lineN`) shift on reorder; assignment names
    // follow the line. Either way, the safe thing is a full recompute
    // from the lowest affected index.
    _scheduleFullRecalc(doc);
  }

  Future<void> _launchNotepadOcr(BuildContext context) async {
    var provider = OcrProviders.active;

    final layoutProvider = OcrProviders.available
        .where((p) => p.name.contains('Layout'))
        .firstOrNull;

    final t = AppLocalizations.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: Icon(Icons.camera_alt, semanticLabel: t.notepadCamera),
            title: Text(t.notepadTakePhoto),
            subtitle: Text(t.notepadSingleFormula),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading:
                Icon(Icons.photo_library, semanticLabel: t.notepadPhotoLibrary),
            title: Text(t.notepadChooseFromGallery),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          if (layoutProvider != null)
            ListTile(
              leading: Icon(Icons.article_outlined,
                  semanticLabel: t.notepadDocumentPage),
              title: Text(t.notepadDocumentPage),
              subtitle: Text(t.notepadDocumentPageSubtitle),
              onTap: () {
                provider = layoutProvider;
                Navigator.pop(ctx, ImageSource.gallery);
              },
            ),
        ]),
      ),
    );
    if (source == null || !mounted) return;

    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, maxWidth: 1024);
    if (picked == null || !mounted) return;

    final bytes = await picked.readAsBytes();

    final activeProvider = provider;
    if (activeProvider == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.notepadNoOcrProvider)),
      );
      return;
    }

    // Try scan cleanup (deskew, crop, whiten) for camera photos.
    final cleaned = await decodeAndCleanup(bytes);
    final Uint8List ocrBytes;
    final int imgWidth;
    final int imgHeight;
    if (cleaned != null) {
      ocrBytes = cleaned.pixels;
      imgWidth = cleaned.width;
      imgHeight = cleaned.height;
    } else {
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      imgWidth = descriptor.width;
      imgHeight = descriptor.height;
      descriptor.dispose();
      buffer.dispose();
      ocrBytes = bytes;
    }
    final result =
        await activeProvider.recognize(ocrBytes, imgWidth, imgHeight);
    if (!context.mounted) return;
    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t.notepadOcrFailed)),
      );
      return;
    }

    final expression = await showOcrCaptureDialog(context, result);
    if (expression == null || expression.isEmpty || !context.mounted) return;

    // Insert as a new line in the current doc
    final doc = _currentDoc;
    if (doc != null) {
      final line = NotepadLine.fresh(source: expression);
      doc.lines.add(line);
      _persistDoc(doc);
      _scheduleRecalc(doc, doc.lines.length - 1);
    }
  }

  Future<void> _showTranslateDialog(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        String? translated;
        AiOutputAttribution? attribution;
        String? error;
        bool loading = false;
        return StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: Row(children: [
              Icon(Icons.auto_awesome,
                  semanticLabel: 'AI', color: cs.primary, size: 20),
              const SizedBox(width: 8),
              Text(AppLocalizations.of(ctx).notepadAiTranslate),
            ]),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    AppLocalizations.of(ctx).notepadAiDescribePrompt,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: AppLocalizations.of(ctx).notepadAiHint,
                      isDense: true,
                      suffixIcon: loading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: Padding(
                                padding: EdgeInsets.all(12),
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : IconButton(
                              icon: const Icon(Icons.send, size: 18),
                              onPressed: controller.text.trim().isEmpty
                                  ? null
                                  : () {
                                      // Trigger the same onSubmitted logic
                                      final field =
                                          FocusScope.of(ctx).focusedChild;
                                      field?.unfocus();
                                    },
                            ),
                    ),
                    onSubmitted: (_) async {
                      if (controller.text.trim().isEmpty || loading) return;
                      setDialogState(() {
                        loading = true;
                        error = null;
                      });
                      try {
                        final svc = CrispAssistService();
                        final cfg = CrispAssistConfig(
                          apiUrl: AppState().crispAssistApiUrl,
                          apiKey: AppState().crispAssistApiKey,
                          model: AppState().crispAssistModel,
                        );
                        final t = await svc.translate(
                          userInput: controller.text.trim(),
                          config: cfg,
                        );
                        attribution = svc.lastAttribution;
                        svc.dispose();
                        setDialogState(() {
                          translated = t.trim();
                          loading = false;
                        });
                      } catch (e) {
                        setDialogState(() {
                          error = e.toString();
                          loading = false;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  if (loading)
                    Center(
                        child: Semantics(
                            container: true,
                            child: const CircularProgressIndicator())),
                  if (error != null)
                    Text(error!,
                        style: TextStyle(color: cs.error, fontSize: 12)),
                  if (translated != null) ...[
                    AiContentNotice(
                      kind: AiOutputKind.assistedExpression,
                      attribution: attribution,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        translated!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(AppLocalizations.of(ctx).cancel),
              ),
              if (translated != null)
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(translated),
                  child: Text(AppLocalizations.of(ctx).dialogInsert),
                ),
            ],
          ),
        );
      },
    );
    if (result == null || result.isEmpty || !mounted) return;
    final doc = _currentDoc;
    if (doc != null) {
      final line = NotepadLine.fresh(source: result);
      doc.lines.add(line);
      _persistDoc(doc);
      _scheduleRecalc(doc, doc.lines.length - 1);
    }
  }

  void recalculateAll() => _recalculateAll();

  // Desktop menu entry points (File menu).
  void newDocument() => _newDocument();
  Future<void> openWorksheetFile() => _openWorksheetFile();
  Future<void> saveWorksheetFile() => _saveWorksheetFile();

  void _newDocument() {
    final base = AppLocalizations.of(context).notepadDefaultDocName;
    final doc = NotepadDocument.fresh(name: _nextUntitledName(base));
    _appState.setNotepadDocument(doc);
    _appState.setCurrentNotepadDoc(doc.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _currentDoc?.id == doc.id) requestFocus();
    });
  }

  /// Adopt validated source and evaluate after the controller switch completes.
  void openImportedWorksheet(NotepadDocument doc) {
    _recalcTimer?.cancel();
    _interruptRecalc(_currentDoc);
    FocusScope.of(context).unfocus();
    _undoHistories.remove(doc.id);
    _appState.setNotepadDocument(doc);
    _appState.setCurrentNotepadDoc(doc.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _currentDoc?.id == doc.id) _scheduleFullRecalc(doc);
    });
  }

  /// Create the guided a=3, f(x)=x²+a, f(4) worksheet, calculate it and
  /// link f to the graph. Also started from the first-run tour.
  Future<void> exploreLinkedWorksheet() async {
    final labels = WorkflowLocalizations.of(context);
    final doc = NotepadTemplates.connectedWorksheet(
        name: labels.text(WorkflowLabel.connectedWorksheetName));
    _recalcTimer?.cancel();
    _interruptRecalc(_currentDoc);
    FocusScope.of(context).unfocus();
    _appState.setNotepadDocument(doc);
    _appState.setCurrentNotepadDoc(doc.id);
    // scopeRevision also changes when calculation caches update. Guard the
    // ordered source/identity snapshot instead, so real results can complete.
    final sources = [for (final line in doc.lines) (line.id, line.source)];
    bool sourceUnchanged() => doc.lines.length == sources.length &&
        doc.lines.indexed.every((row) =>
            (row.$2.id, row.$2.source) == sources[row.$1]);
    // Let the document/controller switch finish before using the real pipeline.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _currentDoc?.id != doc.id || !sourceUnchanged()) {
      return;
    }
    _recalcTimer?.cancel();
    final calculation = _runRecalc(doc);
    final generation = _recalcGeneration;
    await calculation;
    if (!mounted || generation != _recalcGeneration ||
        _currentDoc?.id != doc.id || !sourceUnchanged() ||
        doc.lines.any((line) => line.cachedError != null) ||
        doc.lines.last.cachedResult == null) {
      return;
    }
    try {
      _appState.linkNotepadLine(doc.id, doc.lines[1].id, openGraph: false);
    } on StateError catch (error) {
      if (!mounted || _currentDoc?.id != doc.id) return;
      final full = _appState.graphFunctions.every((source) => source.isNotEmpty);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          full ? labels.text(WorkflowLabel.worksheetGraphFull) :
          labels.text(WorkflowLabel.worksheetLinkFailed, error.message.toString()))));
    }
  }

  /// The graph link that points at a line of [doc], if any. Shared by
  /// the AppBar graph action and the future worksheet rows.
  LinkedGraphSource? _linkedSourceFor(NotepadDocument doc) =>
      _appState.graphLinks.values
          .where((source) =>
              source.documentId == doc.id &&
              doc.lines.any((line) => line.id == source.lineId))
          .firstOrNull;

  Future<void> _openWorksheetFile() async {
    try {
      final doc = await WorksheetFileService.open();
      if (doc == null || !mounted) return;
      openImportedWorksheet(doc);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              '${AppLocalizations.of(context).notepadFileOpenFailed}: $error')));
    }
  }

  Future<void> _saveWorksheetFile() async {
    final doc = _currentDoc;
    if (doc == null) return;
    try {
      final saved = await WorksheetFileService.save(doc);
      if (!mounted || !saved) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(AppLocalizations.of(context).notepadFileSaved)));
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              '${AppLocalizations.of(context).notepadFileSaveFailed}: $error')));
    }
  }

  void _moveLineFocus(NotepadDocument? doc, int offset) {
    if (doc == null || doc.lines.isEmpty) return;
    final current =
        doc.lines.indexWhere((l) => _focusNodes[l.id]?.hasFocus == true);
    final next =
        (current < 0 ? 0 : current + offset).clamp(0, doc.lines.length - 1);
    _focusNodes[doc.lines[next].id]?.requestFocus();
  }

  void _openDocument(String id) {
    _appState.setCurrentNotepadDoc(id);
    final doc = _appState.notepadDocuments[id];
    if (doc == null) return;
    final first = firstCodeLineIndexOf(doc);
    final missing = doc.lines.indexed.any((entry) =>
        entry.$2.cachedResult == null &&
        entry.$2.cachedError == null &&
        const {
          NotepadLineKind.expression,
          NotepadLineKind.assignment,
          NotepadLineKind.aggregate,
          NotepadLineKind.plot
        }.contains(classifyNotepadLine(pageSource(doc, entry.$2.source),
                lineIndex: entry.$1, firstCodeLineIndex: first)
            .kind));
    if (missing) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _currentDoc?.id == doc.id) _scheduleFullRecalc(doc);
      });
    }
  }

  void _openWelcomeSample() {
    if (!_appState.notepadDocuments.containsKey(kWelcomeNotepadDocId)) {
      _appState.setNotepadDocument(buildWelcomeNotepadDocument(
        locale: _appState.locale.languageCode,
      ));
    }
    _appState.setCurrentNotepadDoc(kWelcomeNotepadDocId);
  }

  void _duplicateCurrent() {
    final doc = _currentDoc;
    if (doc == null) return;
    try {
      final copy = duplicateNotepadDocument(doc,
          name: AppLocalizations.of(context).notepadCopyName(
              AppLocalizations.of(context).notepadDisplayDocName(doc.name)));
      openImportedWorksheet(copy);
    } on FormatException {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(WorkflowLocalizations.of(context)
            .text(WorkflowLabel.worksheetCopyFailed)),
      ));
    }
  }

  void _deleteCurrent() {
    final doc = _currentDoc;
    if (doc == null) return;
    final previousCurrent = _appState.currentNotepadDocId;
    _appState.deleteNotepadDocument(doc.id);
    _pendingDeletion = _PendingDeletion.doc(
      doc: doc,
      previousCurrentId: previousCurrent,
    );
    _showUndoSnackbar(
      label: AppLocalizations.of(context).notepadDocumentDeleted(doc.name),
      onUndo: () {
        final pending = _pendingDeletion;
        if (pending == null || pending.kind != _PendingDeletionKind.doc) {
          return;
        }
        _appState.setNotepadDocument(pending.doc);
        if (pending.previousCurrentId == pending.doc.id) {
          _appState.setCurrentNotepadDoc(pending.doc.id);
        }
        _pendingDeletion = null;
      },
    );
  }

  void _copyAsMarkdown() {
    final doc = _currentDoc;
    if (doc == null) return;
    Clipboard.setData(ClipboardData(text:
        exportToMarkdown(doc, format: _appState.formatNumber)));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context).notepadCopiedAsMarkdown),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _previewExport() {
    final doc = _currentDoc;
    if (doc == null) return;
    final expressions = <String>[];
    final warnings = <String>[];
    for (final entry in _appState.graphLinks.entries) {
      if (entry.value.documentId != doc.id) continue;
      final resolved = _appState.linkedGraphResolution(entry.key);
      if (resolved.error != null) {
        warnings.add('${resolved.source}: ${resolved.error}');
      } else if (resolved.expression != null) {
        expressions.add(resolved.expression!);
      }
    }
    final bundle = WorksheetBundle.capture(doc,
        format: _appState.formatNumber,
        expressions: expressions, warnings: warnings);
    showDialog<void>(
        context: context,
        builder: (_) => WorksheetExportDialog(bundle: bundle));
  }

  Future<void> _exportPdf() async {
    final doc = _currentDoc;
    if (doc == null) return;
    final pdf = await exportToPdf(doc, format: _appState.formatNumber);
    if (!mounted) return;
    await Printing.layoutPdf(
      onLayout: (_) => pdf.save(),
      name: '${doc.name}.pdf',
    );
  }

  // ---------------------------------------------------------------------------
  // Phase 5: dispatcher + recalc scheduling
  // ---------------------------------------------------------------------------

  late final _notepadDispatcher = NotepadDispatcher(
      engine: _engine,
      // Lines below calculate with this text; the chosen format must not
      // round it.
      formatNumber: const ResultStyle(digits: ResultStyle.maxDigits).format,
      angleMode: () => _appState.angleMode,
      yieldLocalWork: false);

  /// Resolve the doc's optional `use name1, name2, ...` directive
  /// against the global namespaces (decision #20). Variables in
  /// `AppState.userVariables` are inlined directly into the
  /// document-local scope (a name → value-string map that
  /// [NotepadEvaluator]'s `externalScope` consumes). Unknown names
  /// — neither a global variable nor a user function — bubble up
  /// as an `unknownImport:<name>` error attached to the use line.
  ///
  /// V1 limitation: user functions in `AppState.userFunctions` (which
  /// take arguments) can't be substituted via a flat name → value
  /// map, so they're treated as unknown imports for now. Calling
  /// user functions from inside a notepad doc is a polish item for
  /// Phase 7.
  _UseDirectiveResolution _resolveUseDirective(NotepadDocument doc) {
    final firstCode = firstCodeLineIndexOf(doc);
    if (firstCode < 0) return _UseDirectiveResolution.empty();
    final parsed = classifyNotepadLine(
      doc.lines[firstCode].source,
      lineIndex: firstCode,
      firstCodeLineIndex: firstCode,
    );
    if (parsed.kind != NotepadLineKind.useDirective) {
      return _UseDirectiveResolution.empty();
    }
    // Parse-level errors (invalid identifier, empty list) keep the
    // evaluator's existing handling — we don't second-guess them.
    if (parsed.directiveError != null) {
      return _UseDirectiveResolution(
        useLineIndex: firstCode,
        externalScope: const {},
        unknownImports: const [],
      );
    }
    final scope = <String, String>{};
    final unknown = <String>[];
    for (final name in parsed.imports) {
      final v = _appState.userVariables[name];
      if (v != null) {
        scope[name] = v;
        continue;
      }
      // V1 doesn't support user-function imports; treat as unknown.
      unknown.add(name);
    }
    return _UseDirectiveResolution(
      useLineIndex: firstCode,
      externalScope: scope,
      unknownImports: unknown,
    );
  }

  void _scheduleFullRecalc(NotepadDocument doc) {
    _interruptRecalc(doc);
    _dirtyLineIds
        .putIfAbsent(doc.id, () => {})
        .addAll(doc.lines.map((line) => line.id));
    _recalcTimer?.cancel();
    _recalcTimer = Timer(const Duration(milliseconds: 300), () {
      _runRecalc(doc);
    });
  }

  /// Debounce a recalc starting from [startIndex]. Each fresh
  /// keystroke pushes the firing 300 ms further out.
  void _scheduleRecalc(NotepadDocument doc, int startIndex) {
    if (startIndex < 0 || startIndex >= doc.lines.length) return;
    _interruptRecalc(doc);
    _dirtyLineIds.putIfAbsent(doc.id, () => {}).add(doc.lines[startIndex].id);
    _recalcTimer?.cancel();
    _recalcTimer = Timer(const Duration(milliseconds: 300), () {
      // Flush deferred persistence before recalc.
      _appState.persistNotepadNow();
      _runRecalc(doc, startIndex: startIndex);
    });
  }

  /// Wait for the current command, then run the accumulated edits. Cancelling
  /// the token prevents an obsolete command from committing its late result.
  Future<void> _runRecalc(
    NotepadDocument doc, {
    int? startIndex,
  }) async {
    if (!mounted) return;
    _interruptRecalc(doc);
    if (startIndex != null && startIndex < doc.lines.length) {
      _dirtyLineIds.putIfAbsent(doc.id, () => {}).add(doc.lines[startIndex].id);
    }
    final generation = _recalcGeneration;
    final previous = _activeRecalc;
    final completer = Completer<void>();
    _activeRecalc = completer.future;
    try {
      if (previous != null) await previous;
      if (!mounted || generation != _recalcGeneration) return;
      final cancellation = NotepadEvaluationCancellation();
      _recalcCancellation = cancellation;
      final dirty = _dirtyLineIds.remove(doc.id) ?? <String>{};
      final changed = startIndex == null
          ? null
          : <int>{
              for (var i = 0; i < doc.lines.length; i++)
                if (dirty.contains(doc.lines[i].id)) i,
            };
      await _runRecalcBody(doc,
          changed: changed, cancellation: cancellation, generation: generation);
    } finally {
      completer.complete();
      if (identical(_activeRecalc, completer.future)) _activeRecalc = null;
    }
  }

  Future<void> _runRecalcBody(
    NotepadDocument doc, {
    required Set<int>? changed,
    required NotepadEvaluationCancellation cancellation,
    required int generation,
  }) async {
    if (!mounted) return;

    // Phase 6: resolve `use name1, name2, ...` against AppState
    // before each eval pass so a user variable changing elsewhere
    // is picked up on the next recalc. We set the unknown-import
    // error on the use line up front (before the evaluator runs) —
    // the evaluator's useDirective branch is patched to preserve
    // a pre-existing `useDirective:` error, so this survives the
    // evaluator's pass.
    final useResolution = _resolveUseDirective(doc);
    if (useResolution.useLineIndex >= 0 &&
        useResolution.useLineIndex < doc.lines.length) {
      final useLine = doc.lines[useResolution.useLineIndex];
      if (useResolution.unknownImports.isNotEmpty) {
        useLine.cachedResult = null;
        useLine.cachedError =
            '${NotepadErrorPrefix.useDirective}unknownImport:${useResolution.unknownImports.first}';
        useLine.cachedFreeVars = [];
      } else if (useLine.cachedError != null &&
          useLine.cachedError!.startsWith(NotepadErrorPrefix.useDirective)) {
        // Stale unknown-import from a previous resolution: clear it
        // now since the imports resolve cleanly this time.
        useLine.cachedError = null;
      }
    }

    final progressClock = Stopwatch()..start();
    final evaluator = NotepadEvaluator(
      cancellation: cancellation,
      onProgress: (completed, total, lineId) {
        if (!mounted || generation != _recalcGeneration) return;
        _pendingLineIds.remove(lineId);
        _recalcCompleted = completed;
        _recalcTotal = total;
        if (completed == total || progressClock.elapsedMilliseconds >= 50) {
          _recalcProgress.value++;
          progressClock.reset();
        }
      },
      dispatcher: _notepadDispatcher.evaluate,
      detailedDispatcher: _notepadDispatcher.evaluateDetailed,
      flatzincDispatcher: _notepadDispatcher.solveFlatZinc,
      externalScope: useResolution.externalScope,
    );

    final indices = <int>{};
    if (changed == null) {
      for (var i = 0; i < doc.lines.length; i++) {
        indices.add(i);
      }
    } else {
      final graph = buildDependencyGraph(
        doc,
        externalScope: useResolution.externalScope,
      );
      for (final index in changed) {
        indices.addAll(downstreamFrom(index, graph));
      }
    }
    setState(() {
      _recalcFailed = false;
      _recalcCancelled = false;
      _recalcCompleted = 0;
      _recalcTotal = indices.length;
      _pendingLineIds.clear();
      for (final i in indices) {
        if (i < doc.lines.length) {
          _pendingLineIds.add(doc.lines[i].id);
        }
      }
    });

    try {
      if (changed == null) {
        await evaluator.evaluateAll(doc);
      } else {
        await evaluator.evaluateChanged(doc, changed);
      }
    } on NotepadEvaluationCancelled {
      // A replacement request owns pending rows and persistence now.
      return;
    } catch (_) {
      _recalcFailed = true;
    }

    if (!mounted || generation != _recalcGeneration) return;

    _invalidateScopeCache();
    setState(() {
      _pendingLineIds.clear();
    });
    _persistDoc(doc);
  }

  /// Manual "Recalculate all" entry point from the ⋮ menu — runs a
  /// full evaluateAll() over the current doc. Useful when the user
  /// has just opened a doc shipped without cached values (the
  /// built-in Welcome sample is the main case) or wants to force a
  /// re-eval after toggling a global setting that the dispatcher
  /// reads. Edits during normal use already trigger debounced
  /// per-line recalc via [_scheduleRecalc]; this is the one-shot
  /// catch-all.
  void _recalculateAll() {
    final doc = _currentDoc;
    if (doc == null) return;
    _recalcTimer?.cancel();
    _runRecalc(doc, startIndex: null);
  }

  void _showUndoSnackbar(
      {required String label, required VoidCallback onUndo}) {
    final messenger = ScaffoldMessenger.of(context);
    // clearSnackBars (not hideCurrentSnackBar) so a queued undo from a
    // previous delete cannot resurface after this one has elapsed.
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(label),
        duration: const Duration(seconds: 4),
        // Flutter defaults snackbars with actions to persistent.
        persist: false,
        behavior: SnackBarBehavior.floating,
        showCloseIcon: true,
        action: SnackBarAction(
          label: AppLocalizations.of(context).notepadUndo,
          onPressed: onUndo,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Rename flow
  // ---------------------------------------------------------------------------

  void _startRename() {
    final doc = _currentDoc;
    if (doc == null) return;
    _renameController?.dispose();
    _renameFocus?.dispose();
    _renameController = TextEditingController(
        text: AppLocalizations.of(context).notepadDisplayDocName(doc.name));
    _renameFocus = FocusNode();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _renameFocus?.requestFocus();
      _renameController?.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _renameController?.text.length ?? 0,
      );
    });
  }

  void _commitRename() {
    final doc = _currentDoc;
    final controller = _renameController;
    if (doc == null || controller == null) {
      _cancelRename();
      return;
    }
    final newName = controller.text.trim();
    if (newName.isNotEmpty && newName != doc.name) {
      doc.name = newName;
      _persistDoc(doc);
    }
    _cancelRename();
  }

  void _cancelRename() {
    _renameController?.dispose();
    _renameFocus?.dispose();
    _renameController = null;
    _renameFocus = null;
    setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Result references and blocked-by errors → reveal the source row
  // ---------------------------------------------------------------------------

  void _scrollToLineId(String lineId) {
    unawaited(_revealLineId(lineId));
  }

  Future<void> _revealLineId(String lineId) async {
    final doc = _currentDoc;
    if (doc == null) return;
    final idx = doc.lines.indexWhere((l) => l.id == lineId);
    if (idx < 0) return;
    final generation = ++_lineRevealGeneration;
    // A section ends at the next heading. Expand only the section containing
    // the source, leaving the user's other collapsed sections alone.
    for (var i = idx - 1; i >= 0; i--) {
      final line = doc.lines[i];
      if (!isNotepadTitle(line.source.trim())) continue;
      if (_collapsedHeadings.contains(line.id)) {
        setState(() => _collapsedHeadings.remove(line.id));
      }
      break;
    }
    await WidgetsBinding.instance.endOfFrame;
    var lowerOffset = 0.0;
    double? upperOffset;
    // ReorderableListView builds rows lazily and rows can have very different
    // heights. Bracket the target using the rows actually laid out, rather
    // than assuming a fixed row height or focusing an unbuilt editor.
    for (var attempt = 0; attempt < 24; attempt++) {
      if (!mounted || _currentDoc?.id != doc.id ||
          generation != _lineRevealGeneration) {
        return;
      }
      final controller = _controllers[lineId];
      if (controller == null) return;
      final targetContext = GlobalObjectKey(controller).currentContext;
      if (targetContext != null && targetContext.mounted) {
        await Scrollable.ensureVisible(targetContext, alignment: .2);
        if (mounted && _currentDoc?.id == doc.id &&
            generation == _lineRevealGeneration) {
          _focusNodes[lineId]?.requestFocus();
        }
        return;
      }
      if (!_listScrollController.hasClients) return;
      final position = _listScrollController.position;
      final visible = _visibleLineIndices(doc);
      final target = visible.indexWhere((i) => doc.lines[i].id == lineId);
      if (target < 0) return;
      final viewport = _lineListKey.currentContext?.findRenderObject();
      if (viewport is! RenderBox || !viewport.hasSize) return;
      final viewportTop = viewport.localToGlobal(Offset.zero).dy;
      final viewportBottom = viewportTop + viewport.size.height;
      final built = <int>[];
      for (var i = 0; i < visible.length; i++) {
        final c = _controllers[doc.lines[visible[i]].id];
        if (c == null) continue;
        final box = GlobalObjectKey(c).currentContext?.findRenderObject();
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        final top = box.localToGlobal(Offset.zero).dy;
        if (top <= viewportBottom && top + box.size.height >= viewportTop) {
          built.add(i);
        }
      }
      if (built.isNotEmpty) {
        if (target < built.first) upperOffset = position.pixels;
        if (target > built.last) lowerOffset = position.pixels;
      }
      final high = (upperOffset ?? position.maxScrollExtent)
          .clamp(0.0, position.maxScrollExtent).toDouble();
      final low = lowerOffset.clamp(0.0, high).toDouble();
      var next = attempt == 0 && visible.length > 1
          ? position.maxScrollExtent * target / (visible.length - 1)
          : (low + high) / 2;
      if ((next - position.pixels).abs() < 1) {
        final direction = built.isNotEmpty && target < built.first ? -1 : 1;
        next = (position.pixels + direction * position.viewportDimension)
            .clamp(0.0, position.maxScrollExtent).toDouble();
        if ((next - position.pixels).abs() < 1) return;
      }
      _listScrollController.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final doc = _currentDoc;
    _syncControllersFor(doc);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        for (final meta in [true, false]) ...{
          SingleActivator(LogicalKeyboardKey.keyN, meta: meta, control: !meta):
              _newDocument,
          SingleActivator(LogicalKeyboardKey.keyO, meta: meta, control: !meta):
              () => unawaited(_openWorksheetFile()),
          SingleActivator(LogicalKeyboardKey.keyS, meta: meta, control: !meta):
              () => unawaited(_saveWorksheetFile()),
          SingleActivator(LogicalKeyboardKey.enter, meta: meta, control: !meta):
              _recalculateAll,
          SingleActivator(LogicalKeyboardKey.enter,
              meta: meta, control: !meta, shift: true): () {
            if (doc != null) _appendLine(doc);
          },
        },
        const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): () =>
            _moveLineFocus(doc, 1),
        const SingleActivator(LogicalKeyboardKey.arrowUp, alt: true): () =>
            _moveLineFocus(doc, -1),
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () {
          if (doc != null) _performUndo(doc);
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true, shift: true):
            () {
          if (doc != null) _performRedo(doc);
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
          if (doc != null) _performUndo(doc);
        },
        const SingleActivator(LogicalKeyboardKey.keyZ,
            control: true, shift: true): () {
          if (doc != null) _performRedo(doc);
        },
        // Item 15: Cmd+F / Ctrl+F opens search.
        const SingleActivator(LogicalKeyboardKey.keyF, meta: true): () {
          if (doc != null) _toggleSearch();
        },
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
          if (doc != null) _toggleSearch();
        },
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
            builder: (context, screenConstraints) => Scaffold(
                  appBar: AppBar(
                    title: _buildTitle(doc),
                    actions: _buildActions(doc,
                        sidebar: screenConstraints.maxWidth >= 1000,
                        roomy: screenConstraints.maxWidth >= 600),
                  ),
                  body: LayoutBuilder(
                    builder: (context, constraints) {
                      final wideEnough = constraints.maxWidth >= 1000;
                      final docBody = doc == null
                          ? _buildEmptyState()
                          : Column(
                              children: [
                                if (_pendingLineIds.isNotEmpty ||
                                    _recalcFailed ||
                                    _recalcCancelled)
                                  ListenableBuilder(
                                    listenable: _recalcProgress,
                                    builder: (context, _) {
                                      if (_pendingLineIds.isEmpty &&
                                          !_recalcFailed &&
                                          !_recalcCancelled) {
                                        return const SizedBox.shrink();
                                      }
                                      return NotepadActivity(
                                          busy: _pendingLineIds.isNotEmpty,
                                          failed: _recalcFailed,
                                          cancelled: _recalcCancelled,
                                          completed: _recalcCompleted,
                                          total: _recalcTotal,
                                          onCancel: _cancelRecalc,
                                          onRetry: _recalculateAll);
                                    },
                                  ),
                                if (_searchOpen) _buildSearchBar(doc),
                                Expanded(child: _buildDocBody(doc)),
                                if (!typesOnKeyboard) _mathKeys(doc),
                              ],
                            );
                      if (!wideEnough) return docBody;
                      // Wide layout: left-rail document list + main doc.
                      return Row(
                        children: [
                          SizedBox(
                            width: 240,
                            child: _buildDocSidebar(),
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(child: docBody),
                        ],
                      );
                    },
                  ),
                )),
      ),
    );
  }

  Widget _buildTitle(NotepadDocument? doc) {
    if (doc == null) return Text(AppLocalizations.of(context).navNotepad);
    if (_renameController != null) {
      return TextField(
        controller: _renameController,
        focusNode: _renameFocus,
        autofocus: true,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
        ),
        style: Theme.of(context).textTheme.titleLarge,
        onSubmitted: (_) => _commitRename(),
        onTapOutside: (_) => _commitRename(),
      );
    }
    return InkWell(
      onTap: _startRename,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Text(AppLocalizations.of(context).notepadDisplayDocName(doc.name)),
      ),
    );
  }

  List<Widget> _buildActions(NotepadDocument? doc, {required bool sidebar, required bool roomy}) {
    final t = AppLocalizations.of(context);
    return [
      // Round 108: module help — explains the live-formula model and the
      // `use` / `fzn:` / `Ans in <unit>` directives.
      const ModuleHelpButton(kind: ModuleHelpKind.notepad),
      // The document menu has everything else. Only a graph drawn from this
      // worksheet is worth a button of its own, where there is room.
      if (roomy && doc != null && _linkedSourceFor(doc) != null)
        IconButton(
          icon: const Icon(Icons.show_chart),
          tooltip: WorkflowLocalizations.of(context)
              .text(WorkflowLabel.worksheetGraph),
          onPressed: () => _onMenuSelected('open-linked-graph'),
        ),
      if (doc != null)
        IconButton(
          icon: const Icon(Icons.add),
          tooltip: t.notepadAddLine,
          onPressed: () => _appendLine(doc),
        ),
      Listener(
        onPointerDown: (_) {
          _rememberReferenceInsertionTarget();
          _documentMenuPointerDown = true;
        },
        child: PopupMenuButton<String>(
        key: _documentMenuKey,
        tooltip: t.notepadDocumentMenu,
        onOpened: () {
          if (!_documentMenuPointerDown) _rememberReferenceInsertionTarget();
          _documentMenuPointerDown = false;
        },
        onCanceled: () => _referenceInsertionTarget = null,
        onSelected: _onMenuSelected,
        itemBuilder: (context) {
          final w = WorkflowLocalizations.of(context);
          final item = _menuItem;
          return [
            // The list of documents beside the page has these.
            if (!sidebar) ...[
              item('new', Icons.note_add_outlined, t.notepadNewDocument),
              for (final d in _otherDocsForMenu())
                item('open:${d.id}', Icons.description_outlined,
                    t.notepadDisplayDocName(d.name)),
              item('manage', Icons.folder_copy_outlined, t.notepadManageNotepads),
              const PopupMenuDivider(),
            ],
            if (doc != null) ...[
              item('scan', Icons.camera_alt_outlined, t.notepadScanMath),
              item('write', Icons.draw_outlined, t.notepadWriteMath),
              item('references', Icons.link,
                  '${w.text(WorkflowLabel.references)}…'),
              item('library', Icons.manage_search, '${t.libraryTitle}…'),
              item('search-document', Icons.search,
                  w.text(WorkflowLabel.searchDocument)),
              if (AppState().crispAssistEnabled)
                item('ai-translate', Icons.translate, t.notepadAiTranslate),
              const PopupMenuDivider(),
              item(_thisMenu, Icons.description_outlined,
                  '${t.notepadThisDocument}…'),
              if (_linkedSourceFor(doc) != null)
                item('open-linked-graph', Icons.show_chart,
                    w.text(WorkflowLabel.worksheetGraph)),
              item(_exportMenu, Icons.ios_share, '${t.notepadExportMenu}…'),
            ],
            item('open-file', Icons.folder_open, t.notepadOpenFile),
            item(_examplesMenu, Icons.dashboard_customize_outlined,
                '${t.notepadExamplesMenu}…'),
            if (widget.onOpenCommands != null) ...[
              const PopupMenuDivider(),
              item('search-commands', Icons.keyboard_command_key,
                  w.text(WorkflowLabel.searchCommands)),
            ],
          ];
        },
        ),
      ),
    ];
  }

  static const _thisMenu = 'menu:document';
  static const _exportMenu = 'menu:export';
  static const _examplesMenu = 'menu:examples';
  final _documentMenuKey = GlobalKey();

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label) =>
      PopupMenuItem(
        value: value,
        height: typesOnKeyboard ? 34 : 44,
        child: Row(
          children: [
            Icon(icon,
                size: 20,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 12),
            Flexible(child: Text(label)),
          ],
        ),
      );

  /// What is behind an entry of the document menu, in the place of that menu.
  Future<void> _openSubmenu(String menu) async {
    final t = AppLocalizations.of(context);
    final w = WorkflowLocalizations.of(context);
    final button =
        _documentMenuKey.currentContext?.findRenderObject() as RenderBox?;
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (button == null || overlay == null) return;
    final item = _menuItem;
    final chosen = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
          button.localToGlobal(Offset.zero, ancestor: overlay) & button.size,
          Offset.zero & overlay.size),
      items: menu == _thisMenu
          ? [
              item('rename', Icons.edit_outlined, t.notepadRename),
              item('duplicate', Icons.control_point_duplicate,
                  t.notepadDuplicate),
              item('document-history', Icons.history,
                  w.text(WorkflowLabel.worksheetHistory)),
              item('recalc', Icons.refresh, t.notepadRecalculateAll),
              item(
                  'toggle-latex',
                  _currentDoc?.useLatexInput ?? false
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  t.notepadLatexInput),
              const PopupMenuDivider(),
              item('delete', Icons.delete_outline, t.notepadDeleteDocument),
            ]
          : menu == _exportMenu
          ? [
              item('export-preview', Icons.ios_share,
                  w.text(WorkflowLabel.worksheetExport)),
              item('export-pdf', Icons.picture_as_pdf_outlined,
                  t.notepadExportPdf),
              item('copy-markdown', Icons.copy, t.notepadCopyAsMarkdown),
              item('save-file', Icons.save_outlined, t.notepadSaveFile),
            ]
          : [
              item('template-picker', Icons.dashboard_customize_outlined,
                  '${w.text(WorkflowLabel.insertTemplate)}…'),
              item('examples', Icons.menu_book_outlined, t.workedExamplesTitle),
              item('explore-linked', Icons.lightbulb_outline,
                  w.text(WorkflowLabel.exploreWorksheet)),
              // Listed with the other documents while it exists.
              if (!_appState.notepadDocuments
                  .containsKey(kWelcomeNotepadDocId))
                item('open-welcome', Icons.waving_hand_outlined,
                    t.notepadOpenWelcomeSample),
            ],
    );
    if (chosen != null && mounted) _onMenuSelected(chosen);
  }

  NotepadDocument _createFromTemplate(NotepadTemplate tmpl) {
    final t = AppLocalizations.of(context);
    return tmpl.createDocument(
      localizedName: t.notepadTemplateName(tmpl.id, tmpl.name),
      translateText: t.notepadTemplateText,
    );
  }

  void _onMenuSelected(String value) async {
    final referenceDestination = _referenceInsertionTarget;
    _referenceInsertionTarget = null;
    if (value == _thisMenu ||
        value == _exportMenu ||
        value == _examplesMenu) {
      await _openSubmenu(value);
      return;
    }
    if (value == 'references') {
      await _showReferences(referenceDestination);
      return;
    }
    if (value == 'library') {
      await _pickFromLibrary(referenceDestination);
      return;
    }
    if (value == 'template-picker') {
      final chosen = await showDialog<NotepadTemplate>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(
              WorkflowLocalizations.of(ctx).text(WorkflowLabel.insertTemplate)),
          children: [
            for (final tmpl in NotepadTemplates.all)
              SimpleDialogOption(
                onPressed: () => Navigator.of(ctx).pop(tmpl),
                child: Row(children: [
                  const Icon(Icons.description_outlined, size: 18),
                  const SizedBox(width: 8),
                  Flexible(
                      child: Text(AppLocalizations.of(ctx)
                          .notepadTemplateName(tmpl.id, tmpl.name))),
                ]),
              ),
          ],
        ),
      );
      if (chosen == null || !mounted) return;
      final doc = _createFromTemplate(chosen);
      _appState.setNotepadDocument(doc);
      _appState.setCurrentNotepadDoc(doc.id);
      return;
    }
    if (value == 'search-commands') {
      widget.onOpenCommands?.call();
      return;
    }
    if (value == 'search-document') {
      if (!_searchOpen) _toggleSearch();
      return;
    }
    if (value == 'open-linked-graph') {
      final doc = _currentDoc;
      final linked = doc == null ? null : _linkedSourceFor(doc);
      if (doc == null || linked == null) return;
      _linkLine(doc, doc.lines.firstWhere((line) => line.id == linked.lineId));
      return;
    }
    if (value == 'explore-linked') {
      await exploreLinkedWorksheet();
      return;
    }
    if (value.startsWith('template:')) {
      final id = value.substring('template:'.length);
      final tmpl = NotepadTemplates.all.firstWhere(
        (t) => t.id == id,
        orElse: () => NotepadTemplates.all.first,
      );
      final doc = _createFromTemplate(tmpl);
      _appState.setNotepadDocument(doc);
      _appState.setCurrentNotepadDoc(doc.id);
      return;
    }
    if (value == 'new') {
      _newDocument();
    } else if (value == 'open-file') {
      unawaited(_openWorksheetFile());
    } else if (value == 'save-file') {
      unawaited(_saveWorksheetFile());
    } else if (value == 'scan') {
      _launchNotepadOcr(context);
    } else if (value == 'write') {
      final source = await showHandwritingInputDialog(context);
      if (source == null || source.isEmpty || !mounted || _currentDoc == null) {
        return;
      }
      final doc = _currentDoc!;
      doc.lines.add(NotepadLine.fresh(source: source));
      _persistDoc(doc);
      _scheduleRecalc(doc, doc.lines.length - 1);
    } else if (value == 'examples') {
      showDialog<void>(
          context: context,
          builder: (_) => const WorkedExamplesDialog(
              surface: WorkedExamplesSurface.notepad));
    } else if (value == 'open-welcome') {
      _openWelcomeSample();
    } else if (value == 'manage') {
      showNotepadManagerDialog(context, onSwitchTo: _openDocument);
    } else if (value.startsWith('open:')) {
      _openDocument(value.substring('open:'.length));
    } else if (value == 'recalc') {
      _recalculateAll();
    } else if (value == 'rename') {
      _startRename();
    } else if (value == 'duplicate') {
      _duplicateCurrent();
    } else if (value == 'copy-markdown') {
      _copyAsMarkdown();
    } else if (value == 'document-history') {
      if (_currentDoc != null) {
        showDialog<void>(
            context: context,
            builder: (_) => DocumentHistoryDialog(
                currentDocument: () => _currentDoc!,
                onRestore: openImportedWorksheet));
      }
    } else if (value == 'export-preview') {
      _previewExport();
    } else if (value == 'export-pdf') {
      _exportPdf();
    } else if (value == 'ai-translate') {
      _showTranslateDialog(context);
    } else if (value == 'toggle-latex') {
      final doc = _currentDoc;
      if (doc != null) {
        setState(() => doc.useLatexInput = !doc.useLatexInput);
        _persistDoc(doc);
      }
    } else if (value == 'delete') {
      _deleteCurrent();
    }
  }

  Widget _buildEmptyState() {
    final t = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.notes,
                size: 64, color: Colors.grey, semanticLabel: t.notepadNotes),
            const SizedBox(height: 16),
            Text(
              t.notepadEmptyTitle,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(t.notepadEmptyBody, textAlign: TextAlign.center),
            const SizedBox(height: 24),
            Wrap(
              spacing: 12,
              children: [
                FilledButton.icon(
                  icon: Icon(Icons.add, semanticLabel: t.notepadNew),
                  label: Text(t.notepadNewDocument),
                  onPressed: _newDocument,
                ),
                FilledButton.icon(
                  icon: const Icon(Icons.show_chart),
                  label: Text(WorkflowLocalizations.of(context).text(
                      WorkflowLabel.exploreWorksheet)),
                  onPressed: exploreLinkedWorksheet,
                ),
                OutlinedButton.icon(
                  icon: Icon(Icons.menu_book,
                      semanticLabel: t.notepadWelcomeSample),
                  label: Text(t.notepadOpenWelcomeSample),
                  onPressed: _openWelcomeSample,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Puts an example into the empty document and moves on to the next line.
  void _startWith(NotepadDocument doc, String example) {
    final line = doc.lines.first;
    _controllers[line.id]?.text = example;
    _onLineEdited(doc, line, example, 0);
    _insertLineAfter(doc, 0);
  }

  /// On a computer the empty last line is ready for typing. A touch device
  /// would open its keyboard over the document instead.
  void requestFocus() {
    final doc = _currentDoc;
    if (!typesOnKeyboard || doc == null || doc.lines.isEmpty) return;
    final last = doc.lines.last;
    if (last.source.trim().isEmpty) _focusNodes[last.id]?.requestFocus();
  }

  void _linkLine(NotepadDocument doc, NotepadLine line) {
    // A slot of the graph follows one formula; several are drawn as they are.
    final plot = PlotSpec.tryParse(line.cachedResult);
    if (plot != null && plot.curves.length > 1) {
      if (!_appState.openInGraph(plot.curves, from: plot.lo, to: plot.hi)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(AppLocalizations.of(context).allSlotsFull)));
      }
      return;
    }
    try {
      _appState.linkNotepadLine(doc.id, line.id);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e is StateError ? e.message : e.toString())));
    }
  }

  Widget _buildDocBody(NotepadDocument doc) {
    final requestedLine = _appState.consumeRequestedNotepadLine();
    if (requestedLine != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _scrollToLineId(requestedLine);
        }
      });
    }
    final t = AppLocalizations.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      final sideBySide = constraints.maxWidth >= _kSideBySideBreakpoint;
      // Build visible-line index list, hiding lines under collapsed
      // headings. A heading line is always visible; lines between a
      // collapsed heading and the next heading/divider are hidden.
      final visibleIndices = _visibleLineIndices(doc);

      // Pinned lines render as a sticky section above the scrolling list.
      final pinnedIndices = <int>[
        for (var i = 0; i < doc.lines.length; i++)
          if (doc.lines[i].pinned) i,
      ];

      final listView = ReorderableListView.builder(
        key: _lineListKey,
        scrollController: _listScrollController,
        // On a wide window the results stay near what was typed.
        padding: EdgeInsets.symmetric(
            vertical: 8,
            horizontal: math.max(0, (constraints.maxWidth - 960) / 2)),
        buildDefaultDragHandles: false,
        itemCount: visibleIndices.length,
        footer: doc.lines.length == 1 && doc.lines.first.source.trim().isEmpty
            ? Padding(
                padding: EdgeInsets.fromLTRB(sideBySide ? 36 : 16, 16, 16, 0),
                child: StartExamples(
                  examples: StartExamples.notepadExamples(context),
                  onExample: (example) => _startWith(doc, example),
                  onTour: _openWelcomeSample,
                  tourLabel: t.notepadOpenWelcomeSample,
                ),
              )
            : null,
        onReorderItem: (oldVisIdx, newVisIdx) {
          final oldReal = visibleIndices[oldVisIdx];
          final newReal = newVisIdx < visibleIndices.length
              ? visibleIndices[newVisIdx]
              : doc.lines.length;
          _reorderLines(doc, oldReal, newReal);
        },
        itemBuilder: (context, visIdx) {
          final realIndex = visibleIndices[visIdx];
          final line = doc.lines[realIndex];
          final isHeading = isNotepadTitle(line.source.trim());
          final isCollapsed = _collapsedHeadings.contains(line.id);
          // Count hidden lines for the collapse chip.
          final hiddenCount =
              isHeading && isCollapsed ? _hiddenLinesUnder(doc, realIndex) : 0;
          return SelectedListenableBuilder(
            key: ValueKey(line.id),
            listenable: _recalcProgress,
            select: () => (
              _pendingLineIds.contains(line.id),
              line.source,
              line.cachedResult,
              line.cachedError,
              line.resultEvidence,
              line.cachedFreeVars,
            ),
            builder: (context) => _NotepadLineRow(
              document: doc,
              line: line,
              index: realIndex,
              sideBySide: sideBySide,
              isPending: _pendingLineIds.contains(line.id),
              controller: _controllers[line.id]!,
              focusNode: _focusNodes[line.id]!,
              onChanged: (v) => _onLineEdited(doc, line, v, realIndex),
              onDelete: () => _deleteLine(doc, realIndex),
              onEnter: () => _insertLineAfter(doc, realIndex),
              onPlot: _pendingLineIds.contains(line.id)
                  ? null : () => _linkLine(doc, line),
              onUseResult: !_pendingLineIds.contains(line.id) &&
                      canReferenceNotepadLine(line)
                  ? () => _useResult(doc, line) : null,
              onCorrect: (text) {
                _controllers[line.id]?.value = TextEditingValue(
                    text: text,
                    selection: TextSelection.collapsed(offset: text.length));
                _onLineEdited(doc, line, text, realIndex);
              },
              onScrollToLineId: _scrollToLineId,
              engine: _engine,
              appState: _appState,
              onFormatCycle: () => _cycleLineFormat(doc, line),
              scopeNames: _docScopeNames(doc),
              isCollapsedHeading: isHeading && isCollapsed,
              hiddenLineCount: hiddenCount,
              highlightSearch: _lineMatchesSearch(line),
              useLatexInput: doc.useLatexInput,
              onToggleCollapse:
                  isHeading ? () => _toggleCollapse(line.id) : null,
            ),
          );
        },
      );

      if (pinnedIndices.isEmpty) return listView;

      // Show pinned lines in a non-scrolling section at the top.
      return Column(
        children: [
          ListenableBuilder(
            listenable: _recalcProgress,
            builder: (context, _) => Container(
              color: Theme.of(context)
                  .colorScheme
                  .primaryContainer
                  .withValues(alpha: 0.3),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final pi in pinnedIndices)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 2),
                      child: Row(
                        children: [
                          Icon(Icons.push_pin,
                              size: 14,
                              semanticLabel:
                                  AppLocalizations.of(context).notepadPinned),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              doc.lines[pi].source,
                              style: const TextStyle(
                                  fontFamily: 'monospace', fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _pendingLineIds.contains(doc.lines[pi].id)
                                ? '…'
                                : (doc.lines[pi].cachedResult?.startsWith('__plot__:') ?? false)
                                    ? WorkflowLocalizations.of(context)
                                        .text(WorkflowLabel.worksheetGraph)
                                    : _shownResult(doc.lines[pi].cachedResult),
                            style: TextStyle(
                              fontSize: 13,
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          Expanded(child: listView),
        ],
      );
    });
  }
}

// ---------------------------------------------------------------------------
// Row
// ---------------------------------------------------------------------------

class _UseDirectiveResolution {
  final int useLineIndex;
  final Map<String, String> externalScope;
  final List<String> unknownImports;

  const _UseDirectiveResolution({
    required this.useLineIndex,
    required this.externalScope,
    required this.unknownImports,
  });

  factory _UseDirectiveResolution.empty() => const _UseDirectiveResolution(
        useLineIndex: -1,
        externalScope: {},
        unknownImports: [],
      );
}

// ---------------------------------------------------------------------------
// Snackbar-undo state holder
// ---------------------------------------------------------------------------

enum _PendingDeletionKind { doc, line }

class _PendingDeletion {
  final _PendingDeletionKind kind;
  final NotepadDocument doc;
  final NotepadLine? line;
  final int? lineIndex;
  final String? previousCurrentId;

  _PendingDeletion._({
    required this.kind,
    required this.doc,
    this.line,
    this.lineIndex,
    this.previousCurrentId,
  });

  factory _PendingDeletion.doc({
    required NotepadDocument doc,
    required String? previousCurrentId,
  }) =>
      _PendingDeletion._(
        kind: _PendingDeletionKind.doc,
        doc: doc,
        previousCurrentId: previousCurrentId,
      );

  factory _PendingDeletion.line({
    required NotepadDocument doc,
    required NotepadLine line,
    required int index,
  }) =>
      _PendingDeletion._(
        kind: _PendingDeletionKind.line,
        doc: doc,
        line: line,
        lineIndex: index,
      );
}
