// lib/widgets/calculator_keypad.dart
//
// Adaptive keypad with the full key inventory.
//
// Narrow (mobile, < 900 px): a single tab bar with five tabs — Num /
// Trig / Algebra / Advanced / Vars. One section visible at a time.
//
// Wide (>= 900 px): the number pad stays at the right, and the tabs beside it
// choose among the functions.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import 'calculator_button.dart';
import 'function_ref_help_popover.dart';
import 'keypad_grid.dart';
import 'variable_viewer.dart';

/// From this width the number pad stays beside the functions.
const double kSplitKeypadMinWidth = 900;

enum _PaneKind { num, trig, cas, advanced, vars }

/// Round 102 (P6): per-glyph → FunctionRef.id mapping for the Adv
/// tab. Buttons not in this map carry no popover content; their
/// HelpTarget still renders the help-mode outline but a tap
/// passes through to the normal insert handler. Mapping derived
/// directly from the insert-text side-effects in
/// `calculator_screen.dart`'s `case '<glyph>':` arms — e.g. the
/// `prime` button inserts `isprime()`, so it maps to the
/// `isprime` FunctionRef row.
const Map<String, String> kAdvKeyHelpRefId = {
  '!': 'factorial',
  'fib': 'fibonacci',
  'prime': 'isprime',
  'matrix': 'matrix_literal',
  'det': 'det',
  'inv': 'inv',
  'transpose': 'transpose',
  'rref': 'rref',
  'dot': 'dot',
  'cross': 'cross',
  'norm': 'norm',
  'unit': 'unit',
  'mod': 'mod',
  'ⁿ√x': 'nth_root',
  // Constants (Round 108d).
  'i': 'imaginary_unit',
  'γ': 'euler_gamma',
  '∞': 'infinity',
  'π(N)': 'pi_precision',
  'e(N)': 'e_precision',
  'γ(N)': 'eulergamma_precision',
  '√(2,N)': 'sqrt_precision',
  'nextprime': 'nextprime',
  'prevprime': 'prevprime',
  'factorint': 'factorint',
  'divisors': 'divisors',
  'totient': 'totient',
  'modpow': 'modpow',
  'modinv': 'modinv',
  'jacobi': 'jacobi',
  'cfrac': 'cfrac',
  'convergent': 'convergent',
  'polygcd': 'polygcd',
  'polydiv': 'polydiv',
  'polyresultant': 'polyresultant',
  'polydiscriminant': 'polydiscriminant',
  'polyfactor': 'polyfactor',
  // Special functions (SymEngine + MPFR).
  'gamma': 'gamma',
  'zeta': 'zeta',
  'erf': 'erf',
  'lambertw': 'lambertw',
  'beta': 'beta',
  'evalf': 'evalf',
  'cevalf': 'cevalf',
  'besselj': 'besselj',
  'bessely': 'bessely',
  // Boolean / logic operators (Round 114).
  '==': 'eq_op',
  '≠': 'ne_op',
  '<': 'lt_op',
  '≤': 'le_op',
  '>': 'gt_op',
  '≥': 'ge_op',
  'and': 'and_op',
  'or': 'or_op',
  'not': 'not_op',
  'xor': 'xor_op',
  'if': 'if_cond',
};

/// Round 102b (P6): per-glyph → FunctionRef.id mapping for the CAS
/// tab. The `⌄` step-trace variants (`solve⌄`, `d/dx⌄`, `∫⌄`),
/// the `=` / `,` punctuation, and the `f(x)` user-function template
/// are deliberately absent — they're calculator UX, not engine
/// surface, and have no FunctionRef row. The Adv tab's
/// [kAdvKeyHelpRefId] documents the same convention.
const Map<String, String> kCasKeyHelpRefId = {
  'solve': 'solve',
  'factor': 'factor',
  'expand': 'expand',
  'simplify': 'simplify',
  'd/dx': 'diff',
  '∫': 'integrate',
  'lim': 'limit',
  'subst': 'subst',
  'gcd': 'gcd',
  'lcm': 'lcm',
};

/// Round 108c: per-glyph → FunctionRef.id mapping for the Trig tab.
/// `C` (clear) is UX, not an engine function, so it has no row.
const Map<String, String> kTrigKeyHelpRefId = {
  'sin': 'sin',
  'cos': 'cos',
  'tan': 'tan',
  'ln': 'ln',
  'asin': 'asin',
  'acos': 'acos',
  'atan': 'atan',
  'log': 'log',
  'sinh': 'sinh',
  'cosh': 'cosh',
  'tanh': 'tanh',
  'exp': 'exp',
  'asinh': 'asinh',
  'acosh': 'acosh',
  'atanh': 'atanh',
  'abs': 'abs',
};

/// Round 108c: the Num tab is mostly digits / operators (UX), but its
/// `sqrt` key is a real function that deserves a help popover.
const Map<String, String> kNumKeyHelpRefId = {
  'sqrt': 'sqrt',
  'π': 'pi',
};

/// Round 102: shows a small AlertDialog explaining a single
/// FunctionRef. "Learn more" deep-links to the full Function Reference
/// filtered by id. Round 105b: the implementation now lives in the
/// shared [showFunctionRefHelpPopover] (also used by the Statistics /
/// Constraints / Sudoku module screens); this keeps the keypad's
/// existing call sites working and picks up the localized-description
/// behaviour for free.
void showKeypadHelpPopover(BuildContext context, String refId) =>
    showFunctionRefHelpPopover(context, refId);

class CalculatorKeypad extends StatefulWidget {
  const CalculatorKeypad({
    super.key,
    required this.tabController,
    required this.onButtonPressed,
    required this.localizations,
    required this.appState,
    required this.onVariableTap,
    this.onFunctionTap,
    this.onStoreResult,
    this.forceCompact = false,
    this.extendedKeys = false,
    this.graphKeys = false,
    this.onGoToGraphing,
    this.onGoToAnalysis,
  });

  /// Calls a function of the user, and stores the last result.
  final void Function(String name)? onFunctionTap;
  final VoidCallback? onStoreResult;

  /// 5-length controller for the narrow (tabbed) layout.
  final TabController tabController;
  final void Function(String) onButtonPressed;
  final AppLocalizations localizations;
  final AppState appState;
  final void Function(String) onVariableTap;

  /// Forwarded to the VariableViewer's function-tile context menu so
  /// "Show on graph" can switch the main nav.
  final VoidCallback? onGoToGraphing;

  /// Forwarded to the VariableViewer's "Analyze" action.
  final VoidCallback? onGoToAnalysis;

  /// Force the tab-bar layout even when there's room to spread out.
  final bool forceCompact;

  /// The number pad of the calculator: with units, and `=` for the result.
  final bool extendedKeys;

  /// The number pad of a graph: with what an equation, an area, a point or
  /// `r = 2cos(t)` needs.
  final bool graphKeys;

  @override
  State<CalculatorKeypad> createState() => _CalculatorKeypadState();
}

class _CalculatorKeypadState extends State<CalculatorKeypad> {
  // The functions beside the number pad; a quick preference, not user data.
  _PaneKind _functions = _PaneKind.trig;

  // Full key inventory — same content as the narrow tab bar. Cursor
  // movement, backspace, and EXE live in the always-visible input
  // toolbar (see `calculator_screen.dart`), so the per-tab grids stay
  // focused on operators/functions rather than navigation widgets.
  static const List<List<String>> _numRows = [
    ['x', 'C', 'Ans', '%', '/'],
    ['^', '7', '8', '9', '*'],
    ['sqrt', '4', '5', '6', '-'],
    ['frac', '1', '2', '3', '+'],
    ['π', '0', '.', '(', ')'],
  ];

  static const List<List<String>> _calculatorRows = [
    ['to', 'units', 'C', '(', ')', '/'],
    ['^', '%', '7', '8', '9', '*'],
    ['sqrt', 'frac', '4', '5', '6', '-'],
    ['x', 'π', '1', '2', '3', '+'],
    [',', '±', '0', '.', 'Ans', CalculatorButton.evaluate],
  ];

  static const List<List<String>> _graphRows = [
    ['x', 'y', 'C', '(', ')', '/'],
    ['=', '^', '7', '8', '9', '*'],
    ['<', 'sqrt', '4', '5', '6', '-'],
    ['>', 'frac', '1', '2', '3', '+'],
    ['r', 't', '0', '.', ',', 'π'],
  ];

  List<String> get _numKeys => (widget.extendedKeys
          ? _calculatorRows
          : widget.graphKeys
              ? _graphRows
              : _numRows)
      .expand((r) => r)
      .toList();
  int get _numColumns => widget.extendedKeys || widget.graphKeys ? 6 : 5;

  static const List<String> _trigKeys = [
    'sin',
    'cos',
    'tan',
    'ln',
    'asin',
    'acos',
    'atan',
    'log',
    'sinh',
    'cosh',
    'tanh',
    'exp',
    'asinh',
    'acosh',
    'atanh',
    'abs',
    '°',
    'cot',
    'log2',
    'cbrt',
  ];
  static const List<String> _casKeys = [
    'solve',
    'solve⌄',
    'factor',
    'expand',
    'simplify',
    'd/dx',
    'd/dx⌄',
    '∫',
    '∫⌄',
    'lim',
    'subst',
    'gcd',
    'lcm',
    '=',
    ',',
    'f(x)',
  ];
  /// The keys of the last function tab by subject, the common ones first.
  List<({String title, List<String> keys})> get _advancedGroups {
    final t = widget.localizations;
    return [
      (
        title: t.keypadGroupNumbers,
        keys: ['!', 'ⁿ√x', 'mod', 'round', 'floor', 'ceil', 'i', '∞']
      ),
      (
        title: t.keypadGroupStatistics,
        keys: [
          ...['nCr', 'nPr', 'rand', 'randint'],
          ...['mean', 'median', 'stdev', 'var'],
          ...['normalcdf', 'invNorm', 'binompdf', 'binomcdf'],
        ]
      ),
      (
        title: t.keypadGroupMatrices,
        keys: [
          ...['matrix', 'det', 'inv', 'transpose'],
          ...['rref', 'dot', 'cross', 'norm', 'unit'],
        ]
      ),
      (
        title: t.keypadGroupLogic,
        keys: [
          ...['==', '≠', '<', '≤', '>', '≥'],
          ...['and', 'or', 'not', 'xor', 'if'],
        ]
      ),
      (
        title: t.keypadGroupPrimes,
        keys: [
          ...['prime', 'nextprime', 'prevprime', 'factorint'],
          ...['divisors', 'totient', 'fib', 'jacobi'],
          ...['modpow', 'modinv', 'cfrac', 'convergent'],
        ]
      ),
      (
        title: t.keypadGroupPolynomials,
        keys: [
          ...['polyfactor', 'polygcd', 'polydiv'],
          ...['polyresultant', 'polydiscriminant'],
        ]
      ),
      (
        title: t.keypadGroupSpecial,
        keys: [
          ...['gamma', 'beta', 'zeta', 'erf'],
          ...['lambertw', 'besselj', 'bessely', 'γ'],
        ]
      ),
      (
        title: t.keypadGroupDigits,
        keys: ['evalf', 'cevalf', 'π(N)', 'e(N)', 'γ(N)', '√(2,N)']
      ),
    ];
  }

  Widget _advancedPane() {
    final groups = _advancedGroups;
    return KeypadGrid(
      buttons: [for (final g in groups) ...g.keys],
      groups: [for (final g in groups) (title: g.title, keys: g.keys.length)],
      onButtonPressed: widget.onButtonPressed,
      helpRefIdFor: (text) => kAdvKeyHelpRefId[text],
      onHelpTap: (refId) => showKeypadHelpPopover(context, refId),
    );
  }

  List<String> _keysFor(_PaneKind kind) {
    switch (kind) {
      case _PaneKind.num:
        return _numKeys;
      case _PaneKind.trig:
        return _trigKeys;
      case _PaneKind.cas:
        return _casKeys;
      case _PaneKind.advanced:
      case _PaneKind.vars:
        return const []; // handled specially
    }
  }

  String _labelFor(_PaneKind kind) {
    final t = widget.localizations;
    switch (kind) {
      case _PaneKind.num:
        return t.tabNum;
      case _PaneKind.trig:
        return t.tabTrig;
      case _PaneKind.cas:
        return t.tabCas;
      case _PaneKind.advanced:
        return t.tabAdvanced;
      case _PaneKind.vars:
        return t.tabVars;
    }
  }

  /// Hover / long-press description of a keypad tab or pane chip.
  String _hintFor(_PaneKind kind) {
    final t = widget.localizations;
    return switch (kind) {
      _PaneKind.num => t.keypadTabNumHint,
      _PaneKind.trig => t.keypadTabTrigHint,
      _PaneKind.cas => t.keypadTabCasHint,
      _PaneKind.advanced => t.keypadTabAdvancedHint,
      _PaneKind.vars => t.keypadTabVarsHint,
    };
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = !widget.forceCompact &&
            constraints.maxWidth >= kSplitKeypadMinWidth;
        if (wide) return _buildSplit(context);
        // A tablet held upright: the functions stand above the number pad.
        return !widget.forceCompact &&
                constraints.maxWidth >= 600 &&
                constraints.maxHeight >= 520
            ? _buildStacked()
            : _buildTabbed(context);
      },
    );
  }

  // --- Narrow: five tabs ---
  Widget _buildTabbed(BuildContext context) {
    return Column(
      children: [
        TabBar(
          controller: widget.tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          dividerHeight: 0,
          labelPadding: const EdgeInsets.symmetric(horizontal: 14),
          labelColor: Theme.of(context).colorScheme.onSurface,
          unselectedLabelColor: Theme.of(context).colorScheme.onSurfaceVariant,
          indicatorSize: TabBarIndicatorSize.label,
          tabs: [
            for (final kind in _PaneKind.values)
              Tab(
                height: 36,
                child: Tooltip(
                  message: _hintFor(kind),
                  waitDuration: kKeypadTooltipWait,
                  // The keys are below.
                  preferBelow: false,
                  child: Text(
                    _labelFor(kind),
                    softWrap: false,
                    overflow: TextOverflow.fade,
                  ),
                ),
              ),
          ],
        ),
        Expanded(
          child: TabBarView(
            physics: const NeverScrollableScrollPhysics(),
            controller: widget.tabController,
            children: [
              KeypadGrid(
                buttons: _numKeys,
                columns: _numColumns,
                onButtonPressed: widget.onButtonPressed,
                helpRefIdFor: (text) => kNumKeyHelpRefId[text],
                onHelpTap: (refId) => showKeypadHelpPopover(context, refId),
              ),
              KeypadGrid(
                buttons: _trigKeys,
                onButtonPressed: widget.onButtonPressed,
                helpRefIdFor: (text) => kTrigKeyHelpRefId[text],
                onHelpTap: (refId) => showKeypadHelpPopover(context, refId),
              ),
              KeypadGrid(
                buttons: _casKeys,
                onButtonPressed: widget.onButtonPressed,
                helpRefIdFor: (text) => kCasKeyHelpRefId[text],
                onHelpTap: (refId) => showKeypadHelpPopover(context, refId),
              ),
              _advancedPane(),
              VariableViewer(
                appState: widget.appState,
                onVariableTap: widget.onVariableTap,
                onFunctionTap: widget.onFunctionTap,
                onStoreResult: widget.onStoreResult,
                onGoToGraphing: widget.onGoToGraphing,
                onGoToAnalysis: widget.onGoToAnalysis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStacked() => Column(
        children: [
          _functionTabs(),
          Expanded(flex: 4, child: _paneBody(_functions, fill: true)),
          Expanded(flex: 5, child: _paneBody(_PaneKind.num)),
        ],
      );

  // --- Wide: functions by tab, the number pad always ---
  Widget _buildSplit(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 6,
          child: Column(
            children: [
              _functionTabs(),
              Expanded(child: _paneBody(_functions)),
            ],
          ),
        ),
        Expanded(flex: 5, child: _paneBody(_PaneKind.num)),
      ],
    );
  }

  Widget _functionTabs() {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (final k in _PaneKind.values.skip(1))
            Padding(
              padding: const EdgeInsets.only(right: 4, top: 4),
              child: Tooltip(
                message: _hintFor(k),
                waitDuration: kKeypadTooltipWait,
                  // The keys are below.
                  preferBelow: false,
                child: ChoiceChip(
                  label: Text(_labelFor(k)),
                  selected: k == _functions,
                  showCheckmark: false,
                  // High contrast has no shades of the surface.
                  side: k == _functions &&
                          scheme.surfaceContainer == scheme.surface
                      ? BorderSide(color: scheme.outline, width: 2)
                      : BorderSide.none,
                  backgroundColor: Colors.transparent,
                  selectedColor: scheme.surfaceContainerHighest,
                  labelStyle: TextStyle(
                      color: k == _functions
                          ? scheme.onSurface
                          : scheme.onSurfaceVariant),
                  onSelected: (_) => setState(() => _functions = k),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _paneBody(_PaneKind kind, {bool fill = false}) {
    if (kind == _PaneKind.vars) {
      return VariableViewer(
        appState: widget.appState,
        onVariableTap: widget.onVariableTap,
        onFunctionTap: widget.onFunctionTap,
        onStoreResult: widget.onStoreResult,
        onGoToGraphing: widget.onGoToGraphing,
        onGoToAnalysis: widget.onGoToAnalysis,
      );
    }
    if (kind == _PaneKind.advanced) return _advancedPane();
    // Round 102 / 102b / 108c (P6): every function pane wires the
    // help-mode popover machinery through its per-glyph → FunctionRef map.
    final helpMap = switch (kind) {
      _PaneKind.num => kNumKeyHelpRefId,
      _PaneKind.trig => kTrigKeyHelpRefId,
      _PaneKind.cas => kCasKeyHelpRefId,
      _PaneKind.advanced || _PaneKind.vars => const <String, String>{},
    };
    return KeypadGrid(
      buttons: _keysFor(kind),
      columns: kind == _PaneKind.num ? _numColumns : null,
      fill: fill,
      onButtonPressed: widget.onButtonPressed,
      helpRefIdFor: (text) => helpMap[text],
      onHelpTap: (refId) => showKeypadHelpPopover(context, refId),
    );
  }
}
