// lib/widgets/store_result_dialogs.dart
//
// Stores a result as a variable, or a calculation as a function, under a name
// the user gives. For the history of the calculator, its variables and the
// lines of the notepad.

import 'package:flutter/material.dart';

import 'field_border.dart';
import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import '../utils/expression_preprocessing_utils.dart';
import '../utils/user_function_definition.dart';

class StoreResultDialogs {
  /// Stores [value] as a variable. Its name, or null if it was cancelled.
  static Future<String?> promptStoreAsVariable({
    required BuildContext context,
    required String value,
  }) async {
    final t = AppLocalizations.of(context);
    final suggested = _unusedName();
    final name = await _ask(
      context,
      title: t.storeVariableTitle,
      label: t.storeNameLabel,
      initial: suggested,
      selected: suggested.length,
      value: '= $value',
      problem: (text) {
        final name = text.trim();
        if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(name)) {
          return t.storeNameForm;
        }
        return ExpressionPreprocessingUtils.isReservedName(name)
            ? t.userFunctionsReserved(name)
            : null;
      },
      replaces: (text) {
        final old = AppState().userVariables[text.trim()];
        return old == null ? null : '${text.trim()} = $old';
      },
    );
    if (name == null) return null;
    AppState().setVariable(name.trim(), value);
    return name.trim();
  }

  /// Stores [expression] as a function of its variables, `f(x) = …`. Its name,
  /// or null if it was cancelled or there is no variable.
  static Future<String?> promptStoreAsFunction({
    required BuildContext context,
    required String expression,
  }) async {
    final t = AppLocalizations.of(context);
    final variables =
        ExpressionPreprocessingUtils.extractFreeVariables(expression);
    if (variables.isEmpty) return null;
    final suggested = _unusedName(from: 'f', exclude: variables);
    final text = await _ask(
      context,
      title: t.storeFunctionTitle,
      label: t.storeAsFunctionLabel,
      initial: '$suggested(${variables.join(', ')}) = $expression',
      selected: suggested.length,
      problem: (text) {
        final read = readUserFunction(text);
        return switch (read.problem) {
          DefinitionProblem.reserved => t.userFunctionsReserved(read.name),
          DefinitionProblem.form => t.userFunctionsForm,
          null => null,
        };
      },
      replaces: (text) {
        final old = AppState().userFunctions[readUserFunction(text).name];
        return old == null
            ? null
            : '${old.name}(${old.params.join(', ')}) = ${old.body}';
      },
    );
    if (text == null) return null;
    final function = readUserFunction(text).function!;
    AppState().setUserFunction(function);
    return function.name;
  }

  static Future<String?> _ask(
    BuildContext context, {
    required String title,
    required String label,
    required String initial,
    required int selected,
    required String? Function(String text) problem,
    required String? Function(String text) replaces,
    String? value,
  }) =>
      showDialog<String>(
        context: context,
        builder: (_) => _StoreDialog(
            title: title,
            label: label,
            initial: initial,
            selected: selected,
            problem: problem,
            replaces: replaces,
            value: value),
      );

  /// A letter that means nothing yet, beginning at [from].
  static String _unusedName(
      {String from = 'a', Set<String> exclude = const {}}) {
    final s = AppState();
    final first = from.codeUnitAt(0) - 97;
    for (var i = 0; i < 26; i++) {
      final name = String.fromCharCode(97 + (first + i) % 26);
      if (!s.userVariables.containsKey(name) &&
          !s.userFunctions.containsKey(name) &&
          !exclude.contains(name) &&
          !ExpressionPreprocessingUtils.isReservedName(name)) {
        return name;
      }
    }
    return 'x';
  }
}

class _StoreDialog extends StatefulWidget {
  final String title, label, initial;
  final String? value;

  /// How much of [initial] is the name, to type over.
  final int selected;
  final String? Function(String text) problem, replaces;
  const _StoreDialog(
      {required this.title,
      required this.label,
      required this.initial,
      required this.selected,
      required this.problem,
      required this.replaces,
      required this.value});

  @override
  State<_StoreDialog> createState() => _StoreDialogState();
}

class _StoreDialogState extends State<_StoreDialog> {
  late final _text = TextEditingController.fromValue(TextEditingValue(
      text: widget.initial,
      selection:
          TextSelection(baseOffset: 0, extentOffset: widget.selected)));
  String? _problem;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final problem = widget.problem(_text.text);
    if (problem != null) return setState(() => _problem = problem);
    Navigator.of(context).pop(_text.text);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final value = widget.value;
    final old = widget.replaces(_text.text);
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            TextField(
              controller: _text,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() => _problem = null),
              onSubmitted: (_) => _submit(),
              onEditingComplete: () {},
              decoration: InputDecoration(
                labelText: widget.label,
                border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
                helperText: old == null ? null : t.storeReplaces(old),
                helperMaxLines: 3,
                errorText: _problem,
                errorMaxLines: 3,
              ),
            ),
            if (value != null) ...[
              const SizedBox(height: 12),
              Text(value,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 16, color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.cancel),
        ),
        FilledButton(onPressed: _submit, child: Text(t.storeButton)),
      ],
    );
  }
}
