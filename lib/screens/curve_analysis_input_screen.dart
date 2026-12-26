// lib/screens/curve_analysis_input_screen.dart
//
// Curve sketching: a function, and below it its graph, derivatives, roots,
// extrema and inflection points, which follow what is typed.

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controllers/latex_controller.dart';
import '../engine/analysis_engine.dart';
import '../engine/app_state.dart';
import '../engine/graph_expression.dart';
import '../engine/calculator_engine.dart';
import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import '../utils/formula_latex.dart';
import '../utils/result_latex.dart';
import '../utils/keyboard_input_handler.dart';
import '../utils/keypad_insertion.dart';
import '../utils/latex_conversion_utils.dart';
import '../widgets/calculator_input_bar.dart' show typesOnKeyboard;
import '../widgets/calculator_keypad.dart';
import '../widgets/function_text_field.dart';
import '../widgets/latex_input_field.dart';
import '../widgets/mini_plot_widget.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/module_page.dart';

class CurveAnalysisInputScreen extends StatefulWidget {
  final String? initialFunction;

  const CurveAnalysisInputScreen({super.key, this.initialFunction});

  @override
  State<CurveAnalysisInputScreen> createState() =>
      _CurveAnalysisInputScreenState();
}

class _CurveAnalysisInputScreenState extends State<CurveAnalysisInputScreen>
    with SingleTickerProviderStateMixin {
  final LatexController _latexController = LatexController();
  final AppState _appState = AppState();
  final FocusNode _focusNode = FocusNode();
  final FocusNode _fieldFocus = FocusNode();
  late final TabController _tabController;
  final _engine = CalculatorEngine();
  late final _analysis = AnalysisEngine(_engine);

  AnalysisResult? _result;
  CurveShape? _shape;
  Timer? _timer;

  /// The example is still there as it came.
  late bool _untouched = widget.initialFunction == null;

  /// On a touch device the keypad is there while the function is edited.
  bool _editing = false;

  static const _example = 'x^3 - 3x';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _latexController.plainText = typesOnKeyboard;
    _latexController.insert(widget.initialFunction ?? _example);
    // What is typed takes the place of the example.
    if (typesOnKeyboard && widget.initialFunction == null) {
      _latexController.setEditingValue(const TextEditingValue(
          text: _example,
          selection:
              TextSelection(baseOffset: 0, extentOffset: _example.length)));
    }
    _analyze();
    _latexController.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (typesOnKeyboard ? _fieldFocus : _focusNode).requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _latexController.dispose();
    _focusNode.dispose();
    _fieldFocus.dispose();
    _tabController.dispose();
    super.dispose();
  }

  /// `y = x^2` and `f(x) = x²` are understood as in the graph.
  String get _function {
    final typed = LatexConversionUtils.fromLatex(_latexController.text.trim());
    final read = GraphExpression.read(typed);
    return read.isFunction && read.problem == null
        ? GraphExpression.stored(typed)
        : typed;
  }

  void _changed() {
    _timer?.cancel();
    if (_untouched && _latexController.text != _example) {
      setState(() => _untouched = false);
    }
    if (_function == _result?.originalFunction) return;
    _timer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) setState(_analyze);
    });
  }

  void _analyze() {
    _timer?.cancel();
    final result = _result = _analysis.analyze(_function);
    _shape = result.isValid ? _analysis.shape(_function, found: result) : null;
  }

  void _finish() => setState(() {
        _editing = false;
        _analyze();
      });

  void _onButtonPressed(String value) {
    _focusNode.requestFocus();
    if (value == 'EXE') return _finish();
    final arrow = value == '◀' || value == '▶';
    // On a touch device nothing can show that the example is selected; the
    // first key replaces it all the same.
    if (!typesOnKeyboard && _untouched && !arrow) _latexController.clear();
    _untouched = false;
    insertKeypadKey(_latexController, value);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (typesOnKeyboard) {
      return FunctionTextField.type(
          event, _latexController, _fieldFocus, _finish);
    }
    return KeyboardInputHandler.handleKeyboardInput(
      event,
      _onButtonPressed,
      () => _onButtonPressed('⌫'),
      () => _onButtonPressed('C'),
      _finish,
      (amount) => _onButtonPressed(amount > 0 ? '▶' : '◀'),
    )
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  void _saveAsFunction() {
    final function = _function;
    if (function.isEmpty) return;

    // Find first empty function slot
    for (int i = 0; i < _appState.graphFunctions.length; i++) {
      if (_appState.graphFunctions[i].isEmpty) {
        _appState.updateFunction(i, function);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content:
                  Text(AppLocalizations.of(context).storeSavedAs('Y${i + 1}'))),
        );
        return;
      }
    }

    // If no empty slots, ask user to confirm overwrite
    _showOverwriteFunctionDialog(function);
  }

  void _showOverwriteFunctionDialog(String function) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).curveAllSlotsFullTitle),
        content: Text(AppLocalizations.of(context).curveWhichFunctionReplace),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          ...List.generate(
              _appState.graphFunctions.length,
              (i) => TextButton(
                    onPressed: () {
                      _appState.updateFunction(i, function);
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text(AppLocalizations.of(context)
                                .curveReplacedSlot(i + 1))),
                      );
                    },
                    child: Text(
                        'Y${i + 1}${_appState.graphFunctions[i].isNotEmpty ? ' (${_appState.graphFunctions[i]})' : ''}'),
                  )),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final functions = [
      for (final (i, f) in _appState.graphFunctions.indexed)
        if (GraphExpression.bodyOf(f) case final body?) (i, body),
    ];
    final keypad = typesOnKeyboard ? _appState.calculatorKeypad : _editing;
    return Scaffold(
      appBar: AppBar(
        title: Text(t.moduleCurveSketching),
        actions: [
          if (functions.isNotEmpty)
            PopupMenuButton<String>(
              icon: const Icon(Icons.functions),
              tooltip: t.curveSelectFromSaved,
              onSelected: (function) {
                _untouched = false;
                _latexController.clear();
                _latexController.insert(function);
                _finish();
              },
              itemBuilder: (_) => [
                for (final (i, function) in functions)
                  PopupMenuItem(
                      value: function, child: Text('Y${i + 1} = $function')),
              ],
            ),
          IconButton(
            icon: const Icon(Icons.playlist_add),
            tooltip: t.curveSaveAsFunction,
            onPressed: _saveAsFunction,
          ),
          const ModuleHelpButton(kind: ModuleHelpKind.curveSketching),
        ],
      ),
      body: Focus(
        focusNode: _focusNode,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: LayoutBuilder(builder: (context, constraints) {
          final beside =
              constraints.maxHeight < 480 && constraints.maxWidth >= 600;
          return Flex(
            direction: beside ? Axis.horizontal : Axis.vertical,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: beside ? 1 : 3,
                child: ModulePage(children: [
                  _input(),
                  ..._report(t),
                ]),
              ),
              if (keypad)
                Expanded(
                  flex: beside ? 1 : (typesOnKeyboard ? 3 : 5),
                  child: CalculatorKeypad(
                    tabController: _tabController,
                    onButtonPressed: _onButtonPressed,
                    localizations: t,
                    appState: _appState,
                    onVariableTap: _latexController.insert,
                  ),
                ),
            ],
          );
        }),
      ),
    );
  }

  Widget _input() {
    final scheme = Theme.of(context).colorScheme;
    final w = WorkflowLocalizations.of(context);
    Widget key(IconData icon, String label, String value) => IconButton(
        icon: Icon(icon, size: 22, semanticLabel: label),
        onPressed: () => _onButtonPressed(value));
    return GestureDetector(
      key: const ValueKey('curve-input'),
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (typesOnKeyboard) {
          _fieldFocus.requestFocus();
        } else {
          _focusNode.requestFocus();
          setState(() => _editing = true);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surfaceContainer,
          border: Border.all(
              color: typesOnKeyboard || _editing
                  ? scheme.primary
                  : scheme.outlineVariant,
              width: 1.5),
          borderRadius: BorderRadius.circular(12),
        ),
        padding: const EdgeInsets.only(left: 14, right: 6),
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(children: [
          const Text('f(x) = ', style: TextStyle(fontSize: 18)),
          Expanded(
            child: typesOnKeyboard
                ? FunctionTextField(
                    controller: _latexController,
                    focusNode: _fieldFocus,
                    wraps: !_untouched,
                    onSubmitted: _finish)
                : SizedBox(
                    height: 48,
                    child: IgnorePointer(
                      ignoring: !_editing,
                      child: LatexInputField(
                          controller: _latexController,
                          alignment: Alignment.centerLeft,
                          fontSize: 20),
                    ),
                  ),
          ),
          if (_editing) ...[
            key(Icons.chevron_left, w.text(WorkflowLabel.cursorLeft), '◀'),
            key(Icons.chevron_right, w.text(WorkflowLabel.cursorRight), '▶'),
            key(Icons.backspace_outlined, w.text(WorkflowLabel.backspace), '⌫'),
            IconButton(
                icon: const Icon(Icons.check, size: 22),
                tooltip: MaterialLocalizations.of(context).okButtonLabel,
                onPressed: _finish),
          ],
        ]),
      ),
    );
  }

  /// Engine output such as `-3 + 3*x**2` as a formula.
  static String _latex(String expression) {
    final source = expression.replaceAllMapped(
        // A number needs no dot before a letter or bracket.
        RegExp(r'(?<![\w.^/*])(\d+(?:\.\d+)?)\*(?=[A-Za-z(])'),
        (m) => '${m[1]}');
    return formulaLatex(source) ?? formulaLatex(expression) ?? expression;
  }

  /// The next round number: 2.25 becomes 2.5, and 26 becomes 30.
  static double _round(double span) {
    final step = math.pow(10, (math.log(span) / math.ln10).floor()) / 2;
    return double.parse(((span / step).ceil() * step).toStringAsPrecision(3));
  }

  List<Widget> _report(AppLocalizations t) {
    final result = _result;
    if (result == null || !result.isValid) {
      return [
        Padding(
          padding: const EdgeInsets.all(24),
          child: Text(t.curveEnterFunctionOfX,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
      ];
    }
    final lists = [
      result.roots,
      result.criticalPoints,
      result.inflectionPoints
    ];
    // As much of the axis as shows every point there is, and of a list that
    // may go on forever at least the first.
    var reach = 0.0, searched = false;
    for (final list in lists) {
      final distances = [for (final p in list.points) p.value.abs()];
      if (list.coverage == CurveCoverage.searched) {
        searched = true;
        if (distances.isNotEmpty) {
          reach = math.max(reach, distances.reduce(math.min));
        }
      } else {
        reach = distances.fold(reach, math.max);
      }
    }
    final span = searched && reach < 4
        ? 5.0
        : reach == 0
            ? 4.0
            : _round((reach * 1.3).clamp(1e-3, 1e6));
    return [
      if (PlotSpec(
              expression: result.originalFunction,
              variable: 'x',
              lo: -span,
              hi: span)
          case final spec)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: MiniPlotWidget(
              key: ValueKey('curve-plot:${spec.expression}:$span'),
              spec: spec,
              engine: _engine,
              height: 180,
              marks: [
                for (final list in lists)
                  for (final p in list.points)
                    if (p.yValue case final y? when p.value.abs() <= span)
                      Offset(p.value, y),
              ]),
        ),
      if (_shape case final shape?) _overview(t, shape),
      ModuleGroup(title: t.curveResultDerivatives, children: [
        for (final (name, value) in [
          ('f′(x)', result.firstDerivative),
          ('f″(x)', result.secondDerivative),
        ])
          value == null
              ? ModuleValue(name, text: '–')
              : ModuleValue.math(name, [_latex(value)], plain: value),
        if (result.yIntercept case final y?)
          ModuleValue.math(t.curveResultYIntercept, [_latex(y)], plain: y),
      ]),
      _points(t, t.curveResultRoots, 'f(x) = 0', result.roots),
      _points(t, t.curveResultExtrema, "f′(x) = 0", result.criticalPoints),
      _points(t, t.curveResultInflectionPoints, "f″(x) = 0",
          result.inflectionPoints),
    ];
  }

  /// Where the curve is and what it is like. What is not known is left out.
  Widget _overview(AppLocalizations t, CurveShape shape) {
    Widget value(String label, String text) => ModuleValue.math(
        label, [resultLatex(text) ?? _latex(text)],
        plain: text);
    final lines = shape.asymptotes;
    final children = [
      if (shape.domain case final domain?) value(t.curveDomain, domain),
      if (shape.range case final range?) value(t.curveRange, range),
      if (shape.symmetry case final symmetry?
          when symmetry != CurveSymmetry.none)
        ModuleValue(t.curveSymmetry,
            text: symmetry == CurveSymmetry.even ? t.curveEven : t.curveOdd),
      if (shape.period case final period?) value(t.curvePeriod, period),
      if (lines != null && lines.isNotEmpty)
        ModuleValue.math(
            t.curveAsymptotes, [for (final l in lines) resultLatex(l) ?? _latex(l)],
            plain: lines.join(', '))
      else if (lines != null)
        ModuleValue(t.curveAsymptotes, text: t.curveNone),
    ];
    return children.isEmpty
        ? const SizedBox.shrink()
        : ModuleGroup(title: t.curveResultShape, children: children);
  }

  Widget _points(
      AppLocalizations t, String title, String always, CurvePoints list) {
    String at(CurvePoint p) =>
        '${p.approximate ? r'\approx ' : ''}${_latex(p.x)}';
    String pair(CurvePoint p) => '\\left(${at(p)},\\; '
        '${p.y == null ? '?' : _latex(p.y!)}\\right)';
    String spoken(CurvePoint p) => '(${p.x}, ${p.y ?? '?'})';
    final byKind = <CurvePointKind, List<CurvePoint>>{};
    for (final p in list.points) {
      (byKind[p.kind] ??= []).add(p);
    }
    String? name(CurvePointKind kind) => switch (kind) {
          CurvePointKind.minimum => t.extremumLocalMinimum,
          CurvePointKind.maximum => t.extremumLocalMaximum,
          CurvePointKind.saddle => t.extremumSaddlePoint,
          CurvePointKind.critical => t.extremumCriticalPoint,
          _ => null,
        };
    const most = 12;
    return ModuleGroup(title: title, children: [
      if (list.coverage == CurveCoverage.everywhere)
        ModuleValue(null, text: always)
      else if (list.points.isEmpty)
        ModuleValue(null,
            text: list.coverage == CurveCoverage.unknown ? '–' : t.curveNone),
      for (final MapEntry(key: kind, value: points) in byKind.entries)
        ModuleValue.math(
            name(kind),
            [
              for (final p in points.take(most))
                kind == CurvePointKind.root
                    ? 'x${at(p).startsWith(r'\approx') ? '' : '='}${at(p)}'
                    : pair(p),
              if (points.length > most) r'\ldots',
            ],
            plain: [
              for (final p in points.take(most))
                kind == CurvePointKind.root ? 'x = ${p.x}' : spoken(p)
            ].join(', ')),
      if (list.coverage == CurveCoverage.searched)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
              t.curveSearched('${AnalysisEngine.from.round()}',
                  '${AnalysisEngine.to.round()}'),
              style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
    ]);
  }
}
