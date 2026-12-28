// lib/widgets/formula_form_dialog.dart
//
// A formula with blanks: an integral, a limit, a root. The blanks are text
// fields, so every keyboard works; the formula above them fills in on the way.

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import 'field_border.dart';
import '../localization/app_localizations.dart';
import '../utils/expression_editing.dart';

class FormulaBlank {
  final String label, initial;
  final String? hint;

  /// May stay empty.
  final bool optional;

  /// How much of its row the field takes.
  final int flex;

  const FormulaBlank(this.label,
      {this.initial = '', this.hint, this.optional = false, this.flex = 1});
}

/// Asks for the blanks in [rows]. [draw] puts the filled blanks, as LaTeX,
/// into the formula. [ready] says whether what was typed is enough. The answer
/// is what was typed, with open brackets closed; null if it was cancelled.
Future<List<String>?> showFormulaForm(
  BuildContext context, {
  required String title,
  required String action,
  required List<List<FormulaBlank>> rows,
  required String Function(List<String> latex) draw,
  bool Function(List<String> values)? ready,
  List<String> symbols = const [],
  Map<String, List<String>> fills = const {},
}) =>
    showDialog<List<String>>(
      context: context,
      builder: (_) => _FormulaForm(
          title: title,
          action: action,
          rows: rows,
          draw: draw,
          ready: ready,
          symbols: symbols,
          fills: fills),
    );

/// [text] as LaTeX, or an empty box.
String _drawn(String text) {
  if (text.trim().isEmpty) return r'\square';
  return drawnFormula(text) ??
      closeBrackets(text.trim())
          .replaceAll('∞', r'\infty ')
          .replaceAll('π', r'\pi ')
          .replaceAll('%', r'\%');
}

class _FormulaForm extends StatefulWidget {
  final String title, action;
  final List<List<FormulaBlank>> rows;
  final String Function(List<String>) draw;
  final bool Function(List<String>)? ready;
  final List<String> symbols;
  final Map<String, List<String>> fills;
  const _FormulaForm(
      {required this.title,
      required this.action,
      required this.rows,
      required this.draw,
      required this.ready,
      required this.symbols,
      required this.fills});

  @override
  State<_FormulaForm> createState() => _FormulaFormState();
}

class _FormulaFormState extends State<_FormulaForm> {
  late final List<FormulaBlank> _blanks = [...widget.rows.expand((r) => r)];
  late final List<TextEditingController> _texts = [
    for (final b in _blanks)
      TextEditingController.fromValue(TextEditingValue(
          text: b.initial,
          selection: TextSelection(
              baseOffset: 0, extentOffset: b.initial.length)))
  ];
  late final List<FocusNode> _focus = [for (final _ in _blanks) FocusNode()];

  /// Where a symbol goes: the field that was used last.
  int _current = 0;

  @override
  void initState() {
    super.initState();
    for (final (i, node) in _focus.indexed) {
      node.addListener(() {
        if (node.hasFocus) _current = i;
      });
    }
  }

  @override
  void dispose() {
    for (final c in _texts) {
      c.dispose();
    }
    for (final f in _focus) {
      f.dispose();
    }
    super.dispose();
  }

  List<String> get _values => [
        for (final c in _texts) closeBrackets(c.text.trim())
      ];

  int get _firstMissing => [
        for (final (i, b) in _blanks.indexed)
          !b.optional && _texts[i].text.trim().isEmpty
      ].indexOf(true);

  bool get _ready =>
      _firstMissing < 0 && (widget.ready?.call(_values) ?? true);

  void _submit() {
    if (_ready) {
      Navigator.of(context).pop(_values);
    } else {
      final missing = _firstMissing;
      _focus[missing < 0 ? (_current + 1) % _blanks.length : missing]
          .requestFocus();
    }
  }

  void _insert(String symbol) {
    final text = _texts[_current];
    final at = text.selection.isValid
        ? text.selection
        : TextSelection.collapsed(offset: text.text.length);
    text.value = TextEditingValue(
        text: text.text.replaceRange(at.start, at.end, symbol),
        selection: TextSelection.collapsed(offset: at.start + symbol.length));
    setState(() {});
    _focus[_current].requestFocus();
  }

  Widget _field(int i) {
    final blank = _blanks[i];
    return TextField(
      key: ValueKey('blank-$i'),
      controller: _texts[i],
      focusNode: _focus[i],
      autofocus: i == 0,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.text,
      inputFormatters: const [BracketFormatter()],
      textInputAction: i == _blanks.length - 1
          ? TextInputAction.done
          : TextInputAction.next,
      onChanged: (_) => setState(() {}),
      // Return goes to what is missing before it is the answer.
      onEditingComplete: _submit,
      decoration: InputDecoration(
        labelText: blank.label,
        hintText: blank.hint,
        border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    var next = 0;
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                key: const ValueKey('formula'),
                height: 88,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(8)),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Math.tex(
                    widget.draw([for (final c in _texts) _drawn(c.text)]),
                    textStyle:
                        TextStyle(fontSize: 24, color: scheme.onSurface),
                    onErrorFallback: (_) => const SizedBox.shrink(),
                  ),
                ),
              ),
              for (final row in widget.rows) ...[
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, blank) in row.indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(flex: blank.flex, child: _field(next++)),
                    ],
                  ],
                ),
              ],
              if (widget.symbols.isNotEmpty || widget.fills.isNotEmpty)
                // Part of the fields: the keyboard stays open.
                TextFieldTapRegion(
                  child: ExcludeFocus(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final s in widget.symbols)
                            ActionChip(
                                label: Text(s), onPressed: () => _insert(s)),
                          for (final MapEntry(:key, :value)
                              in widget.fills.entries)
                            ActionChip(
                              label: Text(key),
                              onPressed: () => setState(() {
                                for (final (i, text) in value.indexed) {
                                  if (text.isNotEmpty) _texts[i].text = text;
                                }
                              }),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.cancel),
        ),
        FilledButton(
          onPressed: _ready ? _submit : null,
          child: Text(widget.action),
        ),
      ],
    );
  }
}
