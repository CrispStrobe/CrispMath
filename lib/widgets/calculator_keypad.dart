// lib/widgets/calculator_keypad.dart
//
// Adaptive keypad with the full key inventory.
//
// Narrow (mobile, < 900 px): a single tab bar with five tabs — Num /
// Trig / CAS / Advanced / Vars. One section visible at a time.
//
// Wide (desktop, >= 900 px): TWO side-by-side panes (no more, no less),
// each with its own little tab bar so the user can pick which content
// goes into the left vs right pane independently. Defaults: Num on the
// left, CAS on the right. That keeps cells a comfortable size — the
// earlier four-section layouts (single row or 2×2 grid) made the
// buttons too small.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import 'function_ref_help_popover.dart';
import 'keypad_grid.dart';
import 'variable_viewer.dart';

const double _kFlatKeypadMinWidth = 900;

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
    this.memory,
    this.onMemoryAction,
    this.forceCompact = false,
    this.extendedKeys = false,
    this.onGoToGraphing,
    this.onGoToAnalysis,
  });

  final Map<String, String>? memory;
  final void Function(String)? onMemoryAction;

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

  /// Adds `to`, `units`, `±`, `°` and `,` to the number pad.
  final bool extendedKeys;

  @override
  State<CalculatorKeypad> createState() => _CalculatorKeypadState();
}

class _CalculatorKeypadState extends State<CalculatorKeypad> {
  // Wide-mode pane selections — persisted in widget state, not AppState,
  // because they're a quick UI preference, not user data.
  _PaneKind _leftPane = _PaneKind.num;
  _PaneKind _rightPane = _PaneKind.cas;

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

  /// First column of the number pad where the extended language is available.
  static const List<String> _extendedColumn = ['to', 'units', '±', '°', ','];

  List<String> get _numKeys => [
        for (final (i, row) in _numRows.indexed) ...[
          if (widget.extendedKeys) _extendedColumn[i],
          ...row,
        ],
      ];
  int get _numColumns => widget.extendedKeys ? 6 : 5;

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
    'C',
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
  static const List<String> _advKeys = [
    'gamma',
    '!',
    'fib',
    'prime',
    'mod',
    'ⁿ√x',
    'γ',
    '∞',
    'matrix',
    'det',
    'inv',
    'transpose',
    'rref',
    'dot',
    'cross',
    'norm',
    'unit',
    'i',
    // Round 92 (P6): precision-arc + number-theory functions. Templates
    // are inserted with the cursor positioned between the parens so
    // typing the precision / target number lands in the right slot.
    'π(N)',
    'e(N)',
    'γ(N)',
    '√(2,N)',
    'nextprime',
    'prevprime',
    'factorint',
    // Round 4 (precision arc): modular arithmetic + multiplicative
    // number theory.
    'divisors',
    'totient',
    'modpow',
    'modinv',
    'jacobi',
    // Group B (precision arc): continued fractions.
    'cfrac',
    'convergent',
    // Group B (precision arc): polynomial arithmetic over ℚ.
    'polygcd',
    'polydiv',
    'polyresultant',
    'polydiscriminant',
    'polyfactor',
    // Special functions (SymEngine + MPFR). gamma already has a button
    // above; these add the other showpieces.
    'zeta',
    'erf',
    'lambertw',
    'beta',
    // Generic arbitrary-precision numeric evaluation.
    'evalf',
    'cevalf',
    // Bessel functions (MPFR).
    'besselj',
    'bessely',
    // Round 112 (P7): relational + logical operators. Inserts the
    // ASCII form with surrounding spaces so the round-110 / 111
    // preprocessor can lower them into SymEngine's Eq/Lt/.../
    // And/Or/Xor/Not function form before dispatch.
    '==',
    '≠',
    '<',
    '≤',
    '>',
    '≥',
    'and',
    'or',
    'not',
    'xor',
    // Round 111b (P7): conditional. Inserts an `if(, , )`
    // template with the cursor positioned right after the `(`
    // so the user types the condition first.
    'if',
  ];

  List<String> _keysFor(_PaneKind kind) {
    switch (kind) {
      case _PaneKind.num:
        return _numKeys;
      case _PaneKind.trig:
        return _trigKeys;
      case _PaneKind.cas:
        return _casKeys;
      case _PaneKind.advanced:
        return _advKeys;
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
            constraints.maxWidth >= _kFlatKeypadMinWidth;
        return wide ? _buildTwoPane(context) : _buildTabbed(context);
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
          tabs: [
            for (final kind in _PaneKind.values)
              Tab(
                child: Tooltip(
                  message: _hintFor(kind),
                  waitDuration: kKeypadTooltipWait,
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
              KeypadGrid(
                buttons: _advKeys,
                onButtonPressed: widget.onButtonPressed,
                helpRefIdFor: (text) => kAdvKeyHelpRefId[text],
                onHelpTap: (refId) => showKeypadHelpPopover(context, refId),
              ),
              VariableViewer(
                appState: widget.appState,
                onVariableTap: widget.onVariableTap,
                memory: widget.memory,
                onMemoryAction: widget.onMemoryAction,
                onGoToGraphing: widget.onGoToGraphing,
                onGoToAnalysis: widget.onGoToAnalysis,
                onInsertExpression: widget.onVariableTap,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- Wide: two independently-switchable panes ---
  Widget _buildTwoPane(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(child: _pane(_leftPane, (k) => setState(() => _leftPane = k))),
        const VerticalDivider(width: 1),
        Expanded(
            child: _pane(_rightPane, (k) => setState(() => _rightPane = k))),
      ],
    );
  }

  Widget _pane(_PaneKind kind, void Function(_PaneKind) onChange) {
    return Column(
      children: [
        _paneSelector(kind, onChange),
        const Divider(height: 1),
        Expanded(child: _paneBody(kind)),
      ],
    );
  }

  Widget _paneSelector(_PaneKind kind, void Function(_PaneKind) onChange) {
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: _PaneKind.values.map((k) {
          final selected = k == kind;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Tooltip(
              message: _hintFor(k),
              waitDuration: kKeypadTooltipWait,
              child: ChoiceChip(
              label: Text(_labelFor(k)),
              selected: selected,
              onSelected: (_) => onChange(k),
              visualDensity: VisualDensity.compact,
            ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _paneBody(_PaneKind kind) {
    if (kind == _PaneKind.vars) {
      return VariableViewer(
        appState: widget.appState,
        onVariableTap: widget.onVariableTap,
        memory: widget.memory,
        onMemoryAction: widget.onMemoryAction,
        onGoToGraphing: widget.onGoToGraphing,
        onGoToAnalysis: widget.onGoToAnalysis,
        onInsertExpression: widget.onVariableTap,
      );
    }
    // Round 102 / 102b / 108c (P6): every function pane wires the
    // help-mode popover machinery through its per-glyph → FunctionRef map.
    final helpMap = switch (kind) {
      _PaneKind.num => kNumKeyHelpRefId,
      _PaneKind.trig => kTrigKeyHelpRefId,
      _PaneKind.cas => kCasKeyHelpRefId,
      _PaneKind.advanced => kAdvKeyHelpRefId,
      _PaneKind.vars => const <String, String>{},
    };
    return KeypadGrid(
      buttons: _keysFor(kind),
      columns: kind == _PaneKind.num ? _numColumns : null,
      onButtonPressed: widget.onButtonPressed,
      helpRefIdFor: (text) => helpMap[text],
      onHelpTap: (refId) => showKeypadHelpPopover(context, refId),
    );
  }
}
