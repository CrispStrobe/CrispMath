// lib/screens/graphing_screen.dart - with LaTeX Input & Keypad

import '../widgets/field_border.dart';
import '../widgets/linked_source_dialog.dart';
import '../engine/linked_graph.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import '../engine/graph_expression.dart';
import '../engine/graph_figures.dart';
import '../engine/graph_references.dart';
import '../engine/graph_inspection.dart';
import '../engine/graph_tools.dart';
import '../engine/graph_viewport.dart';
import '../widgets/graph_data_dialogs.dart';
import '../widgets/graph_value_table_dialog.dart';
import 'dart:math' as math;
import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;
import '../engine/graph_sampling.dart';
import '../engine/graph_shapes.dart';
import '../engine/plot_types.dart' show PlotPt;
import '../services/graph_sampling_service.dart';
import '../controllers/latex_controller.dart';
import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import '../utils/number_separators.dart' show showLocalLatex, showLocalValues;
import '../utils/keypad_insertion.dart';
import '../utils/keyboard_input_handler.dart';
import '../utils/latex_conversion_utils.dart';
import '../utils/math_display_utils.dart';
import '../screens/curve_analysis_input_screen.dart';
import '../widgets/calculator_keypad.dart';
import '../widgets/calculator_input_bar.dart' show typesOnKeyboard;
import '../widgets/function_text_field.dart';
import '../widgets/latex_input_field.dart';
import '../widgets/start_examples.dart';

/// 2D plot modes (roadmap C5.2).
enum PlotMode { cartesian, parametric, polar, implicit, vectorField }

/// What is read from a curve: a point, the tangent there, the area under it.
enum GraphTool { point, tangent, area }

/// The colour of the curve and of its name in every list.
Color graphFunctionColor(int index) => const [
      Colors.blue,
      Colors.red,
      Colors.green,
      // Also on a dark ground
      Color(0xFFAB47BC),
      Colors.orange,
      Colors.teal,
      Colors.pink,
      Color(0xFFA1887F),
    ][index % 8];

class GraphingScreen extends StatefulWidget {
  const GraphingScreen({super.key});

  @override
  State<GraphingScreen> createState() => GraphingScreenState();
}

class GraphingScreenState extends State<GraphingScreen>
    with SingleTickerProviderStateMixin {
  final AppState _appState = AppState();
  final LatexController _latexController = LatexController();
  final FocusNode _screenFocusNode = FocusNode(); // For keyboard listener
  final _traceFocus = FocusNode();
  final _editorFocus = FocusNode();

  /// The rows around the input change; a new field would have the focus but
  /// not the keyboard.
  final _editorKey = GlobalKey();
  late final TabController _tabController;

  // FIX: Start with input unfocused. Focus will be given by MainScreen on tab switch.
  bool _isInputFocused = false;

  /// Slot being edited from a function chip; Enter saves back to it.
  int? _editingSlot;

  /// What is being typed, drawn before Enter adds it; the last form of it that
  /// makes sense, so that the curve does not go out at every bracket.
  String? _preview;
  String _typed = '';
  Timer? _previewTimer;

  /// Why Enter did not accept the input.
  String? _inputError;
  // The on-screen keypad starts hidden so the plot has the full graph area.
  // It expands when the user taps the input field, or via the toolbar toggle.
  bool _showKeypad = false;

  // Graph view controls
  double _yRatio = 1;
  Size _plotSize = const Size(600, 400);
  final _undo = GraphUndoHistory<Map<String, dynamic>>();
  bool _fitting = false;
  int _viewRevision = 0;
  int _graphNavigationGeneration = 0;
  double _scale = 1.0;
  Offset _offset = Offset.zero;
  double _startScale = 1.0;
  Offset _startOffset = Offset.zero;
  Offset _focalStart = Offset.zero;

  // When true, the painter overlays root and extremum markers on each curve.
  bool _showAnnotations = false;
  bool _interacting = false;
  bool _tracing = false;

  /// Slots with nothing to see in the present view.
  final _blank = ValueNotifier<Set<int>>(const {});
  int _traceSlot = 0;
  GraphTool _tool = GraphTool.point;

  /// The curve at the other side of the area; null for the x-axis.
  int? _areaSlot;
  final _graph = GlobalKey<_SampledGraphState>();

  /// Sliders that move by themselves, with their way and their end.
  final _playing = <(int, String), (int, double)>{};
  Timer? _playTimer;

  // Plot mode (roadmap C5.2) + its expressions. Sensible defaults so
  // switching modes immediately shows a recognizable curve.
  PlotMode _plotMode = PlotMode.cartesian;
  final _paramXCtrl = TextEditingController(text: 'cos(t)');
  final _paramYCtrl = TextEditingController(text: 'sin(t)');
  final _polarCtrl = TextEditingController(text: '1 + cos(theta)');
  final _implicitCtrl = TextEditingController(text: 'x^2 + y^2 - 4');
  final _vfUCtrl = TextEditingController(text: '-y');
  final _vfVCtrl = TextEditingController(text: 'x');

  @override
  void initState() {
    super.initState();
    _latexController.plainText = typesOnKeyboard;
    _tabController = TabController(length: 5, vsync: this);
    _latexController.addListener(_onTyped);
    _appState.graphChanges.addListener(_handleGraphRequest);
    _handleGraphRequest();
    debugPrint("DEBUG: GraphingScreen initState - Screen initialized.");
    // FIX: Removed focus logic from here to prevent it from running at app startup.
  }

  void _handleGraphRequest() {
    final request = _appState.consumeRequestedGraph();
    if (request == null) return;
    final generation = ++_graphNavigationGeneration;
    // The destination may just have mounted, or changed from a split pane.
    // Wait for its actual plot size before translating domain bounds to pixels.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || generation != _graphNavigationGeneration) return;
      if (_appState.graphFunctions[request.slot].isEmpty) return;
      _recordGraph();
      setState(() {
        _plotMode = PlotMode.cartesian;
        _traceSlot = request.slot;
      });
      final plot = request.plot;
      if (plot == null) return;
      GraphBounds previous;
      try {
        previous = _bounds();
      } on ArgumentError {
        previous = GraphBounds(plot.lo, plot.hi, -10, 10);
      }
      _applyBounds(
          GraphBounds(plot.lo, plot.hi, previous.yMin, previous.yMax),
          record: false);
      final revision = _viewRevision;
      final expression = _functionIn(request.slot);
      try {
        final xs = List.generate(81, (i) => plot.lo + (plot.hi - plot.lo) * i / 80);
        final values = await GraphSamplingService.values(expression, xs);
        if (!mounted || generation != _graphNavigationGeneration ||
            revision != _viewRevision || _plotMode != PlotMode.cartesian ||
            _functionIn(request.slot) != expression) {
          return;
        }
        _applyBounds(fittedGraphBounds(plot.lo, plot.hi,
            values.map((row) => row[1])), record: false);
      } catch (_) {
        // Keep the requested x interval even when no real y values exist.
        // The graph's regular sampling path provides empty/error feedback.
      }
    });
  }

  // FIX: Public method for the parent widget (MainScreen) to call.
  void requestFocus() {
    debugPrint("DEBUG: GraphingScreen - requestFocus() called by parent.");
    if (mounted) {
      // The arrow keys belong to the trace while there is one.
      if (_tracing &&
          _plotMode == PlotMode.cartesian &&
          _appState.graphFunctions.any((f) => f.isNotEmpty)) {
        _traceFocus.requestFocus();
        return;
      }
      setState(() => _isInputFocused = true);
      // A browser settles with the first focused text field whether those work
      // with a screen reader, so opening the tab does not focus one yet.
      if (kIsWeb && !SemanticsBinding.instance.semanticsEnabled) {
        _screenFocusNode.requestFocus();
      } else {
        _focusInput();
      }
    }
  }

  void _focusInput() =>
      (typesOnKeyboard && _plotMode == PlotMode.cartesian
              ? _editorFocus
              : _screenFocusNode)
          .requestFocus();

  void _onTyped() {
    final text = _readInput();
    if (text == _typed) return;
    setState(() {
      _typed = text;
      _inputError = null;
      if (text.isEmpty) _preview = null;
    });
    _previewTimer?.cancel();
    if (text.isEmpty) return;
    // Of several, the one that is being typed
    final shown = severalGraphs(text)?.last ?? text;
    _previewTimer = Timer(const Duration(milliseconds: 120), () {
      if (!mounted || !_canPreview(shown)) return;
      final twin = _twinOf(shown);
      setState(() => _preview = twin >= 0 &&
              twin != _targetSlot &&
              !_appState.hiddenGraphs.contains(twin)
          ? null
          : shown);
    });
  }

  static final _usesX = RegExp(r'(?<![A-Za-z_])x(?![A-Za-z_0-9(])');

  /// Half a name, such as `si`, would pass for a parameter.
  bool _canPreview(String text) {
    if (_validateGraphInput(text, AppLocalizations.of(context)) != null) {
      return false;
    }
    final read = GraphExpression.read(GraphReferences(
            _appState.graphFunctions, _sliders)
        .expand(text));
    return !read.isFunction ||
        read.parameters.isEmpty ||
        _usesX.hasMatch(read.parts.single);
  }

  static String? _nameOf(String text) =>
      GraphExpression.read(text).name ?? GraphReferences.nameOf(text);

  /// The slot with the same graph as [text], or -1. A second curve on top of
  /// the first would not be seen.
  int _twinOf(String text) {
    if (_nameOf(text) != null) return -1;
    final stored = _storedText(text).replaceAll(' ', '');
    return _appState.graphFunctions
        .indexWhere((f) => f.isNotEmpty && f.replaceAll(' ', '') == stored);
  }

  /// The slot that Enter would write to, or -1.
  int get _targetSlot =>
      _editingSlot ?? _appState.graphFunctions.indexWhere((f) => f.isEmpty);

  /// What the plot shows, by slot: the functions, and what is being typed.
  Map<int, String> get _plotted {
    final target = _targetSlot, preview = _preview;
    return {
      for (final (slot, function) in _appState.graphFunctions.indexed)
        if (slot == target && preview != null)
          slot: preview
        else if (function.isNotEmpty && !_appState.hiddenGraphs.contains(slot))
          slot: function,
    };
  }

  /// `A_x` and `A_y` for the points with a name. A hidden one counts too.
  Map<String, double> get _named =>
      pointValues(_written, _sliders);

  /// Every slot, with what is being typed in its place.
  List<String> get _sources {
    final target = _targetSlot, preview = _preview;
    return [
      for (final (slot, text) in _appState.graphFunctions.indexed)
        slot == target && preview != null ? preview : text
    ];
  }

  /// The values of the letters by slot. A letter means the same everywhere: a
  /// new one takes the value that it has in another line.
  Map<int, Map<String, double>> get _sliders {
    final own = _appState.functionParameters;
    return {
      for (final (slot, text) in _sources.indexed)
        if (text.isNotEmpty)
          slot: {
            for (final name in GraphExpression.read(text).parameters)
              name: own[slot]?[name] ??
                  own.values
                      .map((values) => values[name])
                      .firstWhere((v) => v != null, orElse: () => null) ??
                  1.0
          }
    };
  }

  /// Sets the letter in every line that has it.
  void _setLetter(int slot, String name, double value, {bool persist = true}) {
    for (final MapEntry(key: other, value: letters) in _sliders.entries) {
      if (other != slot &&
          letters.containsKey(name) &&
          _appState.graphFunctions[other].isNotEmpty) {
        _appState.setParameter(other, name, value, persist: persist);
      }
    }
    _appState.setParameter(slot, name, value, persist: persist);
  }

  /// Whether a line above [slot] has the slider for [name] already.
  bool _hasSliderAbove(int slot, String name, Map<int, List<String>> letters) {
    final values = _sliders;
    return letters.entries.any((e) =>
        e.key < slot &&
        e.value.contains(name) &&
        values[e.key]?[name] == values[slot]?[name]);
  }

  GraphReferences get _references =>
      GraphReferences(_sources, _sliders);

  /// Every slot with `f(x - 3)` and the like written out.
  List<String> get _written {
    final references = _references;
    return [
      for (final (slot, text) in _sources.indexed)
        references.expand(text, slot: slot)
    ];
  }

  /// `tangent to f at 1` is a formula by now.
  String _readInput() {
    final typed = _latexController.text.trim();
    return isGraphData(typed)
        ? typed
        : GraphReferences(_appState.graphFunctions, _sliders)
            .readTangent(LatexConversionUtils.fromLatex(typed));
  }

  /// How a slot keeps [text], with its name if it has one.
  String _storedText(String text) => GraphExpression.stored(text,
      named: GraphReferences.nameOf(text));

  /// The numbers for the letters in [text]: its sliders and the points.
  Map<String, double> _valuesFor(
      int slot, String text, Map<String, double> named) {
    final needed = GraphExpression.read(text).coordinates;
    return {
      ..._sliders[slot] ?? const {},
      for (final name in needed)
        if (named[name] case final value?) name: value
    };
  }

  /// The slots with a function of x: these can be traced and analysed.
  List<int> get _functionSlots => [
        for (final (slot, text) in _appState.graphFunctions.indexed)
          if (GraphExpression.bodyOf(text) != null &&
              !_appState.hiddenGraphs.contains(slot))
            slot
      ];

  /// The function in [slot] with the numbers of its sliders.
  String _functionIn(int slot) {
    final text = GraphReferences(
            _appState.graphFunctions, _sliders)
        .expand(_appState.graphFunctions[slot], slot: slot);
    return GraphExpression.read(text)
        .withValues(_valuesFor(slot, text, _named))
        .text;
  }

  /// `y =` stands in front of a function, not of an equation.
  bool _hasOwnSides(String text) =>
      text.contains(RegExp('[=<>≤≥]')) ||
      text.isNotEmpty && !GraphExpression.read(text).isFunction;

  /// What kind of plot this is, in front of its input.
  Widget _plotModeMenu() {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final names = {
      PlotMode.cartesian: 'y = f(x)',
      PlotMode.parametric: t.graphModeParametric,
      PlotMode.polar: t.graphModePolar,
      PlotMode.implicit: t.graphModeImplicit,
      PlotMode.vectorField: t.graphModeVectorField,
    };
    final figures = [t.figurePoint, t.figureSegment, t.figureLine, t.figureTriangle, t.figureCircle];
    return PopupMenuButton<PlotMode>(
      key: const ValueKey('graph-plot-mode'),
      tooltip: t.graphPlotType,
      initialValue: _plotMode,
      onSelected: (mode) {
        setState(() => _plotMode = mode);
        if (mode == PlotMode.cartesian) _focusInput();
      },
      itemBuilder: (_) => [
        for (final MapEntry(key: mode, value: name) in names.entries)
          CheckedPopupMenuItem(
              value: mode, checked: mode == _plotMode, child: Text(name)),
        const PopupMenuDivider(),
        for (final (i, name) in figures.indexed)
          PopupMenuItem(
              onTap: () {
                setState(() => _plotMode = PlotMode.cartesian);
                _addFigure(i, name);
                _focusInput();
              },
              child: ListTile(
                  leading: Icon(const [
                    Icons.fiber_manual_record_outlined,
                    Icons.timeline,
                    Icons.open_in_full,
                    Icons.change_history,
                    Icons.circle_outlined,
                  ][i]),
                  title: Text('${name[0].toUpperCase()}${name.substring(1)}'))),
      ],
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_plotMode != PlotMode.cartesian)
              Text(names[_plotMode]!, style: const TextStyle(fontSize: 14))
            else if (!_hasOwnSides(_typed))
              const Text('y =', style: TextStyle(fontSize: 18)),
            Icon(Icons.arrow_drop_down,
                size: 20, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }

  /// The expressions of a plot that is not a function of x.
  Widget _specialInputs() {
    final fields = [
      for (final (controller, label) in switch (_plotMode) {
        PlotMode.cartesian => const <(TextEditingController, String)>[],
        PlotMode.parametric => [(_paramXCtrl, 'x(t)'), (_paramYCtrl, 'y(t)')],
        PlotMode.polar => [(_polarCtrl, 'r(θ)')],
        PlotMode.implicit => [(_implicitCtrl, 'F(x, y) = 0')],
        PlotMode.vectorField => [
            (_vfUCtrl, 'dx/dt = u(x,y)'),
            (_vfVCtrl, 'dy/dt = v(x,y)'),
          ],
      })
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: TextField(
              controller: controller,
              decoration: InputDecoration(
                labelText: label,
                isDense: true,
                border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
              ),
              style: const TextStyle(fontSize: 16),
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      child: LayoutBuilder(
        builder: (_, constraints) => constraints.maxWidth < 600
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [_plotModeMenu(), Row(children: fields)])
            : Row(children: [_plotModeMenu(), ...fields]),
      ),
    );
  }

  Widget _functionInput() {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final editing = _editingSlot;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Its tap would otherwise belong to the whole page, and a browser with
          // accessibility on would keep the plot from hearing of a touch.
          Semantics(
            container: true,
            child: GestureDetector(
            onTap: () {
              setState(() {
                _isInputFocused = true;
                _showKeypad |= !typesOnKeyboard;
              });
              _focusInput();
            },
            child: Container(
              height: 52,
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                border: Border.all(
                  color: _inputError != null
                      ? scheme.error
                      : _isInputFocused
                          ? scheme.primary
                          : scheme.outlineVariant,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  if (editing == null)
                    _plotModeMenu()
                  else
                    Padding(
                      padding: const EdgeInsets.only(left: 14, right: 8),
                      child: Row(children: [
                        CircleAvatar(
                            backgroundColor: graphFunctionColor(editing),
                            radius: 6),
                        const SizedBox(width: 8),
                        if (!_hasOwnSides(_typed))
                          Text('Y${editing + 1} =',
                              style: const TextStyle(fontSize: 18)),
                      ]),
                    ),
                  Expanded(
                    key: _editorKey,
                    child: typesOnKeyboard
                        ? FunctionTextField(
                            controller: _latexController,
                            focusNode: _editorFocus,
                            onSubmitted: _addFunction,
                            hint: editing == null ? t.graphInputHint : '',
                          )
                        : Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Stack(
                                alignment: Alignment.centerLeft,
                                children: [
                                  if (_latexController.text.isEmpty &&
                                      editing == null)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Text(t.graphInputHint,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                              fontSize: 16,
                                              color: scheme.onSurfaceVariant
                                                  .withValues(alpha: 0.6))),
                                    ),
                                  LatexInputField(
                                    controller: _latexController,
                                    alignment: Alignment.centerLeft,
                                    fontSize: 26,
                                  ),
                                ]),
                          ),
                  ),
                  if (editing != null)
                    IconButton(
                        icon: const Icon(Icons.close, size: 20),
                        color: scheme.onSurfaceVariant,
                        tooltip: t.cancel,
                        onPressed: _stopEditing),
                  // Stays while a function is edited: when it goes, a browser
                  // with accessibility on moves the text field, which loses
                  // the focus and the next key.
                  if (_typed.isNotEmpty || editing != null)
                    IconButton(
                        icon: Icon(editing == null ? Icons.add : Icons.check),
                        color: scheme.primary,
                        tooltip: t.plotButton,
                        onPressed: _typed.isEmpty ? null : _addFunction),
                  const SizedBox(width: 4),
                ],
              ),
            ),
          ),
          ),
          if (_inputError case final error?)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: Semantics(
                liveRegion: true,
                child: Text(error,
                    style: TextStyle(color: scheme.error, fontSize: 13)),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _appState.graphChanges.removeListener(_handleGraphRequest);
    _graphNavigationGeneration++;
    _previewTimer?.cancel();
    _wheelTimer?.cancel();
    _playTimer?.cancel();
    _latexController.dispose();
    _screenFocusNode.dispose();
    _traceFocus.dispose();
    _blank.dispose();
    _editorFocus.dispose();
    _paramXCtrl.dispose();
    _paramYCtrl.dispose();
    _polarCtrl.dispose();
    _implicitCtrl.dispose();
    _vfUCtrl.dispose();
    _vfVCtrl.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onButtonPressed(String value) {
    if (typesOnKeyboard) _editorFocus.requestFocus();
    if (!_isInputFocused) {
      debugPrint(
        "DEBUG: Input field not focused. Focusing now via button press.",
      );
      setState(() => _isInputFocused = true);
      _focusInput();
    }

    value == 'EXE' ? _addFunction() : insertKeypadKey(_latexController, value);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    // Other plots have text fields of their own.
    if (_plotMode != PlotMode.cartesian) return KeyEventResult.ignored;
    if (_editingSlot != null &&
        _latexController.text.isEmpty &&
        event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      _stopEditing();
      return KeyEventResult.handled;
    }
    if (!typesOnKeyboard) {
      return _handleKeyboardInput(event)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }
    // Escape and the arrows move through the app as usual until typing starts.
    if (_latexController.text.isEmpty && (event.character ?? '').trim().isEmpty) {
      return KeyEventResult.ignored;
    }
    final used = FunctionTextField.type(
        event, _latexController, _editorFocus, _addFunction);
    if (used == KeyEventResult.handled && !_isInputFocused) {
      setState(() => _isInputFocused = true);
    }
    return used;
  }

  bool _handleKeyboardInput(KeyEvent event) {
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed) {
      return false;
    }
    return KeyboardInputHandler.handleKeyboardInput(
      event,
      (text) => _onButtonPressed(text),
      () => _onButtonPressed('⌫'),
      () => _onButtonPressed('C'),
      () => _addFunction(),
      (amount) => _onButtonPressed(amount > 0 ? '▶' : '◀'),
    );
  }

  void _showAnalysisOptions() {
    final activeFunctionIndices = _functionSlots;

    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              AppLocalizations.of(context).selectFunctionToAnalyze,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ...activeFunctionIndices.map(
              (index) => ListTile(
                leading: CircleAvatar(
                  backgroundColor: graphFunctionColor(
                    index,
                  ).withValues(alpha: 0.2),
                  child: Text(
                    'Y${index + 1}',
                    style: TextStyle(
                      color: graphFunctionColor(index),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text('Y${index + 1}(x)'),
                subtitle: Text(
                  _appState.graphFunctions[index],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  _analyzeFunction(index);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _analyzeFunction(int index) {
    final function = GraphExpression.bodyOf(_functionIn(index));
    if (function != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) =>
              CurveAnalysisInputScreen(initialFunction: function),
        ),
      );
    }
  }

  final _chipKeys = <int, GlobalKey>{};
  final _inputKey = GlobalKey();

  /// Scrolls the name of the function in [slot], with its sliders, into view,
  /// or the input below the last one, for the next.
  void _showChip(int slot) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (final edge in const [
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        ]) {
          final chip = mounted ? _chipKeys[slot]?.currentContext : null;
          if (chip != null) {
            Scrollable.ensureVisible(chip, alignmentPolicy: edge);
          }
        }
        final input = mounted ? _inputKey.currentContext : null;
        if (input != null &&
            !_appState.graphFunctions.skip(slot + 1).any((f) => f.isNotEmpty)) {
          Scrollable.ensureVisible(input,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd);
        }
      });

  void _addFunction() {
    final t = AppLocalizations.of(context);
    final textToAdd = _readInput();

    if (textToAdd.isEmpty) return;

    // Reject obviously-malformed input before it lands in a graph
    // slot. The plot painter would otherwise silently render
    // nothing for an unparseable expression like `tan(x` or
    // `1/(x-` and the user gets no feedback. This is a cheap
    // syntactic gate; expressions that parse but evaluate to NaN
    // at every sample point still slip through (e.g.
    // `sqrt(-x^2 - 1)`) — that case is handled by the plot
    // painter's empty-curve render.
    // `sin(x), cos(x)` are two curves.
    if (_editingSlot == null) {
      if (severalGraphs(textToAdd) case final many?) {
        _addSeveral(many, t);
        return;
      }
    }
    final validationError = _validateGraphInput(textToAdd, t);
    if (validationError != null) {
      setState(() => _inputError = validationError);
      return;
    }

    final editing = _editingSlot;
    if (editing != null) {
      final stored = _storedText(textToAdd);
      // Unchanged, it stays linked to its notepad line.
      if (stored != _appState.graphFunctions[editing]) {
        _recordGraph();
        _appState.updateFunction(editing, stored);
      }
      _showChip(editing);
      _latexController.clear();
      setState(() {
        _editingSlot = null;
        _isInputFocused = true;
      });
      _focusInput();
      return;
    }

    // A second `A = (3, 1)` moves the point; there is no second A.
    final name = _nameOf(textToAdd);
    final twin = _twinOf(textToAdd);
    if (twin >= 0) {
      if (_appState.hiddenGraphs.contains(twin)) {
        _latexController.clear();
        _appState.setGraphHidden(twin, false);
      } else {
        setState(() => _inputError = t.graphAlreadyPlotted('Y${twin + 1}'));
      }
      _showChip(twin);
      return;
    }
    final same = name == null
        ? -1
        : _appState.graphFunctions
            .indexWhere((f) => f.isNotEmpty && _nameOf(f) == name);
    final emptySlotIndex = same >= 0
        ? same
        : _appState.graphFunctions.indexWhere((f) => f.isEmpty);
    if (emptySlotIndex != -1) {
      _recordGraph();
      _appState.updateFunction(
          emptySlotIndex, _storedText(textToAdd));
      _showChip(emptySlotIndex);
      // The curve and its name below the graph show it; a message would cover
      // the input.
      _latexController.clear();
      setState(() => _isInputFocused = true);
      _focusInput();
    } else {
      setState(() => _inputError = t.allSlotsFull);
    }
  }

  void _addSeveral(List<String> texts, AppLocalizations t) {
    var error = texts
        .map((text) => _validateGraphInput(text, t))
        .firstWhere((e) => e != null, orElse: () => null);
    final free = [
      for (final (i, f) in _appState.graphFunctions.indexed)
        if (f.isEmpty) i
    ];
    if (error == null && free.length < texts.length) error = t.allSlotsFull;
    if (error != null) {
      setState(() => _inputError = error);
      return;
    }
    _recordGraph();
    for (final (i, text) in texts.indexed) {
      _appState.updateFunction(free[i], _storedText(text));
    }
    _showChip(free[texts.length - 1]);
    _latexController.clear();
    setState(() => _isInputFocused = true);
    _focusInput();
  }

  /// Cheap syntactic validation for a graph-function string. Returns
  /// a localized error message when the input is obviously broken
  /// (unbalanced parens / brackets / braces, leftover binary
  /// operators), or `null` if the input looks well-formed enough
  /// to attempt plotting.
  String? _validateGraphInput(String input, AppLocalizations t) {
    final src = input.trim();
    if (src.replaceFirst(RegExp(r'^[yY]\s*='), '').trim().isEmpty) {
      return t.graphErrorEmpty;
    }

    // Paren / bracket / brace balance.
    var parens = 0, brackets = 0, braces = 0;
    for (var i = 0; i < src.length; i++) {
      final ch = src[i];
      if (ch == '(') parens++;
      if (ch == ')') parens--;
      if (ch == '[') brackets++;
      if (ch == ']') brackets--;
      if (ch == '{') braces++;
      if (ch == '}') braces--;
      if (parens < 0 || brackets < 0 || braces < 0) {
        return t.graphErrorUnbalanced;
      }
    }
    if (parens != 0 || brackets != 0 || braces != 0) {
      return t.graphErrorUnbalanced;
    }

    // Trailing binary operator (`x +`, `x -`, `x *`, `x /`, `x ^`).
    final lastTok = src.replaceAll(RegExp(r'\s+$'), '');
    if (lastTok.isNotEmpty &&
        '+-*/^=<>≤≥'.contains(lastTok[lastTok.length - 1])) {
      return t.graphErrorTrailingOperator;
    }

    final written = GraphReferences(
            _appState.graphFunctions, _sliders)
        .expand(src);
    final read = GraphExpression.read(written);
    if (read.problem == null) {
      final missing = GraphReferences.missing(written);
      if (missing.isNotEmpty) {
        return missing.first.startsWith('Y')
            ? t.errorUnknownWords(missing.join(', '))
            : t.graphErrorNoFunction(missing.first);
      }
    }
    if (read.problem == null && read.coordinates.isNotEmpty) {
      final named = _named;
      final missing = {
        for (final c in read.coordinates)
          if (!named.containsKey(c)) c.split('_').first
      };
      if (missing.isNotEmpty) return t.graphErrorNoPoint(missing.join(', '));
    }
    return switch (read.problem) {
      null => null,
      GraphProblem.unknownWords => t.errorUnknownWords(read.words.join(', ')),
      GraphProblem.noVariable => t.graphErrorNoVariable,
      GraphProblem.unreadable => t.graphErrorUnreadable,
    };
  }

  /// Load a graphed function into the input; Enter writes it back.
  void _editFunction(int slot) {
    _latexController.clear();
    _latexController.insert(_appState.graphFunctions[slot]);
    setState(() {
      _editingSlot = slot;
      _isInputFocused = true;
      _showKeypad |= !typesOnKeyboard;
    });
    _focusInput();
  }

  void _stopEditing() {
    _latexController.clear();
    setState(() => _editingSlot = null);
    _focusInput();
  }

  /// The undo button of the bar brings it back.
  void _removeFunction(int slot) {
    if (_editingSlot == slot) _stopEditing();
    _recordGraph();
    _appState.clearFunction(slot);
  }

  void _showLinkedSource(int slot) {
    final source = _appState.linkedGraphResolution(slot);
    final document =
        _appState.notepadDocuments[_appState.graphLinks[slot]!.documentId];
    showDialog<void>(
        context: context,
        builder: (_) => LinkedSourceDialog(
              slot: slot,
              source: source,
              editableVariables: {
                for (final name in source.scope.keys)
                  if (linkedVariableLine(document, name) != null) name
              },
              onEditVariable: (name) =>
                  _appState.requestOpenNotepadSource(slot, variable: name),
              onOpenSource: () => _appState.requestOpenNotepadSource(slot),
              onDetach: () => _appState.detachGraphSource(slot),
            ));
  }

  void _recordGraph() {
    _viewRevision++;
    _undo.record({
      ..._appState.captureGraphWorkspace(),
      'scale': _scale,
      'yRatio': _yRatio,
      'offset': _offset,
      'plotMode': _plotMode,
    });
  }

  void _undoGraph() {
    final previous = _undo.undo();
    if (previous == null) return;
    _viewRevision++;
    _appState.restoreGraphWorkspace(previous);
    setState(() {
      _scale = previous['scale'] as double;
      _yRatio = previous['yRatio'] as double;
      _offset = previous['offset'] as Offset;
      _plotMode = previous['plotMode'] as PlotMode;
    });
  }

  GraphBounds _bounds() {
    final ux = 25 * _scale, uy = ux * _yRatio;
    final cx = _plotSize.width / 2 + _offset.dx,
        cy = _plotSize.height / 2 + _offset.dy;
    return GraphBounds(-cx / ux, (_plotSize.width - cx) / ux,
        (cy - _plotSize.height) / uy, cy / uy);
  }

  void _applyBounds(GraphBounds bounds, {bool record = true}) {
    if (record) _recordGraph();
    setState(() {
      final ux = bounds.unitX(_plotSize.width),
          uy = bounds.unitY(_plotSize.height);
      _scale = ux / 25;
      _yRatio = uy / ux;
      _offset = Offset(-bounds.xMin * ux - _plotSize.width / 2,
          bounds.yMax * uy - _plotSize.height / 2);
    });
  }

  void _createWorksheet(int slot) {
    final labels = WorkflowLocalizations.of(context);
    try {
      final bounds = _bounds();
      _recordGraph();
      _appState.createWorksheetFromGraph(slot,
          name: labels.text(WorkflowLabel.graphWorksheetName, '${slot + 1}'),
          xMin: bounds.xMin, xMax: bounds.xMax);
    } catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
          labels.text(WorkflowLabel.worksheetLinkFailed,
              error is StateError ? error.message.toString() : error.toString()))));
    }
  }

  Future<void> _editBounds() async {
    final current = _bounds();
    final controllers = [current.xMin, current.xMax, current.yMin, current.yMax]
        .map((v) => TextEditingController(text: v.toStringAsPrecision(8)))
        .toList();
    String? error;
    final t = AppLocalizations.of(context);
    final result = await showDialog<GraphBounds>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                  title: Text(t.graphBounds),
                  content: SizedBox(
                      width: 360,
                      child: SingleChildScrollView(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                        for (final entry in [
                          t.graphBoundsXMin,
                          t.graphBoundsXMax,
                          t.graphBoundsYMin,
                          t.graphBoundsYMax
                        ].indexed)
                          TextField(
                              controller: controllers[entry.$1],
                              decoration: InputDecoration(labelText: entry.$2)),
                        if (error != null)
                          Text(error!,
                              style: TextStyle(
                                  color: Theme.of(ctx).colorScheme.error)),
                      ]))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(t.cancel)),
                    FilledButton(
                        onPressed: () {
                          try {
                            final v = controllers
                                .map((c) => double.parse(c.text))
                                .toList();
                            Navigator.pop(
                                ctx, GraphBounds(v[0], v[1], v[2], v[3]));
                          } catch (_) {
                            update(() => error = t.graphBoundsInvalid);
                          }
                        },
                        child: Text(t.graphApplyBounds))
                  ],
                )));
    // Apply accepted bounds immediately: another graph command can run while
    // the dismissed dialog animates out and must see the new viewport.
    if (mounted && result != null) _applyBounds(result);
    // Only controller disposal waits for the route animation to finish.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    for (final c in controllers) {
      c.dispose();
    }
  }

  Future<void> _fitGraph() async {
    if (_fitting) return;
    setState(() => _fitting = true);
    try {
      final current = _bounds();
      final xs = List.generate(
          201, (i) => current.xMin + (current.xMax - current.xMin) * i / 200);
      final values = <double?>[];
      final slots = _functionSlots;
      if (slots.isEmpty) {
        final bounds = await _shapeBounds(current);
        if (mounted) _applyBounds(bounds);
        return;
      }
      for (final slot in slots) {
        values.addAll((await GraphSamplingService.values(_functionIn(slot), xs))
            .map((row) => row[1]));
      }
      final bounds = fittedGraphBounds(current.xMin, current.xMax, values);
      if (mounted) _applyBounds(bounds);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(
                content:
                    Text(AppLocalizations.of(context).graphFitFailed('$e'))));
      }
    } finally {
      if (mounted) setState(() => _fitting = false);
    }
  }

  /// Around circles, points and the like, with a circle as a circle. What is
  /// not in view is looked for further out.
  Future<GraphBounds> _shapeBounds(GraphBounds view) async {
    final slots = [
      for (final (i, f) in _appState.graphFunctions.indexed)
        if (f.isNotEmpty) i
    ];
    final named = _named, written = _written;
    for (var wider = 1.0; wider < 1e5; wider *= 8) {
      final halfX = (view.xMax - view.xMin) / 2 * wider,
          halfY = (view.yMax - view.yMin) / 2 * wider,
          midX = (view.xMax + view.xMin) / 2,
          midY = (view.yMax + view.yMin) / 2;
      final samples = await GraphSamplingService.graph({
        'functions': [for (final i in slots) written[i]],
        'parameters': [
          for (final i in slots)
            _valuesFor(i, written[i], named)
        ],
        'width': _plotSize.width,
        'scale': _scale,
        'xMin': midX - halfX,
        'xMax': midX + halfX,
        'yMin': midY - halfY,
        'yMax': midY + halfY,
      });
      final points = [
        for (final (i, s) in samples.shapes.indexed)
          for (final part in [...s.lines, s.points])
            for (final p in part)
              // A figure is shown as a whole.
              if (GraphExpression.read(_appState.graphFunctions[slots[i]])
                          .figure !=
                      null ||
                  (p.x - midX).abs() <= halfX * 1.001 &&
                      (p.y - midY).abs() <= halfY * 1.001)
                p
      ];
      if (points.isEmpty) continue;
      final xs = points.map((p) => p.x), ys = points.map((p) => p.y);
      final left = xs.reduce(math.min), right = xs.reduce(math.max);
      final low = ys.reduce(math.min), high = ys.reduce(math.max);
      final unit = math.max(
          math.max((right - left) / _plotSize.width,
                  (high - low) / _plotSize.height) *
              1.25,
          // One point has no size.
          math.max(1, math.max(left.abs(), high.abs())) * 1e-3);
      final x = (left + right) / 2, y = (low + high) / 2;
      final w = unit * _plotSize.width / 2, h = unit * _plotSize.height / 2;
      return GraphBounds(x - w, x + w, y - h, y + h);
    }
    throw StateError('No finite values in this x interval.');
  }

  void _resetView() {
    _recordGraph();
    setState(() {
      _scale = 1.0;
      _yRatio = 1;
      _offset = Offset.zero;
    });
  }

  void _zoomIn() => _zoomButton(1.4);

  void _zoomOut() => _zoomButton(1 / 1.4);

  void _zoomButton(double factor) {
    _recordGraph();
    setState(() => _zoomAt(_plotSize.center(Offset.zero), factor));
  }

  /// Scales by [factor] and leaves what is at [point] of the plot there.
  void _zoomAt(Offset point, double factor) {
    final scale = (_scale * factor).clamp(1e-12, 1e12);
    final fromCenter = point - _plotSize.center(Offset.zero);
    _offset = fromCenter - (fromCenter - _offset) * (scale / _scale);
    _scale = scale;
  }

  /// Where the finger went down, and the point it holds: slot and number.
  Offset _pressed = Offset.zero;
  (int, int)? _held;

  Timer? _wheelTimer;

  void _onWheel(PointerSignalEvent event) {
    final factor = switch (event) {
      PointerScrollEvent(:final scrollDelta) =>
        math.exp(-scrollDelta.dy.clamp(-400, 400) / 500),
      // Two fingers on a trackpad, in a browser.
      PointerScaleEvent(:final scale) => scale,
      _ => 1.0,
    };
    if (factor == 1 || factor <= 0) return;
    // One turn of the wheel is one change to undo.
    if (_wheelTimer == null) _recordGraph();
    _wheelTimer?.cancel();
    _wheelTimer = Timer(const Duration(milliseconds: 250), () {
      _wheelTimer = null;
      if (mounted) setState(() => _interacting = false);
    });
    setState(() {
      _interacting = true;
      _zoomAt(event.localPosition, factor);
    });
  }

  void _clearAllFunctions() {
    final t = AppLocalizations.of(context);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.clearAllFunctions),
        content: Text(t.clearAllFunctionsConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              _recordGraph();
              for (int i = 0; i < _appState.graphFunctions.length; i++) {
                _appState.clearFunction(i);
              }
              Navigator.of(context).pop();
            },
            child: Text(t.clearAll),
          ),
        ],
      ),
    );
  }



  /// Reading a curve stays in the bar; what sets up the plot is in the menu.
  List<Widget> _actions(bool hasPlots) {
    final t = AppLocalizations.of(context);
    final hasFunctions = _functionSlots.isNotEmpty;
    final curves = _plotMode == PlotMode.cartesian && hasFunctions;
    return [
      if (_undo.canUndo)
        IconButton(
            tooltip: t.graphUndoChange,
            icon: const Icon(Icons.undo),
            onPressed: _undoGraph),
      if (curves) ...[
        IconButton(
            tooltip: t.graphTraceCurve,
            isSelected: _tracing,
            icon: Icon(_tracing ? Icons.gps_fixed : Icons.gps_not_fixed),
            onPressed: () => setState(() => _tracing = !_tracing)),
        IconButton(
            tooltip: t.graphValueTable,
            icon: const Icon(Icons.table_chart_outlined),
            onPressed: _showValueTable),
      ],
      PopupMenuButton<VoidCallback>(
        tooltip: t.graphOptions,
        onSelected: (action) => action(),
        itemBuilder: (_) => [
          for (final (icon, label, action) in [
            (Icons.crop_free, t.graphBounds, _editBounds),
            if (_plotMode == PlotMode.cartesian)
              (Icons.scatter_plot_outlined, t.graphDataPoints, _addData),
            if (hasPlots || _plotMode != PlotMode.cartesian)
              (Icons.image_outlined, t.graphSaveImage, _saveImage),
            if (hasFunctions)
              (Icons.analytics_outlined, t.analyzeFunctions,
                  _showAnalysisOptions),
            if (hasFunctions)
              (
                Icons.bubble_chart_outlined,
                _showAnnotations ? t.hideAnnotations : t.showAnnotations,
                () => setState(() => _showAnnotations = !_showAnnotations)
              ),
            (
              Icons.dialpad,
              _showKeypad ? t.hideKeypad : t.showKeypad,
              () => setState(() => _showKeypad = !_showKeypad)
            ),
            if (hasPlots)
              (Icons.clear_all, t.clearAllFunctions, _clearAllFunctions),
          ])
            PopupMenuItem(
              value: action,
              height: 40,
              child: Row(
                children: [
                  Icon(icon,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Flexible(child: Text(label)),
                ],
              ),
            ),
        ],
      ),
    ];
  }

  // --- Points and figures --------------------------------------------------

  Offset _pixelOf(double x, double y) =>
      _plotSize.center(Offset.zero) +
      _offset +
      Offset(x * 25 * _scale, -y * 25 * _scale * _yRatio);

  /// What is under [at], in steps of about so many [pixels].
  (double, double) _placeOf(Offset at, [double pixels = 5]) {
    final from = at - _plotSize.center(Offset.zero) - _offset;
    final unit = 25 * _scale;
    return (
      neatCoordinate(from.dx / unit, pixels / unit),
      neatCoordinate(-from.dy / (unit * _yRatio), pixels / (unit * _yRatio))
    );
  }

  /// The slot and the number of the point near [at] that can be moved.
  (int, int)? _pointAt(Offset at, double reach) {
    if (_tracing || _plotMode != PlotMode.cartesian) return null;
    (int, int)? best;
    final named = _named, written = _written;
    for (final MapEntry(key: slot, value: text) in _plotted.entries) {
      final read = GraphExpression.read(written[slot]);
      if (read.kind != GraphKind.points ||
          read.problem != null ||
          text != _appState.graphFunctions[slot] ||
          _appState.graphLinks.containsKey(slot)) {
        continue;
      }
      final v = figureValues(read.withValues(_valuesFor(slot, written[slot], named)));
      if (v == null) continue;
      for (var i = 0; i + 1 < v.length; i += 2) {
        final d = (_pixelOf(v[i], v[i + 1]) - at).distance;
        if (d <= reach && movePoint(text, i ~/ 2, 0, 0) != null) {
          best = (slot, i ~/ 2);
          reach = d;
        }
      }
    }
    return best;
  }

  void _movePoint(Offset to) {
    final (slot, index) = _held!;
    final (x, y) = _placeOf(to);
    final text = _appState.graphFunctions[slot];
    final moved = movePoint(text, index, x, y);
    if (moved == null) return;
    for (final MapEntry(:key, :value) in moved.sliders.entries) {
      _stopLetter(key);
      _setLetter(slot, key, value);
    }
    // `(a, b)` is still the same text.
    if (movePoint(text, index, x + 1, y + 1)!.text != moved.text) {
      _appState.updateFunction(slot, moved.text);
    }
  }

  /// Letters without a point.
  Iterable<String> _freeNames() {
    final used = {
      for (final f in _appState.graphFunctions)
        if (f.isNotEmpty) GraphExpression.read(f).name
    };
    return [
      for (var c = 65; c < 91; c++) String.fromCharCode(c)
    ].where((n) => !used.contains(n));
  }

  void _addPoint(Offset at) {
    if (_tracing || _plotMode != PlotMode.cartesian) return;
    if (_pointAt(at, 24) != null) return;
    final (x, y) = _placeOf(at);
    final text = '${_freeNames().first} = ${pointsText([(x, y)])}';
    if (_plot(text)) HapticFeedback.selectionClick();
  }

  /// A figure with points that can be moved: with the last ones that no other
  /// figure has, and new ones where there are too few.
  void _addFigure(int kind, String word) {
    final needed = const [1, 2, 2, 3, 2][kind];
    final functions = _appState.graphFunctions;
    final used = {
      for (final f in functions)
        if (f.isNotEmpty) ...GraphExpression.read(f).coordinates
    };
    final free = [
      if (kind > 0)
        for (final f in functions)
          if (f.isNotEmpty)
            if (GraphExpression.read(f) case GraphExpression(
              kind: GraphKind.points,
              :final name?
            ) when !used.contains('${name}_x'))
              name
    ];
    final names = free.sublist(math.max(0, free.length - needed));
    final missing = needed - names.length;
    final slots = [
      for (final (i, f) in functions.indexed)
        if (f.isEmpty) i
    ];
    if (slots.length < missing + (kind > 0 ? 1 : 0)) {
      setState(
          () => _inputError = AppLocalizations.of(context).allSlotsFull);
      return;
    }
    _recordGraph();
    final middle = _plotSize.center(Offset.zero);
    final far = _plotSize.shortestSide / 5;
    final around = needed == 3
        ? const [Offset(-1, 0.6), Offset(1, 0.6), Offset(0.3, -0.9)]
        : const [Offset(-1, 0.6), Offset(0.9, -0.5)];
    for (final name in _freeNames().take(missing).toList()) {
      final at = needed == 1
          ? middle + Offset(far * 0.5, -far * 0.5)
          : middle + around[names.length] * far;
      _appState.updateFunction(
          slots.removeAt(0), '$name = ${pointsText([_placeOf(at, 25)])}');
      names.add(name);
    }
    if (kind > 0) {
      _appState.updateFunction(slots.first, '$word(${names.join(', ')})');
      _showChip(slots.first);
    }
    setState(() => _inputError = null);
  }

  // --- Sliders that play ---------------------------------------------------

  void _togglePlay(int slot, String name) {
    final key = (slot, name);
    final running = _playing.keys.where((k) => k.$2 == name).toList();
    if (running.isNotEmpty) {
      setState(() => running.forEach(_stopPlaying));
      return;
    }
    _recordGraph();
    final value = _sliders[slot]?[name] ?? 1.0;
    final end = _sliderEnd(value);
    setState(() => _playing[key] = (value >= end ? -1 : 1, end));
    _playTimer ??= Timer.periodic(const Duration(milliseconds: 50), _play);
  }

  void _stopLetter(String name) =>
      _playing.keys.where((k) => k.$2 == name).toList().forEach(_stopPlaying);

  void _stopPlaying((int, String) key) {
    if (_playing.remove(key) == null) return;
    final value = _appState.functionParameters[key.$1]?[key.$2];
    if (value != null) _setLetter(key.$1, key.$2, value);
    if (_playing.isEmpty) {
      _playTimer?.cancel();
      _playTimer = null;
    }
  }

  void _play(Timer _) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    for (final MapEntry(:key, value: (way, end)) in _playing.entries.toList()) {
      final (slot, name) = key;
      // The letter may be gone from the formula by now.
      if (!GraphExpression.read(_written[slot])
          .parameters
          .contains(name)) {
        setState(() => _stopPlaying(key));
        continue;
      }
      var next = (_sliders[slot]?[name] ?? 1.0) + way * end / 100;
      if (next.abs() >= end) {
        next = end * way;
        _playing[key] = (-way, end);
      }
      _setLetter(slot, name, double.parse(next.toStringAsPrecision(6)),
          persist: false);
    }
  }

  Future<void> _typeParameter(int slot, String name) async {
    final value =
        await askParameter(context, name, _sliders[slot]?[name] ?? 1.0);
    if (!mounted || value == null) return;
    _recordGraph();
    setState(() => _stopLetter(name));
    _setLetter(slot, name, value);
  }

  // --- Data ----------------------------------------------------------------

  /// Puts [text] into a free slot.
  bool _plot(String text) {
    final slot = _appState.graphFunctions.indexWhere((f) => f.isEmpty);
    if (slot < 0) {
      setState(() => _inputError = AppLocalizations.of(context).allSlotsFull);
      return false;
    }
    _recordGraph();
    _appState.updateFunction(slot, text);
    _showChip(slot);
    return true;
  }

  Future<void> _addData() async {
    final text = await askDataPoints(context);
    if (!mounted || text == null || !_plot(text)) return;
    final points = pointsOf(text)!;
    final view = _bounds();
    if (points.every((p) =>
        p.$1 >= view.xMin &&
        p.$1 <= view.xMax &&
        p.$2 >= view.yMin &&
        p.$2 <= view.yMax)) {
      return;
    }
    (double, double) around(Iterable<double> values) {
      final low = values.reduce(math.min), high = values.reduce(math.max);
      final room = low == high ? math.max(1.0, low.abs() / 2) : (high - low) / 8;
      return (low - room, high + room);
    }

    final (left, right) = around(points.map((p) => p.$1));
    final (low, high) = around(points.map((p) => p.$2));
    _applyBounds(GraphBounds(left, right, low, high), record: false);
  }

  Future<void> _fitCurve(int slot) async {
    final points = pointsOf(_appState.graphFunctions[slot]);
    if (points == null) return;
    final formula = await askFit(context, points);
    if (mounted && formula != null) _plot(formula);
  }

  Future<void> _saveImage() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _graph.currentState!.image(Directionality.of(context));
      await FilePicker.saveFile(
          fileName: 'graph.png',
          type: FileType.custom,
          allowedExtensions: ['png'],
          bytes: bytes);
    } catch (error) {
      debugPrint('Graph image: $error');
      messenger.showSnackBar(SnackBar(content: Text(t.graphImageFailed)));
    }
  }

  /// Which curve is read, and what is read from it.
  Widget _toolBar(List<int> slots) {
    final t = AppLocalizations.of(context);
    final slot = slots.contains(_traceSlot) ? _traceSlot : slots.first;
    final others = [
      for (final i in slots)
        if (i != slot) i
    ];
    return SizedBox(
      height: 48,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          DropdownButton<int>(
              value: slot,
              underline: const SizedBox.shrink(),
              items: [
                for (final i in slots)
                  DropdownMenuItem(value: i, child: Text(t.graphTraceSlot(i + 1)))
              ],
              onChanged: (v) => setState(() => _traceSlot = v!)),
          const SizedBox(width: 8),
          SegmentedButton<GraphTool>(
            showSelectedIcon: false,
            style: const ButtonStyle(visualDensity: VisualDensity.compact),
            segments: [
              ButtonSegment(value: GraphTool.point, label: Text(t.graphToolPoint)),
              ButtonSegment(
                  value: GraphTool.tangent, label: Text(t.graphToolTangent)),
              ButtonSegment(value: GraphTool.area, label: Text(t.graphToolArea)),
            ],
            selected: {_tool},
            onSelectionChanged: (v) => setState(() => _tool = v.single),
          ),
          if (_tool == GraphTool.area && others.isNotEmpty) ...[
            const SizedBox(width: 12),
            DropdownButton<int>(
                key: const ValueKey('graph-area-to'),
                value: others.contains(_areaSlot) ? _areaSlot : -1,
                underline: const SizedBox.shrink(),
                items: [
                  DropdownMenuItem(value: -1, child: Text(t.graphAreaToAxis)),
                  for (final i in others)
                    DropdownMenuItem(
                        value: i, child: Text(t.graphAreaToSlot(i + 1)))
                ],
                onChanged: (v) =>
                    setState(() => _areaSlot = v == -1 ? null : v)),
          ],
          if (MediaQuery.sizeOf(context).width >= 800) ...[
            const SizedBox(width: 16),
            Text(t.graphTraceHint, style: const TextStyle(fontSize: 12)),
          ],
        ]),
      ),
    );
  }

  void _showValueTable() => showDialog<void>(
        context: context,
        builder: (_) => GraphValueTableDialog(functions: {
          for (final slot in _functionSlots) slot: _functionIn(slot),
        }, colorOf: graphFunctionColor),
      );

  /// On the plot itself, as on a map.
  Widget _zoomButtons(bool hasFunctions, {required bool row}) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: Flex(
        direction: row ? Axis.horizontal : Axis.vertical,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (icon, label, action) in [
            (Icons.add, t.zoomIn, _zoomIn),
            (Icons.remove, t.zoomOut, _zoomOut),
            if (_plotMode == PlotMode.cartesian && hasFunctions)
              (Icons.fit_screen, t.graphFit, _fitting ? null : _fitGraph),
            (Icons.center_focus_strong, t.resetView, _resetView),
          ])
            IconButton(
              icon: Icon(icon, size: 20),
              color: scheme.onSurfaceVariant,
              tooltip: label,
              onPressed: action,
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _screenFocusNode,
      includeSemantics: false,
      // autofocus off — let MainScreen drive focus explicitly so we don't have
      // multiple panes fighting for primary focus on the wide-screen layout.
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: _appState.graphChanges,
        builder: (context, child) {
          final activeFunctions = <String>[];
          final activeFunctionIndices = <int>[];

          for (int i = 0; i < _appState.graphFunctions.length; i++) {
            if (_appState.graphFunctions[i].isNotEmpty) {
              activeFunctions.add(_appState.graphFunctions[i]);
              activeFunctionIndices.add(i);
            }
          }

          final cartesian = _plotMode == PlotMode.cartesian;
          final functionSlots = _functionSlots;
          final plotted = _plotted, named = _named, written = _written;
          return Scaffold(
            resizeToAvoidBottomInset: true,
            appBar: AppBar(
              title: Text(
                AppLocalizations.of(context).navGraphing,
              ),
              actions: _actions(activeFunctions.isNotEmpty),
            ),
            body: SafeArea(
              child: LayoutBuilder(builder: (context, page) {
              // Room for the functions beside the plot, as on paper.
              // A phone on its side has no height for them below it; there the
              // keypad takes that place while a function is typed.
              final low = cartesian &&
                  page.maxHeight < 480 &&
                  page.maxWidth >= 600;
              final keypadBeside = low && _showKeypad;
              final beside =
                  cartesian && page.maxWidth >= 840 && !keypadBeside ||
                      low && !_showKeypad;
              final keypad = CalculatorKeypad(
                graphKeys: true,
                forceCompact: keypadBeside,
                tabController: _tabController,
                onButtonPressed: _onButtonPressed,
                localizations: AppLocalizations.of(context),
                appState: _appState,
                onVariableTap: (name) => _latexController.insert(name),
              );
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (beside) ...[
                    SizedBox(
                      key: const ValueKey('graph-side'),
                      width: page.maxWidth < 840 ? 280 : 320,
                      child: _functionPanel(
                          activeFunctionIndices, activeFunctions),
                    ),
                    const VerticalDivider(width: 1),
                  ],
                  Expanded(child: Column(
                children: [
                  if (_appState.graphLinks.isNotEmpty)
                    SizedBox(
                        height: 38,
                        child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              for (final entry in _appState.graphLinks.entries)
                                TextButton.icon(
                                    icon: const Icon(Icons.link, size: 16),
                                    label: Text(
                                        AppLocalizations.of(context).graphLinkedSlot(
                                            entry.key + 1,
                                            _appState
                                                    .notepadDocuments[entry
                                                        .value.documentId]
                                                    ?.name ??
                                                AppLocalizations.of(context)
                                                    .graphMissingDocument)),
                                    onPressed: () =>
                                        _showLinkedSource(entry.key)),
                            ])),
                  if (_tracing &&
                      functionSlots.isNotEmpty &&
                      _plotMode == PlotMode.cartesian)
                    _toolBar(functionSlots),
                  // --- Graph display area ---
                  Expanded(
                    flex: 3,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                    Listener(
                      onPointerDown: (e) => _pressed = e.localPosition,
                      onPointerSignal: (event) => GestureBinding
                          .instance.pointerSignalResolver
                          .register(event, _onWheel),
                      child: GestureDetector(
                      // The plot's raw pointer handlers own tracing and panning.
                      // A semantic tap button over the entire plot consumes web
                      // touch events before they reach those handlers.
                      excludeFromSemantics: true,
                      onTap: () {
                        if (_tracing) return;
                        debugPrint(
                          "DEBUG: Graph area tapped. Unfocusing input field.",
                        );
                        // Keep keyboard focus on the screen so typing
                        // re-engages the input, as the keypad already does.
                        setState(() => _isInputFocused = false);
                      },
                      onLongPressStart: (details) =>
                          _addPoint(details.localPosition),
                      onScaleStart: (details) {
                        if (_tracing) return;
                        _recordGraph();
                        setState(() {
                          _interacting = true;
                          _held = details.pointerCount == 1
                              ? _pointAt(_pressed, 24)
                              : null;
                        });
                        _focalStart = details.localFocalPoint;
                        _startScale = _scale;
                        _startOffset = _offset;
                      },
                      onScaleUpdate: (details) {
                        if (_tracing) return;
                        if (_held != null) {
                          return _movePoint(details.localFocalPoint);
                        }
                        setState(() {
                          _scale = _startScale;
                          _offset = _startOffset;
                          _zoomAt(_focalStart, details.scale);
                          _offset += details.localFocalPoint - _focalStart;
                        });
                      },
                      onScaleEnd: (_) => setState(() {
                        _interacting = false;
                        _held = null;
                      }),
                      // FIX: Wrap the CustomPaint with ClipRect to prevent drawing out of bounds.
                      child: ClipRect(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              top: BorderSide(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outlineVariant),
                            ),
                          ),
                          child: LayoutBuilder(builder: (context, constraints) {
                            _plotSize = constraints.biggest;
                            return _SampledGraph(
                              key: _graph,
                              interacting:
                                  _interacting || _playing.isNotEmpty,
                              tool: _tool,
                              areaTo: _areaSlot ==
                                          (functionSlots.contains(_traceSlot)
                                              ? _traceSlot
                                              : functionSlots.firstOrNull) ||
                                      !functionSlots.contains(_areaSlot)
                                  ? null
                                  : plotted.keys.toList().indexOf(_areaSlot!),
                              traceFocus: _traceFocus,
                              blank: _blank,
                              movable: (at) => _pointAt(at, 12) != null,
                              traceIndex: _tracing &&
                                      _plotMode == PlotMode.cartesian &&
                                      functionSlots.isNotEmpty
                                  ? math.max(
                                      0,
                                      plotted.keys.toList().indexOf(
                                          functionSlots.contains(_traceSlot)
                                              ? _traceSlot
                                              : functionSlots.first))
                                  : null,
                              painter: GraphPainter(
                                functions: cartesian
                                    ? plotted.values.toList()
                                    : const [],
                                written: cartesian
                                    ? [for (final i in plotted.keys) written[i]]
                                    : const [],
                                functionIndices: cartesian
                                    ? plotted.keys.toList()
                                    : const [],
                                plotMode: _plotMode,
                                parametricX: _paramXCtrl.text,
                                parametricY: _paramYCtrl.text,
                                polarR: _polarCtrl.text,
                                implicitF: _implicitCtrl.text,
                                vfU: _vfUCtrl.text,
                                vfV: _vfVCtrl.text,
                                yRatio: _yRatio,
                                scale: _scale,
                                offset: _offset,
                                getColorForFunction: graphFunctionColor,
                                ink: Theme.of(context).colorScheme.onSurface,
                                paper: Theme.of(context).colorScheme.surface,
                                text: MediaQuery.textScalerOf(context),
                                showAnnotations: _showAnnotations,
                                parameters: {
                                  for (final i in plotted.keys)
                                    if (_valuesFor(i, written[i], named)
                                        case final values
                                        when values.isNotEmpty)
                                      i: values,
                                },
                              ),
                            );
                          }),
                        ),
                      ),
                    ),
                    ),
                        Positioned(
                          right: 12,
                          bottom: 12,
                          top: 12,
                          child: LayoutBuilder(
                            builder: (context, room) => Align(
                              alignment: Alignment.bottomRight,
                              child: _zoomButtons(activeFunctions.isNotEmpty,
                                  row: room.maxHeight < 200),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // --- CONTROLS AREA ---
                  if (!beside) const Divider(height: 1),
                  if (beside)
                    const SizedBox.shrink()
                  else if (cartesian) ...[
                    if (!keypadBeside)
                      _buildActiveFunctionsList(
                          activeFunctionIndices, activeFunctions),
                    _functionInput(),
                  ] else
                    _specialInputs(),
                  Visibility(
                    visible: _showKeypad && cartesian && !keypadBeside,
                    child: Expanded(
                      // Smaller flex than the plot so graphed functions still
                      // dominate vertically when the keypad is open.
                      flex: 2,
                      child: keypad,
                    ),
                  ),
                ],
              )),
                  if (keypadBeside) Expanded(child: keypad),
                ],
              );
              }),
            ),
          );
        },
      ),
    );
  }

  /// The parameters of each function in use; the sliders of the others go.
  Map<int, List<String>> _parametersOf(
      List<int> activeFunctionIndices, List<String> activeFunctions) {
    final paramsPerSlot = <int, List<String>>{};
    final written = _written;
    for (var i = 0; i < activeFunctionIndices.length; i++) {
      final slot = activeFunctionIndices[i];
      final expression = activeFunctions[i];
      final params = GraphExpression.read(written[slot]).parameters;
      paramsPerSlot[slot] = params;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _appState.graphFunctions[slot] == expression) {
          final values = _sliders[slot] ?? const {};
          _appState.pruneParameters(slot, params.toSet());
          // Shown already, so nobody has to be told.
          for (final name in params) {
            _appState.functionParameters
                .putIfAbsent(slot, () => {})
                .putIfAbsent(name, () => values[name] ?? 1.0);
          }
        }
      });
    }
    return paramsPerSlot;
  }

  /// [all], where they have a column of their own and leave the keys their room
  Widget _examples({required bool all}) => _typed.isNotEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: StartExamples(
            examples: [
              'x^2 - 2',
              'sin(x)',
              'a*x + b',
              'x^2 + y^2 = 9',
              'y > x',
              if (all) ...['{x < 0: -x, x^2}', "y' = x - y, y(0) = 1"],
            ],
            onExample: (example) {
              _latexController.insert(example);
              _addFunction();
            },
          ),
        );

  Widget _slidersOf(int slot, List<String> params) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final p in params)
            _ParameterSlider(
              name: p,
              value: _sliders[slot]?[p] ?? 1.0,
              color: graphFunctionColor(slot),
              playing: _playing.keys.any((k) => k.$2 == p),
              onPlay: () => _togglePlay(slot, p),
              onType: () => _typeParameter(slot, p),
              onChanged: (v) {
                _recordGraph();
                setState(() => _stopLetter(p));
                _setLetter(slot, p, v);
              },
            ),
        ],
      );

  /// The functions one below the other, and the input after the last one.
  Widget _functionPanel(List<int> slots, List<String> functions) {
    final params = _parametersOf(slots, functions);
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, slot) in slots.indexed)
            Padding(
              key: _chipKeys.putIfAbsent(slot, GlobalKey.new),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _functionCard(slot, functions[i], wide: true),
                  // One slider for one letter
                  if ([
                    for (final name in params[slot]!)
                      if (!_hasSliderAbove(slot, name, params)) name
                  ]
                      case final own when own.isNotEmpty)
                    _slidersOf(slot, own),
                ],
              ),
            ),
          if (functions.isEmpty) _examples(all: true),
          KeyedSubtree(key: _inputKey, child: _functionInput()),
        ],
      ),
    );
  }

  /// How long, how large: what a figure is drawn for.
  String? _measureOf(int slot, GraphExpression read) {
    final figure = read.figure;
    if (figure == null) return null;
    final v = figureValues(read.withValues(
        _valuesFor(slot, _written[slot], _named)));
    if (v != null && figure == GraphFigure.line) {
      final dx = v[2] - v[0];
      return dx == 0
          ? (v[1] == v[3] ? null : 'x = ${shortNumber(v[0], 4)}')
          : lineText((v[3] - v[1]) / dx, v[0], v[1]);
    }
    final size = v == null ? null : figureMeasure(figure, v);
    if (size == null) return null;
    final t = AppLocalizations.of(context);
    final number = shortNumber(size, 4);
    return switch (figure) {
      GraphFigure.polygon => '${t.graphToolArea} $number',
      // `circle(A, 3)` says it already.
      GraphFigure.circle => v!.length == 3 ? null : 'r = $number',
      _ => '${t.graphLength} $number',
    };
  }

  static Widget _stretched(bool wide, Widget child) =>
      wide ? Expanded(child: child) : child;

  /// The colour, the formula and the menu of a function.
  Widget _functionCard(int originalIndex, String funcText,
      {required bool wide}) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final yLabel = 'Y${originalIndex + 1}';
    final color = graphFunctionColor(originalIndex);
    final hidden = _appState.hiddenGraphs.contains(originalIndex);
    final read = GraphExpression.read(_written[originalIndex]);
    final measure = _measureOf(originalIndex, read);
    final name = _PlotName(
        _hasOwnSides(funcText.split('{').first) ? '' : yLabel, funcText);
    return Material(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                        color: _editingSlot == originalIndex
                            ? color
                            : Colors.transparent),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                      mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
                      children: [
                  // The dot shows and hides the curve.
                  Tooltip(
                    message: hidden ? t.graphShow(yLabel) : t.graphHide(yLabel),
                    child: InkWell(
                      key: ValueKey('graph-visible-$originalIndex'),
                      onTap: () =>
                          _appState.setGraphHidden(originalIndex, !hidden),
                      child: SizedBox(
                        width: 36,
                        height: 40,
                        child: Center(
                          child: ValueListenableBuilder(
                            valueListenable: _blank,
                            builder: (context, blank, _) => hidden
                                ? Icon(Icons.visibility_off_outlined,
                                    size: 16, color: scheme.onSurfaceVariant)
                                // An empty ring: nothing of it is in view.
                                : blank.contains(originalIndex)
                                    ? Tooltip(
                                        message: t.graphNoRealValues,
                                        child: Icon(Icons.circle_outlined,
                                            size: 13, color: color))
                                    : CircleAvatar(
                                        backgroundColor: color, radius: 6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _stretched(
                    wide,
                    InkWell(
                      onTap: () => _editFunction(originalIndex),
                      child: Container(
                        height: 40,
                        alignment: wide ? Alignment.centerLeft : null,
                        padding: const EdgeInsets.only(right: 4),
                        child: Opacity(
                          opacity: hidden ? 0.5 : 1,
                          child: wide
                              ? name
                              : ConstrainedBox(
                                  constraints:
                                      const BoxConstraints(maxWidth: 220),
                                  child: Align(widthFactor: 1, child: name)),
                        ),
                      ),
                    ),
                  ),
                  if (measure != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Text(measure,
                          key: ValueKey('graph-measure-$originalIndex'),
                          style: TextStyle(
                              fontSize: 12, color: scheme.onSurfaceVariant)),
                    ),
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: PopupMenuButton<String>(
                    key: ValueKey('graph-function-actions-$originalIndex'),
                    tooltip: '$yLabel: ${AppLocalizations.of(context).functionActions}',
                    icon: const Icon(Icons.more_horiz, size: 16),
                    padding: EdgeInsets.zero,
                    onSelected: (action) {
                      switch (action) {
                        case 'edit':
                          _editFunction(originalIndex);
                        case 'analyze':
                          _analyzeFunction(originalIndex);
                        case 'worksheet':
                          _createWorksheet(originalIndex);
                        case 'source':
                          _appState.requestOpenNotepadSource(originalIndex);
                        case 'remove':
                          _removeFunction(originalIndex);
                        case 'fit':
                          _fitCurve(originalIndex);
                      }
                    },
                    itemBuilder: (context) {
                      final t = AppLocalizations.of(context);
                      final labels = WorkflowLocalizations.of(context);
                      return [
                        if ((pointsOf(funcText)?.length ?? 0) > 1)
                          PopupMenuItem(
                            value: 'fit',
                            child: ListTile(
                              leading: const Icon(Icons.show_chart),
                              title: Text(t.graphFitCurve),
                            ),
                          ),
                        if (GraphExpression.bodyOf(funcText) != null)
                          PopupMenuItem(
                            value: 'analyze',
                            child: ListTile(
                              leading: const Icon(Icons.analytics_outlined),
                              title: Text(t.funcEditorAnalyzeTooltip),
                            ),
                          ),
                        if (GraphExpression.bodyOf(funcText) != null ||
                            _appState.graphLinks.containsKey(originalIndex))
                          PopupMenuItem(
                          value: _appState.graphLinks.containsKey(originalIndex)
                              ? 'source' : 'worksheet',
                          child: ListTile(
                            leading: const Icon(Icons.description_outlined),
                            title: Text(labels.text(
                                _appState.graphLinks.containsKey(originalIndex)
                                    ? WorkflowLabel.openWorksheetSource
                                    : WorkflowLabel.createWorksheet)),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            leading: const Icon(Icons.edit_outlined),
                            title: Text(t.functionEdit),
                          ),
                        ),
                        PopupMenuItem(
                          value: 'remove',
                          child: ListTile(
                            leading: const Icon(Icons.delete_outline),
                            title: Text(t.functionRemove),
                          ),
                        ),
                      ];
                    },
                    ),
                  ),
                  ]),
                );
  }

  Widget _buildActiveFunctionsList(
    List<int> activeFunctionIndices,
    List<String> activeFunctions,
  ) {
    if (activeFunctions.isEmpty) return _examples(all: false);
    final paramsPerSlot = _parametersOf(activeFunctionIndices, activeFunctions);

    // Two parameters are in sight; more of them scroll.
    final shown = paramsPerSlot.values
        .fold<int>(0, (most, params) => math.max(most, params.length))
        .clamp(0, 2);

    return SizedBox(
      height: 48.0 + shown * 36,
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, slot) in activeFunctionIndices.indexed)
              Container(
                key: _chipKeys.putIfAbsent(slot, GlobalKey.new),
                margin: const EdgeInsets.only(right: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _functionCard(slot, activeFunctions[i], wide: false),
                    if (paramsPerSlot[slot]!.isNotEmpty)
                      Expanded(
                        child: SizedBox(
                          width: 264,
                          child: SingleChildScrollView(
                              child: _slidersOf(slot, paramsPerSlot[slot]!)),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// `Y1 = x²` or `x² + y² = 9` as in a book.
class _PlotName extends StatelessWidget {
  const _PlotName(this.name, this.text);

  /// Empty for what is no function.
  final String name;
  final String text;

  static String _tex(String text) => showLocalLatex(_texOf(text));

  static String _texOf(String text) {
    final range = RegExp(r'^([^{}\\]*)\{([^{}]*)\}$').firstMatch(text.trim());
    String part(String s) =>
        MathDisplayUtils.toHistoryDisplayLatex(LatexConversionUtils.fromLatex(s)
            .replaceAll('<=', '≤')
            .replaceAll('>=', '≥'));
    return range == null
        ? part(text)
        : '${range[1]!.isEmpty ? '' : '${part(range[1]!)}\\;'}\\{${[
            for (final piece in range[2]!.split(':')) part(piece.trim())
          ].join(':\\;')}\\}';
  }

  @override
  Widget build(BuildContext context) {
    final points = pointsOf(this.text);
    final text = points != null && points.length > 3
        ? '${pointsText(points.sublist(0, 2))}, … (${points.length})'
        : this.text;
    final plain = name.isEmpty ? text : '$name = $text';
    return Semantics(
      label: plain,
      excludeSemantics: true,
      child: ClipRect(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (name.isNotEmpty) Text('$name = '),
            Math.tex(
              _tex(text),
              textStyle: const TextStyle(fontSize: 16),
              onErrorFallback: (_) => Text(text),
            ),
          ]),
        ),
      ),
    );
  }
}

class GraphPainter extends CustomPainter {
  final GraphSamples samples;
  final PlotPt? tracePoint;

  /// The slope at [tracePoint], if its tangent is shown.
  final double? slope;

  /// The area between two curves, as x and both values.
  final List<(double, double, double)> area;

  /// The only curve with points, while it is traced.
  final int? traced;

  /// The special point whose coordinates are shown.
  final GraphMarker? named;
  final List<String> functions;

  /// [functions] with what they take from each other written out.
  final List<String>? written;
  final List<int> functionIndices;
  final double scale;
  final double yRatio;
  final Offset offset;
  final Color Function(int) getColorForFunction;
  final bool showAnnotations;

  /// Per-function parameter values, keyed by the *original* function
  /// slot index (the same indices that live in `functionIndices`).
  /// Empty when no function has any parameters. Substituted in
  /// before `x` when evaluating, so `a*sin(b*x)` plots correctly.
  final Map<int, Map<String, double>> parameters;

  /// Non-cartesian plot mode (roadmap C5.2) and its expressions. In
  /// [PlotMode.cartesian] these are ignored and the Y1..Y30 [functions]
  /// are plotted as before. Sampling is owned by [_SampledGraph], and the
  /// painter only transforms cached geometry for the current viewport.
  final PlotMode plotMode;
  final String parametricX;
  final String parametricY;
  final double tMin;
  final double tMax;
  final String polarR;
  final double thetaMax;
  final String implicitF;
  final String vfU;
  final String vfV;
  final Color specialColor;

  /// Grid, axes and numbers are shades of [ink] on [paper].
  final Color ink, paper;

  /// The numbers grow with the text of the app.
  final TextScaler text;

  GraphPainter({
    this.samples = const GraphSamples(),
    this.tracePoint,
    this.slope,
    this.area = const [],
    this.named,
    this.traced,
    required this.functions,
    this.written,
    required this.functionIndices,
    required this.scale,
    this.yRatio = 1,
    required this.offset,
    required this.getColorForFunction,
    this.showAnnotations = false,
    this.parameters = const {},
    this.plotMode = PlotMode.cartesian,
    this.parametricX = '',
    this.parametricY = '',
    this.tMin = 0,
    this.tMax = 6.283185307179586,
    this.polarR = '',
    this.thetaMax = 6.283185307179586,
    this.implicitF = '',
    this.vfU = '',
    this.vfV = '',
    this.specialColor = const Color(0xFF26A69A),
    this.ink = Colors.white,
    this.paper = Colors.black,
    this.text = TextScaler.noScaling,
  });

  GraphPainter withSamples(GraphSamples geometry,
          {PlotPt? tracePoint,
          double? slope,
          List<(double, double, double)> area = const [],
          GraphMarker? named,
          int? traced}) =>
      GraphPainter(
        samples: geometry,
        tracePoint: tracePoint,
        slope: slope,
        area: area,
        named: named,
        traced: traced,
        functions: functions,
        written: written,
        functionIndices: functionIndices,
        scale: scale,
        yRatio: yRatio,
        offset: offset,
        getColorForFunction: getColorForFunction,
        showAnnotations: showAnnotations,
        parameters: parameters,
        plotMode: plotMode,
        parametricX: parametricX,
        parametricY: parametricY,
        tMin: tMin,
        tMax: tMax,
        polarR: polarR,
        thetaMax: thetaMax,
        implicitF: implicitF,
        vfU: vfU,
        vfV: vfV,
        specialColor: specialColor,
        text: text,
        ink: ink,
        paper: paper,
      );

  @override
  void paint(Canvas canvas, Size size) {
    final centerX = size.width / 2 + offset.dx;
    final centerY = size.height / 2 + offset.dy;
    final double unit = 25 * scale;

    // Draw grid and axes
    _drawGrid(canvas, size, centerX, centerY, unit);
    _drawAxes(canvas, size, centerX, centerY);
    _drawSpecialPlots(canvas, size, centerX, centerY, unit);

    // Areas are under every line.
    for (final (i, shape) in samples.shapes.indexed) {
      if (i < functionIndices.length) {
        _drawAreas(canvas, shape, centerX, centerY, unit,
            getColorForFunction(functionIndices[i]));
      }
    }

    if (area.isNotEmpty) {
      Offset at(double x, double y) =>
          Offset(centerX + x * unit, centerY - y * unit * yRatio);
      canvas.drawPath(
          Path()
            ..addPolygon([
              for (final (x, y, _) in area) at(x, y),
              for (final (x, _, z) in area.reversed) at(x, z),
            ], true),
          Paint()..color = specialColor.withValues(alpha: 0.35));
      final edge = Paint()
        ..color = ink.withValues(alpha: 0.6)
        ..strokeWidth = 1.5;
      for (final (x, y, z) in [area.first, area.last]) {
        canvas.drawLine(at(x, y), at(x, z), edge);
        canvas.drawCircle(at(x, y), 5, Paint()..color = ink);
      }
    }

    // Draw functions
    for (int i = 0; i < functions.length; i++) {
      final func = functions[i];
      final color = getColorForFunction(functionIndices[i]);
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;

      try {
        _plotFunction(canvas, size, i, centerX, centerY, unit, paint);
        // Points are over the figures that they belong to.
        if (i < samples.shapes.length && samples.shapes[i].points.isEmpty) {
          _drawShape(
              canvas, size, samples.shapes[i], centerX, centerY, unit, paint,
              GraphExpression.read(func).name);
        }
      } catch (e) {
        debugPrint('Error plotting function $func: $e');
      }
    }
    // No curve runs through the numbers of the axes.
    _drawAxisLabels(canvas, size, centerX, centerY, unit);
    final labels = <Rect>[];
    for (int i = 0; i < functions.length; i++) {
      // Who reads one curve needs no points of the others.
      if (traced != null && traced != i) continue;
      try {
        _drawAnnotations(canvas, size, i, centerX, centerY, unit,
            getColorForFunction(functionIndices[i]), labels);
      } catch (e) {
        debugPrint('Error in the points of ${functions[i]}: $e');
      }
    }
    for (final (i, shape) in samples.shapes.indexed) {
      if (i >= functions.length || shape.points.isEmpty) continue;
      _drawShape(
          canvas,
          size,
          shape,
          centerX,
          centerY,
          unit,
          Paint()..color = getColorForFunction(functionIndices[i]),
          GraphExpression.read(functions[i]).name);
    }
    final trace = tracePoint;
    if (trace != null && trace.ok) {
      final point =
          Offset(centerX + trace.x * unit, centerY - trace.y * unit * yRatio);
      if (slope case final m?) {
        // Across the whole plot, however steep it is.
        final way = Offset(1, -m * yRatio);
        final far = way / way.distance * (size.width + size.height) * 2;
        canvas.drawLine(
            point - far,
            point + far,
            Paint()
              ..color = ink.withValues(alpha: 0.75)
              ..strokeWidth = 1.5);
      }
      canvas.drawCircle(point, 5, Paint()..color = Colors.white);
      canvas.drawCircle(
          point,
          5,
          Paint()
            ..color = Colors.black
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2);
    }
  }

  void _drawGrid(
    Canvas canvas,
    Size size,
    double centerX,
    double centerY,
    double unit,
  ) {
    final gridPaint = Paint()
      ..color = ink.withValues(alpha: 0.15)
      ..strokeWidth = 1;

    void lines(double sx, double sy) {
      for (double x = centerX % sx; x < size.width; x += sx) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
      }
      for (double y = centerY % sy; y < size.height; y += sy) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
      }
    }

    // A strong line at every number, and four faint ones between.
    final sx = graphGridStep(unit) * unit;
    final sy = graphGridStep(unit * yRatio) * unit * yRatio;
    gridPaint.color = ink.withValues(alpha: 0.05);
    lines(sx / 5, sy / 5);
    gridPaint.color = ink.withValues(alpha: 0.13);
    lines(sx, sy);
  }

  void _drawAxes(Canvas canvas, Size size, double centerX, double centerY) {
    final axisPaint = Paint()
      ..color = ink.withValues(alpha: 0.6)
      ..strokeWidth = 1.5;

    // X-axis
    canvas.drawLine(Offset(0, centerY), Offset(size.width, centerY), axisPaint);
    // Y-axis
    canvas.drawLine(
      Offset(centerX, 0),
      Offset(centerX, size.height),
      axisPaint,
    );
  }

  void _drawAxisLabels(
    Canvas canvas,
    Size size,
    double centerX,
    double centerY,
    double unit,
  ) {
    final textPainter =
        TextPainter(textDirection: TextDirection.ltr, textScaler: text);
    // Every number has a border of paper around it.
    final border = TextStyle(
        fontSize: 11,
        foreground: Paint()
          ..color = paper
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = 4);
    final filled =
        TextStyle(color: Color.alphaBlend(ink.withValues(alpha: 0.75), paper), fontSize: 11);
    void write(String text, Offset Function(Size size) at) {
      for (final style in [border, filled]) {
        textPainter
          ..text = TextSpan(text: text, style: style)
          ..layout()
          ..paint(canvas, at(textPainter.size));
      }
    }

    final double step = graphGridStep(unit);
    final int precision =
        ((step < 1) ? (-math.log(step) / math.ln10).ceil() : 0).clamp(0, 15);

    // X-axis labels
    final double startX = -centerX / unit;
    final double endX = (size.width - centerX) / unit;

    for (double i = (startX / step).floor() * step; i <= endX; i += step) {
      if (i.abs() < step / 100) continue; // Skip origin

      final x = centerX + i * unit;
      if (x < 15 || x > size.width - 15) continue;

      double labelY = centerY + 8;
      if (labelY > size.height - 20) labelY = centerY - 20;
      write(showLocalValues(i.toStringAsFixed(precision)),
          (text) => Offset(x - text.width / 2, labelY));
    }

    // Y-axis labels
    final unitY = unit * yRatio;
    final stepY = graphGridStep(unitY);
    final precisionY =
        ((stepY < 1) ? (-math.log(stepY) / math.ln10).ceil() : 0).clamp(0, 15);
    final double startY = -(size.height - centerY) / unitY;
    final double endY = centerY / unitY;

    for (double i = (startY / stepY).floor() * stepY; i <= endY; i += stepY) {
      if (i.abs() < stepY / 100) continue; // Skip origin

      final y = centerY - i * unitY;
      if (y < 15 || y > size.height - 15) continue;

      final left = centerX + 8 > size.width - 30;
      write(
          showLocalValues(i.toStringAsFixed(precisionY)),
          (text) => Offset(left ? centerX - text.width - 8 : centerX + 8,
              y - text.height / 2));
    }
  }

  void _plotFunction(
    Canvas canvas,
    Size size,
    int index,
    double centerX,
    double centerY,
    double unit,
    Paint paint,
  ) {
    if (index >= samples.curves.length) return;
    final path = Path();
    var pen = false;
    double? lastY;
    for (final pt in samples.curves[index]) {
      final sy = centerY - pt.y * unit * yRatio;
      if (!pt.ok || sy < -size.height * 2 || sy > size.height * 3) {
        pen = false;
        lastY = null;
        continue;
      }
      if (lastY != null && (pt.y - lastY).abs() > 50 / (scale * yRatio)) {
        pen = false;
      }
      final sx = centerX + pt.x * unit;
      if (pen) {
        path.lineTo(sx, sy);
      } else {
        path.moveTo(sx, sy);
      }
      pen = true;
      lastY = pt.y;
    }
    canvas.drawPath(path, paint);
  }

  void _drawAreas(Canvas canvas, GraphShape shape, double centerX,
      double centerY, double unit, Color color) {
    if (shape.areas.isEmpty) return;
    final path = Path();
    for (final area in shape.areas) {
      path.addPolygon([
        for (final p in area)
          Offset(centerX + p.x * unit, centerY - p.y * unit * yRatio)
      ], true);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.22)
          // Between smooth edges of neighbours the paper would shine through.
          ..isAntiAlias = false);
  }

  void _drawShape(Canvas canvas, Size size, GraphShape shape, double centerX,
      double centerY, double unit, Paint paint, String? name) {
    Offset at(GraphPoint p) =>
        Offset(centerX + p.x * unit, centerY - p.y * unit * yRatio);
    if (shape.ticks.isNotEmpty) {
      final ticks = Path();
      for (final t in shape.ticks) {
        ticks.addPolygon([for (final p in t) at(p)], false);
      }
      canvas.drawPath(
          ticks,
          Paint()
            ..color = paint.color.withValues(alpha: 0.6)
            ..strokeWidth = 1.3
            ..style = PaintingStyle.stroke);
    }
    final path = Path();
    for (final line in shape.lines) {
      final points = [for (final p in line) at(p)];
      if (!shape.dashed) {
        path.addPolygon(points, false);
        continue;
      }
      // Seven pixels of line and five of nothing.
      var along = 0.0;
      path.moveTo(points.first.dx, points.first.dy);
      for (var i = 1; i < points.length; i++) {
        final from = points[i - 1], way = points[i] - from;
        final length = way.distance;
        if (length == 0 || length > 1e5) continue;
        for (var done = 0.0; done < length;) {
          final rest = along % 12;
          final step =
              math.min((rest < 7 ? 7 : 12) - rest + 1e-6, length - done);
          done += step;
          along += step;
          final to = from + way * (done / length);
          rest < 7 ? path.lineTo(to.dx, to.dy) : path.moveTo(to.dx, to.dy);
        }
      }
    }
    canvas.drawPath(path, paint);
    if (shape.arrow) {
      for (final line in shape.lines) {
        final tip = at(line.last), way = tip - at(line.first);
        if (way.distance < 1) continue;
        final back = way / way.distance * 12, side = Offset(-back.dy, back.dx) * 0.4;
        canvas.drawPath(
            Path()
              ..addPolygon([tip, tip - back + side, tip - back - side], true),
            Paint()..color = paint.color);
      }
    }

    final text =
        TextPainter(textDirection: TextDirection.ltr, textScaler: this.text);
    for (final p in shape.points) {
      final o = at(p);
      if (!(Offset.zero & size).contains(o)) continue;
      canvas.drawCircle(o, 5, Paint()..color = paint.color);
      if (shape.points.length > 12) continue;
      text.text = TextSpan(
          text: showLocalValues(
              '${name == null ? '' : '$name '}(${_plain(p.x)}, ${_plain(p.y)})'),
          style: TextStyle(
              color: ink,
              fontSize: 12,
              backgroundColor: paper.withValues(alpha: 0.7)));
      text.layout();
      text.paint(
          canvas,
          Offset(o.dx + 8 + text.width > size.width ? o.dx - text.width - 8 : o.dx + 8,
              o.dy < text.height + 8 ? o.dy + 6 : o.dy - text.height - 4));
    }
  }

  /// A coordinate as it was given: 3, not 3.00.
  String _plain(double v) {
    final digits = v.toStringAsPrecision(4);
    return digits.contains('e')
        ? digits
        : digits.contains('.')
            ? digits.replaceFirst(RegExp(r'\.?0+$'), '')
            : digits;
  }

  void _drawAnnotations(
    Canvas canvas,
    Size size,
    int index,
    double centerX,
    double centerY,
    double unit,
    Color color,
    List<Rect> labels,
  ) {
    if (index >= samples.markers.length) return;
    // Step 3: draw markers + labels.
    final fillPaint = Paint()..color = color;
    final outlinePaint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final tp = TextPainter(textDirection: TextDirection.ltr, textScaler: text);

    void drawMarker(double mx, double my, String label, bool shown) {
      final sx = centerX + mx * unit;
      final sy = centerY - my * unit * yRatio;
      if (sx < 0 || sx > size.width || sy < 0 || sy > size.height) return;

      // Quiet until somebody asks for it.
      if (!showAnnotations && !shown) {
        canvas.drawCircle(Offset(sx, sy), 3.5, Paint()..color = paper);
        canvas.drawCircle(
            Offset(sx, sy),
            3.5,
            Paint()
              ..color = ink.withValues(alpha: 0.6)
              ..strokeWidth = 1.5
              ..style = PaintingStyle.stroke);
        return;
      }
      canvas.drawCircle(Offset(sx, sy), 5, fillPaint);
      canvas.drawCircle(Offset(sx, sy), 5, outlinePaint);

      tp.text = TextSpan(
        text: label,
        style: TextStyle(
          color: ink,
          fontSize: shown ? 14 : 11,
          fontWeight: FontWeight.w600,
          backgroundColor: paper.withValues(alpha: 0.8),
        ),
      );
      tp.layout();
      // Position label above-right of the marker, with a small offset; flip
      // if it would clip the canvas edge.
      double lx = sx + 8;
      double ly = sy - tp.height - 8;
      if (lx + tp.width > size.width - 4) lx = sx - tp.width - 8;
      if (ly < 4) ly = sy + 8;
      // Two names on top of each other tell nothing.
      final place = Offset(lx, ly) & tp.size;
      if (!shown && labels.any(place.overlaps)) return;
      labels.add(place);
      tp.paint(canvas, Offset(lx, ly));
    }

    final markers = samples.markers[index];
    for (final marker in [
      for (final m in markers)
        if (m == named) m,
      for (final m in markers)
        if (m != named) m,
    ]) {
      final at =
          showLocalValues('(${_fmt(marker.x)}, ${_fmt(marker.y)})');
      drawMarker(
          marker.x,
          marker.y,
          marker.kind == 'min' || marker.kind == 'max'
              ? '${marker.kind} $at'
              : at,
          marker == named);
    }
  }

  /// As many digits as somebody can tell apart in this view, at least two
  /// behind the point: 2, 1.41, 0.0035.
  String _fmt(double v) {
    final neat = neatCoordinate(v, 0.02 / math.max(1, scale));
    return shortNumber(neat.abs() < 1e-9 ? 0 : neat);
  }

  /// Draw prepared geometry for the active non-cartesian plot. Math point (mx, my)
  /// maps to screen (centerX + mx*unit, centerY - my*unit).
  void _drawSpecialPlots(
    Canvas canvas,
    Size size,
    double centerX,
    double centerY,
    double unit,
  ) {
    if (plotMode == PlotMode.cartesian) return;
    final paint = Paint()
      ..color = specialColor
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    Offset toScreen(double mx, double my) =>
        Offset(centerX + mx * unit, centerY - my * unit * yRatio);

    void drawPolyline(List<PlotPt> poly) {
      final path = Path();
      var pen = false;
      for (final pt in poly) {
        if (!pt.ok) {
          pen = false;
          continue;
        }
        final o = toScreen(pt.x, pt.y);
        if (!pen) {
          path.moveTo(o.dx, o.dy);
          pen = true;
        } else {
          path.lineTo(o.dx, o.dy);
        }
      }
      canvas.drawPath(path, paint);
    }

    drawPolyline(samples.special);
    if (plotMode == PlotMode.vectorField) paint.strokeWidth = 1.5;
    for (final seg in samples.segments) {
      canvas.drawLine(
        toScreen(seg.x1, seg.y1),
        toScreen(seg.x2, seg.y2),
        paint,
      );
    }
  }

  Map<String, dynamic> sampleRequest(Size size, bool coarse) {
    final unit = 25 * scale;
    final cx = size.width / 2 + offset.dx;
    final cy = size.height / 2 + offset.dy;
    return {
      'functions': written ?? functions,
      'parameters': [for (final i in functionIndices) parameters[i] ?? const {}],
      'mode': plotMode.name,
      'width': size.width,
      'scale': scale,
      'yRatio': yRatio,
      'xMin': -cx / unit,
      'xMax': (size.width - cx) / unit,
      'yMin': (cy - size.height) / (unit * yRatio),
      'yMax': cy / (unit * yRatio),
      'coarse': coarse,
      'annotations': true,
      'parametricX': parametricX,
      'parametricY': parametricY,
      'tMin': tMin,
      'tMax': tMax,
      'polarR': polarR,
      'thetaMax': thetaMax,
      'implicitF': implicitF,
      'vfU': vfU,
      'vfV': vfV,
    };
  }

  @override
  bool shouldRepaint(covariant GraphPainter oldDelegate) {
    return oldDelegate.tracePoint != tracePoint ||
        oldDelegate.slope != slope ||
        oldDelegate.named != named ||
        oldDelegate.traced != traced ||
        !listEquals(oldDelegate.area, area) ||
        !identical(oldDelegate.samples, samples) ||
        oldDelegate.ink != ink ||
        oldDelegate.paper != paper ||
        oldDelegate.text != text ||
        oldDelegate.scale != scale ||
        oldDelegate.yRatio != yRatio ||
        oldDelegate.offset != offset ||
        oldDelegate.showAnnotations != showAnnotations ||
        !listEquals(oldDelegate.functions, functions) ||
        !listEquals(oldDelegate.written, written) ||
        !listEquals(oldDelegate.functionIndices, functionIndices) ||
        oldDelegate.plotMode != plotMode ||
        oldDelegate.parametricX != parametricX ||
        oldDelegate.parametricY != parametricY ||
        oldDelegate.polarR != polarR ||
        oldDelegate.thetaMax != thetaMax ||
        oldDelegate.tMin != tMin ||
        oldDelegate.tMax != tMax ||
        oldDelegate.implicitF != implicitF ||
        oldDelegate.vfU != vfU ||
        oldDelegate.vfV != vfV ||
        !_parametersEqual(oldDelegate.parameters, parameters);
  }

  static bool _parametersEqual(
    Map<int, Map<String, double>> a,
    Map<int, Map<String, double>> b,
  ) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      final va = a[key];
      final vb = b[key];
      if (vb == null || !mapEquals(va, vb)) return false;
    }
    return true;
  }
}

/// Compact one-line slider for a single function parameter. Range is
/// fixed at [-10, 10] for V1 — wide enough for typical textbook
/// parameters, narrow enough to feel responsive. The current value is
/// shown inline next to the name; tapping the value would open a
/// numeric input (deferred).
class _ParameterSlider extends StatelessWidget {
  final String name;
  final double value;
  final Color color;
  final ValueChanged<double> onChanged;
  final bool playing;
  final VoidCallback onPlay, onType;

  const _ParameterSlider({
    required this.name,
    required this.value,
    required this.color,
    required this.onChanged,
    required this.playing,
    required this.onPlay,
    required this.onType,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final end = _sliderEnd(value);
    return SizedBox(
      height: 36,
      child: Row(
        children: [
          IconButton(
            tooltip: playing ? t.graphPauseParameter(name) : t.graphPlayParameter(name),
            icon: Icon(playing ? Icons.pause : Icons.play_arrow, size: 20),
            color: color,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints.tightFor(width: 36, height: 36),
            onPressed: onPlay,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 12, maxWidth: 40),
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                activeTrackColor: color,
                thumbColor: color,
              ),
              child: Slider(
                value: value.clamp(-end, end),
                min: -end,
                max: end,
                // 0.1 at first: a slider for 2 and 2.5, not for 2.4837.
                divisions: 200,
                onChanged: (v) =>
                    onChanged(double.parse(v.toStringAsPrecision(6))),
              ),
            ),
          ),
          Tooltip(
            message: t.graphParameterValue(name),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: onType,
              child: Container(
                constraints: const BoxConstraints(minWidth: 44, minHeight: 36),
                alignment: Alignment.center,
                child: Text(showLocalValues(shortNumber(value, 4)),
                    style: const TextStyle(fontSize: 13)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ten, or as far as a typed value needs.
double _sliderEnd(double value) {
  var end = 10.0;
  while (end < value.abs()) {
    end *= 10;
  }
  return end;
}

/// Owns sampling, throttles gestures, and discards superseded completions.
/// Cached math coordinates remain usable while the viewport changes.
class _SampledGraph extends StatefulWidget {
  final GraphPainter painter;
  final bool interacting;
  final int? traceIndex;
  final GraphTool tool;

  /// The other curve of an area.
  final int? areaTo;
  final FocusNode traceFocus;
  final ValueNotifier<Set<int>> blank;

  /// Whether a point can be taken there.
  final bool Function(Offset) movable;
  const _SampledGraph(
      {super.key,
      required this.painter,
      this.tool = GraphTool.point,
      this.areaTo,
      required this.interacting,
      required this.traceFocus,
      required this.blank,
      required this.movable,
      this.traceIndex});
  @override
  State<_SampledGraph> createState() => _SampledGraphState();
}

class _SampledGraphState extends State<_SampledGraph> {
  FocusNode get _traceFocus => widget.traceFocus;
  int? _traceSample;

  /// Where the tangent touches, and the edges of the area. Null until then.
  double? _touch;
  (double, double)? _edges;
  bool _movesFirst = false;

  /// The special points under the mouse and under the last tap.
  GraphMarker? _near, _tapped;
  Offset? _down;
  bool _hand = false;
  GraphPainter? _painter;
  final _cache = <String, GraphSamples>{};
  GraphSamples _samples = const GraphSamples();
  String? _key;
  String? _contentKey;

  /// Slots and expressions of the curves in [_samples].
  List<int> _slots = const [];
  List<String> _expressions = const [];
  Timer? _timer;
  int _generation = 0;
  bool _busy = false;
  bool _running = false;
  Map<String, dynamic>? _latestRequest;
  bool _error = false;
  bool _noRealValues = false;

  @override
  void didUpdateWidget(covariant _SampledGraph oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.traceIndex != widget.traceIndex) {
      _traceSample = null;
      if (widget.traceIndex != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              TickerMode.valuesOf(context).enabled &&
              (ModalRoute.of(context)?.isCurrent ?? true)) {
            _traceFocus.requestFocus();
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _generation++;
    super.dispose();
  }

  /// Tells which slots are blank, and whether all of them are.
  bool _nothingIn(GraphSamples samples) {
    final blank = {
      for (var i = 0; i < samples.curves.length && i < _slots.length; i++)
        if (samples.isBlank(i)) _slots[i]
    };
    if (!setEquals(blank, widget.blank.value)) {
      // The names of the plots are being built, or are built already.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.blank.value = blank;
      });
    }
    return blank.isNotEmpty && blank.length == samples.curves.length;
  }

  void _schedule(Size size) {
    if (!TickerMode.valuesOf(context).enabled) {
      _timer?.cancel();
      _timer = null;
      _key = null;
      _busy = false;
      _generation++;
      return;
    }
    final request = widget.painter.sampleRequest(size, widget.interacting);
    final key = jsonEncode(request);
    if (key == _key) return;
    _key = key;
    final contentKey = jsonEncode([
      request['functions'],
      request['parameters'],
      request['mode'],
      request['parametricX'],
      request['parametricY'],
      request['polarR'],
      request['implicitF'],
      request['vfU'],
      request['vfV'],
    ]);
    if (_contentKey != contentKey) {
      final slots = widget.painter.functionIndices;
      final expressions = [
        for (final (i, f) in (request['functions'] as List).indexed)
          '$f ${(request['parameters'] as List)[i]}'
      ];
      // While a function is typed or a parameter moves, its curve stays until
      // the new one is there. A trace never reads from the old one.
      List<PlotPt> kept(int i) {
        final old = _slots.indexOf(slots[i]);
        return old >= 0 &&
                old < _samples.curves.length &&
                (widget.traceIndex == null ||
                    _expressions[old] == expressions[i])
            ? _samples.curves[old]
            : const [];
      }

      _samples = GraphSamples(
          curves: [for (var i = 0; i < slots.length; i++) kept(i)],
          shapes: [
            for (final slot in slots)
              switch (_slots.indexOf(slot)) {
                final old when old >= 0 && old < _samples.shapes.length =>
                  _samples.shapes[old],
                _ => const GraphShape(),
              }
          ]);
      _slots = slots;
      _expressions = expressions;
      _near = _tapped = null;
    }
    _contentKey = contentKey;
    ++_generation;
    _latestRequest = request;
    _error = false;
    _noRealValues = false;
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit;
      _samples = hit;
      _noRealValues = _nothingIn(hit);
      _busy = false;
      _timer?.cancel();
      _timer = null;
      return;
    }
    _busy = true;
    // Throttle rather than debounce: continuous drags still get coarse
    // updates. Only one job runs; edits during it replace the pending job.
    if (_timer == null && !_running) {
      _timer = Timer(
          Duration(milliseconds: widget.interacting ? 40 : 0), _runLatest);
    }
  }

  Future<void> _runLatest() async {
    _timer = null;
    if (!mounted || !_busy || _running) return;
    final generation = _generation;
    final key = _key!;
    final request = _latestRequest!;
    _running = true;
    try {
      var samples = await GraphSamplingService.graph(request);
      if (!mounted) return;
      _cache[key] = samples;
      // Points stay where they are while the view moves.
      if (request['coarse'] == true &&
          generation == _generation &&
          _samples.markers.length == samples.curves.length) {
        samples = samples.withMarkers(_samples.markers);
      }
      if (_cache.length > 8) _cache.remove(_cache.keys.first);
      if (generation == _generation) {
        setState(() {
          _samples = samples;
          _busy = false;
          _noRealValues = _nothingIn(samples);
        });
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(() {
          _busy = false;
          _error = true;
          _samples = const GraphSamples();
        });
      }
    } finally {
      _running = false;
      if (mounted && _busy && generation != _generation) {
        _timer = Timer(
            Duration(milliseconds: widget.interacting ? 40 : 0), _runLatest);
      }
    }
  }

  /// The picture on the screen as PNG, twice as fine, with the names of the
  /// curves.
  Future<Uint8List> image(TextDirection direction) async {
    final painter = _painter!, size = context.size!;
    const fine = 2.0;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(fine);
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(painter.paper, BlendMode.src);
    painter.paint(canvas, size);
    var top = 10.0;
    void line(String text, Color? color) {
      final label = TextPainter(
          text: TextSpan(
              text: text,
              style: TextStyle(
                  color: painter.ink,
                  fontSize: 14,
                  backgroundColor: painter.paper.withValues(alpha: 0.8))),
          textDirection: direction,
          textScaler: painter.text,
          maxLines: 1,
          ellipsis: '…')
        ..layout(maxWidth: math.max(40, size.width - 36));
      if (color != null) {
        canvas.drawCircle(
            Offset(16, top + label.height / 2), 5, Paint()..color = color);
      }
      label.paint(canvas, Offset(26, top));
      top += label.height + 4;
      label.dispose();
    }

    for (final (i, slot) in painter.functionIndices.indexed) {
      final read = GraphExpression.read(painter.functions[i]);
      final text = read
          .withValues(painter.parameters[slot] ?? const {});
      line(
          read.problem == null && read.isFunction
              ? 'Y${slot + 1} = ${text.text}'
              : painter.functions[i],
          painter.getColorForFunction(slot));
    }
    for (final text in _readout) {
      line(text, null);
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(
        (size.width * fine).ceil(), (size.height * fine).ceil());
    picture.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  List<String> _readout = const [];

  /// The curve [index] with its sliders, as a function.
  GraphCurve _curve(int index) => graphFunction(
      GraphExpression.read(
              (widget.painter.written ?? widget.painter.functions)[index])
          .withValues(
          widget.painter.parameters[widget.painter.functionIndices[index]] ??
              const {}));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          _schedule(size);
          final t = AppLocalizations.of(context);
          final view = widget.painter;
          final unit = 25 * view.scale;
          double xAt(double dx) => (dx - size.width / 2 - view.offset.dx) / unit;
          // Two and a half pixels are as near as a finger gets.
          double neat(double dx) => neatCoordinate(xAt(dx), 5 / unit);
          double pixelOf(double x) => x * unit + size.width / 2 + view.offset.dx;

          final tracing = widget.traceIndex != null &&
              widget.traceIndex! < _samples.curves.length;
          final points =
              tracing ? _samples.curves[widget.traceIndex!] : const <PlotPt>[];
          final index = points.isEmpty
              ? null
              : (_traceSample ?? traceSampleIndex(points, 0) ?? 0)
                  .clamp(0, points.length - 1);
          final tool = widget.tool;
          var trace = index == null ? null : points[index];
          double? slope;
          var area = const <(double, double, double)>[];
          final readout = <String>[];
          if (tracing && trace == null) readout.add(t.graphTraceWaiting);
          if (tracing && tool != GraphTool.point && trace != null) {
            final f = _curve(widget.traceIndex!);
            if (tool == GraphTool.tangent) {
              final x = _touch ??
                  neatCoordinate(trace.x, 5 / unit);
              final y = f(x);
              trace = (x: x, y: y ?? 0, ok: y != null && y.isFinite);
              final m = trace.ok ? slopeAt(f, x) : double.nan;
              readout.add('x = ${shortNumber(x)}, y = '
                  '${trace.ok ? shortNumber(trace.y) : t.graphUndefined}');
              readout.add('${t.graphSlope} = '
                  '${m.isFinite ? shortNumber(m) : t.graphUndefined}');
              if (m.isFinite) {
                slope = m;
                readout.add(lineText(m, x, trace.y));
              }
            } else {
              trace = null;
              final (a, b) = _edges ??
                  (neat(size.width * 0.5), neat(size.width * 0.75));
              final g = widget.areaTo == null ? null : _curve(widget.areaTo!);
              final (from, to) = (math.min(a, b), math.max(a, b));
              final found = areaBetween(f, g, from, to);
              readout.add('${shortNumber(from)} ≤ x ≤ ${shortNumber(to)}');
              if (found == null) {
                readout.add(t.graphAreaNone);
              } else {
                if (g == null) {
                  readout.add('∫ = ${shortNumber(found.integral)}');
                }
                // Below the axis the integral is negative, the area is not.
                if (g != null ||
                    (found.area - found.integral).abs() > 1e-9 * found.area) {
                  readout.add('${t.graphToolArea} = ${shortNumber(found.area)}');
                }
                area = [
                  for (var i = 0; i <= 200; i++)
                    if (from + (to - from) * i / 200 case final x)
                      (x, f(x) ?? 0, g?.call(x) ?? 0)
                ];
              }
            }
          } else if (trace != null) {
            readout.add('x = ${trace.x.toStringAsPrecision(6)}, y = '
                '${trace.ok ? trace.y.toStringAsPrecision(6) : t.graphUndefined}');
          }
          for (var i = 0; i < readout.length; i++) {
            readout[i] = showLocalValues(readout[i]);
          }
          _readout = readout;
          final painter = _painter = view.withSamples(_samples,
              tracePoint: trace,
              slope: slope,
              area: area,
              named: tracing ? null : _near ?? _tapped,
              traced: tracing ? widget.traceIndex : null);

          void locate(Offset local, {bool down = false}) {
            if (points.isEmpty) return;
            _traceFocus.requestFocus();
            final x = neat(local.dx);
            setState(() {
              switch (tool) {
                case GraphTool.point:
                  _traceSample = traceSampleIndex(points, xAt(local.dx));
                case GraphTool.tangent:
                  _touch = x;
                case GraphTool.area:
                  var (a, b) = _edges ??
                      (neat(size.width * 0.5), neat(size.width * 0.75));
                  if (down) {
                    // The nearer edge is taken; further away a new area begins.
                    final toA = (pixelOf(a) - local.dx).abs(),
                        toB = (pixelOf(b) - local.dx).abs();
                    _movesFirst = toA < toB;
                    if (math.min(toA, toB) > 28) {
                      _movesFirst = false;
                      a = b = x;
                    }
                  }
                  _edges = _movesFirst ? (x, b) : (a, x);
              }
            });
          }

          GraphMarker? markerAt(Offset local, double reach) {
            GraphMarker? best;
            var nearest = reach;
            for (final m in _samples.markers.expand((l) => l)) {
              final at = Offset(pixelOf(m.x),
                  size.height / 2 + view.offset.dy - m.y * unit * view.yRatio);
              final d = (at - local).distance;
              // Where curves meet is more than where one ends.
              if (d < nearest - (m.kind == 'cross' ? 0 : 0.5) ||
                  m.kind == 'cross' && d <= nearest) {
                best = m;
                nearest = d;
              }
            }
            return best;
          }

          return Stack(
            fit: StackFit.expand,
            children: [
              Focus(
                  includeSemantics: false,
                  focusNode: _traceFocus,
                  onKeyEvent: (_, event) {
                    if (event is KeyUpEvent || index == null) {
                      return KeyEventResult.ignored;
                    }
                    final delta =
                        event.logicalKey == LogicalKeyboardKey.arrowRight
                            ? 1
                            : event.logicalKey == LogicalKeyboardKey.arrowLeft
                                ? -1
                                : 0;
                    if (delta == 0) return KeyEventResult.ignored;
                    setState(() {
                      // One step more of what [neat] counts in.
                      double next(double x) =>
                          neatCoordinate(x, 5 / unit) +
                          delta * neatStep(5 / unit);
                      double step(double x) =>
                          neatCoordinate(next(x), 5 / unit);
                      switch (tool) {
                        case GraphTool.point:
                          _traceSample =
                              (index + delta).clamp(0, points.length - 1);
                        case GraphTool.tangent:
                          _touch = step(_touch ?? points[index].x);
                        case GraphTool.area:
                          final (a, b) = _edges ??
                              (neat(size.width * 0.5), neat(size.width * 0.75));
                          _edges =
                              _movesFirst ? (step(a), b) : (a, step(b));
                      }
                    });
                    return KeyEventResult.handled;
                  },
                  child: MouseRegion(
                      cursor: _hand
                          ? SystemMouseCursors.grab
                          : MouseCursor.defer,
                      onExit: (_) {
                        if (_near != null) setState(() => _near = null);
                      },
                      child: Listener(
                          onPointerHover: (e) {
                            final found = markerAt(e.localPosition, 10);
                            final hand = widget.movable(e.localPosition);
                            if (found != _near || hand != _hand) {
                              setState(() {
                                _near = found;
                                _hand = hand;
                              });
                            }
                          },
                          onPointerDown: (e) {
                            _down = e.localPosition;
                            if (tracing) locate(e.localPosition, down: true);
                          },
                          onPointerMove: tracing
                              ? (e) => locate(e.localPosition)
                              : null,
                          onPointerUp: (e) {
                            final from = _down;
                            _down = null;
                            if (tracing ||
                                from == null ||
                                (e.localPosition - from).distance > 8) {
                              return;
                            }
                            final found = markerAt(e.localPosition, 24);
                            if (found != _tapped) {
                              setState(() => _tapped = found);
                            }
                          },
                          child: RepaintBoundary(
                              child: CustomPaint(painter: painter))))),
              if (widget.traceIndex != null)
                Positioned(
                    top: 6,
                    left: 8,
                    child: IgnorePointer(
                        child: Material(
                            color: Theme.of(context)
                                .colorScheme
                                .surface
                                .withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 6),
                                child: Text(
                                    readout.isEmpty
                                        ? t.graphTraceWaiting
                                        : readout.join('\n'),
                                    key: const ValueKey(
                                        'graph-trace-readout')))))),
              if (_error || _noRealValues)
                Positioned(
                    bottom: 8,
                    left: 8,
                    right: 8,
                    child: Material(
                        color: Theme.of(context).colorScheme.surface,
                        child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(_error
                                      ? t.graphSamplingFailed
                                      : t.graphNoRealValues),
                                  if (_error)
                                    TextButton(
                                        onPressed: () => setState(() {
                                              _key = null;
                                              _error = false;
                                            }),
                                        child: Text(t.graphRetry)),
                                ])))),
              if (_busy)
                Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Semantics(
                        label: t.graphSampling,
                        child: ColoredBox(
                            color: Theme.of(context).colorScheme.primary,
                            child: const SizedBox(height: 2)))),
            ],
          );
        },
      );
}
