import '../widgets/field_border.dart';
import '../engine/calc/calc_convert.dart' show hasMeaning, mixesTimes;
import '../utils/maths_questions.dart';
import '../utils/spoken_math.dart';
import '../utils/written_names.dart';
import '../utils/logarithms.dart';
import '../engine/result_evidence.dart';
import '../engine/calc/calc_hint.dart';
import '../engine/calc/calc_library.dart';
import '../services/engine_dispatch.dart';
import '../services/integral_arguments.dart';
import '../services/linear_system_arguments.dart';
import '../widgets/result_evidence_badge.dart';
// lib/screens/calculator_screen.dart

import 'dart:math' as math;
import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';

// Engine imports
import '../engine/app_state.dart';
import '../engine/currency_evaluator.dart';
import '../engine/graph_expression.dart';
import '../engine/plot_request.dart';
import '../engine/calculator_engine.dart';
import '../engine/curve_questions.dart';
import '../engine/ode_question.dart';
import '../widgets/native_bridge_status_listenable.dart';
import '../engine/function_reference.dart';
import '../engine/inequality_solver.dart';
import '../engine/ocr_provider.dart';
import '../services/ocr_initialization.dart';
import '../engine/scan_cleanup.dart';
import '../widgets/ocr_capture_dialog.dart';
import 'package:image_picker/image_picker.dart';
import 'package:desktop_drop/desktop_drop.dart';

// Widget imports
import '../widgets/calculator_keypad.dart';
import '../widgets/function_reference_dialog.dart';
import '../widgets/history_help_modal.dart';
import '../widgets/history_row.dart';
import '../widgets/number_format_settings.dart';
import '../widgets/calculator_input_bar.dart';
import '../widgets/formula_form_dialog.dart';
import '../widgets/function_picker_dialogs.dart';
import '../widgets/progress_overlay.dart';
import '../widgets/steps_dialog.dart';
import '../widgets/calc_suggestions.dart';
import '../widgets/calculator_library_dialog.dart';
import '../widgets/result_format_bar.dart';
import '../widgets/worked_examples_dialog.dart';
import '../engine/step_engine.dart';
import '../engine/calc/calc_completion.dart';
import '../engine/calc/calc_evaluator.dart';
import '../engine/calc/calc_parser.dart' show CalcParser;
import '../engine/unit_expression.dart';
import '../engine/usual_units.dart';

// Utils imports
import '../services/engine_service.dart';
import '../services/calculator_history_file.dart';
import '../utils/input_notation.dart';
import '../utils/browser_focus.dart'
    if (dart.library.js_interop) '../utils/browser_focus_web.dart';
import '../utils/expression_editing.dart';
import '../utils/keyboard_input_handler.dart';
import '../utils/latex_conversion_utils.dart';
import '../utils/user_function_definition.dart';
import '../utils/number_separators.dart';
import '../utils/typed_units.dart';
import '../utils/written_dates.dart';
import '../utils/error_formatter.dart';
import '../utils/spelling.dart';
import '../utils/everyday_questions.dart' show readNumberList;
import '../utils/expression_preprocessing_utils.dart';
import '../utils/math_display_utils.dart';
import '../utils/share_link.dart';
import '../widgets/handwriting_input_dialog.dart';
import '../widgets/start_examples.dart';
import '../widgets/store_result_dialogs.dart';

// Other imports
import '../controllers/latex_controller.dart';
import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import '../main.dart' show appRouteObserver;
import '../screens/curve_analysis_input_screen.dart';
import '../screens/matrix_editor_screen.dart';

/// Verbose calculator-pipeline tracing. Gated by an
/// `--dart-define=CRISPMATH_VERBOSE=true` env so debug builds
/// stay quiet by default; flip it on (or temporarily edit this
/// to `true`) when investigating dispatch / preprocessing bugs.
const bool _kVerboseCalc =
    bool.fromEnvironment('CRISPMATH_VERBOSE', defaultValue: false);

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen(
      {super.key,
      this.onGoToGraphing,
      this.onGoToAnalysis,
      this.onOpenCommands,
      this.onTour,
      this.engineOpForTesting,
      this.historyFileOpenForTesting,
      this.webInputForTesting});

  /// Overrides whether the editor waits for a sign of use, as in a browser.
  @visibleForTesting
  final bool? webInputForTesting;

  /// Overrides the engine operation boundary in deterministic widget tests.
  @visibleForTesting
  final Future<ComputedResult> Function(EngineOp)? engineOpForTesting;

  /// Overrides the platform file chooser in deterministic widget tests.
  @visibleForTesting
  final Future<List<CalculationEntry>?> Function()? historyFileOpenForTesting;

  /// Optional: switch the main nav to the Graphing tab. Forwarded down
  /// to the VariableViewer's function-tile context menu.
  final VoidCallback? onGoToGraphing;

  /// Optional: switch the main nav to the Analysis hub.
  final VoidCallback? onGoToAnalysis;

  /// Optional: open the shell's command palette. Surfaced as the
  /// search affordance next to the history search so it no longer
  /// needs a full-width row above the tab body.
  final VoidCallback? onOpenCommands;

  /// Optional: shows the tour, offered while the calculator is empty.
  final VoidCallback? onTour;

  @override
  State<CalculatorScreen> createState() => CalculatorScreenState();
}

class CalculatorScreenState extends State<CalculatorScreen>
    with SingleTickerProviderStateMixin, RouteAware {
  // Covers the whole picker/confirmation/write flow, even if this screen is
  // disposed and recreated while the platform picker or a write is pending.
  static bool _historyImportInProgress = false;
  final AppState _appState = AppState();
  final CalculatorEngine _engine = CalculatorEngine();

  late TabController _tabController;
  final GlobalKey<CalculatorInputBarState> _inputBar = GlobalKey();

  /// Computers have a keyboard, so the on-screen keypad waits to be asked for.
  late bool _keypad = !typesOnKeyboard || _appState.calculatorKeypad;

  void _toggleKeypad() {
    setState(() => _keypad = !_keypad);
    _appState.setCalculatorKeypad(_keypad);
    _focusInput();
  }

  /// Tries an example from the empty calculator.
  void _useExample(String example) {
    insertExpression(example);
    _focusInput();
  }
  final LatexController _latexController = LatexController();
  final FocusNode _calculatorFocusNode = FocusNode(); // Dedicated focus node
  final FocusNode _editorFocusNode = FocusNode();
  late bool _asText = typesOnKeyboard && _appState.calculatorAsText;

  // A notifier, not screen state: the preview updates after every pause in
  // typing, and a screen-wide setState rebuilt the history list and keypad
  // on each keystroke.
  final ValueNotifier<String> _resultPreview = ValueNotifier('');
  ResultEvidence? _resultEvidence;
  bool _justCalculated = false;
  Completer<void>? _calculationPending;
  int _inputRevision = 0;
  int _submittedInputRevision = 0;
  String _lastInputText = '';
  bool _showLatexHistory = false; // History display toggle

  /// Watchdog-installed message for the progress overlay. Populated by
  /// `_runWithProgress` after the 300 ms threshold so quick
  /// evaluations don't flash the dialog.
  String _busyMessage = '';

  bool _historySearchOpen = false;
  bool _isDragging = false;
  Uint8List? _ocrDroppedImage;
  int _ocrImageWidth = 0;
  int _ocrImageHeight = 0;
  Rect? _ocrCurrentRegionBox;
  bool _isOcrProcessing = false;
  String _debouncedSearchQuery = '';
  Timer? _historySearchDebounce;
  Timer? _livePreviewDebounce;
  final TextEditingController _historySearchController =
      TextEditingController();
  // Dedicated focus node for the history search field. Without this the
  // calculator's top-level KeyboardListener (focusNode: _calculatorFocusNode)
  // wins the focus race and consumes keystrokes before the TextField can
  // see them, so typing into "Verlauf filtern" silently does nothing.
  final FocusNode _historySearchFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _latexController.addListener(_onInputChanged);
    _historySearchController.addListener(_onHistorySearchChanged);
    // Worked-examples V2: pull in any pre-filled expression that
    // arrived via AppState.requestInsertExpression (the dialog signals
    // here, MainScreen routes us, and we drain the slot on the next
    // listener fire).
    _appState.addListener(_consumePendingInsert);
    _shownAngleMode = _appState.angleMode;
    _appState.addListener(_onAngleModeChanged);
    SemanticsBinding.instance.addSemanticsEnabledListener(_wakeEditor);
    _releaseBrowserFocus = keepBrowserFocus(() => _editorFocusNode.hasFocus);
    // On web the WASM bridge loads asynchronously; repaint once it's ready
    // so availability-dependent chrome stays consistent. (History is a log
    // of past calculations and is intentionally not rewritten; new
    // calculations pick up the live bridge automatically.)
    nativeBridgeStatusListenable.addListener(_onBridgeStatusChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusInput();
      _consumePendingInsert();
    });
  }

  void _onBridgeStatusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Round 71: subscribe to the app-wide RouteObserver so we get a
    // didPopNext callback whenever a pushed route (dialog, module
    // screen, anything that puts a ModalRoute on top of us) pops
    // back. This is what restores hardware-keyboard focus to the
    // calculator without requiring the user to click a keypad
    // button or hit the "reset focus" recovery action.
    final route = ModalRoute.of(context);
    if (route != null) appRouteObserver.subscribe(this, route);
  }

  @override
  void didPopNext() {
    super.didPopNext();
    if (!mounted) return;
    // The route that was on top of us just popped — re-grab focus
    // for the hardware-keyboard listener.
    _focusInput();
  }

  void _onHistorySearchChanged() {
    _historySearchDebounce?.cancel();
    _historySearchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (!mounted) return;
      setState(() {
        _debouncedSearchQuery = _historySearchController.text;
      });
    });
  }

  void _consumePendingInsert() {
    final atCursor = _appState.pendingInsertAtCursor;
    final expr = _appState.consumePendingInsert();
    if (expr == null || !mounted) return;
    if (atCursor) {
      _insertSnippet(expr);
    } else {
      _latexController.clear();
      _latexController.insert(expr);
    }
    _focusInput();
  }

  /// Adds another form of [entry] as the newest result; what is being typed
  /// stays.
  void _convertResult(CalculationEntry entry, ResultFormat format) {
    _appState.addHistoryEntry(
        format.of(entry.ansValue), format.outcome.text,
        ansValue: format.outcome.raw, resultEvidence: format.outcome.evidence);
  }

  /// Draws the curves of [entry]; null if it has none.
  VoidCallback? _graphOf(CalculationEntry entry) {
    final curves =
        curvesOf(MathDisplayUtils.asText(entry.expression), entry.ansValue);
    // A graph is in radians and would not show the 30 of `sin(x) = 1/2`.
    final turned = (entry.angleMode ?? _appState.angleMode) !=
            CalcAngleMode.radians &&
        curves.any((c) => c.contains(RegExp('sin|cos|tan|cot|sec|csc')));
    return curves.isEmpty || turned
        ? null
        : () {
            if (_openCurves(curves, null, null)) return;
            _toast(context, AppLocalizations.of(context).allSlotsFull);
          };
  }

  String? _meantBy(CalculationEntry entry) =>
      correctedInput(entry.expression, entry.result,
          own: _appState.userFunctions.keys,
          decimalComma: _appState.resultStyle.decimalComma) ??
      otherDateMeant(MathDisplayUtils.asText(entry.expression)) ??
      pointedThousandsMeant(MathDisplayUtils.asText(entry.expression)) ??
      thousandsMeant(
          MathDisplayUtils.asText(entry.expression), entry.result) ??
      bytesMeant(MathDisplayUtils.asText(entry.expression)) ??
      rateMeant(MathDisplayUtils.asText(entry.expression), entry.result) ??
      _ownNameMeant(entry) ??
      realRootMeant(
          MathDisplayUtils.asText(entry.expression), entry.result) ??
      (entry.angleMode == CalcAngleMode.radians
          ? degreesMeant(MathDisplayUtils.asText(entry.expression))
          : null);

  /// `rent * 12` for `rnet * 12`, whose answer still has the word in it.
  String? _ownNameMeant(CalculationEntry entry) {
    final values = {
      ..._appState.calculatorVariables.keys,
      ..._appState.userFunctions.keys
    };
    if (values.isEmpty || EngineErrorFormatter.isStatus(entry.result)) {
      return null;
    }
    final text = MathDisplayUtils.asText(entry.expression);
    final words = RegExp(r'[\p{L}_][\p{L}\d_]*', unicode: true);
    final left = {for (final m in words.allMatches(entry.result)) m[0]!};
    return ownNameMeant(
        text,
        {
          for (final m in words.allMatches(text))
            if (left.contains(m[0]) && !hasMeaning(m[0]!)) m[0]!
        },
        values);
  }

  /// `Did you mean sqrt(9)?` under input with a misspelled name, or a sine of
  /// 30 radians.
  Widget _correction(
      BuildContext context, CalculationEntry entry, String meant) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Align(
          alignment: _atStart ? Alignment.centerLeft : Alignment.centerRight,
          child: Material(
            type: MaterialType.transparency,
            child: ActionChip(
              key: const ValueKey('did-you-mean'),
              label: Text(AppLocalizations.of(context).didYouMean(meant)),
              labelStyle: TextStyle(fontSize: 14, color: scheme.primary),
              side: BorderSide.none,
              backgroundColor: scheme.surfaceContainer,
              visualDensity: VisualDensity.compact,
              onPressed: () {
                _appState.removeHistoryEntry(entry);
                _latexController.setEditingValue(TextEditingValue(
                    text: meant,
                    selection: TextSelection.collapsed(offset: meant.length)));
                _calculate(meant);
              },
            ),
          ),
        ),
      ),
    );
  }

  final _suggestionKeys = SuggestionKeys();

  /// ` # note` behind the input that is being calculated.
  String _submittedNote = '';

  void _insertSnippet(String snippet) {
    // ` to hex` on an empty line is about the last result.
    if (_latexController.text.isEmpty &&
        RegExp(r'^[ !]').hasMatch(snippet) &&
        snippet != ' # ' &&
        _appState.history.isNotEmpty) {
      _latexController.insert('Ans');
    }
    _latexController.setEditingValue(insertSnippet(
        TextEditingValue(
            text: _latexController.text,
            selection: _latexController.selection),
        snippet));
  }

  @override
  void dispose() {
    _resultPreview.dispose();
    _previewOf.dispose();
    appRouteObserver.unsubscribe(this);
    _appState.removeListener(_consumePendingInsert);
    _appState.removeListener(_onAngleModeChanged);
    _problemDelay?.cancel();
    _inputProblem.dispose();
    nativeBridgeStatusListenable.removeListener(_onBridgeStatusChanged);
    _tabController.dispose();
    _latexController.removeListener(_onInputChanged);
    _latexController.dispose();
    _calculatorFocusNode.dispose();
    _editorFocusNode.dispose();
    SemanticsBinding.instance.removeSemanticsEnabledListener(_wakeEditor);
    _releaseBrowserFocus();
    _historySearchDebounce?.cancel();
    _livePreviewDebounce?.cancel();
    _historySearchController.dispose();
    _historySearchFocusNode.dispose();
    super.dispose();
  }

  /// OCR: pick image → run provider → show confirmation → insert.
  Future<void> _launchOcr(BuildContext context) async {
    await ensureOcrProviders();
    if (!context.mounted) return;
    var provider = OcrProviders.active;

    // Check if layout-aware OCR is available.
    final layoutProvider = OcrProviders.available
        .where((p) => p.name.contains('Layout'))
        .firstOrNull;

    // Show source picker: camera, gallery, or full document
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: Icon(Icons.camera_alt,
                semanticLabel: AppLocalizations.of(ctx).calcIconCamera),
            title: Text(AppLocalizations.of(ctx).calcOcrTakePhoto),
            subtitle: Text(AppLocalizations.of(ctx).calcOcrSingleFormula),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: Icon(Icons.photo_library,
                semanticLabel: AppLocalizations.of(ctx).calcIconPhotoLibrary),
            title: Text(AppLocalizations.of(ctx).calcOcrChooseFromGallery),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          if (layoutProvider != null)
            ListTile(
              leading: Icon(Icons.article_outlined,
                  semanticLabel: AppLocalizations.of(ctx).calcOcrDocumentPage),
              title: Text(AppLocalizations.of(ctx).calcOcrDocumentPage),
              subtitle:
                  Text(AppLocalizations.of(ctx).calcOcrDocumentPageSubtitle),
              onTap: () {
                provider = layoutProvider;
                Navigator.pop(ctx, ImageSource.gallery);
              },
            ),
        ]),
      ),
    );
    if (source == null || !mounted) return;

    // Pick image
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: source, maxWidth: 1024);
    if (picked == null || !mounted) return;

    final bytes = await picked.readAsBytes();

    final activeProvider = provider;
    if (activeProvider == null) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(AppLocalizations.of(context).calcOcrNoProviderConfiguredYet)),
      );
      return;
    }

    // Run OCR
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(AppLocalizations.of(context).calcOcrRecognizing),
          duration: const Duration(seconds: 1)),
    );

    // Try scan cleanup (deskew, crop, whiten) for camera photos.
    // Falls through to raw JPEG if cleanup fails or isn't available.
    final cleaned = await decodeAndCleanup(bytes);
    final Uint8List ocrBytes;
    final int imgWidth;
    final int imgHeight;
    if (cleaned != null) {
      ocrBytes = cleaned.pixels;
      imgWidth = cleaned.width;
      imgHeight = cleaned.height;
    } else {
      // Fallback: decode dimensions from header only.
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
        SnackBar(
            content: Text(AppLocalizations.of(context).calcOcrFailedClearer)),
      );
      return;
    }

    // Show confirmation dialog
    final expression = await showOcrCaptureDialog(context, result);
    if (expression == null || expression.isEmpty || !context.mounted) return;

    // Insert into the input field
    _latexController.clear();
    _latexController.insert(expression);
  }

  Future<void> _processDroppedFile(XFile file) async {
    await ensureOcrProviders();
    if (!mounted) return;
    final bytes = await file.readAsBytes();

    // Choose layout provider if available, otherwise active provider
    final layoutProvider = OcrProviders.available
        .where((p) => p.name.contains('Layout'))
        .firstOrNull;
    final provider = layoutProvider ?? OcrProviders.active;

    if (provider == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text(AppLocalizations.of(context).calcOcrNoProviderConfigured)),
      );
      return;
    }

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

    setState(() {
      _ocrDroppedImage = bytes; // original bytes for display
      _ocrImageWidth = imgWidth;
      _ocrImageHeight = imgHeight;
      _isOcrProcessing = true;
      _ocrCurrentRegionBox = null;
    });

    final result = await provider.recognize(ocrBytes, imgWidth, imgHeight,
        onProgress: (total, current, x1, y1, x2, y2) {
      if (mounted) {
        setState(() {
          _ocrCurrentRegionBox = Rect.fromLTRB(x1, y1, x2, y2);
        });
      }
    });

    if (!mounted) return;

    setState(() {
      _isOcrProcessing = false;
      _ocrDroppedImage = null;
    });

    if (result == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(AppLocalizations.of(context).calcOcrFailedClearer)),
      );
      return;
    }

    final expression = await showOcrCaptureDialog(context, result);
    if (expression == null || expression.isEmpty || !mounted) return;

    _latexController.clear();
    _latexController.insert(expression);
  }

  /// The keyboard goes to the text editor where there is one; otherwise this
  /// screen receives the keys for the math field.
  void _focusInput() =>
      (_typesText && _editorReady ? _editorFocusNode : _calculatorFocusNode)
          .requestFocus();

  late final void Function() _releaseBrowserFocus;

  bool get _typesText => typesOnKeyboard && _asText;

  /// In a browser Flutter decides with the first focused text field whether
  /// text fields work with a screen reader. Focusing one while the page still
  /// loads would come before the screen reader asks, and lock it out of every
  /// field. So the editor waits for a key, the mouse or the screen reader.
  late bool _editorReady = !(widget.webInputForTesting ?? kIsWeb) ||
      SemanticsBinding.instance.semanticsEnabled;

  void _wakeEditor() {
    if (_editorReady || !mounted) return;
    _editorReady = true;
    if (_typesText && _calculatorFocusNode.hasPrimaryFocus) _focusInput();
  }

  int _recalled = -1;
  String? _recalledText;
  String _draft = '';

  /// Puts an older (-1) or newer (1) calculation into the input. Past the
  /// newest one comes back what was being typed.
  void _recall(int direction) {
    final past = <String>[];
    for (final entry in _appState.history) {
      if (past.isEmpty || past.last != entry.expression) {
        past.add(entry.expression);
      }
    }
    final current = _latexController.text;
    if (_recalledText == null || current != _recalledText) {
      _recalled = -1;
      _draft = current;
    }
    final next = _recalled - direction;
    if (next < -1 || next >= past.length) return;
    _recalled = next;
    // `-5` from the history is no continuation of the last answer.
    _justCalculated = false;
    _suggestionKeys.quietly(() {
      _latexController.clear();
      _latexController.insert(next < 0 ? _draft : past[next]);
    });
    _recalledText = _latexController.text;
  }

  /// Allows parent widgets to request focus for the input field.
  void requestFocus() {
    _focusInput();
  }

  Future<void> _writeMath() async {
    final expr = await showHandwritingInputDialog(context);
    if (expr == null || expr.isEmpty || !mounted) return;
    _latexController.clear();
    _latexController.insert(expr);
  }

  void _openExamples() => showDialog<void>(
      context: context, builder: (_) => const WorkedExamplesDialog());

  /// Insert an expression from an external source (shared link, worked
  /// example, etc.) into the calculator input.
  void insertExpression(String expr) {
    _latexController.clear();
    _latexController.insert(expr);
  }

  /// Converts expression to LaTeX for history display.
  String _toLatex(String text) {
    return MathDisplayUtils.toHistoryDisplayLatex(text);
  }

  // Round 120: per-expression LaTeX *string* cache. The previous
  // version cached the `Math.tex` widget instance itself, which
  // triggered "Duplicate GlobalKey detected" whenever the same
  // expression appeared twice in the visible history tree —
  // flutter_math_fork's internal `Consumer<FlutterMathMode>` carries
  // a GlobalKey that can only be in one place at a time.
  //
  // Cache the *output of `_toLatex`* (the expensive regex
  // preprocessing) and build a fresh `Math.tex` widget on each
  // call. The widget's layout cost is non-trivial too but
  // unavoidable without the GlobalKey trap.
  static const int _kLatexCacheCap = 500;
  final Map<String, String> _latexCache = <String, String>{};

  Widget _renderCachedLatex(String expression) {
    var latex = _latexCache.remove(expression);
    latex ??= _toLatex(expression);
    _latexCache[expression] = latex; // re-insert at MRU position
    if (_latexCache.length > _kLatexCacheCap) {
      _latexCache.remove(_latexCache.keys.first);
    }
    // Isolate Math.tex rendering trees so blinking cursors and active inputs
    // don't force a repaint of complex history formulas.
    // A formula cannot wrap, so a long one scrolls.
    return RepaintBoundary(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: Math.tex(
          commaIsDecimal
              ? latex.replaceAll(RegExp(r'(?<=\d)\.(?=\d)'), '{,}')
              : latex,
          textStyle: _expressionStyle,
          onErrorFallback: (err) => Text(
            expression,
            style: _expressionStyle,
          ),
        ),
      ),
    );
  }

  /// Lines start at the left on a computer, where the text is typed too.
  bool get _atStart => typesOnKeyboard;

  TextStyle get _expressionStyle => TextStyle(
      fontSize: _atStart ? 17 : 20,
      color: Theme.of(context).colorScheme.onSurfaceVariant);

  Widget _buildExpressionDisplay(String expression) {
    if (_showLatexHistory && expression.isNotEmpty) {
      return _renderCachedLatex(expression);
    }
    // Where the input is drawn, what was entered keeps its look.
    if (!typesOnKeyboard && MathDisplayUtils.isDrawnInput(expression)) {
      return _renderCachedLatex(MathDisplayUtils.asText(expression));
    }
    return Text(
      showLocalNumbers(MathDisplayUtils.asText(expression)),
      style: _expressionStyle,
      textAlign: _atStart ? TextAlign.left : TextAlign.right,
    );
  }

  Widget _historyRow(BuildContext context, CalculationEntry entry) =>
      HistoryRow(
        key: ObjectKey(entry),
        entry: entry,
        expression: _buildExpressionDisplay(entry.expression),
        style: _appState.resultStyle,
        angleMode: _appState.angleMode,
        secondForm: _appState.secondResultForm,
        atStart: _atStart,
        onMenu: () => _showHistoryEntryMenu(context, entry),
        onHelp: () => _showHistoryHelpModal(context, entry),
        onUseExpression: () => _useOperand(splitNote(entry.expression).$1),
        onUseResult: _valueOf(entry) == null
            ? null
            : () => _useOperand(_valueOf(entry)!),
        onUseExact: _useOperand,
        onCopy: () => _copyResult(context, entry),
        onEdit: () => _editEntry(entry),
        onDelete: () => _deleteEntry(context, entry),
      );

  /// The value of [entry] as something to calculate with, at full precision.
  /// Null for messages, yes or no, and several solutions.
  static String? _valueOf(CalculationEntry entry) {
    final result = entry.result.trim();
    if (EngineErrorFormatter.isError(result) ||
        EngineErrorFormatter.isStatus(result) ||
        result == 'true' ||
        result == 'false') {
      return null;
    }
    // `0xFF` says more than 255.
    if (RegExp(r'^-?0[xbo][0-9A-F]+$').hasMatch(result)) return result;
    final value =
        ExpressionPreprocessingUtils.extractNumericFromSolveResult(
                entry.ansValue)
            .trim();
    return value.isEmpty || value.contains('=') ? null : value;
  }

  /// Puts a past expression or value at the cursor.
  void _useOperand(String operand) {
    // `-5` from the history is no continuation of the last answer.
    _justCalculated = false;
    _suggestionKeys.quietly(() => _latexController.setEditingValue(
        insertOperand(
            TextEditingValue(
                text: _latexController.text,
                selection: _latexController.selection),
            _latexController.plainText
                ? plainInsertion(operand, operand.length).text
                : operand)));
    _focusInput();
  }

  void _editEntry(CalculationEntry entry) {
    _justCalculated = false;
    _suggestionKeys.quietly(() {
      _latexController.clear();
      _latexController.insert(entry.expression);
    });
    _focusInput();
  }

  Future<void> _copyResult(BuildContext context, CalculationEntry entry) async {
    final t = AppLocalizations.of(context);
    await Clipboard.setData(
        ClipboardData(text: _appState.resultStyle.copy(entry.result)));
    if (!context.mounted) return;
    _toast(context, t.historyEntryCopied);
    _focusInput();
  }

  void _deleteEntry(BuildContext context, CalculationEntry entry) {
    final t = AppLocalizations.of(context);
    final index = _appState.removeHistoryEntry(entry);
    _focusInput();
    if (index < 0) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(t.historyEntryDeleted),
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(
            label: t.undo,
            onPressed: () => _appState.restoreHistoryEntry(index, entry)),
      ));
  }

  /// Called whenever the input text changes.
  /// The value of the input, or of a part of it, or why it can have none.
  Future<({String text, String problem})> _computeLivePreviewAsync(
      {String? of}) async {
    const nothing = (text: "", problem: "");
    ({String text, String problem}) shown(String text) =>
        (text: text, problem: "");
    ({String text, String problem}) wrong(String error, {required bool ours}) =>
        (
          text: "",
          problem: problemWhileTyping(_latexController.text,
              _latexController.selection.extentOffset, error,
              ours: ours)
        );
    final (input, _) = splitNote(of ?? _latexController.text);
    if (input.isEmpty) return nothing;
    final numbers = _numbersOf(input);
    if (numbers.problem case final String problem) {
      return wrong('Error: $problem', ours: true);
    }
    if (_plotRequest(numbers.text) != null) return nothing;
    // `2,5 * 1,3`, as the calculator reads it
    final text = CalcParser.decimalCommas(
        _readNotation(closeBrackets(numbers.text)));
    // `triangle 3 4 5` has been answered in words.
    if (RegExp(r'^\s*"([^"]*)"\s*$').firstMatch(text) case final words?) {
      return words[1]!.startsWith('Error')
          ? wrong(words[1]!, ours: true)
          : shown(words[1]!);
    }
    // `extrema(…)` takes a search, which is for the finished input.
    if (readCurveCall(text.trim(), (_) => 'x') != null) return nothing;
    // `5 km to` still waits for its unit and is no product with a name "to".
    if (RegExp(r'(?:\s(?:to|as)|->|→)\s*$').hasMatch(text)) return nothing;
    try {
      // Same LaTeX → engine syntax conversion as _calculate; the raw field
      // text (`2\cdot 3`, `\frac{1}{2}`) does not parse, so without it the
      // preview stayed empty for nearly every expression.
      final expr = readLogarithms(LatexConversionUtils.fromLatex(text));
      // Assignments / definitions (`x = 3`, `f(x) = …`) only make sense on
      // submit; previewing them printed a misleading parse error.
      if (RegExp(r'(?<![<>=!])=(?!=)').hasMatch(expr)) return nothing;
      final source =
          ExpressionPreprocessingUtils.substituteAns(expr, _appState);
      // `2 A` and `A + A` with a matrix behind the name are no algebra.
      final put = ExpressionPreprocessingUtils.substituteVariables(source, _appState);
      if (put != source && put.contains('Matrix(')) {
        if (put.length > 400) return nothing;
        final result = _engine.evaluate(
            ExpressionPreprocessingUtils.preprocessNativeExpression(
                ExpressionPreprocessingUtils.preprocessExpression(put, _appState)));
        return result.startsWith('Error')
            ? wrong(result, ours: true)
            : shown(matrixInLine(result));
      }
      if (_engine.tryEvaluatePrecisionCall(source) == null) {
        final unit = mixesTimes(source)
            ? null
            : UnitExpressionEvaluator.tryEvaluate(source);
        if (unit != null && !unit.startsWith('Error')) {
          return shown(inUsualUnit(source, unit));
        }
        // A random draw would differ from the submitted one.
        if (text.contains('rand')) return nothing;
        final extended = _evaluateExtended(text, maxSteps: 20000);
        if (extended != null) {
          return extended.isError
              ? wrong(extended.text, ours: true)
              : shown(_inUsualUnit(text, extended.text));
        }
      }
      // The preview runs on the UI thread between keystrokes. Work the
      // submit path would offload (integrate, factor, matrices, long
      // input, big factorials) would freeze typing here, so it is only
      // computed on submit.
      if (EngineService.shouldRunAsync(source) ||
          numbersSideBySide(text) != null ||
          _unknownWords(text).isNotEmpty) {
        return nothing;
      }
      final result = ExpressionPreprocessingUtils.normalizeBooleanResult(
          ExpressionPreprocessingUtils.normalizeComplexResult(
              _engine.evaluate(readImaginary(source,
                  known: _appState.calculatorVariables.keys.toSet()))));
      // A half-typed expression (`2*`) is normal while typing: show nothing
      // rather than "= Error: …" under the field.
      return result.startsWith('Error')
          ? wrong(result, ours: false)
          : shown(result);
    } catch (_) {
      return nothing;
    }
  }

  void _onInputChanged() {
    if (_lastInputText != _latexController.text) {
      _lastInputText = _latexController.text;
      _inputRevision++;
    }
    _traceInput('math-changed');
    if (_justCalculated && _latexController.text.isNotEmpty) {
      final currentInput = _latexController.text.trim();

      final isLatexOperator = currentInput.startsWith(r'\cdot') ||
          currentInput.startsWith(r'\times') ||
          currentInput.startsWith(r'\div');

      // `-7 + 2`, pasted as a whole, begins with a sign.
      final signed = currentInput.length > 1 && RegExp('^[-+−]').hasMatch(currentInput);

      if ((currentInput.isNotEmpty && !signed && !currentInput.startsWith('\\') &&
              _isOperator(currentInput[0])) ||
          isLatexOperator) {
        _latexController.removeListener(_onInputChanged);
        _latexController.clear();
        _latexController.insert('Ans$currentInput');
        _lastInputText = _latexController.text;
        _latexController.addListener(_onInputChanged);

        setState(() => _justCalculated = false);
        return;
      }

      setState(() => _justCalculated = false);
    }

    _scheduleLivePreview();
  }

  void _scheduleLivePreview() {
    _livePreviewDebounce?.cancel();
    _problemDelay?.cancel();
    _inputProblem.value = '';
    _livePreviewDebounce = Timer(const Duration(milliseconds: 150), () async {
      final revision = _inputRevision;
      final part = _selectedPart();
      if (part != null) {
        final preview = await _computeLivePreviewAsync(of: part);
        if (!mounted || revision != _inputRevision || part != _selectedPart()) {
          return;
        }
        if (preview.text.isNotEmpty && preview.text != part) {
          _previewOf.value = part;
          _resultPreview.value = preview.text;
          return;
        }
      }
      final preview = await _computeLivePreviewAsync();
      // Drop a preview for text that has since been edited.
      if (!mounted || revision != _inputRevision) return;
      _previewOf.value = '';
      _resultPreview.value = preview.text;
      if (preview.problem.isEmpty) return;
      // A mistake is only worth a word once typing has paused.
      _problemDelay = Timer(const Duration(milliseconds: 850), () {
        if (mounted && revision == _inputRevision) {
          _inputProblem.value = preview.problem;
        }
      });
    });
  }

  /// What is selected in the text editor, if it can stand alone: not half a
  /// number or name, and with all its brackets.
  String? _selectedPart() {
    final text = _latexController.text;
    final selection = _latexController.selection;
    if (!selection.isValid ||
        selection.isCollapsed ||
        selection.end > text.length) {
      return null;
    }
    final part = selection.textInside(text).trim();
    final word = RegExp(r'[\p{L}\p{N}_.]', unicode: true);
    bool splits(int at) =>
        at > 0 &&
        at < text.length &&
        word.hasMatch(text[at - 1]) &&
        word.hasMatch(text[at]);
    return part.isEmpty ||
            part == text.trim() ||
            splits(selection.start) ||
            splits(selection.end) ||
            missingBrackets(part) != ''
        ? null
        : part;
  }

  /// The selected part [_resultPreview] is the value of, or empty.
  final ValueNotifier<String> _previewOf = ValueNotifier('');

  Timer? _problemDelay;
  final ValueNotifier<String> _inputProblem = ValueNotifier('');

  late CalcAngleMode _shownAngleMode;
  void _onAngleModeChanged() {
    if (_shownAngleMode == _appState.angleMode || !mounted) return;
    setState(() => _shownAngleMode = _appState.angleMode);
    _scheduleLivePreview();
  }

  /// Recover from a stuck HardwareKeyboard state. Hot reload, a brief
  /// volume disconnect (the project lives on an external SSD), or just
  /// abruptly killing the app while a key was held leaves Flutter's
  /// HardwareKeyboard with stale `_pressedKeys` entries — those then
  /// trip an `assert(...)` inside `handleKeyEvent` that fires BEFORE
  /// dispatch in debug mode, so the keyboard becomes unresponsive.
  ///
  /// Strategy: enumerate every key the framework thinks is held via the
  /// public `physicalKeysPressed` / `logicalKeysPressed` views, then
  /// hand-craft a synthetic `KeyUpEvent` for each and feed it back
  /// through `handleKeyEvent`. The framework removes the entry from its
  /// internal map without firing the assertion (KeyUp on a held key is
  /// expected, KeyDown on a held key is the bug). Crucially this does
  /// NOT clear the framework's registered handlers — TextFields and the
  /// FocusManager's global handler keep working.
  Future<void> _resetFocus() async {
    final hw = HardwareKeyboard.instance;

    // Pair physical → logical from the public sets; for unmatched
    // physicals, fall back to LogicalKeyboardKey.unidentified — what
    // matters for clearing is the physicalKey, since that's the map's
    // key.
    final stalePhysical = hw.physicalKeysPressed.toList();
    final logicals = hw.logicalKeysPressed.toList();
    for (var i = 0; i < stalePhysical.length; i++) {
      final phys = stalePhysical[i];
      final log =
          i < logicals.length ? logicals[i] : LogicalKeyboardKey.unidentified;
      try {
        hw.handleKeyEvent(KeyUpEvent(
          physicalKey: phys,
          logicalKey: log,
          timeStamp: Duration.zero,
        ));
      } catch (_) {
        // ignore — keep clearing the rest
      }
    }

    // Belt-and-suspenders: ask the engine for actually-pressed keys.
    try {
      await hw.syncKeyboardState();
    } catch (_) {}

    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusInput();
    });
  }

  /// The last key used here, which must not also move the focus or be typed
  /// by the browser.
  KeyEvent? _consumedEvent;

  /// Leaving the editor and coming back makes Flutter fetch the browser's
  /// focus again, but only if a frame is drawn in between. Releasing a key
  /// that was only tapped comes before that frame.
  bool _fetchingFocus = false;

  void _fetchBrowserFocus() {
    if (_fetchingFocus) return;
    _fetchingFocus = true;
    _calculatorFocusNode.requestFocus();
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _fetchingFocus = false;
        if (mounted && _calculatorFocusNode.hasPrimaryFocus) _focusInput();
      })
      ..ensureVisualUpdate();
  }

  bool _handleKeyboardInput(KeyEvent event) {
    KeyboardInputHandler.debugKeyboardInput(event);

    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _traceInput(event is KeyDownEvent
          ? 'keyboard-enter-down'
          : 'keyboard-enter-other');
    }

    // If another widget (e.g. the history-search TextField) has primary
    // focus, the user is typing INTO that widget — let the event pass
    // through. The top-level KeyboardListener still fires here because
    // it sits on the focus ancestor chain, but we mustn't divert the
    // event into the LaTeX input.
    final primary = FocusManager.instance.primaryFocus;
    if (event.logicalKey == LogicalKeyboardKey.f1 &&
        event is KeyDownEvent &&
        (primary == _calculatorFocusNode || primary == _editorFocusNode)) {
      _openInputHelp();
      return true;
    }
    if (primary != null && primary != _calculatorFocusNode) {
      return false;
    }

    if (_suggestionKeys.handle(event)) {
      _consumedEvent = event;
      return true;
    }
    if (_typesText && event.logicalKey != LogicalKeyboardKey.tab) {
      // The first key arrives here. Consumed, or the browser would type it
      // into the editor a second time.
      _wakeEditor();
      if (!_fetchingFocus) _focusInput();
      final used = _editMathField(event);
      if (used) _consumedEvent = event;
      return used;
    }
    return _editMathField(event);
  }

  /// Help for the function, unit or constant at the cursor, or the whole
  /// library.
  void _openInputHelp() {
    final topic = helpTopicAt(
        _latexController.text, _latexController.selection.extentOffset);
    final reference = FunctionReferences.all
        .where((f) => f.id.toLowerCase() == topic?.toLowerCase())
        .firstOrNull;
    // The library also knows the units and constants. A name neither has
    // would only show an empty list.
    final known = topic != null && searchCalcLibrary(topic).isNotEmpty;
    showDialog<void>(
      context: context,
      builder: (_) => reference != null
          ? FunctionReferenceDialog(initialSearch: reference.id)
          : CalculatorLibraryDialog(
              initialSearch: known ? topic : '', onInsert: _insertSnippet),
    ).then((_) {
      if (mounted) _focusInput();
    });
  }

  bool _editMathField(KeyEvent event) {

    // Handle Enter key specifically to prevent tab switching
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) {
        _onButtonPressed("EXE");
        return true; // Consume the event to prevent tab switching
      }
    }

    if (event is! KeyUpEvent) {
      switch (event.logicalKey) {
        case LogicalKeyboardKey.arrowUp:
          _recall(-1);
          return true;
        case LogicalKeyboardKey.arrowDown:
          _recall(1);
          return true;
        case LogicalKeyboardKey.home:
          _latexController.moveToStart();
          return true;
        case LogicalKeyboardKey.end:
          _latexController.moveToEnd();
          return true;
        case LogicalKeyboardKey.delete:
          _latexController.delete();
          return true;
      }
    }

    return KeyboardInputHandler.handleKeyboardInput(
      event,
      (text) => _latexController.insert(text),
      () => _latexController.backspace(),
      () => _latexController.clear(),
      () => _onButtonPressed("EXE"),
      (amount) => _latexController.moveCursor(amount),
      percent: '%',
      powerAsBraces: !_typesText,
    );
  }

  /// What a dialog has put together, or null if it was cancelled.
  void _insertFormula(String? latex) {
    if (latex != null) {
      _latexController.insert(_latexController.plainText
          ? latex
          : FunctionPickerDialogs.withBraces(latex));
    }
    _focusInput();
  }

  /// Stores the newest result, unrounded, as a variable.
  Future<void> _storeLastResult() async {
    if (_appState.history.isEmpty) return;
    final saved = await StoreResultDialogs.promptStoreAsVariable(
        context: context, value: _appState.history.first.ansValue);
    if (saved != null && mounted) {
      _toast(context, AppLocalizations.of(context).storeSavedAs(saved));
    }
    _focusInput();
  }

  void _onButtonPressed(String value) async {
    // Ensure focus stays on calculator
    _focusInput();

    if (_justCalculated && _isOperator(value) && _appState.history.isNotEmpty) {
      _latexController.insert('Ans');
    }

    switch (value) {
      case 'C':
        _latexController.clear();
        setState(() {
          _justCalculated = false;
        });
        break;

      case '⌫':
        _latexController.backspace();
        break;

      case 'EXE':
        if (_latexController.text.isNotEmpty) {
          await _calculate(_latexController.text);
        }
        break;

      case '◀':
        _latexController.moveCursor(-1);
        break;

      case '▶':
        _latexController.moveCursor(1);
        break;

      // --- LaTeX Template Insertions ---
      // `/` keypad button is now plain division to match keyboard
      // behavior. Earlier it inserted a `\frac{}{}` template which
      // produced confusing two-step "fill the numerator, then move
      // cursor to denominator" UX — users would type `2 / 4` and get
      // `2\frac{4}{}` (empty denominator → parse error). Fractions are
      // still available via the explicit `frac` keypad button below.
      case '/':
        _latexController.insert('/');
        break;
      case 'frac':
        _latexController.insert(r'\frac{}{}', cursorOffsetFromEnd: -3);
        break;

      case 'sqrt':
        _latexController.insert(r'\sqrt{}', cursorOffsetFromEnd: -1);
        break;

      case 'sin':
        _latexController.insert(r'\sin()', cursorOffsetFromEnd: -1);
        break;

      case 'cos':
        _latexController.insert(r'\cos()', cursorOffsetFromEnd: -1);
        break;

      case 'tan':
        _latexController.insert(r'\tan()', cursorOffsetFromEnd: -1);
        break;

      case 'ln':
        _latexController.insert(r'\ln()', cursorOffsetFromEnd: -1);
        break;

      case 'log':
        _latexController.insert(r'\log()', cursorOffsetFromEnd: -1);
        break;

      case 'abs':
        _latexController.insert(r'abs()', cursorOffsetFromEnd: -1);
        break;

      case 'asin':
        _latexController.insert(r'\arcsin()', cursorOffsetFromEnd: -1);
        break;

      case 'acos':
        _latexController.insert(r'\arccos()', cursorOffsetFromEnd: -1);
        break;

      case 'atan':
        _latexController.insert(r'\arctan()', cursorOffsetFromEnd: -1);
        break;

      case 'sinh':
        _latexController.insert(r'\sinh()', cursorOffsetFromEnd: -1);
        break;

      case 'cosh':
        _latexController.insert(r'\cosh()', cursorOffsetFromEnd: -1);
        break;

      case 'tanh':
        _latexController.insert(r'\tanh()', cursorOffsetFromEnd: -1);
        break;

      case '^':
        _latexController.insert(r'^{}', cursorOffsetFromEnd: -1);
        break;

      case '_':
        _latexController.insert(r'_{}', cursorOffsetFromEnd: -1);
        break;

      case 'π':
        _latexController.insert(r'\pi');
        break;

      case 'e':
        _latexController.insert('E');
        break;

      case 'γ':
        _latexController.insert('EulerGamma');
        break;

      case 'solve':
        _latexController.insert('solve()', cursorOffsetFromEnd: -1);
        break;

      case 'solve⌄':
        await _showSolveSteps();
        break;

      case 'factor':
        _latexController.insert('factor()', cursorOffsetFromEnd: -1);
        break;

      case 'expand':
        _latexController.insert('expand()', cursorOffsetFromEnd: -1);
        break;

      case 'simplify':
        _latexController.insert('simplify()', cursorOffsetFromEnd: -1);
        break;

      case 'd/dx':
        // `\bigg( … \bigg)` — sized delimiter big enough to
        // match a numerator-over-denominator `\frac`. `\Big( … \Big)`
        // was visibly shorter than the fraction. The `l`/`r`
        // ("left"/"right") variants aren't recognized by
        // flutter_math_fork (parses `\biggl` as `\bigg` + literal
        // `l`); `\left( … \right)` would auto-scale but refuses
        // empty contents.
        _latexController.insert(r'\frac{d}{dx}\bigg(\bigg)',
            cursorOffsetFromEnd: -6);
        break;

      case 'd/dx⌄':
        await _showDifferentiationSteps();
        break;

      case 'gcd':
        _latexController.insert('gcd(,)', cursorOffsetFromEnd: -2);
        break;

      case 'lcm':
        _latexController.insert('lcm(,)', cursorOffsetFromEnd: -2);
        break;

      case '∫':
        _insertFormula(await FunctionPickerDialogs.showIntegralDialog(context));
        break;

      case '∫⌄':
        await _showIntegrationSteps();
        break;

      case 'ⁿ√x':
        _insertFormula(await FunctionPickerDialogs.showNthRootDialog(context));
        break;

      case 'lim':
        _insertFormula(await FunctionPickerDialogs.showLimitDialog(context));
        break;

      case 'matrix':
        // A matrix that is all there is gets edited, not a second one added.
        final cells = parseMatrixText(_latexController.text);
        final result = await Navigator.of(context).push<String>(
          MaterialPageRoute(
              builder: (context) => MatrixEditorScreen(initial: cells)),
        );
        if (result != null) {
          if (cells != null) _latexController.clear();
          _latexController.insert(result);
        }
        _focusInput();
        break;

      case 'f(x)':
        final call =
            await FunctionPickerDialogs.showFunctionPicker(context, _appState);
        if (call != null) _insertSnippet(call);
        _focusInput();
        break;

      case 'Ans':
        _latexController.insert('Ans');
        break;

      case 'to':
        _insertSnippet(' ${AppLocalizations.of(context).keypadFace('to')} |');
        break;

      case 'units':
        await showDialog<void>(
            context: context,
            builder: (_) => CalculatorLibraryDialog(
                initialKind: LibraryKind.units, onInsert: _insertSnippet));
        break;

      // === Advanced Mathematical Functions ===

      case 'gamma':
        _latexController.insert(r'\Gamma()', cursorOffsetFromEnd: -1);
        break;

      case '!':
        _latexController.insert('!');
        break;

      case '∞':
        _latexController.insert(r'\infty');
        break;

      // Functions that take one value or a list.
      case 'round' || 'floor' || 'ceil' || 'mean' || 'median' || 'stdev' ||
            'var' || 'invNorm' || 'cot' || 'log2' || 'cbrt':
        _latexController.insert('$value()', cursorOffsetFromEnd: -1);
        break;
      case 'nCr' || 'nPr' || 'randint' || 'normalcdf':
        _latexController.insert('$value(, )', cursorOffsetFromEnd: -3);
        break;
      case 'binompdf' || 'binomcdf':
        _latexController.insert('$value(, , )', cursorOffsetFromEnd: -5);
        break;
      case 'rand':
        _latexController.insert('rand()');
        break;

      case 'fib':
        _latexController.insert('fib()', cursorOffsetFromEnd: -1);
        break;

      case 'prime':
        _latexController.insert('isprime()', cursorOffsetFromEnd: -1);
        break;

      // === Round 92 (P6): precision-arc + number-theory templates ===

      case 'π(N)':
        _latexController.insert('pi()', cursorOffsetFromEnd: -1);
        break;

      case 'e(N)':
        _latexController.insert('e()', cursorOffsetFromEnd: -1);
        break;

      case 'γ(N)':
        _latexController.insert('EulerGamma()', cursorOffsetFromEnd: -1);
        break;

      case '√(2,N)':
        // sqrt(2, N) — the precision pre-pass recognizes the
        // two-arg form; one-arg sqrt() falls through to SymEngine.
        _latexController.insert('sqrt(2, )', cursorOffsetFromEnd: -1);
        break;

      case 'nextprime':
        _latexController.insert('nextprime()', cursorOffsetFromEnd: -1);
        break;

      case 'prevprime':
        _latexController.insert('prevprime()', cursorOffsetFromEnd: -1);
        break;

      case 'factorint':
        _latexController.insert('factorint()', cursorOffsetFromEnd: -1);
        break;

      // Round 4 (precision arc): modular arithmetic + multiplicative
      // number theory. Cursor lands inside the parens; comma-separated
      // args are typed by the user.
      case 'divisors':
        _latexController.insert('divisors()', cursorOffsetFromEnd: -1);
        break;

      case 'totient':
        _latexController.insert('totient()', cursorOffsetFromEnd: -1);
        break;

      case 'modpow':
        _latexController.insert('modpow()', cursorOffsetFromEnd: -1);
        break;

      case 'modinv':
        _latexController.insert('modinv()', cursorOffsetFromEnd: -1);
        break;

      case 'jacobi':
        _latexController.insert('jacobi()', cursorOffsetFromEnd: -1);
        break;

      // Group B (precision arc): continued fractions.
      case 'cfrac':
        _latexController.insert('cfrac()', cursorOffsetFromEnd: -1);
        break;

      case 'convergent':
        _latexController.insert('convergent()', cursorOffsetFromEnd: -1);
        break;

      // Group B (precision arc): polynomial arithmetic.
      case 'polygcd':
        _latexController.insert('polygcd()', cursorOffsetFromEnd: -1);
        break;

      case 'polyresultant':
        _latexController.insert('polyresultant()', cursorOffsetFromEnd: -1);
        break;

      case 'polydiv':
        _latexController.insert('polydiv()', cursorOffsetFromEnd: -1);
        break;

      case 'polydiscriminant':
        _latexController.insert('polydiscriminant()', cursorOffsetFromEnd: -1);
        break;

      case 'polyfactor':
        _latexController.insert('polyfactor(, mod=)', cursorOffsetFromEnd: -6);
        break;

      // Special functions (SymEngine + MPFR via basic_evalf).
      case 'zeta':
        _latexController.insert('zeta()', cursorOffsetFromEnd: -1);
        break;

      case 'erf':
        _latexController.insert('erf()', cursorOffsetFromEnd: -1);
        break;

      case 'lambertw':
        _latexController.insert('lambertw()', cursorOffsetFromEnd: -1);
        break;

      case 'beta':
        _latexController.insert('beta()', cursorOffsetFromEnd: -1);
        break;

      case 'evalf':
        _latexController.insert('evalf(, )', cursorOffsetFromEnd: -3);
        break;

      case 'cevalf':
        _latexController.insert('cevalf(, )', cursorOffsetFromEnd: -3);
        break;
      case 'besselj':
        _latexController.insert('besselj(, )', cursorOffsetFromEnd: -3);
        break;

      case 'bessely':
        _latexController.insert('bessely(, )', cursorOffsetFromEnd: -3);
        break;

      case 'mod':
        _latexController.insert(' \\bmod ', cursorOffsetFromEnd: 0);
        break;

      // === Matrix Operations ===

      case 'det':
        _latexController.insert('det()', cursorOffsetFromEnd: -1);
        break;

      case 'inv':
        _latexController.insert('inv()', cursorOffsetFromEnd: -1);
        break;

      case 'transpose':
        _latexController.insert('transpose()', cursorOffsetFromEnd: -1);
        break;

      case 'rref':
        _latexController.insert('rref()', cursorOffsetFromEnd: -1);
        break;

      // === Hyperbolic Inverse Functions ===

      case 'asinh':
        _latexController.insert(r'asinh()', cursorOffsetFromEnd: -1);
        break;

      case 'acosh':
        _latexController.insert(r'acosh()', cursorOffsetFromEnd: -1);
        break;

      case 'atanh':
        _latexController.insert(r'atanh()', cursorOffsetFromEnd: -1);
        break;

      // === Newly restored / added ops ===

      case 'exp':
        _latexController.insert('exp()', cursorOffsetFromEnd: -1);
        break;

      case 'subst':
        _insertFormula(await FunctionPickerDialogs.showSubstituteDialog(
            context, _appState));
        break;

      case 'dot':
        _latexController.insert('dot([], [])', cursorOffsetFromEnd: -5);
        break;

      case 'cross':
        _latexController.insert('cross([], [])', cursorOffsetFromEnd: -5);
        break;

      case 'norm':
        _latexController.insert('norm([])', cursorOffsetFromEnd: -2);
        break;

      case 'unit':
        _latexController.insert('unit([])', cursorOffsetFromEnd: -2);
        break;

      case 'i':
        _latexController.insert('I');
        break;

      // === Round 112 (P7): relational + logical operator keys ===
      // The button labels use mathematical symbols (≠, ≤, ≥); the
      // inserted text is the ASCII form the round-110 / 111
      // preprocessor recognizes. Word operators get surrounding
      // spaces so they don't jam against adjacent identifiers.
      case '==':
        _latexController.insert(' == ');
        break;
      case '≠':
        _latexController.insert(' != ');
        break;
      case '<':
        _latexController.insert(' < ');
        break;
      case '≤':
        _latexController.insert(' <= ');
        break;
      case '>':
        _latexController.insert(' > ');
        break;
      case '≥':
        _latexController.insert(' >= ');
        break;
      case 'and':
        _latexController.insert(' and ');
        break;
      case 'or':
        _latexController.insert(' or ');
        break;
      case 'not':
        _latexController.insert('not ');
        break;
      case 'xor':
        _latexController.insert(' xor ');
        break;
      case 'if':
        // Round 111b: cursor lands inside the parens, ready for
        // the condition. User tabs through comma slots.
        _latexController.insert('if(, , )', cursorOffsetFromEnd: -5);
        break;

      default:
        _latexController.insert(value);
        break;
    }
  }

  // Helper method to check if a value is an operator
  bool _isOperator(String value) {
    return ['+', '-', '*', '/', '^', '%', r'\cdot', r'\times', r'\div']
        .contains(value);
  }

  // Only the draft submitted by this calculation may be consumed. Comparing
  // revisions also protects edits that happen to return to the original text.
  void _finishSubmittedInput({bool justCalculated = false, bool clearPreview = false}) {
    _traceInput('finish-submitted-input');
    if (_inputRevision != _submittedInputRevision) {
      // A completed result can change Ans or variables used by the draft.
      _scheduleLivePreview();
      return;
    }
    if (clearPreview) _resultPreview.value = _previewOf.value = '';
    final failure = _appState.history.firstOrNull?.result ?? '';
    if (EngineErrorFormatter.isError(failure) && _latexController.text.trim().isNotEmpty) {
      _keepFailedInput(failure);
      return;
    }
    if (justCalculated) _justCalculated = true;
    _latexController.clear();
  }

  /// What failed stays to be corrected. It is selected, so that the next input
  /// replaces it, unless only its end is missing.
  void _keepFailedInput(String failure) {
    final text = _latexController.text;
    final open = failure.startsWith('Error: nothing after') ||
        failure == 'Error: unbalanced parenthesis';
    _latexController.setEditingValue(TextEditingValue(
        text: text,
        selection: open
            ? TextSelection.collapsed(offset: text.length)
            : TextSelection(baseOffset: 0, extentOffset: text.length)));
    _livePreviewDebounce?.cancel();
    _resultPreview.value = _previewOf.value = '';
  }

  /// Adds a result of the submitted input, with the note that was typed.
  void _record(String expression, String result,
      {ResultEvidence? resultEvidence, String? ansValue}) {
    final typed = '$expression$_submittedNote';
    // The same mistake again is no news, and `2 + 3` completes `2 +`.
    final last = _appState.history.firstOrNull;
    if (last != null &&
        typed.startsWith(last.expression) &&
        EngineErrorFormatter.isError(last.result)) {
      _appState.removeHistoryEntry(last);
    }
    _appState.addHistoryEntry(typed, result,
        resultEvidence: resultEvidence, ansValue: ansValue);
  }

  /// The numbers of [input], where those after the name of a function are a
  /// list if they cannot be read otherwise.
  static NumberReading _numbersOf(String input) {
    input = readBareList(input) ?? readLocalNumbers(input);
    final numbers = readNumbers(input);
    if (numbers.problem == null) return numbers;
    // `24.12.27`
    final dated = readWrittenDates(input);
    if (dated != input) return readNumbers(dated);
    final list = readNumberList(input);
    return list == null ? numbers : readNumbers(list);
  }

  Future<void> _calculate(String expression) async {
    _traceInput('calculate-called', expression: expression);
    // `x = 5; x^2` stores x, then calculates.
    if (definitionsThenQuestion(expression) case final steps?) {
      for (final step in steps) {
        if (!mounted) return;
        await _calculate(step);
      }
      return;
    }
    // Preserve submission order while keeping the shared result evidence
    // isolated. Capture the draft revision now, not when a queued run starts.
    final inputRevision = _inputRevision;
    while (_calculationPending != null) {
      _traceInput('calculate-waiting', expression: expression);
      await _calculationPending!.future;
      if (!mounted) return;
    }
    final pending = Completer<void>();
    _calculationPending = pending;
    _submittedInputRevision = inputRevision;
    _traceInput('calculate-started', expression: expression);
    _resultEvidence = null;
    // `-5 °C in °F` after a result: `Ans - 5 °C` means nothing.
    expression = expression.replaceFirst(
        RegExp(r'^\s*Ans\s*(?=[-−]\s*\d+(?:\.\d+)?\s*°?\s*[CF]\s+(?:to|in|as)\s+°?\s*[CFK]\s*$)'),
        '');
    if (kDebugMode) debugPrint('CALC: "$expression"');
    try {
      final (code, note) = splitNote(expression);
      _submittedNote = note;
      final numbers = _numbersOf(code);
      if (numbers.problem case final String problem) {
        setState(() {
          _record(
              LatexConversionUtils.latexToReadable(code), 'Error: $problem');
          _finishSubmittedInput();
        });
        return;
      }
      // The history then shows how the numbers were read.
      expression = closeBrackets(numbers.text);
      if (_plot(expression)) return;
      // `d/dx x^2`, `x + y = 3, x - y = 1`: calculated in the notation of the
      // app, shown as typed.
      final trimmed = _readNotation(expression).trim();
      // `triangle 1 2 5` has been read, and there is none.
      if (RegExp(r'^"(Error: [^"]*)"$').firstMatch(trimmed) case final none?) {
        setState(() {
          _record(expression, none[1]!);
          _finishSubmittedInput();
        });
        return;
      }

      // `=(?!=)` keeps `name == value` out of the assignment route —
      // that's a relational predicate (round 110) and gets rewritten
      // to `Eq(...)` below.
      final assignmentMatch =
          RegExp(r'^([a-zA-Z][a-zA-Z0-9_]*)\s*=(?!=)\s*(.+)$')
              .firstMatch(trimmed);
      if (assignmentMatch != null) {
        // `a = 5; b = 6`
        final several = [
          for (final part in trimmed.split(';'))
            RegExp(r'^\s*([a-zA-Z][a-zA-Z0-9_]*)\s*=(?!=)\s*([^;=]+)$')
                .firstMatch(part)
        ];
        if (several.length > 1 && several.every((m) => m != null)) {
          final typed = expression.split(';');
          for (var i = 0; i < several.length; i++) {
            if (!mounted) return;
            await _handleAssignment(
                (typed.elementAtOrNull(i) ?? several[i]![0]!).trim(),
                several[i]!);
          }
          return;
        }
        await _handleAssignment(expression, assignmentMatch);
        return;
      }

      final functionMatch =
          RegExp(r'^([FY])(\d+)\s*=\s*(.+)$').firstMatch(trimmed);
      if (functionMatch != null) {
        await _handleFunctionDefinition(expression, functionMatch);
        return;
      }

      // Named user-function definition: `f(x) = …`, `dist(a, b) = …`.
      // Multi-letter name + comma-separated params. Must precede the
      // bare-equation route (which would try to solve the '=').
      final defined = readUserFunction(trimmed).function;
      if (defined != null) {
        _defineUserFunction(expression, defined);
        return;
      }

      final convertedExpression =
          spellOutPi(readLogarithms(LatexConversionUtils.fromLatex(trimmed)));
      // Collapse whitespace between a function-name identifier and
      // its opening paren so `solve (x, y)` / `diff (x^3, x)` route
      // to the same handler as `solve(...)` / `diff(...)`. SymEngine
      // itself doesn't care, but our dispatch table prefix-matches
      // on `name(` and would otherwise fall through to the generic
      // evaluate path on the space-padded form.
      var converted = convertedExpression
          .trim()
          .replaceAll(RegExp(r'\bpi\s+(?=\()'), 'pi*')
          .replaceAllMapped(RegExp(r'\b([a-zA-Z/]+)\s+\('), (m) => '${m[1]}(');
      converted =
          ExpressionPreprocessingUtils.substituteAns(converted, _appState);

      // Inline-derivative expansion: any `d/dx(expr)` or
      // `diff(expr, var)` *inside* a larger expression (e.g.
      // `2 + d/dx(3*x)`) gets pre-evaluated and substituted with
      // its result. The whole-expression dispatch below catches
      // the bare case; this handles the compound case where the
      // derivative is a subterm.
      if (_kVerboseCalc) {
        debugPrint('CALC: pre-inline-deriv converted="$converted"');
      }
      if (!_isDerivativeCall(converted)) {
        converted = expandSubstitutions(await _expandInlineDerivatives(converted));
      }
      if (!mounted) return;
      if (_kVerboseCalc) {
        debugPrint('CALC: post-inline-deriv converted="$converted"');
      }

      // Round 110 + 111 (P7): rewrite the word-form logical operators
      // (`not`, `and`, `or`, `xor`) plus the top-level relational
      // operators (`==`, `!=`, `<`, `<=`, `>`, `>=`) into SymEngine's
      // named-function form before the dispatch. After this pass the
      // expression contains no word logicals and no top-level
      // relationals — everything is `Not(...)`, `And(...)`,
      // `Or(...)`, `Xor(...)`, `Eq(...)`, `Lt(...)`, etc. Round 110's
      // `=(?!=)` tightening on the assignment regex above keeps
      // `name == value` out of the assignment route.
      // `x^2 - 4 > 0` asks for all x, unless x has a value.
      final isCurveCall = readCurveCall(converted, (_) => 'x') != null;
      final isInequality = !isCurveCall && _looksLikeOpenInequality(converted);
      if (!isCurveCall && !isInequality && !_isFunctionCall(converted, 'solve')) {
        converted =
            ExpressionPreprocessingUtils.preprocessLogicalOperators(converted);
      }

      // Round 111b (P7): fold `if(cond, then, else)` when the
      // condition evaluates to a known boolean. Symbolic
      // conditions return null and we leave the original
      // `if(...)` form alone so SymEngine surfaces the error.
      // After the logical preprocess the condition is already
      // in `Eq(...)` / `And(...)` form so it's directly engine-
      // ready.
      final ifFolded = await ExpressionPreprocessingUtils.tryFoldIfConditional(
        converted,
        (cond) async => await _runEngineOpMaybeAsync(
          'evaluate',
          cond,
          fallback: () => _engine.evaluate(cond),
        ),
      );
      if (!mounted) return;
      if (ifFolded != null) {
        converted = ifFolded;
      }

      // Piecewise fold (roadmap C5.4). UDF-expand first so a piecewise
      // user-function body (f(x) = piecewise(x<0, -x, x)) is inlined
      // before the fold; only adopt the expansion if it actually folds,
      // so non-piecewise expressions are untouched here.
      final pwExpanded = ExpressionPreprocessingUtils.preprocessExpression(
          converted, _appState);
      final pwFolded = await ExpressionPreprocessingUtils.tryFoldPiecewise(
        pwExpanded,
        (cond) async => await _runEngineOpMaybeAsync(
          'evaluate',
          cond,
          fallback: () => _engine.evaluate(cond),
        ),
      );
      if (!mounted) return;
      if (pwFolded != null) {
        converted = pwFolded;
      }

      // Round 91 (P6): precision-arc top-level calls — `pi(100)`,
      // `factorint(360)`, `isprime(2027)`, etc. Routes to the bridge's
      // MPFR / ntheory / FLINT wrappers and bypasses SymEngine entirely.
      // Sits before the unit pre-pass since `e(50)` would otherwise
      // tokenize as the symbol `e` followed by `(50)` and the unit
      // evaluator would refuse it.
      var precisionResult = _engine.tryEvaluatePrecisionCall(converted);
      if (precisionResult != null && precisionResult.startsWith('Error')) {
        // Without the native library `besselj(0, 1)` still has an answer.
        final own = ExtendedCalculator.evaluate(converted,
            scope: _appState.calcScope);
        if (!own.isError) precisionResult = own.text;
      }
      if (precisionResult != null) {
        if (!mounted) return;
        setState(() {
          _record(expression, precisionResult!);
          _finishSubmittedInput(justCalculated: true);
        });
        return;
      }

      // Inline unit arithmetic: `5 km + 3 m`, `100 km in mph`, etc.
      // Runs before the normal dispatcher so SymEngine never sees raw
      // unit symbols (which it would mis-parse as variables).
      // In `5 m to cm`, m is a unit whatever has been stored.
      final changed = RegExp(r'^\s*[\d.]+\s*([A-Za-z]\w*)\s+to\s+\S+\s*$')
          .firstMatch(converted);
      final unitResult = mixesTimes(converted)
          ? null
          : UnitExpressionEvaluator.tryEvaluate(
              changed != null &&
                      _appState.calculatorVariables.containsKey(changed[1])
                  ? converted.replaceFirst(RegExp(r'\sto\s'), ' in ')
                  : converted);

      // Number bases, constants with units, statistics, finance, dates,
      // `where` and `to` conversions. Declines anything symbolic.
      if (unitResult == null || unitResult.startsWith('Error')) {
        final extended = _evaluateExtended(trimmed);
        if (extended != null && (unitResult == null || !extended.isError)) {
          if (!mounted) return;
          setState(() {
            _record(
                LatexConversionUtils.latexToReadable(expression),
                _inUsualUnit(trimmed, extended.text),
                ansValue: extended.raw, resultEvidence: extended.evidence);
            _finishSubmittedInput(justCalculated: true, clearPreview: true);
          });
          return;
        }
      }
      if (unitResult != null) {
        if (!mounted) return;
        setState(() {
          _record(expression, inUsualUnit(converted, unitResult));
          _finishSubmittedInput(justCalculated: true);
        });
        return;
      }

      final strange = [
        ..._unknownWords(trimmed),
        // Whatever `of` can mean has been tried by now.
        if (RegExp(r'(?<![\w\\]|%\s*)of(?![\w(])').hasMatch(trimmed)) 'of',
      ];
      final apart = numbersSideBySide(trimmed);
      final signs = operatorProblem(trimmed);
      if (strange.isNotEmpty || apart != null || signs != null) {
        setState(() {
          _record(
              expression,
              strange.isNotEmpty
                  ? 'Error: unknown words: ${strange.join(', ')}'
                  : signs != null
                      ? 'Error: $signs'
                      : 'Error: no operator between ${apart!.$1} and ${apart.$2}');
          _finishSubmittedInput();
        });
        return;
      }
      converted = readImaginary(converted,
          known: _appState.calculatorVariables.keys.toSet());

      String result;
      if (_isFunctionCall(converted, 'solve')) {
        result = await _handleSolveFunction(converted);
      } else if (_isFunctionCall(converted, 'd/dx') ||
          _isFunctionCall(converted, 'diff')) {
        // `diff(expr, var)` is the SymPy / Mathematica convention;
        // `d/dx(expr, var)` is what the calculator's button emits.
        // Both route to the same handler — see _handleDifferentiateFunction.
        result = await _handleDifferentiateFunction(converted);
      } else if (_isFunctionCall(converted, 'factor')) {
        result = await _handleFactorFunction(converted);
      } else if (readCurveCall(
              converted, ExpressionPreprocessingUtils.detectVariable)
          case final asked?) {
        String native(String text) =>
            ExpressionPreprocessingUtils.preprocessNativeExpression(
                ExpressionPreprocessingUtils.preprocessExpression(
                    text, _appState));
        final f = native(_withNumbers(asked.function, asked.variable));
        result = await _runEngineOpMaybeAsync('curve', f,
            arg2: asked.what,
            arg3: asked.variable,
            arg4: asked.at,
            fallback: () => curveAnswer(
                _engine, f, asked.what, asked.variable, asked.at));
      } else if (_isFunctionCall(converted, 'apart')) {
        result = await _handleApartFunction(converted);
      } else if (_isFunctionCall(converted, 'expand')) {
        result = await _handleExpandFunction(converted);
      } else if (_isFunctionCall(converted, 'simplify')) {
        result = await _handleSimplifyFunction(converted);
      } else if (_isFunctionCall(converted, 'gcd')) {
        result = _handleGcdFunction(converted);
      } else if (_isFunctionCall(converted, 'lcm')) {
        result = _handleLcmFunction(converted);
      } else if (_isFunctionCall(converted, 'integrate')) {
        result = await _handleIntegrateFunction(converted);
      } else if (_isFunctionCall(converted, 'limit')) {
        result = await _handleLimitFunction(converted);
      } else if (_isFunctionCall(converted, 'taylor') ||
          _isFunctionCall(converted, 'series')) {
        result = await _handleSeriesFunction(converted);
      } else if (_isFunctionCall(converted, 'linsolve') ||
          _isFunctionCall(converted, 'solvesys')) {
        result = await _handleLinsolveFunction(converted);
      } else if (_isFunctionCall(converted, 'dsolve')) {
        // NOTE: raw content — preprocessing would mangle the y'/y''
        // derivative ticks.
        final open = converted.indexOf('(');
        result = OdeQuestion.tidy(_engine
            .solveOde(converted.substring(open + 1, converted.length - 1)));
      } else if (isInequality) {
        // `x^2 - 4 > 0` typed directly — route like bare equations are
        // auto-wrapped in solve(). Must run BEFORE the bare-equation
        // branch: `>=` contains `=` and would mis-split there.
        final variable = ExpressionPreprocessingUtils.detectVariable(converted);
        final preprocessedIneq =
            ExpressionPreprocessingUtils.preprocessNativeExpression(
                ExpressionPreprocessingUtils.preprocessExpression(
                    converted, _appState));
        result = _engine.solveInequality(preprocessedIneq, variable);
      } else if (_looksLikeBareEquation(converted)) {
        // `2x + 3 = 0`, `x^2 - 4 = 0`, etc. — anything with a `=` that
        // didn't match the assignment or function-def patterns above. Wrap
        // it in solve(...) automatically so the user doesn't have to.
        result = _solveBareEquation(converted);
      } else {
        // Use `converted` here — it carries the inline-derivative
        // expansion above. Using `convertedExpression` would drop
        // the substitution and the engine would see the original
        // `d/dx(...)`-shaped input instead of the numeric result.
        final substituted = ExpressionPreprocessingUtils.substituteVariables(
            converted, _appState);
        final preprocessed =
            ExpressionPreprocessingUtils.preprocessNativeExpression(
          ExpressionPreprocessingUtils.preprocessExpression(
              substituted, _appState),
        );
        // If preprocessing already produced a bare integer literal
        // (typical case: `100!` → 158-digit BigInt string), don't
        // round-trip it through SymEngine — the engine's parser
        // converts integers past ~15 digits into a RealDouble and
        // returns scientific notation, which defeats exact-integer
        // mode. Just return the literal directly.
        if (RegExp(r'^[+-]?\d+$').hasMatch(preprocessed.trim())) {
          result = preprocessed.trim();
          _resultEvidence = const ResultEvidence(
              ResultAccuracy.exact, ComputationMethod.integerArithmetic);
        } else {
          // Big expressions (integrate, factor, simplify, matrix, long
          // factorials) get offloaded to a worker isolate via
          // EngineService so the UI stays interactive. Short bare
          // arithmetic stays on the main thread — the isolate-init
          // overhead would dwarf the work.
          final rawResult = await _runEngineOpMaybeAsync(
              'evaluate', preprocessed,
              fallback: () => _engine.evaluate(preprocessed));
          result = ExpressionPreprocessingUtils.normalizeBooleanResult(
              ExpressionPreprocessingUtils.normalizeComplexResult(rawResult));
        }
      }

      // Lists, matrices and whole numbers that the algebra library is missing
      // for or does not know
      // `(-8)^(1/3)` as a number instead of `(i*sin(pi/3) + …)*8^(1/3)`
      final polar = isPolarForm(result);
      if (polar || result.startsWith('Error')) {
        final own = ExtendedCalculator.evaluate(
            trimmed.replaceAllMapped(
                RegExp(r'Matrix\((\[\[.*?\]\])\)'), (m) => m[1]!),
            scope: _appState.calcScope);
        if (!own.isError &&
            (!polar || isPlainComplex(own.text))) {
          result = own.text;
          _resultEvidence = own.evidence;
        }
      }

      // One way of writing algebra, whichever solver it came from.
      if (!result.startsWith('Error') &&
          (RegExp(r'^(?:solve|d/dx|diff|factor|apart|expand|simplify|integrate|limit|'
                      r'taylor|series|linsolve|solvesys|dsolve)\(')
                  .hasMatch(converted) ||
              _looksLikeBareEquation(converted)) &&
          !RegExp('[<>≤≥≠∈]').hasMatch(result)) {
        result = ExpressionPreprocessingUtils.normalizeComplexResult(result);
      }
      if (!mounted) return;
      _traceInput('calculate-result',
          expression: expression, resultIsFour: result == '4');
      setState(() {
        _record(
            LatexConversionUtils.latexToReadable(expression), result,
            resultEvidence: _resultEvidence);
        _finishSubmittedInput(justCalculated: true, clearPreview: true);
      });
    } on MissingAnsException {
      if (!mounted) return;
      setState(() {
        _record(expression, 'Error: No Ans in memory');
        _finishSubmittedInput(justCalculated: true, clearPreview: true);
      });
    } catch (e) {
      _traceInput('calculate-error', expression: expression);
      if (kDebugMode) debugPrint('CALC: error: $e');
      if (!mounted) return;
      setState(() =>
          _record(expression, 'Error: ${e.toString()}'));
    } finally {
      _traceInput('calculate-finished', expression: expression);
      _calculationPending = null;
      pending.complete();
    }
  }

  void _traceInput(String stage, {String? expression, bool? resultIsFour}) {
    if (!calculatorInputTraceEnabled) return;
    traceCalculatorInput({
      'stage': stage,
      'mathLength': _latexController.text.length,
      'mathIsTarget': _latexController.text == '2+2',
      'expressionLength': expression?.length,
      'expressionIsTarget': expression == '2+2',
      'resultIsFour': resultIsFour,
      'calculatorPrimaryFocus': _calculatorFocusNode.hasPrimaryFocus,
      'otherPrimaryFocus': FocusManager.instance.primaryFocus != null &&
          !_calculatorFocusNode.hasPrimaryFocus,
      'inputRevision': _inputRevision,
      'submittedRevision': _submittedInputRevision,
      'pending': _calculationPending != null,
      'mounted': mounted,
    });
  }

  bool _looksLikeOpenInequality(String text) => InequalitySolver.isOpen(text,
      known: _appState.calculatorVariables.containsKey);

  /// Letters that have a number get it, but not the [variable] in question.
  String _withNumbers(String text, String variable) {
    final values = {
      for (final e in _appState.calculatorVariables.entries)
        if (e.key != variable &&
            RegExp(r'^-?\d+(?:\.\d+)?(?:/\d+)?$').hasMatch(e.value))
          e.key: e.value
    };
    return values.isEmpty
        ? text
        : text.replaceAllMapped(
            RegExp(r'(?<![A-Za-z_])[A-Za-z]\w*(?![\w(])'),
            (m) => values.containsKey(m[0]) ? '(${values[m[0]]})' : m[0]!);
  }

  /// `diff(…)` alone, not `diff(…) + diff(…)`.
  static bool _isDerivativeCall(String s) {
    final open = s.startsWith('d/dx(')
        ? 4
        : s.startsWith('diff(')
            ? 4
            : -1;
    if (open < 0) return false;
    var depth = 0;
    for (var i = open; i < s.length; i++) {
      if (s[i] == '(') depth++;
      if (s[i] == ')' && --depth == 0) return i == s.length - 1;
    }
    return false;
  }

  bool _isFunctionCall(String s, String name) {
    return s.startsWith('$name(') && s.endsWith(')');
  }

  /// True for inputs like `2x+3=0` or `x^2-4=0` — expressions that contain
  /// `=` but didn't already match the variable-assignment or function-def
  /// patterns. We use this to auto-route them through the solver.
  bool _looksLikeBareEquation(String converted) {
    if (!converted.contains('=')) return false;
    // Already handled — assignment / function-def regexes caught it before
    // we got here, so anything still containing `=` is a real equation.
    return RegExp(r'[a-zA-Z]').hasMatch(converted);
  }

  /// Single-letter identifiers that are constants, not variables.
  static const _kReservedLetters = {'e', 'E', 'I'};

  /// True if `expression` contains at least one letter that isn't part of a
  /// reserved constant. Used to distinguish `a = 5` (value) from
  /// `y = 2x - 5` (function of x).
  bool _hasFreeVariable(String expression) {
    final regex = RegExp(r'(?<![a-zA-Z])([a-zA-Z])(?![a-zA-Z])');
    for (final m in regex.allMatches(expression)) {
      if (!_kReservedLetters.contains(m.group(1))) return true;
    }
    return false;
  }

  /// Route `name = <expr-with-free-var>` to the next empty Y-slot so the
  /// function can be plotted / analyzed. We don't try to honor the user's
  /// chosen `name` (e.g. `y` or `f`) for naming — graphing is keyed off
  /// Y1..Y30 — but we do mention it in the history entry so the user can
  /// see what happened.
  Future<void> _handleFunctionAssignment(
      String originalExpression, String name, String body) async {
    final slot = _appState.graphFunctions.indexWhere((f) => f.isEmpty);
    if (slot < 0) {
      setState(() {
        _record(
            originalExpression, 'Error: all Y slots are full');
        _finishSubmittedInput();
      });
      return;
    }
    _appState.updateFunction(slot, body);
    setState(() {
      _record(
        originalExpression,
        'Stored Y${slot + 1} ($name): $body',
      );
      _finishSubmittedInput(justCalculated: true);
    });
  }

  /// Detect a variable, build `solve(LHS - (RHS), var)`, dispatch.
  String _solveBareEquation(String converted) {
    final parts = converted.split('=');
    if (parts.length != 2) {
      return 'Error: equations must have exactly one "="';
    }
    final lhs = parts[0].trim();
    final rhs = parts[1].trim();
    final body = (rhs.isEmpty || rhs == '0') ? lhs : '$lhs - ($rhs)';
    final variable = ExpressionPreprocessingUtils.detectVariable(body);

    final preprocessed =
        ExpressionPreprocessingUtils.preprocessNativeExpression(
      ExpressionPreprocessingUtils.preprocessExpression(
          _withNumbers(body, variable), _appState),
    );
    return _engine.solve(preprocessed, variable);
  }

  List<String> _unknownWords(String text) {
    if (text.contains(r'\')) return const [];
    final words = unknownWords(
        text,
        (word) =>
            hasMeaning(word) ||
            _appState.calculatorVariables.containsKey(word) ||
            _appState.userFunctions.containsKey(word));
    // `1 btc to usd`: only one of the two is the problem.
    final strange = [
      for (final word in words)
        if (!CurrencyEvaluator.knownCodes.contains(word.toUpperCase())) word
    ];
    return strange.isEmpty ? words : strange;
  }

  PlotRequest? _plotRequest(String text) {
    final name = RegExp(r'^\s*[A-Za-z]+').firstMatch(text)?[0]?.trim();
    if (name == null || _appState.calculatorVariables.containsKey(name)) return null;
    return readPlotRequest(LatexConversionUtils.fromLatex(text), body: (name) {
      final function = _appState.userFunctions[name.toLowerCase()];
      return function == null || function.arity != 1
          ? null
          : function.body.replaceAll(
              RegExp('(?<![A-Za-z_])${function.paramVar}(?![A-Za-z_\\d(])'),
              'x');
    });
  }

  /// False if there is no room for all of [plots].
  bool _openCurves(List<String> plots, double? from, double? to) =>
      _appState.openInGraph(
          [for (final p in plots) GraphExpression.stored(p)],
          from: from,
          to: to,
          values: {
            for (final MapEntry(:key, :value)
                in _appState.calculatorVariables.entries)
              if (double.tryParse(value) case final double v when v.isFinite)
                key: v
          });

  /// `plot x^2` opens the graph.
  bool _plot(String text) {
    final request = _plotRequest(text);
    if (request == null) return false;
    final t = AppLocalizations.of(context);
    String? problem;
    for (final plot in request.plots) {
      final read = GraphExpression.read(plot);
      problem ??= switch (read.problem) {
        null => null,
        GraphProblem.unknownWords => t.errorUnknownWords(read.words.join(', ')),
        GraphProblem.noVariable => t.graphErrorNoVariable,
        GraphProblem.unreadable => t.graphErrorUnreadable,
      };
    }
    if (problem == null &&
        !_openCurves(request.plots, request.from, request.to)) {
      problem = t.allSlotsFull;
    }
    setState(() {
      if (problem != null) {
        _record(LatexConversionUtils.latexToReadable(text), 'Error: $problem');
      }
      _finishSubmittedInput(clearPreview: true);
    });
    return true;
  }

  /// `monthly rent = 950` and what is calculated with it later
  String _readNames(String text) {
    if (text.contains('"')) return text;
    // `first number = 3; second number = 5`
    if (text.contains(';') && text.contains('=')) {
      return text.split(';').map(_readName).join(';');
    }
    return _readName(text);
  }

  String _readName(String text) {
    final known = _appState.calculatorVariables.keys;
    final defined = writtenDefinition(text);
    return defined == null
        ? withIdentifiers(text, known)
        : '${rememberName(defined.name)}${withIdentifiers(defined.rest, known)}';
  }

  /// [result] of [source] in the unit that people use for it, whatever its
  /// names stand for.
  String _inUsualUnit(String source, String result) => inUsualUnit(
      withValues(source, _appState.calculatorVariables), result);

  String _readNotation(String input) {
    final text = withPercentages(_readNames(input), _appState.calculatorPercentVariables);
    // `weight of 72 kg` asks, even when a weight is stored.
    final asked = RegExp(r'^\s*([^\W\d_]+) of \d').firstMatch(text);
    if (asked != null && _appState.calculatorVariables.containsKey(asked[1])) {
      final read = readNotation(text);
      if (read != text) return read;
    }
    // `3 g` is three times g once there is a g.
    final lone = UnitExpressionEvaluator.loneQuantity.firstMatch(text);
    if (lone != null &&
        _appState.calculatorVariables.containsKey(lone[1]) &&
        !UnitExpressionEvaluator.staysUnit(
            text, _appState.calculatorVariables[lone[1]])) {
      return '${text.substring(0, text.lastIndexOf(lone[1]!)).trim()}*${lone[1]}';
    }
    return _readNotationOf(text);
  }

  String _readNotationOf(String text) {
    final read = _inNotation(text);
    // `180 € / 4 nights`, but `5 apples * 3` stays algebra.
    if (RegExp('[€\$£¥]').hasMatch(text)) {
      bool known(String word) =>
          hasMeaning(word) || _appState.calculatorVariables.containsKey(word);
      final counted = withoutRemarks(withoutCounted(text, known), known);
      if (counted != text) return _readNotationOf(counted);
    }
    // `Mon: 3.5 h`
    if (RegExp(r'^\s*[^\W\d_]{3}[^:=]*: +[\$€£¥]?\d|^\s*[A-Z]\d: +\d').hasMatch(text)) {
      final amount = withoutAmountLabel(text, hasMeaning);
      if (amount != null && amount != text) return _readNotationOf(amount);
    }
    if (_unknownWords(read).isEmpty &&
        !RegExp(r'\btriple\s').hasMatch(read)) {
      return read;
    }
    // `2 weeks after start`, `price with 19% tax`
    final values = withValues(text, _appState.calculatorVariables);
    if (values != text) {
      final again = readNotation(values);
      if (_unknownWords(again).isEmpty) return again;
    }
    // `7 h + 2 h break`
    final plain = withoutRemarks(
        text,
        (word) =>
            hasMeaning(word) || _appState.calculatorVariables.containsKey(word));
    if (plain != text) {
      final again = _readNotationOf(plain);
      if (_unknownWords(again).isEmpty) return again;
    }
    // `gas 45 L at 1.75 €/L`: the words are what the amount is for.
    bool meant(String word) =>
            hasMeaning(word) ||
            _appState.calculatorVariables.containsKey(word) ||
            // `sqt 9 cm`; `trip` and `rent` are no functions
            const {
              'sqrt', 'sin', 'cos', 'tan', 'log', 'abs', 'exp', 'round', 'max', //
              'min', 'mean', 'median', 'average', 'factorial',
            }.contains(correctedInput('$word(1)', 'Error: unknown function $word')
                ?.replaceFirst('(1)', '')) &&
                !RegExp(r'[€$£¥]').hasMatch(text);
    final amount = withoutTermLabels(text, meant) ?? withoutAmountLabel(text, meant);
    if (amount == null) return read;
    final again = _readNotationOf(amount);
    return _unknownWords(again).isEmpty ? again : read;
  }

  String _inNotation(String text) => _isDate(text.trim()) ||
          // `start`, a stored date
          _isDate(_appState.calculatorVariables[text.trim()] ?? '')
      // Not two subtractions
      ? '${text.trim()} + 0 days'
      : readNotation(
          _appState.angleMode == CalcAngleMode.degrees
              ? trigInDegrees(text, always: true) ?? text
              : text,
          known: _appState.calculatorVariables.keys.toSet(),
          functions: _appState.userFunctions.keys.toSet());

  /// `2026-12-26`, but not `1234-56-78`
  static bool _isDate(String s) =>
      RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s) &&
      (DateTime.tryParse(s)?.toIso8601String().startsWith(s) ?? false);

  CalcOutcome? _evaluateExtended(String source, {int? maxSteps}) {
    final scope = _appState.calcScope;
    return ExtendedCalculator.tryEvaluate(
        ExpressionPreprocessingUtils.substituteAns(source, _appState),
        scope: maxSteps == null
            ? scope
            : CalcScope(
                variables: scope.variables,
                functions: scope.functions,
                angleMode: scope.angleMode,
                maxSteps: maxSteps));
  }

  Future<void> _handleAssignment(
      String originalExpression, RegExpMatch match) async {
    final name = match.group(1)!;
    if (ExpressionPreprocessingUtils.isAnswerName(name)) {
      setState(() {
        _record(originalExpression, 'Error: reserved answer name $name');
        _finishSubmittedInput();
      });
      return;
    }
    // As it was written, `monthly rent`
    final shown = writtenDefinition(originalExpression)?.name ?? name;
    final valueExpression = match.group(2)!;
    try {
      // `d = 5 km`, `m = mean([1, 2, 6])`, `mask = 0xFF`
      final date = _isDate(valueExpression.trim());
      final extended =
          _evaluateExtended(date ? '$valueExpression + 0 days' : valueExpression);
      if (extended != null && !extended.isError) {
        // `7 L/100 km` is no area.
        final text = date
            ? valueExpression.trim()
            : rateAsTyped(valueExpression, extended.text) ?? extended.text;
        final typed = valueExpression.trim();
        _appState.setVariable(
            name, text == extended.text ? extended.raw ?? text : text,
            percent:
                RegExp(r'^\d+(?:\.\d+)?\s*%$').hasMatch(typed) ? typed : null);
        setState(() {
          _record(
              originalExpression, "Stored $shown = $text");
          _finishSubmittedInput(justCalculated: true);
        });
        return;
      }
      // `data = [3, 5, 8, 1]`
      final list = ExtendedCalculator.listOf(valueExpression, _appState.calcScope);
      if (list != null) {
        _appState.setVariable(name, list);
        setState(() {
          _record(originalExpression, 'Stored $shown = $list');
          _finishSubmittedInput(justCalculated: true);
        });
        return;
      }
      final convertedValue = LatexConversionUtils.fromLatex(valueExpression);
      final substitutedValue = ExpressionPreprocessingUtils.substituteVariables(
          readLogarithms(convertedValue), _appState);

      // Heuristic: if the RHS still has a free variable after substitution,
      // the user meant "define a function", not "store a value". Route it
      // to the next empty Y-slot so it can be plotted and analyzed.
      if (_hasFreeVariable(substitutedValue)) {
        await _handleFunctionAssignment(
            originalExpression, name, convertedValue);
        return;
      }

      final preprocessed =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
              ExpressionPreprocessingUtils.preprocessExpression(
                  substitutedValue, _appState));
      final evaluatedValue = _engine.evaluate(preprocessed);
      final normalizedValue =
          ExpressionPreprocessingUtils.normalizeComplexResult(evaluatedValue);

      if (normalizedValue != "Error" && !normalizedValue.contains("Error")) {
        // `s = sqrt(2)` keeps the root: s^2 is 2, not 1.99999999999999.
        final closed = substitutedValue.trim();
        _appState.setVariable(
            name,
            normalizedValue.contains('.') &&
                    closed.length <= 60 &&
                    !closed.contains('.') &&
                    RegExp(r'^(?:\d+|pi|e|sqrt|cbrt|[-+*/^() ])+$')
                        .hasMatch(closed)
                ? closed
                : normalizedValue);
        setState(() {
          _record(
              originalExpression, "Stored $shown = $normalizedValue");
          _finishSubmittedInput(justCalculated: true);
        });
      } else {
        setState(() {
          _record(
              originalExpression, "Error: Could not evaluate $valueExpression");
          _finishSubmittedInput();
        });
      }
    } on MissingAnsException {
      rethrow;
    } catch (e) {
      setState(() {
        _record(
            originalExpression, "Error: Invalid assignment");
        _finishSubmittedInput();
      });
    }
  }

  /// Keeps a function typed as `name(params) = body`.
  void _defineUserFunction(String originalExpression, UserFunction function) {
    _appState.setUserFunction(function);
    setState(() {
      _record(originalExpression,
          'Defined ${function.name}(${function.params.join(', ')})');
      _finishSubmittedInput(justCalculated: true);
    });
  }

  Future<void> _handleFunctionDefinition(
      String originalExpression, RegExpMatch match) async {
    final functionType = match.group(1)!;
    final functionIndex = int.parse(match.group(2)!) - 1;
    final functionExpression = match.group(3)!;
    try {
      final convertedExpression =
          LatexConversionUtils.fromLatex(functionExpression);

      if (functionType == 'Y') {
        if (functionIndex >= 0 &&
            functionIndex < _appState.graphFunctions.length) {
          _appState.updateFunction(functionIndex, convertedExpression);
          setState(() {
            _record(
                originalExpression, "Stored Y${functionIndex + 1}");
            _finishSubmittedInput(justCalculated: true);
          });
        } else {
          setState(() => _record(
              originalExpression, "Error: Invalid function index"));
        }
      } else if (functionType == 'F') {
        // F-function syntax (`F1 = ...`) is the calculator's old name for the
        // Y-function slots — same storage, different label. Treat F<N> as Y<N>
        // so muscle memory still works.
        if (functionIndex >= 0 &&
            functionIndex < _appState.graphFunctions.length) {
          _appState.updateFunction(functionIndex, convertedExpression);
          setState(() {
            _record(
                originalExpression, 'Stored Y${functionIndex + 1} (F → Y)');
            _finishSubmittedInput(justCalculated: true);
          });
        } else {
          setState(() => _record(
              originalExpression, 'Error: Invalid function index'));
        }
      }
    } catch (e) {
      setState(() {
        _record(
            originalExpression, "Error: Invalid function definition");
        _finishSubmittedInput();
      });
    }
  }

  Future<String> _handleSolveFunction(String expression) async {
    try {
      final solveContent =
          expression.substring(6, expression.length - 1).trim();
      String equation, variable;

      final parts = solveContent.split(',');
      if (parts.length == 1) {
        equation = parts[0].trim();
        variable = ExpressionPreprocessingUtils.detectVariable(equation);
      } else if (parts.length == 2) {
        equation = parts[0].trim();
        variable = parts[1].trim();
      } else {
        return 'Error: solve() format: solve(equation) or solve(equation, variable)';
      }

      if (InequalitySolver.looksLikeInequality(equation)) {
        final preprocessedIneq =
            ExpressionPreprocessingUtils.preprocessNativeExpression(
                ExpressionPreprocessingUtils.preprocessExpression(
                    equation, _appState));
        return _engine.solveInequality(preprocessedIneq, variable);
      }

      if (equation.contains('=')) {
        final eqParts = equation.split('=');
        if (eqParts.length == 2) {
          final leftSide = eqParts[0].trim();
          final rightSide = eqParts[1].trim();
          equation = rightSide == '0' || rightSide.isEmpty
              ? leftSide
              : '$leftSide - ($rightSide)';
        }
      }

      final preprocessed =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
              ExpressionPreprocessingUtils.preprocessExpression(
                  _withNumbers(equation, variable), _appState));

      final result = await _runEngineOpMaybeAsync('solve', preprocessed,
          arg2: variable,
          fallback: () => _engine.solve(preprocessed, variable));
      if (!mounted) return result;

      // Auto-bind (opt-in via Settings, default off): if the
      // solver returned exactly one numeric value, stash it into
      // the global userVariables under [variable] so subsequent
      // expressions can reference it without an explicit `x = Ans`.
      // Multi-solution / symbolic results are skipped — picking
      // one arbitrarily would be misleading.
      if (_appState.autoBindSolve && !result.startsWith('Error')) {
        final bound = _extractSingleSolveValue(result);
        if (bound != null) _appState.setVariable(variable, bound);
      }
      return result;
    } catch (e) {
      return 'Error: Invalid solve() syntax';
    }
  }

  /// Walk [src] looking for `d/dx(…)` or `diff(…)` subexpressions,
  /// evaluate each derivative, and substitute the result wrapped
  /// in parens. Multiple occurrences are handled left-to-right; if
  /// any one fails, the corresponding span is left as-is and the
  /// rest of the expression continues. Lets users write compound
  /// expressions like `2 + d/dx(3*x)` and have the derivative
  /// computed in place — the calculator's whole-expression dispatch
  /// can't catch this on its own.
  Future<String> _expandInlineDerivatives(String src) async {
    var s = src;
    // Try each prefix until no more occurrences. `d/dx(` first
    // because it overlaps `d/d` in `diff`-less inputs; the order
    // is otherwise irrelevant.
    for (final prefix in const ['d/dx(', 'diff(']) {
      while (true) {
        if (!mounted) return s;
        final start = s.indexOf(prefix);
        if (start < 0) break;
        // Walk to find the matching close-paren of the prefix's `(`.
        final openIdx = start + prefix.length - 1;
        var depth = 0;
        var closeIdx = -1;
        for (var i = openIdx; i < s.length; i++) {
          final ch = s[i];
          if (ch == '(') {
            depth++;
          } else if (ch == ')') {
            depth--;
            if (depth == 0) {
              closeIdx = i;
              break;
            }
          }
        }
        if (closeIdx < 0) break;
        final args = s.substring(openIdx + 1, closeIdx);
        // depth-naive comma split is fine — inner derivatives have
        // already been expanded by a prior pass, and balanced
        // sub-parens don't contain top-level commas in typical
        // calculus inputs. Falls back to detect-variable when
        // there's just one arg.
        final parts = args.split(',');
        final expr = parts[0].trim();
        final variable = parts.length > 1
            ? parts[1].trim()
            : ExpressionPreprocessingUtils.detectVariable(expr);
        final preprocessed =
            ExpressionPreprocessingUtils.preprocessNativeExpression(
          ExpressionPreprocessingUtils.preprocessExpression(expr, _appState),
        );
        String derivResult;
        try {
          derivResult = await _runEngineOpMaybeAsync(
              'differentiate', preprocessed,
              arg2: variable,
              fallback: () => _engine.differentiate(preprocessed, variable));
        } catch (_) {
          // If the derivative fails, leave the span alone and bail
          // out of this prefix's loop so we don't infinite-loop on
          // the same failing input.
          break;
        }
        if (derivResult.startsWith('Error')) break;
        s = '${s.substring(0, start)}($derivResult)${s.substring(closeIdx + 1)}';
      }
    }
    return s;
  }

  /// Pull a single scalar value out of a solve() result string.
  /// SymEngine returns `{1}` or `[1]` for a single solution; this
  /// returns `"1"`. Returns null for multi-solution / symbolic /
  /// unparseable results so the caller skips the auto-bind.
  String? _extractSingleSolveValue(String raw) {
    var s = raw.trim();
    // Strip one layer of set/list brackets.
    if ((s.startsWith('{') && s.endsWith('}')) ||
        (s.startsWith('[') && s.endsWith(']'))) {
      s = s.substring(1, s.length - 1).trim();
    }
    if (s.isEmpty) return null;
    // Comma-split (depth 0) — anything more than one element bails.
    var depth = 0;
    var parts = 0;
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      if (ch == '(' || ch == '[' || ch == '{') {
        depth++;
      } else if (ch == ')' || ch == ']' || ch == '}') {
        depth--;
      } else if (ch == ',' && depth == 0) {
        parts++;
      }
    }
    if (parts > 0) return null;
    // Accept either a bare numeric or `<var> = <numeric>`.
    final eq = s.indexOf('=');
    if (eq >= 0) s = s.substring(eq + 1).trim();
    if (double.tryParse(s) == null) return null;
    return s;
  }

  Future<String> _handleDifferentiateFunction(String expression) async {
    try {
      // Accept both prefixes — `d/dx(EXPR, VAR)` from the keypad and
      // `diff(EXPR, VAR)` from typed input. Slice the right opener.
      final prefix = expression.startsWith('d/dx(') ? 'd/dx(' : 'diff(';
      final content =
          expression.substring(prefix.length, expression.length - 1).trim();
      final parts = parseDifferentiationArguments(expression) ??
          content.split(',');

      String expr = parts[0].trim();
      String variable = parts.length > 1
          ? parts[1].trim()
          : ExpressionPreprocessingUtils.detectVariable(expr);

      final preprocessed =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
              ExpressionPreprocessingUtils.preprocessExpression(
                  expr, _appState));
      final order = parts.length > 2 ? parts[2].trim() : null;
      return _runEngineOpMaybeAsync('differentiate', preprocessed,
          arg2: variable,
          arg3: order,
          fallback: () => _engine.differentiateTimes(
              preprocessed, variable, int.tryParse(order ?? '1') ?? 1));
    } catch (e) {
      return 'Error: Invalid d/dx() syntax';
    }
  }

  Future<String> _handleFactorFunction(String expression) async {
    try {
      final content = expression.substring(7, expression.length - 1).trim();
      final preprocessed =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
              ExpressionPreprocessingUtils.preprocessExpression(
                  content, _appState));
      return _runEngineOpMaybeAsync('factor', preprocessed,
          fallback: () => _engine.factor(preprocessed));
    } catch (e) {
      return 'Error: Invalid factor() syntax';
    }
  }

  Future<String> _handleApartFunction(String expression) async {
    final parts = expression.substring(6, expression.length - 1).split(',');
    if (parts.length > 2) return 'Error: apart(expr, var) expected';
    final body = ExpressionPreprocessingUtils.preprocessNativeExpression(
        ExpressionPreprocessingUtils.preprocessExpression(
            parts[0].trim(), _appState));
    final variable = parts.length == 2
        ? parts[1].trim()
        : ExpressionPreprocessingUtils.detectVariable(parts[0]);
    return _runEngineOpMaybeAsync('apart', body,
        arg2: variable,
        fallback: () => _engine.partialFractions(body, variable));
  }

  Future<String> _handleExpandFunction(String expression) async {
    try {
      final content = expression.substring(7, expression.length - 1).trim();
      final preprocessed =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
              ExpressionPreprocessingUtils.preprocessExpression(
                  content, _appState));
      return _runEngineOpMaybeAsync('expand', preprocessed,
          fallback: () => _engine.expand(preprocessed));
    } catch (e) {
      return 'Error: Invalid expand() syntax';
    }
  }

  Future<String> _handleSimplifyFunction(String expression) async {
    try {
      final content = expression.substring(9, expression.length - 1).trim();
      final preprocessed =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
              ExpressionPreprocessingUtils.preprocessExpression(
                  content, _appState));
      return _runEngineOpMaybeAsync('simplify', preprocessed,
          fallback: () => _engine.simplify(preprocessed));
    } catch (e) {
      return 'Error: Invalid simplify() syntax';
    }
  }

  String _handleGcdFunction(String expression) {
    try {
      final content = expression.substring(4, expression.length - 1).trim();
      final parts = content.split(',');
      if (parts.length != 2) return 'Error: gcd() requires exactly 2 arguments';

      final a = ExpressionPreprocessingUtils.preprocessNativeExpression(
          ExpressionPreprocessingUtils.preprocessExpression(
              parts[0].trim(), _appState));
      final b = ExpressionPreprocessingUtils.preprocessNativeExpression(
          ExpressionPreprocessingUtils.preprocessExpression(
              parts[1].trim(), _appState));
      return _engine.gcd(a, b);
    } catch (e) {
      return 'Error: Invalid gcd() syntax';
    }
  }

  String _handleLcmFunction(String expression) {
    try {
      final content = expression.substring(4, expression.length - 1).trim();
      final parts = content.split(',');
      if (parts.length != 2) return 'Error: lcm() requires exactly 2 arguments';

      final a = ExpressionPreprocessingUtils.preprocessNativeExpression(
          ExpressionPreprocessingUtils.preprocessExpression(
              parts[0].trim(), _appState));
      final b = ExpressionPreprocessingUtils.preprocessNativeExpression(
          ExpressionPreprocessingUtils.preprocessExpression(
              parts[1].trim(), _appState));
      return _engine.lcm(a, b);
    } catch (e) {
      return 'Error: Invalid lcm() syntax';
    }
  }

  /// Accept both flat and tuple bounds, matching the worksheet dispatcher.
  Future<String> _handleIntegrateFunction(String expression) async {
    final args = parseIntegralArguments(expression);
    if (args == null) {
      return 'Error: integrate(expr, var), integrate(expr, var, lower, upper) or integrate(expr, (var, lower, upper)) expected';
    }
    final body = ExpressionPreprocessingUtils.preprocessNativeExpression(
        ExpressionPreprocessingUtils.preprocessExpression(args[0], _appState));
    final lower = args.length == 4 ? args[2] : null;
    final upper = args.length == 4 ? args[3] : null;
    return _runEngineOpMaybeAsync('integrate', body,
        arg2: args[1],
        arg3: lower,
        arg4: upper,
        fallback: () => _engine.integrate(body, args[1], lower, upper));
  }

  /// limit(expr, var, point)
  Future<String> _handleLimitFunction(String expression) async {
    try {
      final content = expression.substring(6, expression.length - 1).trim();
      final parts = content.split(',').map((s) => s.trim()).toList();
      if (parts.length != 3) {
        return 'Error: limit(expr, var, point) expected';
      }
      final preprocessedExpr =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
        ExpressionPreprocessingUtils.preprocessExpression(parts[0], _appState),
      );
      return _runEngineOpMaybeAsync('limit', preprocessedExpr,
          arg2: parts[1],
          arg3: parts[2],
          fallback: () => _engine.limit(preprocessedExpr, parts[1], parts[2]));
    } catch (e) {
      return 'Error: Invalid limit() syntax';
    }
  }

  /// series(expr, var, order?) — Maclaurin; taylor(expr, var, x0?, order?)
  /// — expansion about x0. Defaults: x0 = 0, order = 6.
  Future<String> _handleSeriesFunction(String expression) async {
    try {
      final open = expression.indexOf('(');
      final content =
          expression.substring(open + 1, expression.length - 1).trim();
      final parts = content.split(',').map((s) => s.trim()).toList();
      if (parts.length < 2 || parts.length > 4) {
        return 'Error: taylor(expr, var, point, order) expected';
      }
      final isTaylor = expression.startsWith('taylor');
      String point = '0';
      var order = 6;
      if (parts.length == 4) {
        point = parts[2];
        order = int.tryParse(parts[3]) ?? -1;
      } else if (parts.length == 3) {
        // taylor's 3rd arg is the expansion point; series' is the order.
        if (isTaylor) {
          point = parts[2];
        } else {
          order = int.tryParse(parts[2]) ?? -1;
        }
      }
      if (order < 1 || order > 64) return 'Error: order must be in 1..64';
      final preprocessedExpr =
          ExpressionPreprocessingUtils.preprocessNativeExpression(
        ExpressionPreprocessingUtils.preprocessExpression(parts[0], _appState),
      );
      return _runEngineOpMaybeAsync('series', preprocessedExpr,
          arg2: parts[1],
          arg3: point,
          arg4: order.toString(),
          fallback: () => _engine.series(preprocessedExpr, parts[1],
              point: point, order: order));
    } catch (e) {
      return 'Error: Invalid taylor()/series() syntax';
    }
  }

  /// linsolve(eq1; eq2; ..., x, y, ...) — symbolic linear-system solve.
  /// Equations are ';'-separated (so "," can separate the unknowns);
  /// each equation may be "lhs = rhs" or an expression implicitly = 0.
  Future<String> _handleLinsolveFunction(String expression) async {
    try {
      final args = parseLinearSystemArguments(expression);
      if (args == null) {
        return 'Error: linsolve([eq1,eq2],[x,y]) or linsolve(eq1;eq2,x,y) expected';
      }
      return _runEngineOpMaybeAsync('linsolve', args.equations.join('; '),
          arg2: args.symbols.join(', '),
          fallback: () => _engine.solveLinearSystem(args.equations, args.symbols));
    } catch (e) {
      return 'Error: Invalid linsolve() syntax';
    }
  }

  /// Prompt for an expression + variable, then open the step-by-step
  /// derivative trace dialog. The current LaTeX field's text is used as
  /// the default expression so a user can type a function first and then
  /// tap this button.
  Future<void> _showDifferentiationSteps() async {
    final t = AppLocalizations.of(context);
    final expr = _latexController.text.trim();
    final defaultExpr =
        expr.isEmpty ? 'x*sin(x)' : LatexConversionUtils.fromLatex(expr);
    final defaultVar = ExpressionPreprocessingUtils.detectVariable(defaultExpr);

    final asked = await showFormulaForm(
      context,
      title: t.differentiationStepsTitle,
      action: t.dialogShowSteps,
      rows: [
        [FormulaBlank(t.dialogExpression, initial: defaultExpr, flex: 3)],
        [FormulaBlank(t.dialogVariable, initial: defaultVar)],
      ],
      draw: (v) => '\\frac{d}{d${v[1]}} \\left(${v[0]}\\right)',
    );
    if (asked == null) return;
    final [exprText, varText] = asked;

    final preprocessed =
        ExpressionPreprocessingUtils.preprocessNativeExpression(
      ExpressionPreprocessingUtils.preprocessExpression(exprText, _appState),
    );
    final steps = StepEngine.differentiate(preprocessed, varText, _engine);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StepsDialog(
        title: t.differentiationStepsTitle,
        expression: preprocessed,
        variable: varText,
        steps: steps,
        subtitle: t.differentiationStepsHeader(varText),
      ),
    );
  }

  /// Counterpart to _showDifferentiationSteps: prompts for an equation
  /// (or expression to set to 0) and a variable, then runs StepEngine.solve
  /// and renders the trace.
  Future<void> _showSolveSteps() async {
    final t = AppLocalizations.of(context);
    final raw = _latexController.text.trim();
    final defaultExpr =
        raw.isEmpty ? '2x + 3 = 7' : LatexConversionUtils.fromLatex(raw);
    final defaultVar = ExpressionPreprocessingUtils.detectVariable(defaultExpr);

    final asked = await showFormulaForm(
      context,
      title: t.solveStepsTitle,
      action: t.dialogShowSteps,
      rows: [
        [FormulaBlank(t.solveStepsEquationLabel, initial: defaultExpr, flex: 3)],
        [FormulaBlank(t.solveStepsSolveFor, initial: defaultVar)],
      ],
      draw: (v) => v[0].contains('=') ? v[0] : '${v[0]} = 0',
    );
    if (asked == null) return;
    final [exprText, varText] = asked;

    // Run the input through the same preprocessor as a normal evaluate
    // call so `2x` becomes `2*x`, German commas become dots, etc.
    final preprocessed =
        ExpressionPreprocessingUtils.preprocessNativeExpression(
      ExpressionPreprocessingUtils.preprocessExpression(exprText, _appState),
    );
    final steps = StepEngine.solve(preprocessed, varText, _engine);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StepsDialog(
        title: t.solveStepsTitle,
        expression: preprocessed,
        variable: varText,
        steps: steps,
        subtitle: t.solveStepsHeader(varText),
        headlineLatex: _toLatex(
            preprocessed.contains('=') ? preprocessed : '$preprocessed = 0'),
      ),
    );
  }

  /// Prompt for an integrand + variable, then open the integration
  /// step-by-step dialog. Mirrors _showDifferentiationSteps and
  /// _showSolveSteps; same dialog widget with different headline.
  Future<void> _showIntegrationSteps() async {
    final t = AppLocalizations.of(context);
    final raw = _latexController.text.trim();
    final defaultExpr =
        raw.isEmpty ? 'x^2' : LatexConversionUtils.fromLatex(raw);
    final defaultVar = ExpressionPreprocessingUtils.detectVariable(defaultExpr);

    final asked = await showFormulaForm(
      context,
      title: t.integrationStepsTitle,
      action: t.dialogShowSteps,
      rows: [
        [FormulaBlank(t.integrationStepsIntegrandLabel, initial: defaultExpr, flex: 3)],
        [FormulaBlank(t.integrationStepsWrt, initial: defaultVar)],
      ],
      draw: (v) => '\\int ${v[0]} \\, d${v[1]}',
    );
    if (asked == null) return;
    final [exprText, varText] = asked;

    final preprocessed =
        ExpressionPreprocessingUtils.preprocessNativeExpression(
      ExpressionPreprocessingUtils.preprocessExpression(exprText, _appState),
    );
    final steps = StepEngine.integrate(preprocessed, varText, _engine);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StepsDialog(
        title: t.integrationStepsTitle,
        expression: preprocessed,
        variable: varText,
        steps: steps,
        subtitle: t.integrationStepsHeader(varText),
        headlineLatex: r'\int ' + _toLatex(preprocessed) + r' \, d' + varText,
      ),
    );
  }

  /// Long-press OR right-click on a history entry opens a context menu
  /// with copy/reuse + the same math actions exposed on the function-tile
  /// menu (Show on graph, Analyze, Differentiate, Integrate, Solve f=0).
  Future<void> _showHistoryEntryMenu(
      BuildContext context, CalculationEntry entry) async {
    final t = AppLocalizations.of(context);
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        // The menu has ~8 ListTiles; without a scroll wrapper the
        // Column overflows on short bottom sheets (the ~half-screen
        // default modal height). Wrap so it scrolls instead of
        // throwing a layout assertion.
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (operand, label) in [
                (_valueOf(entry), t.historyEntryInsertResult),
                (entry.expression, t.historyEntryInsertExpression),
              ])
                if (operand != null)
                  ListTile(
                    leading: Icon(Icons.keyboard_return, semanticLabel: label),
                    title: Text(label),
                    onTap: () {
                      Navigator.of(ctx).pop();
                      _useOperand(operand);
                    },
                  ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.show_chart,
                    semanticLabel: t.funcCtxShowOnGraph),
                title: Text(t.funcCtxShowOnGraph),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _showOnGraph(entry.expression);
                },
              ),
              ListTile(
                leading:
                    Icon(Icons.analytics, semanticLabel: t.calcIconAnalyze),
                title: Text(t.funcCtxAnalyze),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _analyzeExpression(entry.expression);
                },
              ),
              ListTile(
                leading: Icon(Icons.trending_up,
                    semanticLabel: t.funcCtxDifferentiate),
                title: Text(t.funcCtxDifferentiate),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _latexController.insert('diff(${entry.expression}, x)');
                },
              ),
              ListTile(
                leading:
                    Icon(Icons.area_chart, semanticLabel: t.funcCtxIntegrate),
                title: Text(t.funcCtxIntegrate),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _latexController.insert('integrate(${entry.expression}, x)');
                },
              ),
              ListTile(
                leading: Icon(Icons.lightbulb_outline,
                    semanticLabel: t.calcIconSolve),
                title: Text(t.funcCtxSolve),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _latexController.insert('solve(${entry.expression} = 0, x)');
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.copy, semanticLabel: t.calcIconCopy),
                title: Text(t.historyEntryCopyResult),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _copyResult(context, entry);
                },
              ),
              ListTile(
                leading: Icon(Icons.functions,
                    semanticLabel: t.historyEntryCopyLatex),
                title: Text(t.historyEntryCopyLatex),
                subtitle: Text(t.historyEntryCopyLatexSubtitle,
                    style: Theme.of(ctx).textTheme.bodySmall),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final latex =
                      '${MathDisplayUtils.toHistoryDisplayLatex(entry.expression)} = ${entry.result}';
                  await Clipboard.setData(ClipboardData(text: latex));
                  if (!context.mounted) return;
                  _toast(context, t.historyEntryCopied);
                },
              ),
              ListTile(
                leading:
                    Icon(Icons.share, semanticLabel: t.calcShareLink),
                title: Text(t.calcShareLink),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  await copyShareLink(entry.expression);
                  if (!context.mounted) return;
                  _toast(context, t.calcLinkCopied);
                },
              ),
              if (entry.resultEvidence != null)
                ListTile(
                  leading: Icon(Icons.info_outline,
                      semanticLabel: WorkflowLocalizations.of(context)
                          .text(WorkflowLabel.resultDetails)),
                  title: Text(WorkflowLocalizations.of(context)
                      .text(WorkflowLabel.resultDetails)),
                  onTap: () {
                    final evidence = entry.resultEvidence!;
                    Navigator.of(ctx).pop();
                    showResultEvidenceDialog(context, evidence);
                  },
                ),
              ListTile(
                leading:
                    Icon(Icons.refresh, semanticLabel: t.historyEntryReuse),
                title: Text(t.historyEntryReuse),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _editEntry(entry);
                },
              ),
              ListTile(
                leading: Icon(Icons.delete_outline,
                    semanticLabel: t.historyEntryDelete),
                title: Text(t.historyEntryDelete),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _deleteEntry(context, entry);
                },
              ),
              const Divider(height: 1),
              // Round 91: capture this row into a named slot. Variable
              // is always available (every result is a value). Function
              // is only meaningful when the expression has at least one
              // free identifier the user could parameterise on.
              ListTile(
                leading: Icon(Icons.save_alt,
                    semanticLabel: t.calcIconStoreAsVariable),
                title: Text(t.storeAsVariable),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  final saved = await StoreResultDialogs.promptStoreAsVariable(
                    context: context,
                    value: _valueOf(entry) ?? entry.result,
                  );
                  if (saved != null && context.mounted) {
                    _toast(context, t.storeSavedAs(saved));
                  }
                },
              ),
              if (ExpressionPreprocessingUtils.extractFreeVariables(
                      entry.expression)
                  .isNotEmpty)
                ListTile(
                  leading: Icon(Icons.functions,
                      semanticLabel: t.storeAsFunction),
                  title: Text(t.storeAsFunction),
                  onTap: () async {
                    Navigator.of(ctx).pop();
                    final saved =
                        await StoreResultDialogs.promptStoreAsFunction(
                      context: context,
                      expression: entry.expression,
                    );
                    if (saved != null && context.mounted) {
                      _toast(context, t.storeSavedAs(saved));
                    }
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Round 103 (P6): help-mode tap on a history row opens this modal.
  /// Detection runs on the readable expression — see [detectHistoryHelp]
  /// for the routing table. The modal explains the engine used (or the
  /// "direct evaluation" fallback) and offers a Learn-more deep-link
  /// into the Function Reference plus, where supported, a step-trace
  /// dialog re-rendered live from [StepEngine].
  void _showHistoryHelpModal(BuildContext context, CalculationEntry entry) {
    final info = detectHistoryHelp(entry.expression);
    showDialog<void>(
      context: context,
      builder: (dialogContext) => HistoryRowHelpModal(
        entry: entry,
        info: info,
        onShowSteps: info.hasSteps
            ? () {
                Navigator.of(dialogContext).pop();
                _runStepTraceForHistory(info);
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

  /// Re-runs the appropriate [StepEngine] entry point on the args
  /// extracted from a history expression and opens [StepsDialog].
  /// Mirrors the dialog shape used by the explicit `solve⌄` /
  /// `d/dx⌄` / `∫⌄` keypad buttons, minus the input prompt — values
  /// come from the history row's parsed call. Round 104b lifted the
  /// dispatch into [runHistoryStepTrace] so the Notepad row can share
  /// the same trace without duplicating the switch.
  Future<void> _runStepTraceForHistory(HistoryHelpInfo info) async {
    await runHistoryStepTrace(
      context: context,
      info: info,
      engine: _engine,
      appState: _appState,
    );
  }

  /// Park the given expression in the first free Y-slot and switch to
  /// the Graphing tab. Used by both the history context menu and the
  /// variable-viewer function-tile menu.
  void _showOnGraph(String expression) {
    final slot = _appState.graphFunctions.indexWhere((f) => f.isEmpty);
    if (slot >= 0) {
      _appState.updateFunction(slot, expression);
    }
    widget.onGoToGraphing?.call();
  }

  /// Push the curve-analysis input screen pre-filled with the expression.
  void _analyzeExpression(String expression) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => CurveAnalysisInputScreen(initialFunction: expression),
    ));
  }

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// V1 was a no-cancel watchdog; V2 adds a cancel button via a
  /// monotonic run-id discard pattern. We can't actually `Isolate.kill`
  /// a `compute()` worker, so cancel works by:
  ///   1. Bumping [_runId] when the user taps Cancel.
  ///   2. Popping the overlay and ignoring whatever the worker
  ///      eventually returns.
  /// The bridge call still runs to completion in the background — UI is
  /// unblocked, but the actual computation isn't aborted. Real
  /// isolate-kill cancellation is V3 work.
  int _runId = 0;

  /// Runs [task] and shows the [ProgressOverlay] if it hasn't finished
  /// within 300 ms. The overlay has a Cancel button; tapping it
  /// dismisses the overlay and causes this function to throw
  /// `_CancelledByUserException` (caller catches and surfaces a
  /// friendly "Cancelled" history entry).
  Future<T> _runWithProgress<T>(
    String message,
    Future<T> Function() task,
  ) async {
    final myRunId = ++_runId;
    var overlayOpen = false;
    final watchdog = Timer(const Duration(milliseconds: 300), () {
      if (!mounted || myRunId != _runId) return;
      overlayOpen = true;
      _busyMessage = message;
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
          canPop: false,
          child: ProgressOverlay(
            isVisible: true,
            title: _busyMessage,
            onCancel: () {
              _runId++; // invalidate the in-flight task
              // V3: actually kill the worker isolate. The pending
              // future completes with EngineCancelled, which the
              // catch below reraises as _CancelledByUserException.
              EngineService.cancelInFlight();
              if (mounted) {
                Navigator.of(context, rootNavigator: true).pop();
              }
            },
          ),
        ),
      );
    });
    try {
      final result = await task();
      if (myRunId != _runId) {
        throw const _CancelledByUserException();
      }
      return result;
    } on EngineCancelled {
      throw const _CancelledByUserException();
    } finally {
      watchdog.cancel();
      if (overlayOpen && mounted && myRunId == _runId) {
        Navigator.of(context, rootNavigator: true).pop();
      }
    }
  }

  /// Heuristic dispatch: when the input looks slow enough, route the
  /// engine op through the worker isolate with the progress overlay;
  /// otherwise call [fallback] synchronously. The async branch uses
  /// [EngineService.runOpAsync] which serializes (op kind + args)
  /// across the isolate boundary.
  Future<String> _runEngineOpMaybeAsync(
    String op,
    String arg1, {
    String? arg2,
    String? arg3,
    String? arg4,
    required String Function() fallback,
  }) async {
    if (!mounted) return 'Error: cancelled';
    final operation = EngineOp(op, arg1, arg2, arg3, arg4);
    final testOperation = widget.engineOpForTesting;
    if (testOperation != null) {
      final computed = await testOperation(operation);
      _resultEvidence = computed.evidence;
      return computed.value;
    }
    if (!EngineService.shouldRunAsync(arg1)) {
      _engine.lastResultEvidence = null;
      final computed = describeEngineResult(_engine, operation, fallback());
      _resultEvidence = computed.evidence;
      return computed.value;
    }
    try {
      final computed = await _runWithProgress(
        AppLocalizations.of(context).calculating,
        () => EngineService.runOpDetailedAsync(operation),
      );
      _resultEvidence = computed.evidence;
      return computed.value;
    } on _CancelledByUserException {
      return 'Error: cancelled';
    }
  }

  void _toggleHistorySearch() {
    setState(() {
      _historySearchOpen = !_historySearchOpen;
      if (!_historySearchOpen) _historySearchController.clear();
    });
    if (_historySearchOpen) {
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _historySearchOpen) _historySearchFocusNode.requestFocus();
      });
    } else {
      _focusInput();
    }
  }

  /// Save the visible history to a portable file.
  Future<void> _saveHistoryToFile() async {
    final t = WorkflowLocalizations.of(context);
    try {
      final path =
          await CalculatorHistoryFile.save(List.of(_appState.history));
      if (!mounted) return;
      // A null path is a cancelled picker on native, and on web it means the
      // bytes were handed to the browser as a download. Never claim a file
      // exists when the platform did not confirm one.
      if (path == null && !kIsWeb) return;
      _toast(
          context,
          path == null
              ? t.text(WorkflowLabel.historyFileUnsaved)
              : t.text(WorkflowLabel.historyFileSaved));
    } catch (error) {
      if (!mounted) return;
      _toast(context, t.text(WorkflowLabel.historyFileFailed, '$error'));
    }
  }

  /// Replace the history with the contents of a portable history file.
  Future<void> _openHistoryFromFile() async {
    final t = WorkflowLocalizations.of(context);
    if (_historyImportInProgress) {
      _toast(context, t.text(WorkflowLabel.historyFileImportBusy));
      return;
    }
    _historyImportInProgress = true;
    try {
      var confirmedHistory = List<CalculationEntry>.of(_appState.history);
      final confirmed = await _confirmHistoryReplacement(t);
      if (confirmed != true || !mounted) return;
      final entries = await (widget.historyFileOpenForTesting ??
          CalculatorHistoryFile.open)();
      // Null is a cancelled picker; an invalid file throws instead, which
      // leaves the current history untouched.
      if (entries == null || !mounted) return;
      while (true) {
        // Wait for late calculations before deciding what will be replaced.
        while (_calculationPending != null) {
          await _calculationPending!.future;
          if (!mounted) return;
        }
        if (listEquals(confirmedHistory, _appState.history)) break;
        // The confirmation did not cover new results that appeared while the
        // picker or a calculation was open. Ask again, and check again after
        // the dialog, since the history could change while it is displayed.
        confirmedHistory = List<CalculationEntry>.of(_appState.history);
        if (await _confirmHistoryReplacement(t, changed: true) != true ||
            !mounted) {
          return;
        }
      }
      await _appState.replaceHistory(entries);
      if (!mounted) return;
      setState(() {});
      _toast(
          context,
          listEquals(entries, _appState.history)
              ? t.text(WorkflowLabel.historyFileReplaced, '${entries.length}')
              : t.text(WorkflowLabel.historyFileReplacedWithChanges));
    } catch (error) {
      if (!mounted) return;
      _toast(context, t.text(WorkflowLabel.historyFileFailed, '$error'));
    } finally {
      _historyImportInProgress = false;
    }
  }

  Future<bool?> _confirmHistoryReplacement(WorkflowLocalizations t,
      {bool changed = false}) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.text(WorkflowLabel.openHistoryFile)),
        content: Text(t.text(changed
            ? WorkflowLabel.historyFileChangedNotice
            : WorkflowLabel.historyFileReplaceNotice)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).cancel),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t.text(WorkflowLabel.openHistoryFile)),
          ),
        ],
      ),
    );
  }

  void _confirmClearHistory() {
    final t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.clearHistory),
        content: Text(t.clearHistoryConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              _appState.clearHistory();
              if (_historySearchOpen) {
                _toggleHistorySearch();
              } else {
                // The toolbar reads the history directly, and the clear
                // path previously only rebuilt when search was open.
                setState(() {});
              }
              Navigator.of(context).pop();
            },
            child: Text(t.clearAll),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerHover: (_) => _wakeEditor(),
        onPointerDown: (_) => _wakeEditor(),
        child: _buildScreen(context),
      );

  Widget _buildKeypad() => CalculatorKeypad(
        tabController: _tabController,
        onButtonPressed: _onButtonPressed,
        localizations: AppLocalizations.of(context),
        appState: _appState,
        onVariableTap: (name) {
          final saved = ExpressionPreprocessingUtils.isAnswerName(name)
              ? _appState.userVariables[name]
              : null;
          if (saved == null) {
            _latexController.insert(name);
          } else {
            _useOperand('($saved)');
          }
        },
        onFunctionTap: (name) => _insertSnippet('$name(|)'),
        onStoreResult: _storeLastResult,
        onGoToGraphing: widget.onGoToGraphing,
        onGoToAnalysis: widget.onGoToAnalysis,
        extendedKeys: true,
      );

  /// What is needed all the time stays visible, the rest is in one menu.
  Widget _toolbar() {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          // While help mode is on, keys explain themselves instead of working;
          // the way out must be in sight.
          ListenableBuilder(
            listenable: _appState.calculatorChanges,
            builder: (context, _) => _appState.helpMode
                ? IconButton(
                    icon: Icon(Icons.help,
                        size: 22, semanticLabel: t.calcIconDisableHelpMode),
                    color: scheme.primary,
                    tooltip: t.helpModeDisableTooltip,
                    onPressed: _appState.toggleHelpMode,
                  )
                : const SizedBox.shrink(),
          ),
          IconButton(
            key: const ValueKey('calculator-library'),
            icon: Icon(Icons.manage_search,
                size: 22, semanticLabel: t.libraryTitle),
            color: scheme.onSurfaceVariant,
            tooltip: t.libraryTitle,
            onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const CalculatorLibraryDialog()),
          ),
          if (typesOnKeyboard)
            IconButton(
              key: const ValueKey('keypad-toggle'),
              icon: const Icon(Icons.dialpad, size: 20),
              color: _keypad ? scheme.primary : scheme.onSurfaceVariant,
              tooltip: _keypad ? t.keypadHide : t.keypadShow,
              onPressed: _toggleKeypad,
            ),
          _menu(),
        ],
      ),
    );
  }

  Widget _menu() {
    final scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<VoidCallback>(
      icon: Icon(Icons.more_vert, size: 22, color: scheme.onSurfaceVariant),
      tooltip:
          WorkflowLocalizations.of(context).text(WorkflowLabel.calculatorMenu),
      onSelected: (action) => action(),
      itemBuilder: (context) {
        final t = AppLocalizations.of(context);
        final w = WorkflowLocalizations.of(context);
        final history = _appState.history.isNotEmpty;
        PopupMenuItem<VoidCallback> item(
                IconData icon, String label, VoidCallback action) =>
            PopupMenuItem(
              value: action,
              height: 40,
              child: Row(
                children: [
                  Icon(icon, size: 20, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Flexible(child: Text(label)),
                ],
              ),
            );
        final asText = _inputBar.currentState?.asText ?? _asText;
        return [
          item(Icons.camera_alt_outlined, t.calcScanMath,
              () => _launchOcr(this.context)),
          item(Icons.draw_outlined, t.calcWriteMath, _writeMath),
          item(
              asText ? Icons.functions : Icons.text_fields,
              asText ? t.inputAsFormula : t.inputAsText,
              () => _inputBar.currentState?.toggleEditor()),
          const PopupMenuDivider(),
          if (history) ...[
            item(Icons.search, t.searchHistory, _toggleHistorySearch),
            item(
                _showLatexHistory ? Icons.text_fields : Icons.functions,
                _showLatexHistory ? t.historyAsText : t.historyAsFormulas,
                () => setState(() => _showLatexHistory = !_showLatexHistory)),
            item(Icons.save_outlined, w.text(WorkflowLabel.saveHistoryFile),
                _saveHistoryToFile),
          ],
          // Offered with an empty history too: that is exactly when a saved
          // file is wanted.
          item(Icons.folder_open, w.text(WorkflowLabel.openHistoryFile),
              _openHistoryFromFile),
          if (history)
            item(Icons.delete_outline, t.clearHistory, _confirmClearHistory),
          const PopupMenuDivider(),
          item(Icons.numbers, t.settingsNumberFormat,
              () => showResultFormatDialog(this.context)),
          if (widget.onOpenCommands != null)
            item(Icons.keyboard_command_key,
                w.text(WorkflowLabel.searchCommands), widget.onOpenCommands!),
          item(Icons.menu_book_outlined, t.workedExamplesTitle, _openExamples),
          item(Icons.help_outline, t.calcIconHelpMode,
              _appState.toggleHelpMode),
        ];
      },
    );
  }

  Widget _buildScreen(BuildContext context) {
    return DropTarget(
      onDragDone: (detail) async {
        setState(() => _isDragging = false);
        if (detail.files.isNotEmpty) {
          await _processDroppedFile(detail.files.first);
        }
      },
      onDragEntered: (detail) {
        setState(() => _isDragging = true);
      },
      onDragExited: (detail) {
        setState(() => _isDragging = false);
      },
      child: Stack(
        children: [
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (_, event) => identical(event, _consumedEvent)
                ? KeyEventResult.handled
                : KeyEventResult.ignored,
            child: KeyboardListener(
            focusNode: _calculatorFocusNode,
            // autofocus is off on purpose: MainScreen calls requestFocus() when this
            // becomes the active pane. Two KeyboardListener(autofocus: true) instances
            // alive at once (calc + graph + editor in the wide split) crash the
            // focus tree after a few clicks.
            onKeyEvent: (KeyEvent event) {
              final handled = _handleKeyboardInput(event);
              if (handled) {
                _focusInput();
              }
            },
            child: SafeArea(
              child: LayoutBuilder(builder: (context, constraints) {
                // The keyboard of a phone takes the place of the keypad.
                final keypad = _keypad && View.of(context).viewInsets.bottom == 0;
                // In line with the text in the box of the input.
                final margin =
                    _atStart && constraints.maxWidth >= 480 ? 28.0 : 16.0;
                // A phone on its side has no height for keys below the input.
                final beside = keypad &&
                    constraints.maxHeight < 480 &&
                    constraints.maxWidth >= 600;
                final column = Column(
                children: [
                  // History display section
                  Expanded(
                    flex: 3,
                    child: Column(
                      children: [
                        _toolbar(),
                        if (_historySearchOpen && _appState.history.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                            child: TextField(
                              controller: _historySearchController,
                              focusNode: _historySearchFocusNode,
                              decoration: InputDecoration(
                                isDense: true,
                                prefixIcon: Icon(Icons.search,
                                    size: 18,
                                    semanticLabel:
                                        WorkflowLocalizations.of(context)
                                            .text(WorkflowLabel.search)),
                                hintText: AppLocalizations.of(context)
                                    .searchHistoryHint,
                                border: fieldBorder(context, named: false), filled: true,
                                suffixIcon: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (_historySearchController.text.isNotEmpty)
                                      IconButton(
                                        icon: const Icon(Icons.clear, size: 18),
                                        tooltip: AppLocalizations.of(context)
                                            .clearSearchTooltip,
                                        onPressed: _historySearchController.clear,
                                      ),
                                    IconButton(
                                      icon: const Icon(Icons.close, size: 18),
                                      tooltip: WorkflowLocalizations.of(context)
                                          .text(WorkflowLabel.close),
                                      onPressed: _toggleHistorySearch,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),

                        // History list
                        Expanded(
                          child: ListenableBuilder(
                              listenable: _appState.calculatorChanges,
                              builder: (context, child) {
                                if (_appState.history.isEmpty) {
                                  return Align(
                                    alignment: _atStart
                                        ? Alignment.bottomLeft
                                        : Alignment.bottomRight,
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(
                                          horizontal: margin,
                                          vertical: 12),
                                      child: StartExamples(
                                        alignment: _atStart
                                            ? WrapAlignment.start
                                            : WrapAlignment.end,
                                        onExample: _useExample,
                                        onTour: _appState.onboardingDismissed
                                            ? null
                                            : widget.onTour,
                                      ),
                                    ),
                                  );
                                }

                                final q =
                                    _debouncedSearchQuery.trim().toLowerCase();
                                final entries = q.isEmpty
                                    ? _appState.history
                                    : _appState.history
                                        .where((e) =>
                                            e.expression
                                                .toLowerCase()
                                                .contains(q) ||
                                            e.result
                                                .toLowerCase()
                                                .contains(q) ||
                                            _appState
                                                .showResult(e.result)
                                                .toLowerCase()
                                                .contains(q))
                                        .toList();

                                if (entries.isEmpty) {
                                  return Center(
                                    child: Text(
                                      AppLocalizations.of(context)
                                          .historyNoMatches,
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant),
                                    ),
                                  );
                                }

                                return ListView.builder(
                                  itemCount: entries.length,
                                  reverse: true,
                                  itemBuilder: (context, index) {
                                    final entry = entries[index];
                                    return Padding(
                                      padding: EdgeInsets.symmetric(
                                          horizontal: margin,
                                          vertical: 8),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _historyRow(context, entry),
                                          if (identical(entry, _appState.history.first))
                                            if (_meantBy(entry) case final meant?)
                                              _correction(context, entry, meant)
                                            else if (!EngineErrorFormatter.isError(entry.result))
                                            ResultFormatBar(
                                                entry: entry,
                                                atStart: _atStart,
                                                onGraph: _graphOf(entry),
                                                onConvert: (f) =>
                                                    _convertResult(entry, f)),
                                        ],
                                      ),
                                    );
                                  },
                                );
                              }),
                        ),
                      ],
                    ),
                  ),

                  ListenableBuilder(
                    listenable:
                        Listenable.merge([
                      _resultPreview,
                      _previewOf,
                      _inputProblem,
                      _tabController,
                    ]),
                    builder: (context, _) => CalculatorInputBar(
                      key: _inputBar,
                      keypad: keypad,
                      // The number pad has the key.
                      evaluateBelow: (width) =>
                          keypad &&
                          (width >= kSplitKeypadMinWidth ||
                              _tabController.index == 0),
                      controller: _latexController,
                      onResetFocus: _resetFocus,
                      onFieldTap: _focusInput,
                      fieldFocus: _calculatorFocusNode,
                      editorFocus: _editorFocusNode,
                      startAsText: _asText,
                      onAsTextChanged: (asText) {
                        _asText = asText;
                        if (typesOnKeyboard) {
                          _appState.setCalculatorAsText(asText);
                        }
                      },
                      onRecall: _recall,
                      onStrayKey: (event) {
                        if (!_editMathField(event)) return false;
                        _fetchBrowserFocus();
                        return true;
                      },
                      suggestionKeys: _suggestionKeys,
                      suggestionScope: () => _appState.calcScope,
                      prepareSource: (source) =>
                          ExpressionPreprocessingUtils.substituteAns(
                              source, _appState),
                      onEvaluate: () => _onButtonPressed('EXE'),
                      onTextSubmitted: () {
                        _traceInput('screen-text-submitted');
                        if (_latexController.text.isNotEmpty) {
                          _calculate(_latexController.text);
                        }
                      },
                      resultPreview: _appState.showResult(
                          _appState.formatNumber(_resultPreview.value)),
                      previewOf: _previewOf.value,
                      problem: _inputProblem.value.isEmpty
                          ? ''
                          : EngineErrorFormatter.format(_inputProblem.value,
                              AppLocalizations.of(context)),
                      onAngleMode: _appState.setAngleMode,
                    ),
                  ),

                  if (beside)
                    const SizedBox.shrink()
                  else if (keypad && typesOnKeyboard)
                    SizedBox(
                      height: math.min(300, constraints.maxHeight * 0.5),
                      child: _buildKeypad(),
                    )
                  else if (keypad)
                    Expanded(flex: 5, child: _buildKeypad()),
                ],
              );
                if (!beside) return column;
                return Row(children: [
                  Expanded(child: column),
                  Expanded(child: _buildKeypad()),
                ]);
              }),
            ),
          )),
          if (_isDragging)
            Positioned.fill(
              child: Container(
                color: Colors.blue.withValues(alpha: 0.2),
                child: const Center(
                  child: Icon(Icons.upload_file, size: 100, color: Colors.blue),
                ),
              ),
            ),
          if (_isOcrProcessing && _ocrDroppedImage != null)
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: 0.8),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: _ocrImageWidth.toDouble(),
                      height: _ocrImageHeight.toDouble(),
                      child: Stack(
                        children: [
                          Image.memory(_ocrDroppedImage!),
                          if (_ocrCurrentRegionBox != null)
                            Positioned.fromRect(
                              rect: _ocrCurrentRegionBox!,
                              child: Container(
                                decoration: BoxDecoration(
                                  border: Border.all(
                                      color: Colors.greenAccent, width: 6),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Internal signal raised by [CalculatorScreenState._runWithProgress]
/// when the user taps the Cancel button on the progress overlay. The
/// in-flight compute() can't be aborted (Isolate.kill via a real
/// long-lived worker is V3 work), so we mark the run as cancelled and
/// the caller surfaces a friendly "Error: cancelled" entry.
class _CancelledByUserException implements Exception {
  const _CancelledByUserException();
}
