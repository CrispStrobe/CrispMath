// lib/engine/app_state.dart
//
// Singleton app state with a small persistence layer on top of
// shared_preferences. Everything that should survive a relaunch is saved
// the moment it changes:
//   - locale (en/de/fr/es)
//   - number display format
//   - theme mode (system/light/dark)
//   - calculation history (capped at 200 entries)
//   - user variables
//   - graph function slots (Y1..Y30)
//
// JSON-encoded for the collection fields so they stay readable in a prefs
// dump and don't need a separate format-version field today.

import '../utils/logarithms.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/expression_preprocessing_utils.dart';
import '../utils/latex_conversion_utils.dart';
import '../utils/number_separators.dart' show commaIsDecimal, gradIsDegree;
import '../utils/written_dates.dart' show monthFirst;
import '../utils/result_style.dart';
import 'calc/calc_evaluator.dart';
import 'calc/calc_hint.dart';
import 'notepad.dart';
import 'linked_graph.dart';
import 'notepad_plot.dart';
import 'currency_evaluator.dart';
import 'graph_expression.dart';
import 'graph_references.dart';
import 'graph_viewport.dart';
import 'result_evidence.dart';
import 'scene_3d/scene_object.dart';
import 'scene_3d/scene_state.dart';

enum AppStateDomain {
  appearance,
  settings,
  history,
  variables,
  graphs,
  documents,
  scene,
  navigation
}

enum HistoryEntryType { calculation, solve }

enum NumberDisplayFormat { integer, oneDecimal, twoDecimal, auto }

class CalculationEntry {
  final String expression;
  final String result;
  final ResultEvidence? resultEvidence;

  /// The engine's unrounded result string, kept only when display
  /// formatting changed it. `Ans` substitutes this instead of the
  /// rounded [result] so chained calculations don't inherit display
  /// rounding error (`8/3` shown as `2.66666666667`, then `Ans*3`
  /// yielding `8.00000000001` instead of `8`).
  final String? rawResult;

  /// The result before formatting, where neither [result] nor [rawResult]
  /// has it.
  final String? unformatted;

  /// The angle unit at the time, if it decided the result.
  final CalcAngleMode? angleMode;
  final HistoryEntryType type;
  final DateTime lastModified;

  CalculationEntry({
    required this.expression,
    required this.result,
    this.rawResult,
    this.unformatted,
    this.angleMode,
    this.resultEvidence,
    this.type = HistoryEntryType.calculation,
    DateTime? lastModified,
  }) : lastModified = lastModified ?? DateTime.now().toUtc();

  /// What `Ans` should resolve to: full precision when available.
  String get ansValue => rawResult ?? result;

  /// The entry in the style [now] instead of [before].
  CalculationEntry restyled(ResultStyle before, ResultStyle now) {
    final raw = rawResult;
    final source = unformatted ??
        (raw != null && before.format(raw) == result ? raw : result);
    final formatted = now.format(source);
    if (formatted == result) return this;
    return CalculationEntry(
      expression: expression,
      result: formatted,
      rawResult: raw ?? source,
      unformatted: raw == null || raw == source ? null : source,
      angleMode: angleMode,
      resultEvidence: resultEvidence,
      type: type,
      lastModified: lastModified,
    );
  }

  Map<String, dynamic> toJson() => {
        'e': expression,
        'r': result,
        if (resultEvidence != null) 'evidence': resultEvidence!.toJson(),
        if (rawResult != null) 'raw': rawResult,
        if (unformatted != null) 'u': unformatted,
        if (angleMode != null) 'angle': angleMode!.name,
        't': type.name,
        'lm': lastModified.toIso8601String(),
      };

  static CalculationEntry fromJson(Map<String, dynamic> j) => CalculationEntry(
        expression: j['e'] as String? ?? '',
        result: j['r'] as String? ?? '',
        rawResult: j['raw'] as String?,
        unformatted: j['u'] as String?,
        angleMode: CalcAngleMode.values
            .where((m) => m.name == j['angle'])
            .firstOrNull,
        resultEvidence: ResultEvidence.fromJson(j['evidence']),
        type: HistoryEntryType.values.firstWhere(
          (v) => v.name == j['t'],
          orElse: () => HistoryEntryType.calculation,
        ),
        lastModified: j['lm'] != null ? DateTime.tryParse(j['lm']) : null,
      );
}

/// A named, user-defined function. Stored by AppState and inlined by
/// [ExpressionPreprocessingUtils] when the calculator encounters
/// `<name>(<arg>, …)` in an expression. Supports composition via
/// successive expansion passes (`g(f(x))` works as long as both are
/// defined).
///
/// V2 (2026-07-04): multi-letter names and multiple parameters —
/// `dist(a, b) = sqrt(a^2 + b^2)`. V1 single-param definitions load
/// unchanged (legacy `v` key → single-element [params]); the
/// [paramVar] getter is kept so older call sites keep compiling.
class UserFunction {
  /// Identifier used in expressions. ASCII letters/digits, must start
  /// with a letter, lowercased on save. Callers must reject names that
  /// collide with built-ins (`sin`, `gcd`, `Matrix`) via
  /// `ExpressionPreprocessingUtils.isReservedName`.
  final String name;

  /// Parameter variables, in call order. At least one; defaults to
  /// `[x]`.
  final List<String> params;

  /// Right-hand side of the definition. e.g. `x^2 + 1`.
  final String body;

  final DateTime lastModified;

  UserFunction({
    required this.name,
    List<String>? params,
    String? paramVar,
    required this.body,
    DateTime? lastModified,
  })  : params = params ?? [paramVar ?? 'x'],
        lastModified = lastModified ?? DateTime.now().toUtc();

  /// First parameter — back-compat for single-arg call sites.
  String get paramVar => params.isEmpty ? 'x' : params.first;

  int get arity => params.length;

  Map<String, dynamic> toJson() => {
        'n': name,
        'p': params,
        'b': body,
        'lm': lastModified.toIso8601String(),
      };

  static UserFunction fromJson(Map<String, dynamic> j) => UserFunction(
        name: (j['n'] as String? ?? '').toLowerCase(),
        params: (j['p'] as List?)?.cast<String>() ??
            [j['v'] as String? ?? 'x'], // legacy single-param key
        body: j['b'] as String? ?? '',
        lastModified: j['lm'] != null ? DateTime.tryParse(j['lm']) : null,
      );
}

class _StateChannel extends ChangeNotifier {
  void emit() => notifyListeners();
}

class AppState extends ChangeNotifier {
  final _channels = {
    for (final domain in AppStateDomain.values) domain: _StateChannel()
  };
  Listenable changesFor(AppStateDomain domain) => _channels[domain]!;
  late final appearanceChanges = changesFor(AppStateDomain.appearance);
  late final settingsChanges = changesFor(AppStateDomain.settings);
  late final graphChanges = changesFor(AppStateDomain.graphs);
  late final documentChanges = changesFor(AppStateDomain.documents);
  late final sceneChanges = changesFor(AppStateDomain.scene);
  late final navigationChanges = changesFor(AppStateDomain.navigation);
  late final calculatorChanges = Listenable.merge([
    changesFor(AppStateDomain.history),
    changesFor(AppStateDomain.variables),
    graphChanges,
    settingsChanges,
    navigationChanges,
  ]);
  late final notepadChanges = Listenable.merge([
    documentChanges,
    changesFor(AppStateDomain.variables),
    graphChanges,
    settingsChanges,
  ]);

  void _notify(Set<AppStateDomain> domains) {
    for (final domain in domains) {
      _channels[domain]!.emit();
    }
    super.notifyListeners();
  }

  /// Retains the legacy API for imports and callers that mutate collections
  /// directly, while normal setters notify only their affected UI domains.
  @override
  void notifyListeners() => _notify(AppStateDomain.values.toSet());

  static final AppState _instance = AppState._internal();
  factory AppState() => _instance;

  /// Isolated state for tests; production callers use the singleton.
  @visibleForTesting
  AppState.forTesting() : this._internal();

  AppState._internal() {
    graphFunctions = List.generate(_kGraphSlotCount, (_) => '');
    // Default examples — replaced once load() restores user data.
    graphFunctions[0] = _kExampleCurves[0];
    graphFunctions[1] = _kExampleCurves[1];
  }

  static const _kLocale = 'crisp.locale';
  static const _kNumberFormat = 'crisp.numberFormat';
  static const _kExchangeRates = 'crisp.exchangeRates';
  static const _kDecimalPlaces = 'crisp.decimalPlaces';
  static const _kResultNotation = 'crisp.resultNotation';
  static const _kResultDigits = 'crisp.resultDigits';
  static const _kDigitGrouping = 'crisp.digitGrouping';
  static const _kDecimalComma = 'crisp.decimalComma';
  static const _kSecondResult = 'crisp.secondResult';
  static const _kThemeMode = 'crisp.themeMode';
  static const _kHistory = 'crisp.history';
  static const _kVariables = 'crisp.variables';
  static const _kPercentVariables = 'crisp.percentVariables';
  static const _kFunctions = 'crisp.functions';
  static const _kHiddenGraphs = 'crisp.hiddenGraphs';
  static const _kParameters = 'crisp.parameters';
  static const _kExactIntegerMode = 'crisp.exactIntegerMode';
  static const _kAngleMode = 'crisp.angleMode';
  static const _kCalculatorAsText = 'crisp.calculatorAsText';
  static const _kCalculatorKeypad = 'crisp.calculatorKeypad';
  static const _kLibraryRecents = 'crisp.libraryRecents';
  static const _kOnboardingDismissed = 'crisp.onboardingDismissed';
  static const _kLogBaseKnown = 'crisp.logBase10Known';
  static const _kAutoBindSolve = 'crisp.autoBindSolve';
  static const _kUserFunctions = 'crisp.userFunctions';
  static const _kNotepadDocs = 'crisp.notepadDocs'; // legacy migration source
  static const _kNotepadIndex = 'crisp.notepadIndex';
  static String _docKey(String id) =>
      'crisp.notepadDoc.${Uri.encodeComponent(id)}';
  final _dirtyDocIds = <String>{};
  final _storedDocIds = <String>{};
  Future<void> _documentWrites = Future.value();
  int _pendingDocumentWrites = 0;
  /// What a new graph shows
  static const _kExampleCurves = ['sin(x)', 'x^2 - 2'];
  static const _kTextScale = 'crisp.textScale';
  static const _kHighContrast = 'crisp.highContrast';
  static const _kCurrentNotepadDoc = 'crisp.currentNotepadDoc';
  static const _kGraphLinks = 'crisp.graphLinks';
  static const _kScene3D = 'crisp.scene3d';
  static const _kCrispAssistApiUrl = 'crisp.copilot.apiUrl';
  static const _kCrispAssistApiKey = 'crisp.copilot.apiKey';
  static const _kCrispAssistModel = 'crisp.copilot.model';

  static const int _kGraphSlotCount = 30;
  static const int _kHistoryCap = 200;

  /// Maximum number of history entries kept in memory and on disk. Portable
  /// history files (`CalculatorHistoryFile.maxEntries`) use the same cap.
  static const int historyCap = _kHistoryCap;

  SharedPreferences? _prefs;
  bool _loaded = false;
  bool get isLoaded => _loaded;

  Locale _locale = const Locale('en');
  Locale get locale => _locale;

  NumberDisplayFormat _numberFormat = NumberDisplayFormat.auto;
  NumberDisplayFormat get numberFormat => _numberFormat;

  /// Arbitrary-N decimal-places setting. Replaces the
  /// [NumberDisplayFormat] enum's hard-coded 0/1/2-only choices.
  /// `-1` means "auto" (existing default — keep integers as integers,
  /// non-integer doubles render with Dart's `toString`). `0` ≤ n
  /// means render via `toStringAsFixed(n)`.
  ///
  /// The legacy enum is kept for backwards-compat (existing tests +
  /// older prefs blobs round-trip cleanly) but the int is the
  /// canonical setting now. [setNumberFormat] migrates to the int.
  int _decimalPlaces = -1;
  int get decimalPlaces => _decimalPlaces;

  ResultNotation _resultNotation = ResultNotation.automatic;
  int _resultDigits = ResultStyle.defaultDigits;
  DigitGrouping _digitGrouping = DigitGrouping.none;
  /// Null until it is chosen: then the language decides.
  bool? _decimalCommaChoice;
  bool get _decimalComma =>
      _decimalCommaChoice ??
      const {'de', 'fr', 'es'}.contains(_locale.languageCode);

  static const _languages = {'en', 'de', 'fr', 'es'};

  /// The languages of the device, the preferred one first.
  @visibleForTesting
  static List<Locale> Function() deviceLocales =
      () => PlatformDispatcher.instance.locales;

  /// The language of the device, as long as none is chosen.
  static Locale get _deviceLocale {
    for (final l in deviceLocales()) {
      if (_languages.contains(l.languageCode)) return Locale(l.languageCode);
    }
    return const Locale('en');
  }

  /// `05/12/2027` is in May for English in the United States.
  bool get _monthFirst =>
      _locale.languageCode == 'en' &&
      deviceLocales().firstOrNull?.countryCode == 'US';

  SecondResult _secondResult = SecondResult.none;

  /// The form shown below each result.
  SecondResult get secondResultForm => _secondResult;

  /// How results look, here and in the notepad.
  ResultStyle get resultStyle => ResultStyle(
      notation: _resultNotation,
      decimalPlaces: _decimalPlaces,
      digits: _resultDigits,
      exactIntegers: _exactIntegerMode,
      grouping: _digitGrouping,
      decimalComma: _decimalComma,
      language: _locale.languageCode);

  ThemeMode _themeMode = ThemeMode.system;
  ThemeMode get themeMode => _themeMode;

  double _textScale = 1.0;
  double get textScale => _textScale;

  bool _highContrast = false;
  bool get highContrast => _highContrast;

  /// When true (default), integer-shaped engine results like `100!` are
  /// kept verbatim — full digit string preserved through the display
  /// pipeline rather than going through a lossy double round-trip.
  /// Toggle off to fall back to the old `numberFormat`-driven behavior
  /// (handy if someone wants compact scientific-notation displays even
  /// for big factorials).
  bool _exactIntegerMode = true;
  bool get exactIntegerMode => _exactIntegerMode;

  /// How numeric trigonometry reads a plain number. Symbolic algebra, graphs
  /// and calculus always use radians.
  CalcAngleMode _angleMode = CalcAngleMode.radians;
  bool _calculatorAsText = true;
  bool _calculatorKeypad = false;
  CalcAngleMode get angleMode => _angleMode;

  /// What the extended calculator language may refer to.
  CalcScope get calcScope => CalcScope(
        variables: calculatorVariables,
        functions: userFunctions.map((name, f) =>
            MapEntry(name, CalcUserFunction(f.params, f.body))),
        angleMode: _angleMode,
      );

  /// True once the user has completed or skipped the first-launch tour
  /// (or pressed "Don't show again" from the Settings re-trigger). The
  /// main screen checks this on each launch and shows the
  /// `OnboardingTour` overlay when false.
  bool _onboardingDismissed = false;
  bool get onboardingDismissed => _onboardingDismissed;

  /// Saved work written when `log` was still the natural logarithm: names of
  /// notes, functions and graphs. Empty once the notice was closed.
  List<String> _worksWithLog = const [];
  List<String> get worksWithLog => _worksWithLog;

  void setLogBaseKnown() {
    _worksWithLog = const [];
    _prefs?.setBool(_kLogBaseKnown, true);
  }

  List<String> _findWorksWithLog() {
    bool uses(String text) => readLogarithms(text) != text;
    return [
      for (final doc in notepadDocuments.values)
        if (doc.lines.any((l) => uses(l.source))) doc.name,
      for (final f in userFunctions.values)
        if (uses(f.body)) f.name,
      for (final g in graphFunctions)
        if (uses(g)) 'y = $g',
    ];
  }

  /// When true, `solve(eq, x)` in the calculator/notepad also stores
  /// the solution into `AppState.userVariables` (variable `x`), so a
  /// subsequent `x + 1`-style expression resolves with that value.
  /// Default off — standard CAS behavior is stateless (Mathematica,
  /// SymPy, TI all return a solution without rebinding the variable).
  /// Multi-solution results pick the first numeric value; if no
  /// numeric value can be extracted nothing is stored.
  bool _autoBindSolve = false;
  bool get autoBindSolve => _autoBindSolve;

  /// Round 101 (P6): app-wide help mode. When true, target widgets
  /// on Calculator + Notepad render a dotted-blue outline as an
  /// affordance hint; tap handling is layered on in Rounds 102-104.
  /// Ephemeral — not persisted across launches (help mode is a
  /// momentary exploration state, not a sticky preference).
  bool _helpMode = false;
  bool get helpMode => _helpMode;

  // ---- CrispAssist settings (persisted) ---------------------------------

  String _crispAssistApiUrl = '';
  String get crispAssistApiUrl => _crispAssistApiUrl;

  String _crispAssistApiKey = '';
  String get crispAssistApiKey => _crispAssistApiKey;

  String _crispAssistModel = 'claude-sonnet-4-20250514';
  String get crispAssistModel => _crispAssistModel;

  /// True when the user has configured a working CrispAssist provider.
  bool get crispAssistEnabled =>
      _crispAssistApiUrl.isNotEmpty && _crispAssistApiKey.isNotEmpty;

  /// Read persisted settings into memory. Must be awaited before runApp.
  /// Pass `force: true` (from tests) to re-read prefs after they've been
  /// mocked with new values — production callers should leave this alone.
  Future<void> load({bool force = false}) async {
    if (_loaded && !force) return;
    if (_loaded) await flushPersistence();
    _dirtyDocIds.clear();
    _storedDocIds.clear();
    // Reset to defaults before reading so an empty mock prefs map gives
    // defaults instead of whatever the previous test left behind.
    _locale = _deviceLocale;
    _numberFormat = NumberDisplayFormat.auto;
    _decimalPlaces = -1;
    _resultNotation = ResultNotation.automatic;
    _resultDigits = ResultStyle.defaultDigits;
    _digitGrouping = DigitGrouping.none;
    _decimalCommaChoice = null;
    _secondResult = SecondResult.none;
    _themeMode = ThemeMode.system;
    _exactIntegerMode = true;
    _angleMode = CalcAngleMode.radians;
    _calculatorAsText = true;
    _calculatorKeypad = false;
    _libraryRecents = const [];
    _onboardingDismissed = false;
    _worksWithLog = const [];
    _textScale = 1.0;
    _highContrast = false;
    _autoBindSolve = false;
    _crispAssistApiUrl = '';
    _crispAssistApiKey = '';
    _crispAssistModel = 'claude-sonnet-4-20250514';
    _helpMode = false;
    history.clear();
    userVariables.clear();
    userFunctions.clear();
    functionParameters.clear();
    graphLinks.clear();
    _linkViewSignatures.clear();
    _requestedGraph = null;
    _requestedTab = null;
    _requestedNotepadLine = null;
    notepadDocuments.clear();
    _currentNotepadDocId = null;
    for (var i = 0; i < graphFunctions.length; i++) {
      graphFunctions[i] = '';
    }
    hiddenGraphs.clear();
    // Restore the demo examples; user data (if any) overwrites them below.
    graphFunctions[0] = _kExampleCurves[0];
    graphFunctions[1] = _kExampleCurves[1];

    try {
      _prefs = await SharedPreferences.getInstance();
      CurrencyEvaluator.current = null;
      if (_prefs!.getString(_kExchangeRates) case final String stored) {
        try {
          final json = jsonDecode(stored) as Map;
          CurrencyEvaluator.current = ExchangeRates.read(
              json, DateTime.parse('${json['since']}'));
        } catch (_) {
          // The bundled rates are always there.
        }
      }
      final lang = _prefs!.getString(_kLocale);
      if (lang != null && _languages.contains(lang)) {
        _locale = Locale(lang);
      }
      final formatName = _prefs!.getString(_kNumberFormat);
      if (formatName != null) {
        _numberFormat = NumberDisplayFormat.values.firstWhere(
          (v) => v.name == formatName,
          orElse: () => NumberDisplayFormat.auto,
        );
        // Migrate legacy enum to the int. Persisted int takes
        // precedence (read just below); this line only matters when
        // the saved blob predates the int setting.
        _decimalPlaces = _enumToDecimalPlaces(_numberFormat);
      }
      final dp = _prefs!.getInt(_kDecimalPlaces);
      if (dp != null) _decimalPlaces = dp;
      _resultNotation =
          _named(ResultNotation.values, _prefs!.getString(_kResultNotation)) ??
              ResultNotation.automatic;
      _resultDigits = (_prefs!.getInt(_kResultDigits) ??
              ResultStyle.defaultDigits)
          .clamp(ResultStyle.minDigits, ResultStyle.maxDigits);
      _digitGrouping =
          _named(DigitGrouping.values, _prefs!.getString(_kDigitGrouping)) ??
              DigitGrouping.none;
      _decimalCommaChoice = _prefs!.getBool(_kDecimalComma);
      commaIsDecimal = _decimalComma;
      gradIsDegree = _locale.languageCode == 'de';
    monthFirst = _monthFirst;
      _secondResult =
          _named(SecondResult.values, _prefs!.getString(_kSecondResult)) ??
              SecondResult.none;
      final themeName = _prefs!.getString(_kThemeMode);
      if (themeName != null) {
        _themeMode = ThemeMode.values.firstWhere(
          (v) => v.name == themeName,
          orElse: () => ThemeMode.system,
        );
      }
      final textScale = _prefs!.getDouble(_kTextScale);
      if (textScale != null) _textScale = textScale.clamp(0.8, 1.5);
      final hc = _prefs!.getBool(_kHighContrast);
      if (hc != null) _highContrast = hc;
      final exactMode = _prefs!.getBool(_kExactIntegerMode);
      if (exactMode != null) _exactIntegerMode = exactMode;
      _calculatorAsText = _prefs!.getBool(_kCalculatorAsText) ?? true;
      _calculatorKeypad = _prefs!.getBool(_kCalculatorKeypad) ?? false;
      final angle = _prefs!.getString(_kAngleMode);
      _angleMode = CalcAngleMode.values.where((m) => m.name == angle).firstOrNull ??
          CalcAngleMode.radians;
      _libraryRecents = List.unmodifiable(
          _prefs!.getStringList(_kLibraryRecents) ?? const <String>[]);
      final onboarded = _prefs!.getBool(_kOnboardingDismissed);
      if (onboarded != null) _onboardingDismissed = onboarded;
      final autoBind = _prefs!.getBool(_kAutoBindSolve);
      if (autoBind != null) _autoBindSolve = autoBind;
      _crispAssistApiUrl = _prefs!.getString(_kCrispAssistApiUrl) ?? '';
      _crispAssistApiKey = _prefs!.getString(_kCrispAssistApiKey) ?? '';
      _crispAssistModel =
          _prefs!.getString(_kCrispAssistModel) ?? 'claude-sonnet-4-20250514';
      final udfJson = _prefs!.getString(_kUserFunctions);
      if (udfJson != null) {
        try {
          final list = jsonDecode(udfJson) as List<dynamic>;
          for (final raw in list) {
            final f = UserFunction.fromJson(raw as Map<String, dynamic>);
            if (f.name.isNotEmpty) userFunctions[f.name] = f;
          }
        } catch (e) {
          debugPrint('STATE: failed to parse user functions: $e');
        }
      }
      _restoreList<CalculationEntry>(
        key: _kHistory,
        target: history,
        fromJson: (j) => CalculationEntry.fromJson(j as Map<String, dynamic>),
      );
      final varJson = _prefs!.getString(_kVariables);
      if (varJson != null) {
        try {
          final map = jsonDecode(varJson) as Map<String, dynamic>;
          for (final entry in map.entries) {
            userVariables[entry.key] = entry.value.toString();
          }
        } catch (e) {
          debugPrint('STATE: failed to parse variables: $e');
        }
        try {
          final map = jsonDecode(_prefs!.getString(_kPercentVariables) ?? '{}') as Map;
          for (final MapEntry(:key, :value) in map.entries) {
            if (userVariables.containsKey(key)) percentVariables['$key'] = '$value';
          }
        } catch (_) {}
      }
      final funcJson = _prefs!.getString(_kFunctions);
      if (funcJson != null) {
        try {
          final list = jsonDecode(funcJson) as List<dynamic>;
          for (var i = 0; i < graphFunctions.length && i < list.length; i++) {
            graphFunctions[i] = list[i]?.toString() ?? '';
          }
        } catch (e) {
          debugPrint('STATE: failed to parse functions: $e');
        }
      }
      hiddenGraphs.addAll([
        for (final slot in _prefs!.getStringList(_kHiddenGraphs) ?? const [])
          if (int.tryParse(slot) case final int i
              when i >= 0 && i < graphFunctions.length && graphFunctions[i].isNotEmpty)
            i,
      ]);
      final paramJson = _prefs!.getString(_kParameters);
      if (paramJson != null) {
        try {
          final map = jsonDecode(paramJson) as Map<String, dynamic>;
          for (final entry in map.entries) {
            final slot = int.tryParse(entry.key);
            if (slot == null) continue;
            final inner = entry.value as Map<String, dynamic>;
            functionParameters[slot] = {
              for (final p in inner.entries) p.key: (p.value as num).toDouble(),
            };
          }
        } catch (e) {
          debugPrint('STATE: failed to parse parameters: $e');
        }
      }
      final indexJson = _prefs!.getString(_kNotepadIndex);
      var recoverIndex = false;
      List<String>? ids;
      if (indexJson != null) {
        try {
          ids = (jsonDecode(indexJson) as List).cast<String>().toList();
          _storedDocIds.addAll(ids);
        } catch (e) {
          // Individual records remain recoverable if the index was damaged.
          recoverIndex = true;
          ids = [];
          for (final key in _prefs!.getKeys()) {
            if (!key.startsWith('crisp.notepadDoc.')) continue;
            try {
              ids.add(Uri.decodeComponent(
                  key.substring('crisp.notepadDoc.'.length)));
            } catch (_) {
              // Ignore malformed keys without discarding valid records.
            }
          }
          debugPrint('STATE: recovering document index: $e');
        }
        for (final id in ids) {
          try {
            final raw = _prefs!.getString(_docKey(id));
            if (raw == null) continue;
            final doc = NotepadDocument.fromJson(
                jsonDecode(raw) as Map<String, dynamic>);
            if (doc.id == id) notepadDocuments[id] = doc;
          } catch (e) {
            debugPrint('STATE: failed to restore document $id: $e');
          }
        }
      }
      if (indexJson == null || recoverIndex) {
        final legacy = _prefs!.getString(_kNotepadDocs);
        if (legacy != null) {
          try {
            for (final raw in jsonDecode(legacy) as List) {
              final doc =
                  NotepadDocument.fromJson(Map<String, dynamic>.from(raw));
              if (doc.id.isNotEmpty) {
                notepadDocuments.putIfAbsent(doc.id, () => doc);
              }
            }
            _dirtyDocIds.addAll(notepadDocuments.keys);
            await _persistNotepadDocs();
            // Retain the old blob until every new record and index is durable.
            await _prefs!.remove(_kNotepadDocs);
          } catch (e) {
            debugPrint('STATE: failed to migrate notepad documents: $e');
          }
        } else if (recoverIndex && notepadDocuments.isNotEmpty) {
          _dirtyDocIds.addAll(notepadDocuments.keys);
          await _persistNotepadDocs();
        }
      }
      _currentNotepadDocId = _prefs!.getString(_kCurrentNotepadDoc);
      if (notepadDocuments.isNotEmpty &&
          !notepadDocuments.containsKey(_currentNotepadDocId)) {
        _currentNotepadDocId = notepadDocuments.keys.first;
        _persistCurrentNotepadDoc();
      }
      final sceneJson = _prefs!.getString(_kScene3D);
      if (sceneJson != null) {
        try {
          final raw = jsonDecode(sceneJson);
          if (raw is Map) {
            _scene3D = Scene3D.fromJson(Map<String, dynamic>.from(raw));
          }
        } catch (e) {
          debugPrint('STATE: failed to parse scene3D: $e');
        }
      }
    } catch (e) {
      debugPrint('STATE: failed to load prefs: $e');
    }
    final linksJson = _prefs?.getString(_kGraphLinks);
    if (linksJson != null) {
      try {
        final map = jsonDecode(linksJson) as Map;
        for (final entry in map.entries) {
          final slot = int.tryParse(entry.key.toString());
          if (slot != null && slot >= 0 && slot < graphFunctions.length) {
            graphLinks[slot] = LinkedGraphSource.fromJson(
                Map<String, dynamic>.from(entry.value as Map));
          }
        }
        _refreshLinkedGraphs();
      } catch (e) {
        debugPrint('STATE: failed to restore graph links: $e');
      }
    }
    if (_prefs?.getBool(_kLogBaseKnown) != true) {
      _worksWithLog = _findWorksWithLog();
      // New work already means base 10
      if (_worksWithLog.isEmpty) setLogBaseKnown();
    }
    // First-launch seed (decision #7): empty `Untitled` + the static
    // `Welcome` sample. Runs whenever there are zero notepad docs,
    // not just on a literal first launch — if a user deletes every
    // doc (including Welcome) and relaunches, they get a clean slate
    // back. The Welcome sample is always recreated from the constant
    // so its content stays in sync across releases.
    if (notepadDocuments.isEmpty) {
      final untitled = NotepadDocument.fresh(name: 'Untitled');
      final welcome = buildWelcomeNotepadDocument(locale: _locale.languageCode);
      notepadDocuments[untitled.id] = untitled;
      notepadDocuments[welcome.id] = welcome;
      _currentNotepadDocId = untitled.id;
      _dirtyDocIds.addAll(notepadDocuments.keys);
      await _persistNotepadDocs();
      _persistCurrentNotepadDoc();
    }
    _loaded = true;
  }

  void _restoreList<T>({
    required String key,
    required List<T> target,
    required T Function(dynamic) fromJson,
  }) {
    final raw = _prefs?.getString(key);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        target.clear();
        for (final item in decoded) {
          target.add(fromJson(item));
        }
      }
    } catch (e) {
      debugPrint('STATE: failed to restore $key: $e');
    }
  }

  void setLocale(Locale locale) {
    // Also when it is the one of the device, which can change.
    _prefs?.setString(_kLocale, locale.languageCode);
    if (_locale.languageCode == locale.languageCode) return;
    _locale = locale;
    commaIsDecimal = _decimalComma;
    gradIsDegree = _locale.languageCode == 'de';
    monthFirst = _monthFirst;
    _notify({AppStateDomain.appearance, AppStateDomain.settings});
  }

  void setNumberFormat(NumberDisplayFormat format) {
    final dp = _enumToDecimalPlaces(format);
    if (_numberFormat == format && _decimalPlaces == dp) return;
    _numberFormat = format;
    _restyle(() => _decimalPlaces = dp);
    _prefs?.setString(_kNumberFormat, format.name);
    _prefs?.setInt(_kDecimalPlaces, dp);
    _notify({AppStateDomain.settings});
  }

  /// Canonical API for "render numeric results with N decimal places".
  /// `-1` = auto (integer-shaped values stay integers; non-integer
  /// doubles render at 12 significant digits). `0` ≤ N ≤ 15 renders
  /// via `toStringAsFixed(N)`. Values are clamped on the caller side
  /// (the Settings slider goes 0–10).
  void setDecimalPlaces(int n) {
    if (_decimalPlaces == n) return;
    _restyle(() => _decimalPlaces = n);
    // Keep the legacy enum in sync for serialization parity and
    // for any consumer that still reads `numberFormat`. Anything
    // outside the enum's range maps to `auto`.
    _numberFormat = _decimalPlacesToEnum(n);
    _prefs?.setInt(_kDecimalPlaces, n);
    _prefs?.setString(_kNumberFormat, _numberFormat.name);
    _notify({AppStateDomain.settings});
  }

  static T? _named<T extends Enum>(List<T> values, Object? name) =>
      values.where((v) => v.name == name).firstOrNull;

  void setResultNotation(ResultNotation notation) {
    if (_resultNotation == notation) return;
    _restyle(() => _resultNotation = notation);
    _prefs?.setString(_kResultNotation, notation.name);
    _notify({AppStateDomain.settings});
  }

  /// Significant digits of results that have no fixed number of decimals.
  void setResultDigits(int digits) {
    digits = digits.clamp(ResultStyle.minDigits, ResultStyle.maxDigits);
    if (_resultDigits == digits) return;
    _restyle(() => _resultDigits = digits);
    _prefs?.setInt(_kResultDigits, digits);
    _notify({AppStateDomain.settings});
  }

  void setDigitGrouping(DigitGrouping grouping) {
    if (_digitGrouping == grouping) return;
    _digitGrouping = grouping;
    _prefs?.setString(_kDigitGrouping, grouping.name);
    _notify({AppStateDomain.settings});
  }

  void setDecimalComma(bool enabled) {
    if (_decimalComma == enabled) return;
    _decimalCommaChoice = enabled;
    commaIsDecimal = _decimalComma;
    _prefs?.setBool(_kDecimalComma, enabled);
    _notify({AppStateDomain.settings});
  }

  void setSecondResult(SecondResult form) {
    if (_secondResult == form) return;
    _secondResult = form;
    _prefs?.setString(_kSecondResult, form.name);
    _notify({AppStateDomain.settings});
  }

  /// Changes the style and shows past results in it, from their full values.
  void _restyle(void Function() change) {
    final before = resultStyle;
    change();
    final now = resultStyle;
    if (history.isEmpty) return;
    _editHistory((target) {
      for (var i = 0; i < target.length; i++) {
        target[i] = target[i].restyled(before, now);
      }
    });
  }

  static int _enumToDecimalPlaces(NumberDisplayFormat f) {
    switch (f) {
      case NumberDisplayFormat.auto:
        return -1;
      case NumberDisplayFormat.integer:
        return 0;
      case NumberDisplayFormat.oneDecimal:
        return 1;
      case NumberDisplayFormat.twoDecimal:
        return 2;
    }
  }

  static NumberDisplayFormat _decimalPlacesToEnum(int n) {
    switch (n) {
      case 0:
        return NumberDisplayFormat.integer;
      case 1:
        return NumberDisplayFormat.oneDecimal;
      case 2:
        return NumberDisplayFormat.twoDecimal;
      default:
        return NumberDisplayFormat.auto;
    }
  }

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    _prefs?.setString(_kThemeMode, mode.name);
    _notify({AppStateDomain.appearance, AppStateDomain.settings});
  }

  void setTextScale(double scale) {
    scale = scale.clamp(0.8, 1.5);
    if (_textScale == scale) return;
    _textScale = scale;
    _prefs?.setDouble(_kTextScale, scale);
    _notify({AppStateDomain.appearance, AppStateDomain.settings});
  }

  void setHighContrast(bool enabled) {
    if (_highContrast == enabled) return;
    _highContrast = enabled;
    _prefs?.setBool(_kHighContrast, enabled);
    _notify({AppStateDomain.appearance, AppStateDomain.settings});
  }

  void setExactIntegerMode(bool enabled) {
    if (_exactIntegerMode == enabled) return;
    _restyle(() => _exactIntegerMode = enabled);
    _prefs?.setBool(_kExactIntegerMode, enabled);
    _notify({AppStateDomain.settings});
  }

  /// Whether the calculator input is a text field on computers. Phones and
  /// tablets start with the math field, which needs no on-screen keyboard.
  bool get calculatorAsText => _calculatorAsText;

  /// Whether a computer shows the on-screen keypad. Touch devices always do.
  bool get calculatorKeypad => _calculatorKeypad;

  void setCalculatorKeypad(bool shown) {
    if (_calculatorKeypad == shown) return;
    _calculatorKeypad = shown;
    _prefs?.setBool(_kCalculatorKeypad, shown);
  }

  void setCalculatorAsText(bool asText) {
    if (_calculatorAsText == asText) return;
    _calculatorAsText = asText;
    _prefs?.setBool(_kCalculatorAsText, asText);
  }

  void setAngleMode(CalcAngleMode mode) {
    if (_angleMode == mode) return;
    _angleMode = mode;
    _prefs?.setString(_kAngleMode, mode.name);
    _notify({AppStateDomain.settings});
  }

  void setOnboardingDismissed(bool dismissed) {
    if (_onboardingDismissed == dismissed) return;
    _onboardingDismissed = dismissed;
    _prefs?.setBool(_kOnboardingDismissed, dismissed);
    _notify({AppStateDomain.settings});
  }

  void setAutoBindSolve(bool enabled) {
    if (_autoBindSolve == enabled) return;
    _autoBindSolve = enabled;
    _prefs?.setBool(_kAutoBindSolve, enabled);
    _notify({AppStateDomain.settings});
  }

  void setHelpMode(bool enabled) {
    if (_helpMode == enabled) return;
    _helpMode = enabled;
    _notify({AppStateDomain.settings});
  }

  void toggleHelpMode() => setHelpMode(!_helpMode);

  /// Force a rebuild of all listeners without changing state.
  void refresh() => notifyListeners();

  // ---- CrispAssist setters -----------------------------------------------

  void setCrispAssistApiUrl(String url) {
    if (_crispAssistApiUrl == url) return;
    _crispAssistApiUrl = url;
    _prefs?.setString(_kCrispAssistApiUrl, url);
    _notify({AppStateDomain.settings});
  }

  void setCrispAssistApiKey(String key) {
    if (_crispAssistApiKey == key) return;
    _crispAssistApiKey = key;
    _prefs?.setString(_kCrispAssistApiKey, key);
    _notify({AppStateDomain.settings});
  }

  void setCrispAssistModel(String model) {
    if (_crispAssistModel == model) return;
    _crispAssistModel = model;
    _prefs?.setString(_kCrispAssistModel, model);
    _notify({AppStateDomain.settings});
  }

  void setUserFunction(UserFunction fn) {
    userFunctions[fn.name] = fn;
    _persistUserFunctions();
    _notify({AppStateDomain.graphs});
  }

  void removeUserFunction(String name) {
    if (userFunctions.remove(name) != null) {
      _persistUserFunctions();
      _notify({AppStateDomain.graphs});
    }
  }

  void _persistUserFunctions() {
    _prefs?.setString(
      _kUserFunctions,
      jsonEncode(userFunctions.values.map((f) => f.toJson()).toList()),
    );
  }

  Future<void> _persistNotepadDocs() {
    _refreshLinkedGraphs();
    final prefs = _prefs;
    if (prefs == null) return Future.value();
    final ids = notepadDocuments.keys.toSet();
    final changed = <String, String>{};
    for (final id in {..._dirtyDocIds, ...ids.difference(_storedDocIds)}) {
      final doc = notepadDocuments[id];
      if (doc != null) changed[id] = jsonEncode(doc.toJson());
    }
    final removed = _storedDocIds.difference(ids);
    final indexChanged =
        ids.length != _storedDocIds.length || !ids.containsAll(_storedDocIds);
    _dirtyDocIds.clear();
    _storedDocIds
      ..clear()
      ..addAll(ids);
    if (changed.isEmpty && removed.isEmpty && !indexChanged) {
      return _pendingDocumentWrites == 0
          ? Future<void>.value()
          : _documentWrites;
    }
    // Snapshot content now; later edits cannot mutate a queued write. Writes
    // are serialized so an older save can never overwrite a newer edit.
    final previous =
        _pendingDocumentWrites == 0 ? Future<void>.value() : _documentWrites;
    _pendingDocumentWrites++;
    final write = previous.then((_) async {
      for (final entry in changed.entries) {
        if (!await prefs.setString(_docKey(entry.key), entry.value)) {
          throw StateError('Failed to save document ${entry.key}');
        }
      }
      if (indexChanged &&
          !await prefs.setString(_kNotepadIndex, jsonEncode(ids.toList()))) {
        throw StateError('Failed to save document index');
      }
      for (final id in removed) {
        await prefs.remove(_docKey(id));
      }
    });
    // Keep the queue usable after a failed platform write, while the returned
    // future still tells explicit flush callers about the failure.
    _documentWrites = write.catchError((Object error) {
      _dirtyDocIds.addAll(changed.keys);
      _storedDocIds.clear();
      debugPrint('STATE: document save failed: $error');
    }).whenComplete(() => _pendingDocumentWrites--);
    return write;
  }

  /// Flush deferred document edits, queued history writes and the debounced
  /// scene viewport.
  Future<void> flushPersistence() async {
    _scene3DPersistTimer?.cancel();
    // Include an addHistoryEntry whose coalescing microtask has not run yet.
    if (_historyPersistScheduled) await Future<void>.value();
    if (_pendingHistoryWrites > 0) await _historyWrites;
    if (_prefs != null) {
      await _prefs!.setString(_kScene3D, jsonEncode(_scene3D.toJson()));
    }
    if (_pendingDocumentWrites > 0) await _documentWrites;
    await _persistNotepadDocs();
    if (_pendingDocumentWrites > 0) await _documentWrites;
  }

  void _persistCurrentNotepadDoc() {
    final id = _currentNotepadDocId;
    if (id == null) {
      _prefs?.remove(_kCurrentNotepadDoc);
    } else {
      _prefs?.setString(_kCurrentNotepadDoc, id);
    }
  }

  /// Insert or update a notepad document. The `updatedAt` timestamp
  /// is the caller's responsibility — bump it on the doc before
  /// passing it in if you want the doc list to re-sort.
  /// Insert or update a notepad document in memory and persist to disk.
  /// When [notify] is false, skips `notifyListeners` and disk I/O —
  /// use this for high-frequency updates (per-keystroke) where the
  /// caller will persist later via [persistNotepadNow].
  void setNotepadDocument(NotepadDocument doc, {bool notify = true}) {
    notepadDocuments[doc.id] = doc;
    _dirtyDocIds.add(doc.id);
    _refreshLinkedGraphs();
    if (notify) {
      _persistNotepadDocs();
      _notify({AppStateDomain.documents});
    }
  }

  /// Flush notepad documents to disk. Call after a debounce window.
  Future<void> persistNotepadNow() => _persistNotepadDocs();

  /// Remove a notepad document. If [id] was the current doc, the
  /// next one (alphabetically by id) becomes current, or `null` if
  /// none remain. Callers that want snackbar-undo (decision #18)
  /// should snapshot the doc *before* calling this.
  void deleteNotepadDocument(String id) {
    final removed = notepadDocuments.remove(id);
    if (removed == null) return;
    _refreshLinkedGraphs();
    if (_currentNotepadDocId == id) {
      _currentNotepadDocId =
          notepadDocuments.isEmpty ? null : notepadDocuments.keys.first;
      _persistCurrentNotepadDoc();
    }
    _persistNotepadDocs();
    _notify({AppStateDomain.documents});
  }

  void setCurrentNotepadDoc(String? id) {
    if (_currentNotepadDocId == id) return;
    if (id != null && !notepadDocuments.containsKey(id)) return;
    _currentNotepadDocId = id;
    _persistCurrentNotepadDoc();
    _notify({AppStateDomain.documents});
  }

  // -- P9-A2: 3D scene mutations ------------------------------------

  /// Append [obj] to the scene, or replace the existing entry with
  /// the same id. Persists immediately.
  void addOrUpdateSceneObject(SceneObject obj) {
    _scene3D = _scene3D.withObject(obj);
    _persistScene3D();
    _notify({AppStateDomain.scene});
  }

  /// Remove the scene object with the given [id]. No-op if it
  /// doesn't exist.
  void removeSceneObject(String id) {
    final next = _scene3D.withoutObject(id);
    if (identical(next.objects, _scene3D.objects)) return;
    _scene3D = next;
    _persistScene3D();
    _notify({AppStateDomain.scene});
  }

  Timer? _scene3DPersistTimer;

  /// Live viewport update for rotate / zoom gestures. Visual updates
  /// are immediate (notifyListeners); disk persistence is debounced
  /// to avoid thrashing SharedPreferences at 60 Hz during gestures.
  void updateSceneViewport({
    double? azimuth,
    double? elevation,
    double? zoom,
    double? range,
  }) {
    if (azimuth != null) _scene3D.azimuth = azimuth;
    if (elevation != null) _scene3D.elevation = elevation;
    if (zoom != null) _scene3D.zoom = zoom;
    if (range != null) _scene3D.range = range;
    _scene3DPersistTimer?.cancel();
    _scene3DPersistTimer = Timer(
      const Duration(milliseconds: 500),
      _persistScene3D,
    );
    _notify({AppStateDomain.scene});
  }

  /// Reorder the scene object list (drag-handle interactions on
  /// the Scene3D panel). Follows [ReorderableListView]'s newIndex
  /// convention; no-op on out-of-bounds indices.
  void reorderSceneObjects(int oldIndex, int newIndex) {
    final next = _scene3D.withReorderedObjects(oldIndex, newIndex);
    if (identical(next.objects, _scene3D.objects)) return;
    _scene3D = next;
    _persistScene3D();
    _notify({AppStateDomain.scene});
  }

  /// Reset the viewport to the default starting orientation.
  void resetSceneViewport() {
    _scene3D.azimuth = kDefaultSceneAzimuth;
    _scene3D.elevation = kDefaultSceneElevation;
    _scene3D.zoom = kDefaultSceneZoom;
    _persistScene3D();
    _notify({AppStateDomain.scene});
  }

  void _persistScene3D() {
    _prefs?.setString(_kScene3D, jsonEncode(_scene3D.toJson()));
  }

  // --- Volatile (now also persisted) state --------------------------------

  final List<CalculationEntry> history = [];
  final Map<String, String> userVariables = {};

  /// Older workspaces can still display and export variables named after
  /// answer slots. The calculator resolves those names from history.
  Map<String, String> get calculatorVariables =>
      _withoutAnswerNames(userVariables);

  Map<String, String> get calculatorPercentVariables =>
      _withoutAnswerNames(percentVariables);

  static Map<String, String> _withoutAnswerNames(Map<String, String> variables) {
    if (!variables.keys.any(ExpressionPreprocessingUtils.isAnswerName)) {
      return variables;
    }
    return {
      for (final entry in variables.entries)
        if (!ExpressionPreprocessingUtils.isAnswerName(entry.key))
          entry.key: entry.value,
    };
  }
  late final List<String> graphFunctions;

  /// Slots whose curve is not drawn for now.
  final Set<int> hiddenGraphs = {};

  void setGraphHidden(int slot, bool hidden) {
    if (slot < 0 || slot >= graphFunctions.length) return;
    if (hidden ? hiddenGraphs.add(slot) : hiddenGraphs.remove(slot)) {
      _prefs?.setStringList(
          _kHiddenGraphs, [for (final i in hiddenGraphs) '$i']);
      _notify({AppStateDomain.graphs});
    }
  }

  /// Named user-defined functions keyed by `UserFunction.name` (always
  /// lowercase). The calculator preprocessor inlines `<name>(arg)`
  /// occurrences before sending the expression to SymEngine, with up to
  /// `_kUdfExpansionDepth` passes so `g(f(x))` composes correctly.
  final Map<String, UserFunction> userFunctions = {};

  /// Notepad / document-mode state (P5 strategic next, Phase 1).
  /// Keyed by `NotepadDocument.id`. The static Welcome sample lives
  /// under the reserved id [kWelcomeNotepadDocId] so first-launch
  /// seeding and the "Open Welcome sample" menu action never
  /// double-create it.
  final Map<String, NotepadDocument> notepadDocuments = {};

  /// Active document on the Notepad screen. Persisted so the
  /// notepad re-opens whichever doc was last viewed.
  String? _currentNotepadDocId;
  String? get currentNotepadDocId => _currentNotepadDocId;

  /// P9-A2: the (single) 3D scene the user is editing. V1 ships one
  /// global scene; multi-scene named documents are deferred to a
  /// later round. Always non-null — defaults to an empty scene that
  /// can be populated via [addOrUpdateSceneObject].
  Scene3D _scene3D = Scene3D.empty(name: 'Scene');
  Scene3D get scene3D => _scene3D;

  /// Cross-screen "insert this expression into the calculator field"
  /// signal. Set by [requestInsertExpression] (typically from a dialog
  /// in another tab); the main screen listens and switches to the
  /// Calculator tab; the calculator screen reads + clears via
  /// [consumePendingInsert] on its post-frame callback.
  String? _pendingInsertExpression;
  String? get pendingInsertExpression => _pendingInsertExpression;

  /// Asks the app to switch to the Calculator tab and pre-fill its
  /// input field with [expression]. Returns immediately; the actual
  /// navigation + insertion happen on the next listener tick.
  void requestInsertExpression(String expression) {
    _pendingInsertExpression = expression;
    _pendingInsertAtCursor = false;
    _notify({AppStateDomain.navigation});
  }

  /// Like [requestInsertExpression], but adds [snippet] at the cursor and
  /// keeps what is already typed. `|` marks where the cursor goes.
  void requestInsertSnippet(String snippet) {
    _pendingInsertExpression = snippet;
    _pendingInsertAtCursor = true;
    _notify({AppStateDomain.navigation});
  }

  bool _pendingInsertAtCursor = false;

  /// Whether the pending insertion is a snippet for the cursor position.
  bool get pendingInsertAtCursor => _pendingInsertAtCursor;

  /// Library entries by id, the one used last first.
  List<String> _libraryRecents = const [];
  List<String> get libraryRecents => _libraryRecents;

  void rememberLibraryEntry(String id) {
    _libraryRecents = List.unmodifiable(
        [id, ..._libraryRecents.where((other) => other != id)].take(10));
    _prefs?.setStringList(_kLibraryRecents, _libraryRecents);
  }

  /// One-shot read: returns the pending expression and clears the slot.
  /// Called by the calculator screen after it's inserted the value.
  String? consumePendingInsert() {
    final value = _pendingInsertExpression;
    if (value != null) {
      _pendingInsertExpression = null;
      // Don't notify — we're being called from a listener already.
    }
    return value;
  }

  /// Round 73: pending "open the Constraints DSL tab and load this
  /// example" signal. Mirrors [_pendingInsertExpression] but
  /// targets the Constraints screen's Free-form tab. Set by the
  /// worked-examples dialog when a `dsl:<id>` sentinel is tapped;
  /// drained by the DSL tab's initState. The value is the gallery
  /// id (e.g. `magicSquare3`) — the tab owns the id → program
  /// mapping so the rest of the app doesn't need to.
  String? _pendingDslProgramId;
  String? get pendingDslProgramId => _pendingDslProgramId;

  void requestLoadDslProgram(String id) {
    _pendingDslProgramId = id;
    _notify({AppStateDomain.navigation});
  }

  String? consumePendingDslProgramId() {
    final value = _pendingDslProgramId;
    if (value != null) {
      _pendingDslProgramId = null;
    }
    return value;
  }

  /// Pending "open the Constraints screen's Cryptarithm tab and load
  /// this puzzle" signal. Set by the worked-examples dialog when an
  /// `open:constraints?cryptarithm=<puzzle>` sentinel is tapped (e.g.
  /// `SEND+MORE=MONEY`); drained by `_CryptarithmTabState.initState`,
  /// which fills the puzzle field. The value is the raw puzzle string
  /// (not a gallery id) — the cryptarithm solver parses it directly,
  /// so there's no id→puzzle catalog to keep in sync. Mirrors
  /// [_pendingDslProgramId].
  String? _pendingCryptarithmPuzzle;
  String? get pendingCryptarithmPuzzle => _pendingCryptarithmPuzzle;

  void requestLoadCryptarithm(String puzzle) {
    _pendingCryptarithmPuzzle = puzzle;
    _notify({AppStateDomain.navigation});
  }

  String? consumePendingCryptarithmPuzzle() {
    final value = _pendingCryptarithmPuzzle;
    if (value != null) {
      _pendingCryptarithmPuzzle = null;
    }
    return value;
  }

  /// Round 95 (P6): pending "open the Sudoku module and load this
  /// preset" signal. Set by the worked-examples dialog when an
  /// `open:sudoku?preset=<id>` sentinel is tapped; drained by
  /// `_SudokuScreenState.initState`. The value is one of the ids in
  /// `SudokuPresets.all` (e.g. `killer9x9`). Mirrors
  /// [_pendingDslProgramId].
  String? _pendingSudokuPresetId;
  String? get pendingSudokuPresetId => _pendingSudokuPresetId;

  void requestLoadSudokuPreset(String id) {
    _pendingSudokuPresetId = id;
    _notify({AppStateDomain.navigation});
  }

  String? consumePendingSudokuPresetId() {
    final value = _pendingSudokuPresetId;
    if (value != null) {
      _pendingSudokuPresetId = null;
    }
    return value;
  }

  /// Round 95 (P6): pending "open the Statistics module on a
  /// specific tab" signal. Set by the worked-examples dialog when an
  /// `open:statistics?tab=<id>` sentinel is tapped; drained by
  /// `_StatisticsScreenState.initState`. Valid ids are
  /// `descriptive` / `regression` / `distributions` / `tests`.
  /// V1 stops at tab-pick — pre-filling input fields is a future
  /// extension.
  String? _pendingStatisticsTab;
  String? get pendingStatisticsTab => _pendingStatisticsTab;

  void requestLoadStatisticsTab(String id) {
    _pendingStatisticsTab = id;
    _notify({AppStateDomain.navigation});
  }

  String? consumePendingStatisticsTab() {
    final value = _pendingStatisticsTab;
    if (value != null) {
      _pendingStatisticsTab = null;
    }
    return value;
  }

  /// Round 95 follow-up (P6): pending "open the Statistics module with
  /// a named pre-fill preset" signal. Set by the worked-examples
  /// dialog when an `open:statistics?preset=<id>` sentinel is tapped;
  /// drained by `_StatisticsScreenState.initState`. The id resolves
  /// against `StatisticsPresets.all`, which carries the tab, the
  /// Tests-tab test kind, and the field-value overrides. Mirrors
  /// [_pendingStatisticsTab]; the two are independent slots so the
  /// existing `tab=<id>` entry keeps working unchanged.
  String? _pendingStatisticsPresetId;
  String? get pendingStatisticsPresetId => _pendingStatisticsPresetId;

  void requestLoadStatisticsPreset(String id) {
    _pendingStatisticsPresetId = id;
    _notify({AppStateDomain.navigation});
  }

  String? consumePendingStatisticsPresetId() {
    final value = _pendingStatisticsPresetId;
    if (value != null) {
      _pendingStatisticsPresetId = null;
    }
    return value;
  }

  /// Parameter values per graph slot. Keyed by slot index, then by
  /// parameter name. Used by the graphing screen's slider panel: any
  /// identifier in a function string that isn't `x` (or a reserved
  /// constant / function name) becomes a parameter; this map carries
  /// its current value, defaulting to 1.0 the first time it's seen.
  final Map<int, Map<String, double>> functionParameters = {};

  /// [text] in the chosen notation and precision. Digit groups and a decimal
  /// comma are added by [showResult], since this text is calculated with.
  String formatNumber(String text) => resultStyle.format(text);

  /// A stored result as it is displayed.
  String showResult(String text) => resultStyle.show(text);

  void addHistoryEntry(
    String expression,
    String result, {
    HistoryEntryType type = HistoryEntryType.calculation,
    ResultEvidence? resultEvidence,
    String? ansValue,
  }) {
    // `2/3 to 4 decimals` has the form that was asked for.
    final formatted = ansValue != null && num.tryParse(result) != null
        ? result
        : formatNumber(result);
    final entry = CalculationEntry(
      expression: expression,
      result: formatted,
      resultEvidence: resultEvidence,
      // Keep the engine's unrounded string when formatting changed
      // it, so `Ans` can chain at full precision.
      rawResult: ansValue ?? (formatted == result ? null : result),
      unformatted: ansValue == null || formatted == result ? null : result,
      angleMode: type == HistoryEntryType.calculation &&
              !result.startsWith('Error') &&
              usesAngleUnit(expression, scope: calcScope)
          ? _angleMode
          : null,
      type: type,
    );
    void addTo(List<CalculationEntry> target) {
      target.insert(0, entry);
      while (target.length > _kHistoryCap) {
        target.removeLast();
      }
    }
    addTo(history);
    for (final edits in _pendingHistoryReplacements) {
      edits.add(addTo);
    }
    _schedulePersistHistory();
    _notify({AppStateDomain.history});
  }

  void _schedulePersistHistory() {
    if (_historyPersistScheduled) return;
    _historyPersistScheduled = true;
    Future.microtask(() {
      _historyPersistScheduled = false;
      _persistHistory();
    });
  }

  /// Applies [edit] now, and again to a history that is about to replace this
  /// one.
  void _editHistory(void Function(List<CalculationEntry> target) edit) {
    edit(history);
    for (final edits in _pendingHistoryReplacements) {
      edits.add(edit);
    }
    _schedulePersistHistory();
    _notify({AppStateDomain.history});
  }

  /// Removes one calculation and returns where it was, or -1.
  int removeHistoryEntry(CalculationEntry entry) {
    final index = history.indexOf(entry);
    if (index >= 0) _editHistory((target) => target.remove(entry));
    return index;
  }

  /// Puts back what [removeHistoryEntry] took from [index].
  void restoreHistoryEntry(int index, CalculationEntry entry) {
    if (history.contains(entry)) return;
    // Calculations made in the meantime are newer and stay in front.
    final after = index < history.length ? index : history.length;
    var at = after;
    while (at < history.length &&
        history[at].lastModified.isAfter(entry.lastModified)) {
      at++;
    }
    _editHistory((target) => target.insert(at.clamp(0, target.length), entry));
  }

  bool _historyPersistScheduled = false;

  /// Tail of the serialized history-write queue, plus the number of writes
  /// still in flight. History was the only persisted collection written
  /// fire-and-forget (`_prefs?.setString`), so an older save could land after a
  /// newer one when two writes overlapped (e.g. import while a calculation is
  /// being recorded). Every history write now goes through this single queue.
  Future<void> _historyWrites = Future.value();
  int _pendingHistoryWrites = 0;
  final _pendingHistoryReplacements =
      <List<void Function(List<CalculationEntry>)>>[];

  void _persistHistory() {
    // Resolve at execution time: a pending replacement may commit or fail
    // before this later edit reaches the backend.
    _enqueueHistoryWrite(() async {
      final prefs = _prefs;
      if (prefs != null) {
        await _writeHistory(
          prefs,
          jsonEncode(history.map((e) => e.toJson()).toList()),
        );
      }
    });
  }

  /// Serialize writes and keep the queue usable after failures. Ordinary edits
  /// resolve their payload when executed, after any earlier import has settled.
  Future<void> _enqueueHistoryWrite(Future<void> Function() perform) {
    final previous = _pendingHistoryWrites == 0 ? null : _historyWrites;
    _pendingHistoryWrites++;
    final write = previous == null ? perform() : previous.then((_) => perform());
    _historyWrites = write.catchError((Object error) {
      debugPrint('STATE: history save failed: $error');
    }).whenComplete(() => _pendingHistoryWrites--);
    return write;
  }

  Future<void> _writeHistory(SharedPreferences prefs, String payload) async {
    // The plugin updates its cache *before* the platform write. Restore that
    // cache on either false or throw; a failed restore is logged, not masked as
    // a successful import. All history writes remain serialized during repair.
    final previous = prefs.getString(_kHistory);
    try {
      if (!await prefs.setString(_kHistory, payload)) {
        throw StateError('Failed to save calculation history');
      }
    } catch (_) {
      try {
        final restored = previous == null
            ? await prefs.remove(_kHistory)
            : await prefs.setString(_kHistory, previous);
        if (!restored) debugPrint('STATE: history cache restore failed');
      } catch (error) {
        debugPrint('STATE: history cache restore failed: $error');
      }
      rethrow;
    }
  }

  /// Replace the entire calculation history with [entries] and persist it.
  ///
  /// This is the import path for a portable history file
  /// (`CalculatorHistoryFile.decode` / `.open`). The entries are stored
  /// verbatim: same order as [entries] (index 0 is newest), no merging,
  /// re-sorting, re-formatting or truncation, so `raw` full precision for
  /// `Ans`, result evidence and timestamps survive unchanged.
  ///
  /// Validation happens before any mutation: more than [historyCap] entries
  /// throws [ArgumentError] and leaves the in-memory history and the persisted
  /// value untouched.
  ///
  /// The first successful backend write commits the replacement irrevocably.
  /// Edits made while it was pending are replayed exactly once; later saves
  /// use the ordinary serialized queue and do not change the import result.
  /// A failed initial write leaves the live history unchanged apart from
  /// concurrent edits. SharedPreferences acknowledges a platform write, not
  /// crash-safe disk durability; later edit saves can also fail independently.
  /// Only the history domain is notified for a successful replacement.
  Future<void> replaceHistory(List<CalculationEntry> entries) async {
    if (entries.length > _kHistoryCap) {
      throw ArgumentError.value(
        entries.length,
        'entries',
        'History is capped at $_kHistoryCap entries; the replacement was '
            'refused',
      );
    }
    final incoming = List<CalculationEntry>.of(entries);
    final edits = <void Function(List<CalculationEntry>)>[];
    _pendingHistoryReplacements.add(edits);
    try {
      await _enqueueHistoryWrite(() async {
        final prefs = _prefs;
        if (prefs == null) {
          throw StateError('History storage is unavailable');
        }
        // Edits queued before this write begins belong in its one payload.
        final count = edits.length;
        final candidate = List<CalculationEntry>.of(incoming);
        for (var i = 0; i < count; i++) {
          edits[i](candidate);
        }
        await _writeHistory(
          prefs,
          jsonEncode(candidate.map((e) => e.toJson()).toList()),
        );
        // The successful write is the commit point. Apply only edits which
        // arrived during that write, then detach before notifying listeners.
        for (var i = count; i < edits.length; i++) {
          edits[i](candidate);
        }
        _pendingHistoryReplacements.remove(edits);
        history
          ..clear()
          ..addAll(candidate);
        _notify({AppStateDomain.history});
      });
    } finally {
      _pendingHistoryReplacements.remove(edits);
    }
  }

  void _persistVariables() {
    _prefs?.setString(_kVariables, jsonEncode(userVariables));
    percentVariables.removeWhere((name, _) => !userVariables.containsKey(name));
    _prefs?.setString(_kPercentVariables, jsonEncode(percentVariables));
  }

  void _persistFunctions() {
    _prefs?.setString(_kFunctions, jsonEncode(graphFunctions));
  }

  void _persistParameters() {
    _prefs?.setString(
      _kParameters,
      jsonEncode(
        functionParameters.map(
          (slot, params) => MapEntry(slot.toString(), params),
        ),
      ),
    );
  }

  /// Current value of [name] for the function in [slot], defaulting to
  /// 1.0 the first time we see it. Auto-creates the per-slot map so
  /// callers don't have to.
  double getParameter(int slot, String name) {
    final params = functionParameters.putIfAbsent(slot, () => {});
    return params.putIfAbsent(name, () => 1.0);
  }

  /// While a value runs by itself, it is stored only at its end.
  void setParameter(int slot, String name, double value,
      {bool persist = true}) {
    final params = functionParameters.putIfAbsent(slot, () => {});
    if (params[name] == value && !persist) return;
    params[name] = value;
    if (persist) _persistParameters();
    _notify({AppStateDomain.graphs});
  }

  /// Drop any parameters for [slot] that aren't in [keep]. Called by the
  /// graphing screen after a function string changes so stale slider
  /// state doesn't accumulate.
  void pruneParameters(int slot, Set<String> keep) {
    final params = functionParameters[slot];
    if (params == null) return;
    var changed = false;
    for (final k in params.keys.toList()) {
      if (!keep.contains(k)) {
        params.remove(k);
        changed = true;
      }
    }
    if (changed) {
      if (params.isEmpty) functionParameters.remove(slot);
      _persistParameters();
      _notify({AppStateDomain.graphs});
    }
  }

  /// Variables that were written as a percentage, `tax` as `8%`: `price + tax`
  /// is 8% more, as `price + 8%` is.
  final Map<String, String> percentVariables = {};

  void setVariable(String name, String value, {String? percent}) {
    if (ExpressionPreprocessingUtils.isAnswerName(name)) return;
    userVariables[name] = value;
    if (percent != null) {
      percentVariables[name] = percent;
    } else {
      percentVariables.remove(name);
    }
    _refreshLinkedGraphs();
    _persistVariables();
    _notify({AppStateDomain.variables});
  }

  String? getVariable(String name) => userVariables[name];

  void removeVariable(String name) {
    if (userVariables.containsKey(name)) {
      userVariables.remove(name);
      percentVariables.remove(name);
      _refreshLinkedGraphs();
      _persistVariables();
      _notify({AppStateDomain.variables});
    }
  }

  final Map<int, LinkedGraphSource> graphLinks = {};
  final Map<int, String> _linkViewSignatures = {};
  int? _requestedTab;
  String? _requestedNotepadLine;
  ({int slot, PlotSpec? plot})? _requestedGraph;

  /// One-shot graph navigation, separate from persistent graph definitions.
  /// A plot row supplies its interval; ordinary expressions retain the view.
  ({int slot, PlotSpec? plot})? consumeRequestedGraph() {
    final request = _requestedGraph;
    _requestedGraph = null;
    return request;
  }
  int? consumeRequestedTab() {
    final tab = _requestedTab;
    _requestedTab = null;
    return tab;
  }

  String? consumeRequestedNotepadLine() {
    final line = _requestedNotepadLine;
    _requestedNotepadLine = null;
    return line;
  }

  void requestOpenNotepadSource(int slot, {String? variable}) {
    final link = graphLinks[slot];
    if (link == null || !notepadDocuments.containsKey(link.documentId)) return;
    final document = notepadDocuments[link.documentId]!;
    final target =
        variable == null ? link.lineId : linkedVariableLine(document, variable);
    if (target == null || !document.lines.any((line) => line.id == target)) {
      return;
    }
    _requestedNotepadLine = target;
    _currentNotepadDocId = link.documentId;
    _persistCurrentNotepadDoc();
    _requestedTab = 1;
    _notify({AppStateDomain.documents, AppStateDomain.navigation});
  }

  LinkedGraphResolution linkedGraphResolution(int slot) {
    final link = graphLinks[slot]!;
    return resolveLinkedGraph(notepadDocuments[link.documentId], link.lineId,
        globals: userVariables);
  }

  int linkNotepadLine(String documentId, String lineId,
      {bool openGraph = true}) {
    final resolved = resolveLinkedGraph(notepadDocuments[documentId], lineId,
        globals: userVariables);
    if (resolved.error != null) throw StateError(resolved.error!);
    var slot = graphLinks.entries
        .where(
            (e) => e.value.documentId == documentId && e.value.lineId == lineId)
        .map((e) => e.key)
        .firstOrNull;
    slot ??= graphFunctions.indexWhere((f) => f.isEmpty);
    if (slot < 0) {
      throw StateError(
          'All graph slots are full. Clear a slot before linking.');
    }
    graphLinks[slot] = LinkedGraphSource(documentId, lineId);
    functionParameters.remove(slot);
    _persistParameters();
    _refreshLinkedGraphs();
    _persistGraphLinks();
    if (openGraph) _requestedGraph = (slot: slot, plot: resolved.plot);
    _notify({AppStateDomain.graphs});
    if (openGraph) {
      _requestedTab = 2;
      _notify({AppStateDomain.navigation});
    }
    return slot;
  }

  void setExchangeRates(ExchangeRates rates) {
    CurrencyEvaluator.current = rates;
    _prefs?.setString(_kExchangeRates, jsonEncode(rates.toJson()));
    _notify({AppStateDomain.settings});
  }

  /// Draws [plots] in free slots and opens the graph there. False without
  /// enough of them. A plot that is there already is not drawn twice.
  bool openInGraph(List<String> plots,
      {double? from, double? to, Map<String, double> values = const {}}) {
    // The examples of a new graph make way for what somebody asks for.
    if (graphLinks.isEmpty &&
        graphFunctions[0] == _kExampleCurves[0] &&
        graphFunctions[1] == _kExampleCurves[1] &&
        graphFunctions.skip(2).every((f) => f.isEmpty)) {
      for (final (i, f) in _kExampleCurves.indexed) {
        if (!plots.contains(f)) clearFunction(i);
      }
    }
    final slots = <int>[];
    for (final plot in plots) {
      final there = graphFunctions.indexOf(plot);
      final slot = there >= 0
          ? there
          : [
              for (final (i, f) in graphFunctions.indexed)
                if (f.isEmpty && !slots.contains(i)) i
            ].firstOrNull;
      if (slot == null) return false;
      slots.add(slot);
    }
    for (final (i, slot) in slots.indexed) {
      if (graphFunctions[slot] != plots[i]) updateFunction(slot, plots[i]);
      for (final name in GraphExpression.read(plots[i]).parameters) {
        if (values[name] case final double value) {
          setParameter(slot, name, value);
        }
      }
    }
    final expression = GraphExpression.bodyOf(plots.first);
    _requestedGraph = (
      slot: slots.first,
      plot: from == null || to == null || expression == null
          ? null
          : PlotSpec(expression: expression, variable: 'x', lo: from, hi: to)
    );
    _notify({AppStateDomain.graphs});
    _requestedTab = 2;
    _notify({AppStateDomain.navigation});
    return true;
  }

  /// Bring an independent graph into a fresh document with its current slider
  /// values. The document becomes the source of the existing slot, so edits
  /// remain connected and cannot overwrite another worksheet's definitions.
  /// An already linked graph returns to its existing source instead.
  NotepadDocument createWorksheetFromGraph(int slot,
      {required String name, required double xMin, required double xMax}) {
    if (slot < 0 || slot >= graphFunctions.length) {
      throw StateError('Choose an existing graph.');
    }
    final link = graphLinks[slot];
    if (link != null) {
      final existing = notepadDocuments[link.documentId];
      if (existing != null &&
          existing.lines.any((line) => line.id == link.lineId)) {
        requestOpenNotepadSource(slot);
        return existing;
      }
      throw StateError('The source worksheet is missing. Restore it or detach the graph first.');
    }
    // Match the finite interval limits accepted by the graph view.
    GraphBounds(xMin, xMax, -1, 1);
    final expression = GraphExpression.bodyOf(LatexConversionUtils.fromLatex(
            GraphReferences(graphFunctions, functionParameters)
                .expand(graphFunctions[slot], slot: slot))) ??
        '';
    if (expression.isEmpty) throw StateError('Choose a nonempty graph.');
    final document = NotepadDocument.fresh(name: name)..lines.clear();
    for (final parameter
        in GraphExpression.read(expression).parameters) {
      final value = functionParameters[slot]?[parameter] ?? 1.0;
      if (!value.isFinite) {
        throw StateError('Use a finite value for $parameter.');
      }
      document.lines.add(NotepadLine.fresh(source: '$parameter = $value')
        ..cachedResult = value.toString());
    }
    final plotLine = NotepadLine.fresh(
        source: 'plot($expression, x, $xMin, $xMax)');
    document.lines.add(plotLine);
    final resolved = resolveLinkedGraph(document, plotLine.id);
    if (resolved.error != null || resolved.plot == null) {
      throw StateError(resolved.error ?? 'This graph cannot become a worksheet.');
    }
    plotLine.cachedResult = resolved.plot!.toSentinel();
    // Validate everything before changing either the document collection or
    // graph ownership. The numeric caches above are the captured slider values.
    setNotepadDocument(document, notify: false);
    graphLinks[slot] = LinkedGraphSource(document.id, plotLine.id);
    functionParameters.remove(slot);
    _refreshLinkedGraphs();
    _persistParameters();
    _persistGraphLinks();
    _persistNotepadDocs();
    requestOpenNotepadSource(slot);
    return document;
  }

  void detachGraphSource(int slot) {
    if (graphLinks.remove(slot) == null) return;
    _persistGraphLinks();
    _notify({AppStateDomain.graphs});
  }

  void _persistGraphLinks() => _prefs?.setString(
      _kGraphLinks,
      jsonEncode(graphLinks
          .map((slot, link) => MapEntry(slot.toString(), link.toJson()))));

  void _refreshLinkedGraphs() {
    var changed = false, metadataChanged = false;
    _linkViewSignatures.removeWhere((slot, _) => !graphLinks.containsKey(slot));
    for (final entry in graphLinks.entries) {
      final resolution = linkedGraphResolution(entry.key);
      final expression = resolution.expression ?? '';
      final signature = jsonEncode([
        notepadDocuments[entry.value.documentId]?.name,
        resolution.source,
        resolution.scope,
        resolution.error,
        resolution.plot?.toSentinel(),
      ]);
      if (_linkViewSignatures[entry.key] != signature) {
        _linkViewSignatures[entry.key] = signature;
        metadataChanged = true;
      }
      if (graphFunctions[entry.key] != expression) {
        graphFunctions[entry.key] = expression;
        changed = true;
      }
    }
    if (changed) _persistFunctions();
    if (changed || metadataChanged) _notify({AppStateDomain.graphs});
  }

  Map<String, dynamic> captureGraphWorkspace() => {
        'functions': List<String>.from(graphFunctions),
        'parameters': {
          for (final e in functionParameters.entries)
            e.key: Map<String, double>.from(e.value)
        },
        'links': Map<int, LinkedGraphSource>.from(graphLinks),
      };

  void restoreGraphWorkspace(Map<String, dynamic> snapshot) {
    graphFunctions.setAll(0, (snapshot['functions'] as List).cast<String>());
    functionParameters
      ..clear()
      ..addAll((snapshot['parameters'] as Map).map(
          (k, v) => MapEntry(k as int, Map<String, double>.from(v as Map))));
    graphLinks
      ..clear()
      ..addAll(Map<int, LinkedGraphSource>.from(snapshot['links'] as Map));
    _refreshLinkedGraphs();
    _persistFunctions();
    _persistParameters();
    _persistGraphLinks();
    _notify({AppStateDomain.graphs});
  }

  void updateFunction(int index, String expression) {
    if (index >= 0 && index < graphFunctions.length) {
      if (graphLinks.remove(index) != null) {
        _persistGraphLinks();
        _notify({AppStateDomain.graphs});
      }
      if (graphFunctions[index] != expression) {
        setGraphHidden(index, false);
        graphFunctions[index] = expression;
        _persistFunctions();
        _notify({AppStateDomain.graphs});
      }
    }
  }

  void clearFunction(int index) {
    if (index >= 0 && index < graphFunctions.length) {
      final detached = graphLinks.remove(index) != null;
      if (detached) {
        _persistGraphLinks();
        _notify({AppStateDomain.graphs});
      }
      if (graphFunctions[index].isNotEmpty) {
        setGraphHidden(index, false);
        graphFunctions[index] = '';
        functionParameters.remove(index);
        _persistFunctions();
        _persistParameters();
        _notify({AppStateDomain.graphs});
      }
    }
  }

  /// The function of x in [slot], with others that it uses written out.
  String? graphBody(int slot) => slot < 0 || slot >= graphFunctions.length
      ? null
      : GraphExpression.bodyOf(GraphReferences(graphFunctions, functionParameters)
          .expand(graphFunctions[slot], slot: slot));

  String getGraphFunction(int index) {
    if (index >= 0 && index < graphFunctions.length) {
      return graphFunctions[index];
    }
    return '';
  }

  void clearHistory() {
    history.clear();
    for (final edits in _pendingHistoryReplacements) {
      edits.add((target) => target.clear());
    }
    _persistHistory();
    _notify({AppStateDomain.history});
  }

  /// Serialize every piece of user-mutable state into a single JSON
  /// document. Used by Settings → Export data so a user can copy it
  /// out (clipboard, a Notes app, a backup file) before reinstalling.
  /// The schema is intentionally simple — each top-level key is the
  /// same name we use for the matching shared_preferences entry, so a
  /// future import-from-JSON path can just round-trip these.
  /// Restores everything in [json] over the current AppState. Returns
  /// a short human-readable summary describing what was imported (used
  /// by the import dialog's toast). Throws [FormatException] on a
  /// malformed payload — caller surfaces that to the user.
  ///
  /// Missing keys are tolerated: a payload from an older export round
  /// won't crash, it just leaves the unknown fields alone. Same for a
  /// payload from a newer release with extra keys we don't yet
  /// recognize.
  String importFromJson(Map<String, dynamic> json, {bool merge = false}) {
    final imported = <String>[];

    if (json['locale'] is String) {
      final code = json['locale'] as String;
      if (const {'en', 'de', 'fr', 'es'}.contains(code)) {
        setLocale(Locale(code));
        imported.add('locale');
      }
    }
    if (json['numberFormat'] is String) {
      final fmt = NumberDisplayFormat.values
          .where((v) => v.name == json['numberFormat'])
          .firstOrNull;
      if (fmt != null) {
        setNumberFormat(fmt);
        imported.add('number format');
      }
    }
    if (json['themeMode'] is String) {
      final mode = ThemeMode.values
          .where((v) => v.name == json['themeMode'])
          .firstOrNull;
      if (mode != null) {
        setThemeMode(mode);
        imported.add('theme');
      }
    }
    if (json['textScale'] is num) {
      setTextScale((json['textScale'] as num).toDouble());
      imported.add('text scale');
    }
    if (json['highContrast'] is bool) {
      setHighContrast(json['highContrast'] as bool);
      imported.add('high contrast');
    }
    if (json['exactIntegerMode'] is bool) {
      setExactIntegerMode(json['exactIntegerMode'] as bool);
      imported.add('exact integer mode');
    }
    if (json['decimalPlaces'] case final int places) {
      setDecimalPlaces(places.clamp(-1, 15));
    }
    if (_named(ResultNotation.values, json['resultNotation'])
        case final notation?) {
      setResultNotation(notation);
    }
    if (json['resultDigits'] case final int digits) setResultDigits(digits);
    if (_named(DigitGrouping.values, json['digitGrouping'])
        case final grouping?) {
      setDigitGrouping(grouping);
    }
    if (json['decimalComma'] case final bool comma) setDecimalComma(comma);
    if (_named(SecondResult.values, json['secondResult']) case final form?) {
      setSecondResult(form);
    }
    final angle = CalcAngleMode.values
        .where((m) => m.name == json['angleMode'])
        .firstOrNull;
    if (angle != null) {
      setAngleMode(angle);
      imported.add('angle mode');
    }
    if (json['history'] is List) {
      final newEntries = <CalculationEntry>[];
      for (final raw in (json['history'] as List)) {
        if (raw is Map) {
          newEntries.add(
            CalculationEntry.fromJson(Map<String, dynamic>.from(raw)),
          );
        }
      }
      void applyImport(List<CalculationEntry> target) {
        if (merge) {
          final allEntries = [...target, ...newEntries];
          // Deduplicate by expression + result, taking newest
          final dedup = <String, CalculationEntry>{};
          for (final e in allEntries) {
            // Two devices may round the same result differently.
            final key = '${e.expression}|${e.ansValue}';
            if (!dedup.containsKey(key) ||
                dedup[key]!.lastModified.isBefore(e.lastModified)) {
              dedup[key] = e;
            }
          }
          final merged = dedup.values.toList();
          merged.sort((a, b) => b.lastModified.compareTo(a.lastModified));
          target
            ..clear()
            ..addAll(merged.take(_kHistoryCap));
        } else {
          target
            ..clear()
            ..addAll(newEntries.take(_kHistoryCap));
        }
      }
      applyImport(history);
      for (final edits in _pendingHistoryReplacements) {
        edits.add(applyImport);
      }
      _persistHistory();
      imported.add('${history.length} history entries');
    }
    if (json['variables'] is Map) {
      userVariables.clear();
      (json['variables'] as Map).forEach((k, v) {
        userVariables[k.toString()] = v.toString();
      });
      _persistVariables();
      imported.add('${userVariables.length} variables');
    }
    if (json['functions'] is List) {
      if (!merge) {
        graphLinks.clear();
        _persistGraphLinks();
      }
      final list = json['functions'] as List;
      for (var i = 0; i < graphFunctions.length; i++) {
        graphFunctions[i] = i < list.length ? (list[i]?.toString() ?? '') : '';
      }
      _persistFunctions();
      imported.add('graph functions');
    }
    if (json['parameters'] is Map) {
      functionParameters.clear();
      (json['parameters'] as Map).forEach((k, v) {
        final slot = int.tryParse(k.toString());
        if (slot == null || v is! Map) return;
        functionParameters[slot] = {
          for (final p in v.entries)
            p.key.toString():
                (p.value is num ? (p.value as num).toDouble() : 0.0),
        };
      });
      _persistParameters();
      imported.add('parameters');
    }
    if (json['userFunctions'] is List) {
      if (!merge) {
        userFunctions.clear();
      }
      for (final raw in (json['userFunctions'] as List)) {
        if (raw is Map) {
          final f = UserFunction.fromJson(Map<String, dynamic>.from(raw));
          if (f.name.isNotEmpty) {
            if (merge && userFunctions.containsKey(f.name)) {
              if (userFunctions[f.name]!.lastModified.isBefore(
                    f.lastModified,
                  )) {
                userFunctions[f.name] = f;
              }
            } else {
              userFunctions[f.name] = f;
            }
          }
        }
      }
      _persistUserFunctions();
      imported.add('${userFunctions.length} user functions');
    }
    if (json['notepadDocuments'] is List) {
      if (!merge) {
        notepadDocuments.removeWhere((id, _) => id != kWelcomeNotepadDocId);
      }
      var importedCount = 0;
      for (final raw in (json['notepadDocuments'] as List)) {
        if (raw is Map) {
          final doc = NotepadDocument.fromJson(Map<String, dynamic>.from(raw));
          if (doc.id.isEmpty || doc.id == kWelcomeNotepadDocId) continue;
          if (merge && notepadDocuments.containsKey(doc.id)) {
            if (notepadDocuments[doc.id]!.updatedAt.isBefore(doc.updatedAt)) {
              notepadDocuments[doc.id] = doc;
              importedCount++;
            }
          } else {
            notepadDocuments[doc.id] = doc;
            importedCount++;
          }
        }
      }
      _dirtyDocIds.addAll(notepadDocuments.keys);
      _persistNotepadDocs();
      imported.add('$importedCount notepad documents');
    }
    if (json['currentNotepadDocId'] is String) {
      final id = json['currentNotepadDocId'] as String;
      if (notepadDocuments.containsKey(id)) {
        _currentNotepadDocId = id;
        _persistCurrentNotepadDoc();
      }
    }
    if (json['scene3D'] is Map) {
      try {
        _scene3D = Scene3D.fromJson(
          Map<String, dynamic>.from(json['scene3D'] as Map),
        );
        _persistScene3D();
        imported.add('3D scene');
      } catch (_) {
        // Tolerated — older exports won't have this key, malformed
        // payloads just keep the existing scene.
      }
    }

    if (json['graphLinks'] is Map) {
      if (!merge) graphLinks.clear();
      for (final entry in (json['graphLinks'] as Map).entries) {
        final slot = int.tryParse(entry.key.toString());
        if (slot != null &&
            slot >= 0 &&
            slot < graphFunctions.length &&
            entry.value is Map) {
          try {
            graphLinks[slot] = LinkedGraphSource.fromJson(
                Map<String, dynamic>.from(entry.value));
          } catch (_) {}
        }
      }
      _persistGraphLinks();
      _refreshLinkedGraphs();
    }
    notifyListeners();
    return imported.isEmpty
        ? 'Nothing recognized in payload'
        : imported.join(', ');
  }

  Map<String, dynamic> exportToJson() {
    return {
      'version': 1,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'locale': _locale.languageCode,
      'numberFormat': _numberFormat.name,
      'themeMode': _themeMode.name,
      'textScale': _textScale,
      'highContrast': _highContrast,
      'exactIntegerMode': _exactIntegerMode,
      'decimalPlaces': _decimalPlaces,
      'resultNotation': _resultNotation.name,
      'resultDigits': _resultDigits,
      'digitGrouping': _digitGrouping.name,
      'decimalComma': _decimalComma,
      'secondResult': _secondResult.name,
      'angleMode': _angleMode.name,
      'userFunctions':
          userFunctions.values.map((f) => f.toJson()).toList(growable: false),
      'history': history.map((e) => e.toJson()).toList(),
      'variables': Map<String, String>.from(userVariables),
      'functions': List<String>.from(graphFunctions),
      'graphLinks': graphLinks
          .map((slot, link) => MapEntry(slot.toString(), link.toJson())),
      'parameters': functionParameters.map(
        (slot, params) => MapEntry(slot.toString(), params),
      ),
      // Notepad docs (excluding the always-recreated Welcome sample
      // — it's reseeded on import / reinstall from the static
      // constant in lib/engine/notepad.dart so its body stays in
      // sync with the release).
      'notepadDocuments': notepadDocuments.values
          .where((d) => d.id != kWelcomeNotepadDocId)
          .map((d) => d.toJson())
          .toList(growable: false),
      'currentNotepadDocId': _currentNotepadDocId,
      'scene3D': _scene3D.toJson(),
    };
  }

  void clearAllVariables() {
    userVariables.clear();
    _refreshLinkedGraphs();
    _persistVariables();
    _notify({AppStateDomain.variables});
  }

  void clearAllFunctions() {
    graphLinks.clear();
    _persistGraphLinks();
    for (int i = 0; i < graphFunctions.length; i++) {
      graphFunctions[i] = '';
    }
    _persistFunctions();
    _notify({AppStateDomain.graphs});
  }
}
