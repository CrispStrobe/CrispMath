// lib/main.dart
//
// App entry + adaptive shell. Loads persisted settings (locale, number
// format) before runApp, then watches AppState so a language change in
// Settings takes effect immediately.
//
// Layout:
//   < 720 px  : bottom navigation bar
//   >= 720 px : NavigationRail

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

// Headless diagnostic self-test. Native (dart:io) impl on desktop/mobile;
// no-op stub on web (no dart:io). Keeps main.dart web-compilable.
import 'diagnostics_runner_stub.dart'
    if (dart.library.io) 'diagnostics_runner_io.dart';
import 'engine/app_state.dart';
import 'widgets/workspace_backup_dialog.dart';
import 'widgets/menu_keys.dart';
import 'engine/calculator_engine.dart';
import 'localization/app_localizations.dart';
import 'screens/about_screen.dart';
import 'screens/analysis_hub_screen.dart';
import 'screens/calculator_screen.dart';
import 'screens/function_editor_screen.dart';
import 'screens/graphing_screen.dart';
import 'screens/help_screen.dart';
import 'screens/notepad_screen.dart';
import 'screens/settings_screen.dart';
import 'services/crash_reporter.dart';
import 'services/sync_service.dart';
import 'services/apple_workflow.dart';
import 'utils/share_link.dart';
import 'widgets/perf_overlay.dart';
import 'widgets/command_palette.dart';
import 'widgets/desktop_menu_bar.dart';
import 'engine/command_catalog.dart';
import 'widgets/module_navigation.dart';
import 'widgets/unit_converter_dialog.dart';
import 'services/native_licenses.dart';
import 'widgets/export_data_dialog.dart';
import 'widgets/import_data_dialog.dart';
import 'widgets/onboarding_tour.dart';
import 'widgets/user_functions_dialog.dart';
import 'widgets/sync_dialog.dart';
import 'widgets/calculator_library_dialog.dart';
import 'widgets/function_reference_dialog.dart';
import 'widgets/worked_examples_dialog.dart';
import 'widgets/web_legal_strip.dart';
import 'widgets/web_unsupported_banner.dart';

/// Round 71: a single app-wide [RouteObserver] so screens / dialogs
/// pushed onto the root navigator can subscribe via [RouteAware] and
/// react when the user navigates back. The calculator uses this to
/// reclaim hardware-keyboard focus on every `didPopNext` — without
/// it, dismissing a dialog (Unit Converter, Constants, etc.) or
/// returning from a module screen (Sudoku, Constraints, …) leaves
/// focus stranded on whichever widget the dialog/screen last held,
/// and the user can't type into the calculator until they click a
/// keypad button or hit the "reset focus" recovery action.
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Opt-in crash reporter: collects errors into a ring buffer.
  // No data leaves the device without explicit user action (email/issue).
  // Also silences the known HardwareKeyboard false-positive assertion.
  CrashReporter.instance.install();

  await AppState().load();
  // Register native (SymEngine / GMP / MPFR / MPC / FLINT) license texts so
  // they appear in `showLicensePage` alongside the pub deps.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(SyncService.instance.init());
    unawaited(registerNativeLicenses());
  });

  // Headless self-test for CI / manual verification. Invoke with the
  // `CRISPMATH_DIAGNOSTIC=matrix|steps|workflows` environment variable set (desktop
  // only). Runs the matrix / step battery against the native bridge,
  // prints PASS/FAIL lines, and exits non-zero on any failure. On web this
  // is a no-op (the conditional import resolves to the stub).
  await runDiagnosticsIfRequested();

  // The SymEngine bridge loads synchronously on native, but on web the WASM
  // module (web/symengine.js + symengine.wasm) resolves asynchronously after
  // the page boots. Kick off the handshake so CalculatorEngine instances
  // re-acquire the real bridge once it's live — until then they run in the
  // pure-Dart fallback. Fire-and-forget: it flips `nativeBridgeReady` on
  // success and gives up quietly if WASM never loads.
  unawaited(pollForNativeBridge());

  runApp(const CrispMathApp());
}

class CrispMathApp extends StatelessWidget {
  const CrispMathApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState.appearanceChanges,
      builder: (context, _) {
        return MaterialApp(
          title: 'CrispMath - CAS Calculator',
          debugShowCheckedModeBanner: false,
          actions: {
            ...WidgetsApp.defaultActions,
            ScrollIntent: MenuArrowKeys(),
          },
          locale: appState.locale,
          localizationsDelegates: const [
            AppLocalizationsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('en', ''),
            Locale('de', ''),
            Locale('fr', ''),
            Locale('es', ''),
          ],
          themeMode: appState.themeMode,
          theme: appState.highContrast ? _highContrastLightTheme : _lightTheme,
          darkTheme:
              appState.highContrast ? _highContrastDarkTheme : _darkTheme,
          builder: (context, child) {
            final app = WebLegalStrip(child: child!);
            final scale = appState.textScale;
            if (scale == 1.0) return app;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
              ),
              child: app,
            );
          },
          navigatorObservers: [appRouteObserver],
          home: const MainScreen(),
        );
      },
    );
  }
}

final _lightTheme = _buildLightTheme();
final _darkTheme = _buildDarkTheme();
final _highContrastLightTheme = _buildHighContrastLightTheme();
final _highContrastDarkTheme = _buildHighContrastDarkTheme();

/// Calm greys and one accent: colour marks what can be done next, not every
/// control.
ThemeData _buildTheme(ColorScheme scheme) => ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: scheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: ChipThemeData(
        // The colour says which one is selected.
        showCheckmark: false,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surfaceContainer,
        surfaceTintColor: Colors.transparent,
      ),
    );

ThemeData _buildDarkTheme() => _buildTheme(
      ColorScheme.fromSeed(
        seedColor: const Color(0xFF4C8DF6),
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFF8AB4F8),
        onPrimary: const Color(0xFF0B2447),
        surface: const Color(0xFF17181B),
        surfaceContainerLowest: const Color(0xFF111214),
        surfaceContainerLow: const Color(0xFF1C1E21),
        surfaceContainer: const Color(0xFF212327),
        surfaceContainerHigh: const Color(0xFF2A2C31),
        surfaceContainerHighest: const Color(0xFF34373D),
        onSurface: const Color(0xFFE6E7EA),
        onSurfaceVariant: const Color(0xFFA3A7AF),
        outline: const Color(0xFF7D828B),
        outlineVariant: const Color(0xFF33363C),
      ),
    );

ThemeData _buildLightTheme() => _buildTheme(
      ColorScheme.fromSeed(seedColor: const Color(0xFF1A66D6)).copyWith(
        primary: const Color(0xFF1A62CC),
        onPrimary: Colors.white,
        surface: const Color(0xFFFFFFFF),
        surfaceContainerLowest: const Color(0xFFFFFFFF),
        surfaceContainerLow: const Color(0xFFF7F8F9),
        surfaceContainer: const Color(0xFFF2F3F5),
        surfaceContainerHigh: const Color(0xFFEBEDF0),
        surfaceContainerHighest: const Color(0xFFE1E4E8),
        onSurface: const Color(0xFF1B1D21),
        onSurfaceVariant: const Color(0xFF5B616B),
        outline: const Color(0xFF7D838D),
        outlineVariant: const Color(0xFFDDE0E5),
      ),
    );

ThemeData _buildHighContrastDarkTheme() {
  return ThemeData.dark().copyWith(
    scaffoldBackgroundColor: Colors.black,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.black,
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    colorScheme:
        const ColorScheme.highContrastDark(error: Color(0xFFFF8A80)),
    dividerColor: Colors.white54,
    cardTheme: CardThemeData(
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colors.white70, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}

ThemeData _buildHighContrastLightTheme() {
  return ThemeData.light().copyWith(
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Colors.black,
      elevation: 0,
    ),
    colorScheme: const ColorScheme.highContrastLight(),
    dividerColor: Colors.black54,
    cardTheme: CardThemeData(
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: Colors.black87, width: 2),
        borderRadius: BorderRadius.circular(8),
      ),
    ),
  );
}

const double _railBreakpoint = 720;

// Index constants for the tab order in [_screens] / [_destinations].
// Only a subset is referenced by name today (the cross-tab nav callbacks);
// the rest are kept as documentation so the next person inserting a tab
// can renumber without spelunking through the IndexedStack indices.
const int _kCalculator = 0;
const int _kNotepad = 1;
const int _kGraphing = 2;
const int _kFunctionEditor = 3;
const int _kAnalysis = 4;
// ignore: unused_element
const int _kSettings = 5;

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver {
  int _selectedIndex = _kCalculator;
  final _visitedTabs = <int>{_kCalculator};
  bool _showPerfOverlay = false;

  final GlobalKey<CalculatorScreenState> _calculatorKey = GlobalKey();
  final GlobalKey<GraphingScreenState> _graphingKey = GlobalKey();
  final GlobalKey<NotepadScreenState> _notepadKey = GlobalKey();
  final GlobalKey<FunctionEditorScreenState> _functionEditorKey = GlobalKey();

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_restoreLostFocus);
    _screens = [
      CalculatorScreen(
        key: _calculatorKey,
        onTour: _runOnboarding,
        onGoToGraphing: () => _select(_kGraphing),
        onGoToAnalysis: () => _select(_kAnalysis),
        onOpenCommands: _openCommands,
      ),
      NotepadScreen(key: _notepadKey, onOpenCommands: _openCommands),
      GraphingScreen(key: _graphingKey),
      FunctionEditorScreen(
        key: _functionEditorKey,
        onSwitchToGraphing: (_) => _select(_kGraphing),
      ),
      const AnalysisHubScreen(),
      SettingsScreen(
        onWorkspaceRestored: _onWorkspaceRestored,
        onReplayTour: _runOnboarding,
      ),
    ];
    // The first launch opens straight on the calculator, which offers
    // examples and the tour while it is empty.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Calculator's own initState postFrame already requests focus,
      // but it can lose the focus race when the IndexedStack mounts
      // sibling screens (Notepad, Graphing, etc.) and their
      // TextEditingControllers/FocusNodes get instantiated. Belt-and-
      // suspender re-request here ensures the calculator captures
      // hardware-keyboard focus on cold launch without the user
      // having to tap the "reset focus" recovery action.
      if (_selectedIndex == _kCalculator) {
        _calculatorKey.currentState?.requestFocus();
      }
      _showLogNotice();
      // Shared link: auto-populate calculator from URL params on web.
      final share = ShareParams.fromCurrentUrl();
      if (share != null) {
        if (share.tab != null && share.tab! >= 0 && share.tab! < 6) {
          _select(share.tab!);
        }
        if (share.expression != null) {
          _calculatorKey.currentState?.insertExpression(share.expression!);
        }
      }
      unawaited(AppleWorkflowBridge.listen((action) async {
        if (!mounted) return;
        if (action.expression != null) {
          _select(_kCalculator);
          _calculatorKey.currentState?.insertExpression(action.expression!);
        }
        final doc = action.document;
        if (doc != null) {
          final state = AppState();
          state.setNotepadDocument(doc);
          state.setCurrentNotepadDoc(doc.id);
          _select(_kNotepad);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && state.currentNotepadDocId == doc.id) {
              _notepadKey.currentState?.recalculateAll();
            }
          });
        }
      }, (error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).settingsWorkflowOpenFailed('$error'))));
      }));
    });
    // Worked-examples V2: when a dialog signals "insert this into the
    // calculator", switch to the Calculator tab. The CalculatorScreen
    // itself consumes the pending expression and inserts it.
    WidgetsBinding.instance.addObserver(this);
    AppState().navigationChanges.addListener(_maybeRouteToCalculator);
  }

  /// Says once that `log` in saved work is to base 10 now.
  void _showLogNotice() {
    final works = AppState().worksWithLog;
    if (works.isEmpty) return;
    final t = AppLocalizations.of(context);
    final shown = works.take(4).join(', ') + (works.length > 4 ? ' …' : '');
    final messenger = ScaffoldMessenger.of(context);
    messenger.showMaterialBanner(MaterialBanner(
      content: Text(t.logNotice(shown)),
      actions: [
        TextButton(
          onPressed: () {
            AppState().setLogBaseKnown();
            messenger.hideCurrentMaterialBanner();
          },
          child: Text(t.onboardingDone),
        ),
      ],
    ));
  }

  /// Give hardware-keyboard focus to the active pane's key listener.
  void _focusActivePane() {
    if (!mounted) return;
    switch (_selectedIndex) {
      case _kCalculator:
        _calculatorKey.currentState?.requestFocus();
      case _kNotepad:
        _notepadKey.currentState?.requestFocus();
      case _kGraphing:
        _graphingKey.currentState?.requestFocus();
      case _kFunctionEditor:
        _functionEditorKey.currentState?.requestFocus();
    }
  }

  bool _focusRestoreScheduled = false;

  /// When focus falls back to a scope (a closed dialog or menu, a disposed
  /// field, a click that unfocused), no key listener receives typed keys and
  /// they are silently dropped. Return focus to the active pane instead,
  /// unless another route (a dialog or pushed screen) is on top.
  void _restoreLostFocus() {
    final primary = FocusManager.instance.primaryFocus;
    if (primary != null && primary is! FocusScopeNode) return;
    if (_focusRestoreScheduled) return;
    _focusRestoreScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusRestoreScheduled = false;
      if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
      final now = FocusManager.instance.primaryFocus;
      if (now == null || now is FocusScopeNode) _focusActivePane();
    });
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_restoreLostFocus);
    _fadingTimer?.cancel();
    AppleWorkflowBridge.stop();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(AppState().flushPersistence());
    AppState().navigationChanges.removeListener(_maybeRouteToCalculator);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      unawaited(AppState().flushPersistence());
    }
  }

  /// Show the tour; when the user picks the live worksheet, open the
  /// Notepad tab (mounting it if needed) and start the guided example.
  Future<void> _runOnboarding() async {
    final tryWorksheet = await OnboardingTour.show(context);
    if (!mounted || !tryWorksheet) return;
    _select(_kNotepad);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notepad = _notepadKey.currentState;
      if (mounted && notepad != null) {
        unawaited(notepad.exploreLinkedWorksheet());
      }
    });
  }

  void _maybeRouteToCalculator() {
    if (!mounted) return;
    final requested = AppState().consumeRequestedTab();
    if (requested != null) {
      _select(requested);
      return;
    }
    if (AppState().pendingInsertExpression != null &&
        _selectedIndex != _kCalculator) {
      _select(_kCalculator);
    }
  }

  int? _fadingTab;
  Timer? _fadingTimer;

  void _select(int i) {
    if (i == _selectedIndex) return;
    // The graph shows what was being typed.
    _functionEditorKey.currentState?.finishEditing();
    // A hidden tab does not animate, so its open tooltip would stay on the
    // screen, and take the keyboard focus along at the next click. Let the
    // tab run until the tooltip has faded.
    if (Tooltip.dismissAllToolTips()) {
      _fadingTab = _selectedIndex;
      _fadingTimer?.cancel();
      _fadingTimer = Timer(const Duration(milliseconds: 200),
          () => setState(() => _fadingTab = null));
    }
    setState(() {
      _selectedIndex = i;
      _visitedTabs.add(i);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusActivePane());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    // Ctrl/Cmd + 1-6 switch between tabs (accessibility / power-user).
    return DesktopMenuBar(
      actions: _menuActions,
      child: CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyK, control: true):
            _openCommands,
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true):
            _openCommands,
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () =>
            _select(0),
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () =>
            _select(1),
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () =>
            _select(2),
        const SingleActivator(LogicalKeyboardKey.digit4, control: true): () =>
            _select(3),
        const SingleActivator(LogicalKeyboardKey.digit5, control: true): () =>
            _select(4),
        const SingleActivator(LogicalKeyboardKey.digit6, control: true): () =>
            _select(5),
        const SingleActivator(LogicalKeyboardKey.digit1, meta: true): () =>
            _select(0),
        const SingleActivator(LogicalKeyboardKey.digit2, meta: true): () =>
            _select(1),
        const SingleActivator(LogicalKeyboardKey.digit3, meta: true): () =>
            _select(2),
        const SingleActivator(LogicalKeyboardKey.digit4, meta: true): () =>
            _select(3),
        const SingleActivator(LogicalKeyboardKey.digit5, meta: true): () =>
            _select(4),
        const SingleActivator(LogicalKeyboardKey.digit6, meta: true): () =>
            _select(5),
        const SingleActivator(LogicalKeyboardKey.keyP,
                control: true, shift: true):
            () => setState(() => _showPerfOverlay = !_showPerfOverlay),
        const SingleActivator(LogicalKeyboardKey.keyP, meta: true, shift: true):
            () => setState(() => _showPerfOverlay = !_showPerfOverlay),
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            if (width >= _railBreakpoint) {
              return _buildRailLayout(t);
            }
            return _buildBottomNavLayout(t);
          },
        ),
      ),
    ),
    );
  }

  void _onWorkspaceRestored() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _notepadKey.currentState?.recalculateAll();
    });
  }

  /// Switch to the Notepad (mounting it on first visit), then run [action].
  void _withNotepad(void Function(NotepadScreenState notepad) action) {
    _select(_kNotepad);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final notepad = _notepadKey.currentState;
      if (mounted && notepad != null) action(notepad);
    });
  }

  void _dialog(Widget dialog) =>
      unawaited(showDialog<void>(context: context, builder: (_) => dialog));

  void _push(Widget screen) => unawaited(Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen)));

  late final _menuActions = DesktopMenuActions(
    selectTab: _select,
    openCommandPalette: () => unawaited(_openCommands()),
    newWorksheet: () => _withNotepad((n) => n.newDocument()),
    openWorksheet: () => _withNotepad((n) => unawaited(n.openWorksheetFile())),
    saveWorksheet: () => _withNotepad((n) => unawaited(n.saveWorksheetFile())),
    importData: () => _dialog(const ImportDataDialog()),
    exportData: () => _dialog(const ExportDataDialog()),
    workspaceBackups: () =>
        _dialog(WorkspaceBackupDialog(onRestored: _onWorkspaceRestored)),
    sync: () => _dialog(
        SyncDialog(appState: AppState(), onRestored: _onWorkspaceRestored)),
    unitConverter: () => _dialog(const UnitConverterDialog()),
    functionReference: () => _dialog(const FunctionReferenceDialog()),
    userFunctions: () => _dialog(const UserFunctionsDialog()),
    workedExamples: () => _dialog(const WorkedExamplesDialog()),
    openModule: (sentinel) => dispatchModuleSentinel(context, sentinel),
    help: () => _push(const HelpScreen()),
    replayTour: () => unawaited(_runOnboarding()),
    about: () => _push(const AboutScreen()),
  );

  Future<void> _openCommands() async {
    final command = await showDialog<AppCommand>(
        context: context, builder: (_) => const CommandPalette());
    if (!mounted || command == null) return;
    final target = command.target;
    if (target.startsWith('tab:')) {
      _select(int.parse(target.substring(4)));
    } else if (target == 'units') {
      await showDialog<void>(
          context: context, builder: (_) => const UnitConverterDialog());
    } else if (target == 'library' && _selectedIndex == _kNotepad) {
      await _notepadKey.currentState?.openLibrary();
    } else if (target == 'library') {
      await showDialog<void>(
          context: context, builder: (_) => const CalculatorLibraryDialog());
    } else if (target.startsWith('reference:')) {
      await showDialog<void>(
          context: context,
          builder: (_) =>
              FunctionReferenceDialog(initialSearch: target.substring(10)));
    } else {
      dispatchModuleSentinel(context, target);
    }
  }

  List<({IconData icon, String label})> _destinations(AppLocalizations t) {
    return [
      (icon: Icons.calculate, label: t.navCalculator),
      (icon: Icons.notes, label: t.navNotepad),
      (icon: Icons.show_chart, label: t.navGraphing),
      (icon: Icons.functions, label: t.navFunctions),
      (icon: Icons.donut_large, label: t.navAnalysis),
      (icon: Icons.settings, label: t.navSettings),
    ];
  }

  /// Wraps a shell body with the web-only "CAS unavailable" banner above
  /// it. Off-web the banner renders nothing, so this is a transparent
  /// pass-through on native.
  Widget _withWebBanner(Widget body) => Column(
        children: [
          if (_showPerfOverlay) const PerfOverlay(),
          const WebUnsupportedBanner(),
          Expanded(child: body),
        ],
      );

  /// Mount a module on its first visit, then retain its editing state.
  /// Hidden modules also stop animation-driven work and graph sampling.
  Widget _tabStack() => IndexedStack(
        index: _selectedIndex,
        children: [
          for (var i = 0; i < _screens.length; i++)
            TickerMode(
              enabled: i == _selectedIndex || i == _fadingTab,
              child: _visitedTabs.contains(i)
                  ? _screens[i]
                  : const SizedBox.shrink(),
            ),
        ],
      );

  Widget _buildBottomNavLayout(AppLocalizations t) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: _withWebBanner(_tabStack()),
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        backgroundColor: cs.surface,
        elevation: 0,
        iconSize: 22,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        selectedItemColor: cs.primary,
        unselectedItemColor: cs.onSurface.withValues(alpha: 0.6),
        currentIndex: _selectedIndex,
        onTap: _select,
        items: _destinations(t)
            .map((d) => BottomNavigationBarItem(
                  icon: Icon(d.icon, semanticLabel: d.label),
                  label: d.label,
                ))
            .toList(),
      ),
    );
  }

  Widget _buildRailLayout(AppLocalizations t) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: _withWebBanner(Row(
        children: [
          NavigationRail(
            backgroundColor: cs.surface,
            selectedIndex: _selectedIndex,
            onDestinationSelected: _select,
            labelType: NavigationRailLabelType.all,
            selectedLabelTextStyle: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: cs.onSurface),
            unselectedLabelTextStyle: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: cs.onSurfaceVariant),
            unselectedIconTheme:
                IconThemeData(color: cs.onSurfaceVariant, size: 22),
            selectedIconTheme:
                IconThemeData(color: cs.onSecondaryContainer, size: 22),
            destinations: _destinations(t)
                .map((d) => NavigationRailDestination(
                      icon: Icon(d.icon, semanticLabel: d.label),
                      label: Text(d.label),
                    ))
                .toList(),
          ),
          VerticalDivider(width: 1, color: cs.outlineVariant),
          Expanded(
            child: _tabStack(),
          ),
        ],
      )),
    );
  }
}
