// lib/widgets/user_functions_dialog.dart
//
// The functions the user has defined, and a line to define another one as it
// is written: `f(x) = x^2 + 1`. The same line in the calculator does the same.

import 'package:flutter/material.dart';

import 'field_border.dart';
import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import '../utils/user_function_definition.dart';
import 'math_key_row.dart';

class UserFunctionsDialog extends StatefulWidget {
  const UserFunctionsDialog({super.key});

  @override
  State<UserFunctionsDialog> createState() => _UserFunctionsDialogState();
}

class _UserFunctionsDialogState extends State<UserFunctionsDialog> {
  final AppState _appState = AppState();
  final _input = TextEditingController();
  final _focus = FocusNode();

  /// The function that is being changed; its name may change too.
  UserFunction? _editing;
  String? _problem;

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  static String _written(UserFunction fn) =>
      '${fn.name}(${fn.params.join(', ')}) = ${fn.body}';

  void _submit() {
    if (_input.text.trim().isEmpty) return;
    final t = AppLocalizations.of(context);
    final read = readUserFunction(_input.text);
    final function = read.function;
    setState(() {
      if (function == null) {
        _problem = read.problem == DefinitionProblem.reserved
            ? t.userFunctionsReserved(read.name)
            : t.userFunctionsForm;
        return;
      }
      final before = _editing?.name;
      if (before != null && before != function.name) {
        _appState.removeUserFunction(before);
      }
      _appState.setUserFunction(function);
      _stopEditing();
    });
    _focus.requestFocus();
  }

  void _stopEditing() {
    _editing = null;
    _problem = null;
    _input.clear();
  }

  void _edit(UserFunction fn) {
    setState(() {
      _editing = fn;
      _problem = null;
      _input.text = _written(fn);
    });
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final empty = _input.text.trim().isEmpty;
    return MathKeys.dialog(child: AlertDialog(
      title: Text(t.userFunctionsTitle),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      content: SizedBox(
        width: 480,
        child: ListenableBuilder(
          listenable: _appState,
          builder: (context, _) {
            final fns = _appState.userFunctions.values.toList()
              ..sort((a, b) => a.name.compareTo(b.name));
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 6),
                TextField(
                  controller: _input,
                  focusNode: _focus,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() => _problem = null),
                  onSubmitted: (_) => _submit(),
                  onEditingComplete: () {},
                  decoration: InputDecoration(
                    labelText: _editing == null
                        ? t.userFunctionsAddFunction
                        : t.userFunctionsEdit,
                    hintText: 'f(x) = x^2 + 1',
                    floatingLabelBehavior: FloatingLabelBehavior.always,
                    border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
                    helperText: t.userFunctionsHelp,
                    helperMaxLines: 3,
                    errorText: _problem,
                    errorMaxLines: 3,
                    suffixIcon: empty
                        ? null
                        : IconButton(
                            icon:
                                Icon(_editing == null ? Icons.add : Icons.check),
                            tooltip: _editing == null
                                ? t.userFunctionsAdd
                                : t.scene3DSave,
                            onPressed: _submit,
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final fn in fns)
                        ListTile(
                          key: ValueKey('function:${fn.name}'),
                          contentPadding: const EdgeInsets.only(left: 12),
                          selected: _editing?.name == fn.name,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8)),
                          title: Text(_written(fn)),
                          onTap: () => _edit(fn),
                          trailing: IconButton(
                            icon: Icon(Icons.delete_outline,
                                size: 20, color: scheme.onSurfaceVariant),
                            tooltip: '${t.userFunctionsDelete} ${fn.name}',
                            onPressed: () {
                              if (_editing?.name == fn.name) {
                                setState(_stopEditing);
                              }
                              _appState.removeUserFunction(fn.name);
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.dialogClose),
        ),
      ],
    ));
  }
}
