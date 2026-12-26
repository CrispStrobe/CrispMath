// lib/widgets/variable_viewer.dart
//
// What is stored: variables, the user's functions and the graph functions.
// A tap puts one into the input.

import '../utils/written_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import 'user_functions_dialog.dart';

class VariableViewer extends StatelessWidget {
  const VariableViewer({
    super.key,
    required this.appState,
    required this.onVariableTap,
    this.onFunctionTap,
    this.onStoreResult,
    this.onGoToGraphing,
    this.onGoToAnalysis,
  });

  final AppState appState;

  /// Inserts a name or an expression into the input.
  final void Function(String text) onVariableTap;

  /// Inserts a call of the function with this name.
  final void Function(String name)? onFunctionTap;

  /// Stores the last result under a name.
  final VoidCallback? onStoreResult;

  /// Switches to the graph and to the analysis, for the graph functions.
  final VoidCallback? onGoToGraphing, onGoToAnalysis;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        final variables = appState.userVariables.entries.toList();
        final functions = appState.userFunctions.values.toList()
          ..sort((a, b) => a.name.compareTo(b.name));
        final graphs = [
          for (final (i, body) in appState.graphFunctions.indexed)
            if (body.isNotEmpty) (index: i, body: body)
        ];
        final store = onStoreResult;
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 4),
          children: [
            _Header(t.sectionVariables,
                onClear: variables.length < 2
                    ? null
                    : () => _confirmClear(context, t.sectionVariables,
                        appState.clearAllVariables)),
            for (final v in variables)
              _Entry(
                '${asWritten(v.key)} = ${v.value}',
                onTap: () => onVariableTap(asWritten(v.key)),
                trailing: _DeleteButton(
                    tooltip: '${t.varViewerDeleteVariable} ${asWritten(v.key)}',
                    onPressed: () => appState.removeVariable(v.key)),
              ),
            if (variables.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(t.varViewerHint,
                    style: TextStyle(
                        fontSize: 13,
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant)),
              ),
            if (store != null)
              _AddButton(t.storeAsVariable,
                  onPressed: appState.history.isEmpty ? null : store),
            _Header(t.userFunctionsTitle),
            for (final f in functions)
              _Entry(
                '${f.name}(${f.params.join(', ')}) = ${f.body}',
                onTap: () =>
                    (onFunctionTap ?? (n) => onVariableTap('$n()'))(f.name),
                trailing: _DeleteButton(
                    tooltip: '${t.userFunctionsDelete} ${f.name}',
                    onPressed: () => appState.removeUserFunction(f.name)),
              ),
            _AddButton(t.userFunctionsAddFunction,
                onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const UserFunctionsDialog())),
            if (graphs.isNotEmpty)
              _Header(t.sectionGraphFunctions,
                  onClear: graphs.length < 2
                      ? null
                      : () => _confirmClear(context, t.sectionGraphFunctions,
                          appState.clearAllFunctions)),
            for (final g in graphs)
              _GraphFunction(
                name: 'Y${g.index + 1}',
                expression: g.body,
                onInsert: onVariableTap,
                onDelete: () => appState.clearFunction(g.index),
                onShowOnGraph: onGoToGraphing,
                onAnalyze: onGoToAnalysis,
              ),
          ],
        );
      },
    );
  }

  static void _confirmClear(
          BuildContext context, String section, VoidCallback clear) =>
      showDialog<void>(
        context: context,
        builder: (context) {
          final t = AppLocalizations.of(context);
          return AlertDialog(
            title: Text(t.varViewerClearAllTitle(section)),
            content: Text(t.varViewerClearAllConfirm(section)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(t.cancel),
              ),
              FilledButton(
                onPressed: () {
                  clear();
                  Navigator.of(context).pop();
                },
                child: Text(t.clearAll),
              ),
            ],
          );
        },
      );
}

class _Header extends StatelessWidget {
  final String title;
  final VoidCallback? onClear;
  const _Header(this.title, {this.onClear});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 8),
      child: SizedBox(
        height: 36,
        child: Row(
          children: [
            Expanded(
              child: Text(title,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: scheme.onSurfaceVariant)),
            ),
            if (onClear != null)
              IconButton(
                onPressed: onClear,
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.clear_all,
                    size: 20, color: scheme.onSurfaceVariant),
                tooltip: AppLocalizations.of(context)
                    .varViewerClearAllTooltip(title),
              ),
          ],
        ),
      ),
    );
  }
}

class _Entry extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final Widget trailing;
  const _Entry(this.text,
      {required this.onTap, required this.trailing, this.onLongPress});

  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        contentPadding: const EdgeInsets.only(left: 16, right: 8),
        // The rest of a long value.
        title: Tooltip(
          message: text.length > 40 ? text : '',
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 15)),
        ),
        trailing: trailing,
        onTap: onTap,
        onLongPress: onLongPress,
      );
}

class _DeleteButton extends StatelessWidget {
  final String tooltip;
  final VoidCallback onPressed;
  const _DeleteButton({required this.tooltip, required this.onPressed});

  @override
  Widget build(BuildContext context) => IconButton(
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        icon: Icon(Icons.delete_outline,
            size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
        tooltip: tooltip,
      );
}

class _AddButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const _AddButton(this.label, {required this.onPressed});

  @override
  Widget build(BuildContext context) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsets.only(left: 4),
          child: TextButton.icon(
            onPressed: onPressed,
            icon: const Icon(Icons.add, size: 18),
            label: Text(label),
          ),
        ),
      );
}

class _GraphFunction extends StatelessWidget {
  final String name, expression;
  final void Function(String expression) onInsert;
  final VoidCallback onDelete;
  final VoidCallback? onShowOnGraph, onAnalyze;
  _GraphFunction({
    required this.name,
    required this.expression,
    required this.onInsert,
    required this.onDelete,
    required this.onShowOnGraph,
    required this.onAnalyze,
  }) : super(key: ValueKey(name));

  final _menu = GlobalKey<PopupMenuButtonState<VoidCallback>>();

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    PopupMenuItem<VoidCallback> item(
            IconData icon, String label, VoidCallback run) =>
        PopupMenuItem(
          value: run,
          child: Row(children: [
            Icon(icon, size: 18),
            const SizedBox(width: 12),
            Text(label),
          ]),
        );
    return GestureDetector(
      onSecondaryTap: () => _menu.currentState?.showButtonMenu(),
      child: _Entry(
        '$name = $expression',
        onTap: () => onInsert(expression),
        onLongPress: () => _menu.currentState?.showButtonMenu(),
        trailing: PopupMenuButton<VoidCallback>(
          key: _menu,
          tooltip: '${MaterialLocalizations.of(context).showMenuTooltip} $name',
          icon: Icon(Icons.more_vert,
              size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          onSelected: (run) => run(),
          itemBuilder: (context) => [
            if (onShowOnGraph case final show?)
              item(Icons.show_chart, t.funcCtxShowOnGraph, show),
            if (onAnalyze case final analyze?)
              item(Icons.analytics_outlined, t.funcCtxAnalyze, analyze),
            item(Icons.trending_up, t.funcCtxDifferentiate,
                () => onInsert('diff($expression, x)')),
            item(Icons.area_chart, t.funcCtxIntegrate,
                () => onInsert('integrate($expression, x)')),
            item(Icons.lightbulb_outline, t.funcCtxSolve,
                () => onInsert('solve($expression = 0, x)')),
            item(Icons.copy, t.funcCtxCopy,
                () => Clipboard.setData(ClipboardData(text: expression))),
            item(Icons.delete_outline, t.varViewerDeleteFunction, onDelete),
          ],
        ),
      ),
    );
  }
}
