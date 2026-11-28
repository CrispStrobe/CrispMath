// lib/widgets/calculator_input_bar.dart
//
// The calculator's LaTeX input row plus its always-visible action
// toolbar (reset focus, backspace, ◀/▶, =/EXE). Extracted from
// CalculatorScreen (Round 108) so the responsive behaviour is unit-
// testable in isolation.
//
// The field is right-bound — new characters appear on the right. On
// wide (tablet / desktop / landscape) layouts the toolbar sits to the
// LEFT of the field, out of the way. On phone-width layouts that fixed
// ~5-button toolbar starved the field so long numbers had no room to
// display, so there the row STACKS: the field takes the full width on
// its own line and the toolbar drops beneath it.

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../controllers/latex_controller.dart';
import '../engine/calc/calc_evaluator.dart';
import '../engine/calc/calc_hint.dart';
import '../localization/app_localizations.dart';
import '../utils/browser_focus.dart'
    if (dart.library.js_interop) '../utils/browser_focus_web.dart';
import '../utils/expression_editing.dart';
import 'angle_mode_button.dart';
import 'calc_suggestions.dart';
import 'latex_input_field.dart';
import '../localization/workflow_localizations.dart';
import 'one_line_paste.dart';

// Explicitly opted-in debug-web browser probes only. Never log input text.
@visibleForTesting
bool inputTraceEnabledFor(bool debug, bool web, Uri uri) =>
    debug && web && uri.queryParameters['crispInputTrace'] == '1';

bool get calculatorInputTraceEnabled =>
    inputTraceEnabledFor(kDebugMode, kIsWeb, Uri.base);

void traceCalculatorInput(Map<String, Object?> fields) {
  if (calculatorInputTraceEnabled) {
    debugPrintSynchronously('[CALC-INPUT-TRACE] ${jsonEncode(fields)}');
  }
}

/// Whether this computer has a physical keyboard for certain. A browser
/// reports the system it runs on, so a phone in a browser is a phone.
bool get typesOnKeyboard => switch (defaultTargetPlatform) {
      TargetPlatform.macOS ||
      TargetPlatform.windows ||
      TargetPlatform.linux =>
        true,
      _ => false,
    };

class CalculatorInputBar extends StatefulWidget {
  const CalculatorInputBar({
    super.key,
    required this.controller,
    required this.onResetFocus,
    required this.onEvaluate,
    this.onTextSubmitted,
    this.onFieldTap,
    this.fieldFocus,
    this.editorFocus,
    this.startAsText = false,
    this.onAsTextChanged,
    this.onRecall,
    this.onStrayKey,
    this.suggestionKeys,
    this.suggestionScope,
    this.prepareSource,
    this.resultPreview = '',
    this.previewOf = '',
    this.problem = '',
    this.onAngleMode,
    this.keypad = false,
    this.evaluateBelow,
    this.stackBelowWidth = 480,
    this.webInputForTesting,
  });

  final LatexController controller;

  /// Recovers from a stuck keyboard-focus state when the math field returns.
  final VoidCallback onResetFocus;

  /// Submits the current expression (the =/EXE button).
  final VoidCallback onEvaluate;

  /// Submits from the text editor without surrendering text focus.
  final VoidCallback? onTextSubmitted;

  /// Tapping/clicking the math field, or a button beside the text editor of a
  /// computer. The math field itself is not focusable (keys arrive through the
  /// screen's KeyboardListener), so the screen uses this to take keyboard
  /// focus back after it went elsewhere.
  final VoidCallback? onFieldTap;

  /// Has focus while keys reach the math field; suggestions follow it.
  final FocusNode? fieldFocus;

  /// Focus of the text editor, for a screen that hands it the keyboard.
  final FocusNode? editorFocus;

  /// Starts with the text editor instead of the math field.
  final bool startAsText;

  /// The user changed between the text editor and the math field.
  final ValueChanged<bool>? onAsTextChanged;

  /// Shows an older (-1) or newer (1) calculation in the text editor.
  final ValueChanged<int>? onRecall;

  /// Uses a key that arrived although the browser's focus is not in the text
  /// editor, as after a screen reader pressed a button. Returns whether it did.
  final bool Function(KeyEvent event)? onStrayKey;

  /// Receives the keys of the math field for the open suggestions.
  final SuggestionKeys? suggestionKeys;
  final CalcScope Function()? suggestionScope;

  /// Prepares what precedes `to` for reading its unit (`Ans`).
  final String Function(String source)? prepareSource;

  /// Live "= …" preview shown under the field; hidden when empty.
  final String resultPreview;

  /// The selected part the preview is the value of; empty for all of it.
  final String previewOf;

  /// Why the input has no result, shown in place of the preview.
  final String problem;

  /// Changes the angle unit. It stands out while the result depends on it.
  final ValueChanged<CalcAngleMode>? onAngleMode;

  /// Whether a keypad is on screen, whose user needs a key to delete.
  final bool keypad;

  /// Whether a keypad of the given width has a key for the result now. There
  /// is one way to evaluate on screen, not two.
  final bool Function(double width)? evaluateBelow;

  /// A computer keeps field and result in one box. Touch devices, and windows
  /// narrower than this (logical px), have a row of editing keys below.
  final double stackBelowWidth;

  /// Overrides the web text-input configuration for focused widget tests.
  @visibleForTesting
  final bool? webInputForTesting;

  @override
  State<CalculatorInputBar> createState() => CalculatorInputBarState();
}

class CalculatorInputBarState extends State<CalculatorInputBar> {
  late final TextEditingController _editor;
  FocusNode? _ownFocus;
  FocusNode get _editorFocus =>
      widget.editorFocus ?? (_ownFocus ??= FocusNode());
  late bool _plain = widget.startAsText;
  String? _drawnText;
  String? _drawn;
  bool _syncing = false;
  LatexController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _editor = TextEditingController();
    controller.plainText = _plain;
    _syncFromMath();
    controller.addListener(_syncFromMath);
    _editor.addListener(_syncToMath);
    _editorFocus.addListener(_traceFocus);
  }

  void _traceEditor(String stage) {
    if (!calculatorInputTraceEnabled) return;
    traceCalculatorInput({
      'stage': stage,
      'editorLength': _editor.text.length,
      'editorIsTarget': _editor.text == '2+2',
      'mathLength': controller.text.length,
      'mathIsTarget': controller.text == '2+2',
      'selectionBase': _editor.selection.baseOffset,
      'selectionExtent': _editor.selection.extentOffset,
      'mathSelectionBase': controller.selection.baseOffset,
      'mathSelectionExtent': controller.selection.extentOffset,
      'editorHasFocus': _editorFocus.hasFocus,
      'editorPrimaryFocus': _editorFocus.hasPrimaryFocus,
      'plain': _plain,
      'syncing': _syncing,
    });
  }

  void _traceFocus() => _traceEditor('editor-focus');

  void _syncFromMath() {
    if (_syncing) return;
    _syncing = true;
    _editor.value = TextEditingValue(
        text: controller.text, selection: controller.selection);
    _syncing = false;
    _traceEditor('math-to-editor');
  }

  void _syncToMath() {
    if (_syncing) return;
    _syncing = true;
    controller.setEditingValue(_editor.value);
    _syncing = false;
    _traceEditor('editor-to-math');
    // A calculator listener may synchronously rewrite the input (for
    // example, '/' becomes 'Ans/'). Its notification was suppressed while
    // syncing, so reflect the final text and selection before the next edit.
    if (_editor.text != controller.text ||
        _editor.selection != controller.selection) {
      _syncFromMath();
    }
  }

  @override
  void didUpdateWidget(CalculatorInputBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != controller) {
      oldWidget.controller.removeListener(_syncFromMath);
      controller.addListener(_syncFromMath);
      controller.plainText = _plain;
      _syncFromMath();
    }
    final oldFocus = oldWidget.editorFocus ?? _ownFocus;
    if (oldFocus != _editorFocus) {
      oldFocus?.removeListener(_traceFocus);
      _editorFocus.addListener(_traceFocus);
    }
  }

  @override
  void dispose() {
    controller.removeListener(_syncFromMath);
    _editor.removeListener(_syncToMath);
    _editorFocus.removeListener(_traceFocus);
    _editor.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  /// Typing goes on in the text editor after a click on a button.
  void _press(VoidCallback edit) {
    edit();
    if (_plain && typesOnKeyboard) widget.onFieldTap?.call();
  }

  /// Whether the input is typed as text.
  bool get asText => _plain;

  /// Changes between the text editor and the math field.
  void toggleEditor() => _toggleEditor();

  void _toggleEditor() {
    setState(() => _plain = !_plain);
    controller.plainText = _plain;
    if (_plain) controller.toPlainText();
    widget.onAsTextChanged?.call(_plain);
    if (_plain) {
      _editorFocus.requestFocus();
    } else {
      _editorFocus.unfocus();
      widget.onResetFocus();
    }
  }

  /// Keys the text field leaves to the calculator. An open suggestion list
  /// has seen them before.
  KeyEventResult _onEditorKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (!browserTypesText() && (widget.onStrayKey?.call(event) ?? false)) {
      return KeyEventResult.handled;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isShiftPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final recall = widget.onRecall;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp when recall != null:
        recall(-1);
      case LogicalKeyboardKey.arrowDown when recall != null:
        recall(1);
      case LogicalKeyboardKey.escape when controller.text.isNotEmpty:
        controller.clear();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// The expression as a formula beside the text it is typed as.
  Widget _formula(double maxWidth) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          if (controller.text != _drawnText) {
            _drawnText = controller.text;
            _drawn = drawnFormula(controller.text);
          }
          final latex = _drawn;
          if (latex == null) return const SizedBox.shrink();
          return Padding(
            padding: const EdgeInsets.only(left: 16),
            child: ExcludeSemantics(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 48),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: RepaintBoundary(
                    child: Math.tex(
                      latex,
                      key: const ValueKey('drawn-formula'),
                      mathStyle: MathStyle.display,
                      textStyle: TextStyle(
                          fontSize: 28,
                          color: Theme.of(context).colorScheme.onSurface),
                      onErrorFallback: (_) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      );

  Widget _iconButton(IconData icon, String tooltip, VoidCallback onPressed) =>
      IconButton(
        icon: Icon(icon, size: 22),
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        tooltip: tooltip,
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
      );

  @override
  Widget build(BuildContext context) {
    final t = WorkflowLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final shortcut = AppLocalizations.of(context).keypadTooltipShortcut;

    return LayoutBuilder(
      builder: (context, constraints) {
        final stack = !typesOnKeyboard ||
            constraints.maxWidth < widget.stackBelowWidth;
        final backspace = _iconButton(
            Icons.backspace_outlined,
            '${t.text(WorkflowLabel.backspace)}\n${shortcut('⌫')}',
            () => _press(controller.backspace));
        final evaluate = (widget.evaluateBelow?.call(constraints.maxWidth) ??
                false)
            ? null
            : Tooltip(
                message:
                    '${t.text(WorkflowLabel.evaluate)}\n${shortcut('Enter')}',
                waitDuration: const Duration(milliseconds: 500),
                excludeFromSemantics: true,
                child: FilledButton(
                  key: const ValueKey('evaluate'),
                  onPressed: widget.onEvaluate,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(52, 40),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: Semantics(
                      label: t.text(WorkflowLabel.evaluate),
                      excludeSemantics: true,
                      child: const Text('=', style: TextStyle(fontSize: 20))),
                ),
              );
        // A computer reads from the left like any text, a phone from the
        // right like a pocket calculator.
        final side =
            typesOnKeyboard ? Alignment.centerLeft : Alignment.centerRight;
        final textAlign = typesOnKeyboard ? TextAlign.left : TextAlign.right;

        // One tree for both forms, so that the editor keeps its state.
        final field = Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _plain ? _onEditorKey : null,
            child: CalcSuggestions(
            // The editor mirrors the math field, so one list serves both.
            controller: _editor,
            focusNode: _plain ? _editorFocus : widget.fieldFocus ?? _editorFocus,
            above: true,
            fromRight: !typesOnKeyboard,
            keys: widget.suggestionKeys,
            scope: widget.suggestionScope,
            prepare: widget.prepareSource,
            child: Container(
          alignment: side,
          constraints: BoxConstraints(minHeight: stack ? 60 : 48),
          child: _plain
              ? OneLinePaste(
                  child: TextField(
                  controller: _editor,
                  focusNode: _editorFocus,
                  contextMenuBuilder: OneLinePaste.menu,
                  style: const TextStyle(fontSize: 22),
                  textAlign: textAlign,
                  autocorrect: false,
                  enableSuggestions: false,
                  inputFormatters: const [BracketFormatter()],
                  // Focus comes and goes with dialogs and the keypad; what is
                  // typed next must not replace the whole expression.
                  selectAllOnFocus: false,
                  onTapOutside: typesOnKeyboard ? (_) {} : null,
                  keyboardType: TextInputType.text,
                  // On web, `done` restarts the input client after submission;
                  // the semantics input strategy may then lose its listener.
                  textInputAction: (widget.webInputForTesting ?? kIsWeb)
                      ? TextInputAction.none
                      : TextInputAction.done,
                  // Retain focus after the native done action as well.
                  onEditingComplete: () => _traceEditor('editing-complete'),
                  onSubmitted: (_) {
                    _traceEditor('editor-submitted');
                    (widget.onTextSubmitted ?? widget.onEvaluate)();
                  },
                  decoration: InputDecoration.collapsed(
                      hintText: t.text(WorkflowLabel.expression),
                      hintStyle: TextStyle(
                          color: scheme.onSurfaceVariant
                              .withValues(alpha: 0.6))),
                ))
              : GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onFieldTap,
                  child: SingleChildScrollView(
                    reverse: true,
                    scrollDirection: Axis.horizontal,
                    child: RepaintBoundary(
                      child: LatexInputField(
                        controller: controller,
                        alignment: side,
                        fontSize: stack ? 40 : 24,
                      ),
                    ),
                  ),
                ),
        )));

        // Always reserve the preview row, so the field does not jump up
        // when a preview appears (and back down when it disappears).
        final rowHeight = MediaQuery.textScalerOf(context).scale(28);
        final Widget message;
        if (widget.resultPreview.isNotEmpty) {
          final part = widget.previewOf.length > 24
              ? '${widget.previewOf.substring(0, 24)}…'
              : widget.previewOf;
          final text =
              '${part.isEmpty ? '' : '$part '}= ${widget.resultPreview}';
          message = Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: textAlign,
              style: TextStyle(
                  fontSize: text.length > 28 ? 15 : 20,
                  color: scheme.onSurfaceVariant));
        } else if (widget.problem.isNotEmpty) {
          message = Semantics(
            liveRegion: true,
            child: Tooltip(
              message: widget.problem,
              excludeFromSemantics: true,
              child: Text(widget.problem,
                  key: const ValueKey('input-problem'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: textAlign,
                  style: TextStyle(
                      fontSize: 12, height: 1.1, color: scheme.error)),
            ),
          );
        } else {
          message = const SizedBox.shrink();
        }
        final preview = SizedBox(
            height: rowHeight, child: Align(alignment: side, child: message));
        final angle = widget.onAngleMode == null
            ? null
            : ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  final scope =
                      widget.suggestionScope?.call() ?? const CalcScope();
                  return AngleModeButton(
                      key: const ValueKey('angle-mode'),
                      strong: usesAngleUnit(controller.text, scope: scope),
                      mode: scope.angleMode,
                      onChanged: widget.onAngleMode!);
                },
              );

        if (stack) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                field,
                preview,
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (angle != null) angle,
                    _iconButton(
                        _plain ? Icons.functions : Icons.keyboard_outlined,
                        t.text(_plain
                            ? WorkflowLabel.mathPreview
                            : WorkflowLabel.editExpression),
                        _toggleEditor),
                    const Spacer(),
                    _iconButton(
                        Icons.chevron_left,
                        '${t.text(WorkflowLabel.cursorLeft)}\n${shortcut('←')}',
                        () => _press(() => controller.moveCursor(-1))),
                    _iconButton(
                        Icons.chevron_right,
                        '${t.text(WorkflowLabel.cursorRight)}\n${shortcut('→')}',
                        () => _press(() => controller.moveCursor(1))),
                    backspace,
                    if (evaluate != null) ...[
                      const SizedBox(width: 8),
                      evaluate,
                    ],
                  ],
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          child: Material(
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(child: field),
                      if (_plain) _formula(constraints.maxWidth * 0.35),
                      const SizedBox(width: 8),
                      if (widget.keypad) backspace,
                      if (evaluate != null) evaluate,
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(child: preview),
                      if (angle != null) angle,
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
