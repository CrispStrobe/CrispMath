// lib/widgets/calculator_library_dialog.dart
//
// Search everything the calculator understands beyond the CAS functions:
// syntax, functions, constants and units.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/calc/calc_library.dart';
import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';

class CalculatorLibraryDialog extends StatefulWidget {
  const CalculatorLibraryDialog({super.key, this.initialSearch = ''});
  final String initialSearch;

  @override
  State<CalculatorLibraryDialog> createState() =>
      _CalculatorLibraryDialogState();
}

class _CalculatorLibraryDialogState extends State<CalculatorLibraryDialog> {
  late final _search = TextEditingController(text: widget.initialSearch);
  LibraryKind? _kind;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final results = searchCalcLibrary(_search.text, _kind);
    String label(LibraryKind? kind) => switch (kind) {
          null => t.workedExamplesCatAll,
          LibraryKind.syntax => t.librarySyntax,
          LibraryKind.functions => t.libraryFunctions,
          LibraryKind.constants => t.libraryConstants,
          LibraryKind.units => t.libraryUnits,
        };
    return AlertDialog(
      title: Text(t.libraryTitle),
      content: SizedBox(
        width: 560,
        height: 480,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _search,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search,
                    size: 18,
                    semanticLabel: WorkflowLocalizations.of(context)
                        .text(WorkflowLabel.search)),
                hintText: t.librarySearchHint,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final kind in [null, ...LibraryKind.values])
                  ChoiceChip(
                    label: Text(label(kind)),
                    selected: _kind == kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: results.isEmpty
                  ? Center(child: Text(t.functionRefEmpty))
                  : ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) =>
                          _row(theme, t, results[i]),
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.dialogClose),
        ),
      ],
    );
  }

  Widget _row(ThemeData theme, AppLocalizations t, LibraryEntry e) {
    const mono = TextStyle(fontFamily: 'monospace', fontSize: 13);
    final result = e.result;
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: Text(e.title, style: mono),
      subtitle: Text.rich(TextSpan(children: [
        TextSpan(
            text: e.group.isEmpty
                ? e.description
                : '${e.description} · ${e.group}'),
        if (result != null && result.isNotEmpty)
          TextSpan(
              text: e.kind == LibraryKind.constants
                  ? '\n$result'
                  : '\n${e.example} = $result',
              style: mono.copyWith(
                  fontSize: 12, color: theme.colorScheme.primary)),
      ])),
      trailing: IconButton(
        icon: Icon(Icons.input,
            size: 18, semanticLabel: t.functionRefTryInCalculator),
        tooltip: t.functionRefTryInCalculator,
        onPressed: () {
          AppState().requestInsertExpression(e.example);
          Navigator.of(context).pop();
        },
      ),
    );
  }
}
