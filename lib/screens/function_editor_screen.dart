// lib/screens/function_editor_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../controllers/latex_controller.dart';

import '../engine/app_state.dart';

import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import '../utils/keyboard_input_handler.dart';
import '../utils/latex_conversion_utils.dart';
import '../utils/math_display_utils.dart';

import '../widgets/calculator_input_bar.dart' show typesOnKeyboard;
import '../widgets/calculator_keypad.dart';
import '../widgets/function_text_field.dart';
import '../widgets/latex_input_field.dart';

import '../screens/curve_analysis_input_screen.dart';
import '../screens/graphing_screen.dart';

class FunctionEditorScreen extends StatefulWidget {
  final void Function(int functionIndex)? onSwitchToGraphing;

  const FunctionEditorScreen({super.key, this.onSwitchToGraphing});

  @override
  State<FunctionEditorScreen> createState() => FunctionEditorScreenState();
}

class FunctionEditorScreenState extends State<FunctionEditorScreen>
    with SingleTickerProviderStateMixin {
  final AppState _appState = AppState();
  late final LatexController _activeController; // Single active controller
  final FocusNode _screenFocusNode = FocusNode();
  final _editorFocus = FocusNode();
  int? _activeFunctionIndex; // Which function is currently being edited
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _activeController = LatexController()..plainText = typesOnKeyboard;
    _tabController = TabController(length: 5, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _screenFocusNode.requestFocus();
    });
  }

  /// Lets MainScreen give hardware-keyboard focus back to this pane.
  void requestFocus() {
    if (!mounted) return;
    if (_activeFunctionIndex != null && typesOnKeyboard) {
      _editorFocus.requestFocus();
    } else {
      _screenFocusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _activeController.dispose();
    _screenFocusNode.dispose();
    _editorFocus.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _analyzeFunction(int index) {
    final function = _appState.graphFunctions[index];
    if (function.isNotEmpty) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) =>
              CurveAnalysisInputScreen(initialFunction: function),
        ),
      );
    }
  }

  void _graphFunction(int index) {
    final function = _appState.graphFunctions[index];
    if (function.isNotEmpty) {
      // Prefer the tab-switch callback supplied by the main nav. Falls
      // back to a Navigator.push when the editor is opened outside the
      // main scaffold (e.g. from a test harness).
      if (widget.onSwitchToGraphing != null) {
        widget.onSwitchToGraphing!(index);
      } else {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => const GraphingScreen(),
          ),
        );
      }
    }
  }

  /// What the editor held when it was opened. A function linked to a notepad
  /// line stays linked while it is only looked at.
  String _opened = '';

  void _activateFunction(int index) {
    if (_activeFunctionIndex == index) return;
    _saveFunctionFromController();
    setState(() {
      _activeFunctionIndex = index;
      _activeController.clear();
      final functionText = _appState.graphFunctions[index];
      if (functionText.isNotEmpty) {
        _activeController.insert(functionText);
      }
      _opened = _activeController.text;
    });
    requestFocus();
  }

  /// Keeps what was typed and closes the editor row.
  void finishEditing() {
    if (_activeFunctionIndex == null) return;
    _saveFunctionFromController();
    setState(() {
      _activeFunctionIndex = null;
      _activeController.clear();
    });
  }

  void _deactivateFunction() {
    finishEditing();
    _screenFocusNode.requestFocus();
  }

  void _saveFunctionFromController() {
    final index = _activeFunctionIndex;
    if (index == null || _activeController.text == _opened) return;
    _appState.updateFunction(
        index, LatexConversionUtils.fromLatex(_activeController.text.trim()));
  }

  /// The first free slot, or -1.
  int get _free => _appState.graphFunctions.indexWhere((f) => f.isEmpty);

  void _insertVariable(String name) {
    if (_activeFunctionIndex != null) _activeController.insert(name);
    requestFocus();
  }

  void _onButtonPressed(String value) {
    if (_activeFunctionIndex == null) {
      // Typing starts a new function.
      if (const {'C', '⌫', 'EXE', '◀', '▶'}.contains(value) || _free < 0) {
        return;
      }
      _activateFunction(_free);
    }
    requestFocus();

    // Handle button presses and insert into the active controller
    switch (value) {
      case 'C':
        _activeController.clear();
        break;
      case '⌫':
        _activeController.backspace();
        break;
      case 'EXE':
        _deactivateFunction(); // Acts as a "Done" button
        break;
      case '◀':
        _activeController.moveCursor(-1);
        break;
      case '▶':
        _activeController.moveCursor(1);
        break;
      // --- LaTeX Template Insertions ---
      case '/':
      case 'frac':
        _activeController.insert(r'\frac{}{}', cursorOffsetFromEnd: -3);
        break;
      case 'sqrt':
        _activeController.insert(r'\sqrt{}', cursorOffsetFromEnd: -1);
        break;
      case 'sin':
        _activeController.insert(r'\sin()', cursorOffsetFromEnd: -1);
        break;
      case 'cos':
        _activeController.insert(r'\cos()', cursorOffsetFromEnd: -1);
        break;
      case 'tan':
        _activeController.insert(r'\tan()', cursorOffsetFromEnd: -1);
        break;
      case 'ln':
        _activeController.insert(r'\ln()', cursorOffsetFromEnd: -1);
        break;
      case 'log':
        _activeController.insert(r'\log()', cursorOffsetFromEnd: -1);
        break;
      case 'abs':
        _activeController.insert(r'abs()', cursorOffsetFromEnd: -1);
        break;
      case 'asin':
        _activeController.insert(r'\arcsin()', cursorOffsetFromEnd: -1);
        break;
      case 'acos':
        _activeController.insert(r'\arccos()', cursorOffsetFromEnd: -1);
        break;
      case 'atan':
        _activeController.insert(r'\arctan()', cursorOffsetFromEnd: -1);
        break;
      case 'sinh':
        _activeController.insert(r'\sinh()', cursorOffsetFromEnd: -1);
        break;
      case 'cosh':
        _activeController.insert(r'\cosh()', cursorOffsetFromEnd: -1);
        break;
      case 'tanh':
        _activeController.insert(r'\tanh()', cursorOffsetFromEnd: -1);
        break;
      case '^':
        _activeController.insert(r'^{}', cursorOffsetFromEnd: -1);
        break;
      case '_':
        _activeController.insert(r'_{}', cursorOffsetFromEnd: -1);
        break;
      case 'π':
        _activeController.insert(r'\pi');
        break;
      case 'e':
        _activeController.insert('E');
        break;
      case 'γ':
        _activeController.insert('EulerGamma');
        break;
      case '!':
        _activeController.insert('!');
        break;
      case '∞':
        _activeController.insert(r'\infty');
        break;
      default:
        _activeController.insert(value);
        break;
    }
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (!typesOnKeyboard) {
      return _handleKeyboardInput(event)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    if (_activeFunctionIndex == null) {
      final character = event.character ?? '';
      if (event is KeyUpEvent || character.trim().isEmpty || _free < 0) {
        return KeyEventResult.ignored;
      }
      // Typing starts a new function. Shortcuts and control keys do not.
      final probe = LatexController()..plainText = true;
      final typed = KeyboardInputHandler.handleKeyboardInput(
          event, probe.insert, () {}, () {}, () {}, (_) {},
          multiplicationAsCdot: false, powerAsBraces: false);
      final text = probe.text;
      probe.dispose();
      if (!typed || text.isEmpty) return KeyEventResult.ignored;
      _activateFunction(_free);
      _activeController.insert(text);
      return KeyEventResult.handled;
    }
    return FunctionTextField.type(
        event, _activeController, _editorFocus, _deactivateFunction);
  }

  bool _handleKeyboardInput(KeyEvent event) {
    return KeyboardInputHandler.handleKeyboardInput(
      event,
      (text) => _onButtonPressed(text), // Reuse button handler logic
      () => _onButtonPressed('⌫'),
      () => _onButtonPressed('C'),
      () => _onButtonPressed('EXE'),
      (amount) => _onButtonPressed(amount > 0 ? '▶' : '◀'),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _screenFocusNode,
      includeSemantics: false,
      // No autofocus — see calculator_screen.dart for the reasoning.
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: _appState.graphChanges,
        builder: (context, child) {
          final t = AppLocalizations.of(context);
          final keypad = _activeFunctionIndex != null &&
              (!typesOnKeyboard || _appState.calculatorKeypad);
          return Scaffold(
            appBar: AppBar(title: Text(t.navFunctions)),
            body: LayoutBuilder(builder: (context, constraints) {
              // A phone on its side has no height for keys below the list.
              final beside =
                  constraints.maxHeight < 480 && constraints.maxWidth >= 600;
              final keys = CalculatorKeypad(
                tabController: _tabController,
                onButtonPressed: _onButtonPressed,
                localizations: t,
                appState: _appState,
                onVariableTap: _insertVariable,
                memory: null,
                onMemoryAction: null,
              );
              return Flex(
                direction: beside ? Axis.horizontal : Axis.vertical,
                children: [
                  Expanded(
                      flex: beside ? 1 : 3,
                      child: _buildFunctionList(constraints.maxWidth)),
                  if (keypad)
                    if (typesOnKeyboard && !beside)
                      SizedBox(
                          height: (constraints.maxHeight * .55).clamp(200, 320),
                          child: keys)
                    else
                      Expanded(flex: beside ? 1 : 5, child: keys),
                ],
              );
            }),
          );
        },
      ),
    );
  }

  /// The functions in use, and a row to add one.
  Widget _buildFunctionList(double width) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final functions = _appState.graphFunctions;
    final free = _free;
    return ListView(
      padding: EdgeInsets.symmetric(
          horizontal: ((width - 720) / 2).clamp(12.0, double.infinity),
          vertical: 8),
      children: [
        for (var i = 0; i < functions.length; i++)
          if (i == _activeFunctionIndex)
            _editorRow(i)
          else if (functions[i].isNotEmpty)
            _functionRow(i),
        if (free >= 0 && _activeFunctionIndex == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              key: const ValueKey('add-function'),
              onPressed: () => _activateFunction(free),
              icon: const Icon(Icons.add, size: 20),
              label: Text(t.funcEditorAdd),
              style: TextButton.styleFrom(
                  foregroundColor: scheme.primary,
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(horizontal: 16)),
            ),
          ),
      ],
    );
  }

  Widget _name(int index) => SizedBox(
        width: 44,
        child: Text('Y${index + 1}',
            style: TextStyle(
                color: graphFunctionColor(index),
                fontWeight: FontWeight.w600,
                fontSize: 16)),
      );

  Widget _functionRow(int index) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final function = _appState.graphFunctions[index];
    Widget action(IconData icon, String tooltip, VoidCallback onPressed) =>
        IconButton(
            icon: Icon(icon, size: 20),
            color: scheme.onSurfaceVariant,
            tooltip: tooltip,
            onPressed: onPressed);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: ValueKey('function:$index'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => _activateFunction(index),
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Row(children: [
              _name(index),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Math.tex(
                    MathDisplayUtils.toHistoryDisplayLatex(function),
                    textStyle: const TextStyle(fontSize: 18),
                    onErrorFallback: (_) =>
                        Text(function, style: const TextStyle(fontSize: 18)),
                  ),
                ),
              ),
              action(Icons.show_chart, t.funcEditorGraphTooltip,
                  () => _graphFunction(index)),
              action(Icons.analytics_outlined, t.funcEditorAnalyzeTooltip,
                  () => _analyzeFunction(index)),
              action(Icons.close, t.clearFunctionSlotTooltip,
                  () => _appState.clearFunction(index)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _editorRow(int index) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final w = WorkflowLocalizations.of(context);
    Widget key(IconData icon, String label, String value) => IconButton(
        icon: Icon(icon, size: 22, semanticLabel: label),
        onPressed: () => _onButtonPressed(value));
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border.all(color: scheme.primary, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.only(left: 14, right: 6),
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(children: [
        _name(index),
        Expanded(
          child: typesOnKeyboard
              ? FunctionTextField(
                  controller: _activeController,
                  focusNode: _editorFocus,
                  onSubmitted: _deactivateFunction)
              : SizedBox(
                  height: 48,
                  child: LatexInputField(
                      controller: _activeController,
                      alignment: Alignment.centerLeft,
                      fontSize: 20),
                ),
        ),
        if (!typesOnKeyboard) ...[
          key(Icons.chevron_left, w.text(WorkflowLabel.cursorLeft), '◀'),
          key(Icons.chevron_right, w.text(WorkflowLabel.cursorRight), '▶'),
          key(Icons.backspace_outlined, w.text(WorkflowLabel.backspace), '⌫'),
        ],
        IconButton(
          key: const ValueKey('finish-function'),
          icon: const Icon(Icons.check, size: 22),
          color: scheme.primary,
          tooltip: t.funcEditorDone,
          onPressed: _deactivateFunction,
        ),
      ]),
    );
  }
}
