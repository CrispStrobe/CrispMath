// lib/widgets/calculator_library_dialog.dart
//
// Search everything the calculator understands beyond the CAS functions:
// syntax, functions, constants and units.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/calc/calc_library.dart';
import '../localization/app_localizations.dart';
import '../localization/calc_library_texts.dart';
import '../localization/workflow_localizations.dart';

class CalculatorLibraryDialog extends StatefulWidget {
  const CalculatorLibraryDialog(
      {super.key,
      this.initialSearch = '',
      this.initialKind,
      this.onInsert});

  /// The category shown first; null shows everything.
  final LibraryKind? initialKind;
  final String initialSearch;

  /// Receives the chosen snippet (`|` marks the cursor); by default it goes
  /// to the calculator.
  final void Function(String snippet)? onInsert;

  @override
  State<CalculatorLibraryDialog> createState() =>
      _CalculatorLibraryDialogState();
}

class _CalculatorLibraryDialogState extends State<CalculatorLibraryDialog> {
  late final _search = TextEditingController(text: widget.initialSearch);
  late LibraryKind? _kind = widget.initialKind;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    String label(LibraryKind? kind) => switch (kind) {
          null => t.workedExamplesCatAll,
          LibraryKind.syntax => t.librarySyntax,
          LibraryKind.functions => t.libraryFunctions,
          LibraryKind.constants => t.libraryConstants,
          LibraryKind.units => t.libraryUnits,
        };
    final language = Localizations.localeOf(context).languageCode;
    final results = searchCalcLibrary(
        _search.text, _kind, (text) => libraryTextFor(language, text));
    final recent = [
      if (_search.text.trim().isEmpty)
        for (final id in AppState().libraryRecents)
          ...calcLibrary.where(
              (e) => e.id == id && (_kind == null || e.kind == _kind)),
    ];
    final rows = <Widget Function()>[
      if (recent.isNotEmpty) ...[
        () => _heading(theme, t.libraryRecent),
        for (final e in recent) () => _row(theme, t, e),
        () => _heading(theme, label(_kind)),
      ],
      for (final e in results) () => _row(theme, t, e),
    ];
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
                      itemCount: rows.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, i) => rows[i](),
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

  Widget _heading(ThemeData theme, String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
        child: Semantics(
            header: true, child: Text(text, style: theme.textTheme.titleSmall)),
      );

  void _insert(LibraryEntry e) {
    AppState().rememberLibraryEntry(e.id);
    Navigator.of(context).pop();
    (widget.onInsert ?? AppState().requestInsertSnippet)(e.insert);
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
            text: [e.description, e.group]
                .where((s) => s.isNotEmpty)
                .map((s) => libraryText(context, s))
                .join(' · ')),
        if (result != null && result.isNotEmpty)
          TextSpan(
              text: e.kind == LibraryKind.constants
                  ? '\n$result'
                  : '\n${e.example} = $result',
              style: mono.copyWith(
                  fontSize: 12, color: theme.colorScheme.primary)),
      ])),
      onTap: () => _insert(e),
      trailing: IconButton(
        icon: Icon(Icons.add, size: 18, semanticLabel: t.libraryInsert),
        tooltip: t.libraryInsert,
        onPressed: () => _insert(e),
      ),
    );
  }
}
