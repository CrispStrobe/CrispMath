// lib/widgets/function_picker_dialogs.dart
//
// What a few keys ask before they insert something: the parts of an integral,
// a limit, a root or a substitution, and which function.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/graph_expression.dart';
import '../localization/app_localizations.dart';
import 'formula_form_dialog.dart';
import 'user_functions_dialog.dart';

class FunctionPickerDialogs {
  static String _tex(String text) =>
      text.replaceAll('∞', r'\infty').replaceAll('π', r'\pi');

  /// [latex] with braces around an exponent of several characters. The formula
  /// editor needs them; text does not.
  static String withBraces(String latex) => latex.replaceAllMapped(
      RegExp(r'\^([A-Za-z0-9.]{2,})(?![(A-Za-z0-9.])'), (m) => '^{${m[1]}}');

  static String _integral(List<String> v) {
    final bounds =
        v[2].isEmpty && v[3].isEmpty ? ' ' : '_{${v[2]}}^{${v[3]}} ';
    return '\\int$bounds${v[0]} \\, d${v[1]}';
  }

  static Future<String?> showIntegralDialog(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final v = await showFormulaForm(
      context,
      title: t.integralTitle,
      action: t.dialogInsert,
      rows: [
        [FormulaBlank(t.dialogFunction, hint: 'x^2')],
        [
          FormulaBlank(t.dialogVariable, initial: 'x'),
          FormulaBlank(t.integralFrom, optional: true),
          FormulaBlank(t.integralTo, optional: true),
        ],
      ],
      symbols: const ['∞', 'π'],
      // One bound alone means nothing.
      ready: (v) => v[2].isEmpty == v[3].isEmpty,
      draw: (v) => v[2] == r'\square' && v[3] == r'\square'
          ? _integral([v[0], v[1], '', ''])
          : _integral(v),
    );
    return v == null ? null : _integral([...v.map(_tex)]);
  }

  static Future<String?> showNthRootDialog(BuildContext context) async {
    final t = AppLocalizations.of(context);
    String root(List<String> v) => '\\sqrt[${v[1]}]{${v[0]}}';
    final v = await showFormulaForm(
      context,
      title: t.nthRootTitle,
      action: t.dialogInsert,
      rows: [
        [
          FormulaBlank(t.nthRootBase, flex: 3),
          const FormulaBlank('n', initial: '3'),
        ],
      ],
      draw: root,
    );
    return v == null ? null : root([...v.map(_tex)]);
  }

  static Future<String?> showLimitDialog(BuildContext context) async {
    final t = AppLocalizations.of(context);
    String limit(List<String> v) => '\\lim_{${v[1]} \\to ${v[2]}} ${v[0]}';
    final v = await showFormulaForm(
      context,
      title: t.limitTitle,
      action: t.dialogInsert,
      rows: [
        [FormulaBlank(t.dialogFunction, hint: 'sin(x)/x')],
        [
          FormulaBlank(t.dialogVariable, initial: 'x'),
          FormulaBlank(t.limitApproaches, initial: '0'),
        ],
      ],
      symbols: const ['∞', 'π'],
      draw: limit,
    );
    return v == null ? null : limit([...v.map(_tex)]);
  }

  static Future<String?> showSubstituteDialog(
      BuildContext context, AppState appState) async {
    final t = AppLocalizations.of(context);
    final v = await showFormulaForm(
      context,
      title: t.substituteTitle,
      action: t.dialogInsert,
      rows: [
        [FormulaBlank(t.dialogExpression, hint: 'x^2 + 1')],
        [
          FormulaBlank(t.dialogVariable, initial: 'x'),
          FormulaBlank(t.dialogValue),
        ],
      ],
      fills: {
        for (final MapEntry(:key, :value) in appState.userVariables.entries)
          if (value.isNotEmpty && value.length < 24)
            '$key = $value': ['', key, value],
      },
      draw: (v) => '\\left. ${v[0]} \\right|_{${v[1]} = ${v[2]}}',
    );
    return v == null ? null : 'subst(${v[0]}, ${v[1]}, ${v[2]})';
  }

  /// Which function to call: `Y1(|)`, with the cursor inside.
  static Future<String?> showFunctionPicker(
          BuildContext context, AppState appState) =>
      showDialog<String>(
        context: context,
        builder: (context) {
          final t = AppLocalizations.of(context);
          return AlertDialog(
            title: Text(t.selectFunction),
            contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
            content: SizedBox(
              width: 420,
              child: ListenableBuilder(
                listenable: appState,
                builder: (context, _) => ListView(
                  shrinkWrap: true,
                  children: [
                    for (final f in appState.userFunctions.values)
                      ListTile(
                        title: Text('${f.name}(${f.params.join(', ')})'
                            ' = ${f.body}'),
                        onTap: () =>
                            Navigator.of(context).pop('${f.name}(|)'),
                      ),
                    for (final (i, body) in appState.graphFunctions.indexed)
                      if (GraphExpression.bodyOf(body) != null)
                        ListTile(
                          title: Text(
                              'Y${i + 1}(x) = ${GraphExpression.stored(body)}'),
                          onTap: () =>
                              Navigator.of(context).pop('Y${i + 1}(|)'),
                        ),
                    ListTile(
                      leading: const Icon(Icons.add),
                      title: Text(t.userFunctionsAddFunction),
                      onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => const UserFunctionsDialog()),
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
            ],
          );
        },
      );
}
