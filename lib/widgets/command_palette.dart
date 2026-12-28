import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../engine/command_catalog.dart';
import '../engine/function_reference.dart';
import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import 'field_border.dart';

/// Every screen, tool and function in the language of the app. The English
/// name finds them as well.
List<AppCommand> appCommandsIn(AppLocalizations t) => [
      AppCommand('tab-0', t.navCalculator, '', 'tab:0', 'calculator'),
      AppCommand('tab-1', t.navNotepad, '', 'tab:1', 'notepad'),
      AppCommand('tab-2', t.navGraphing, '', 'tab:2', 'graphing plot'),
      AppCommand('tab-3', t.navAnalysis, '', 'tab:3', 'analysis'),
      AppCommand('tab-4', t.navSettings, '', 'tab:4', 'settings'),
      AppCommand('units', t.moduleUnitConverterTitle,
          t.moduleUnitConverterSubtitle, 'units', 'unit converter temperature'),
      AppCommand('constants', t.settingsConstants, t.settingsConstantsSubtitle,
          'constants', 'constants physics'),
      AppCommand('curve', t.moduleCurveSketching, t.moduleCurveSketchingSubtitle,
          'open:curve', 'curve sketching derivative extrema'),
      AppCommand('planes', t.modulePlanes, t.modulePlanesSubtitle,
          'open:planes', 'planes vectors'),
      AppCommand('conics', t.moduleConics, t.moduleConicsSubtitle,
          'open:conics', 'conic sections circle ellipse'),
      AppCommand('triangle', t.moduleTriangle, t.moduleTriangleSubtitle,
          'open:triangle', 'triangle'),
      AppCommand('statistics', t.moduleStatistics, t.moduleStatisticsSubtitle,
          'open:statistics', 'statistics regression distributions tests'),
      AppCommand('graph3d', t.module3DTitle, t.module3DSubtitle, 'open:graph3d',
          '3d graphing surface'),
      AppCommand('constraints', t.moduleConstraintsTitle,
          t.moduleConstraintsSubtitle, 'open:constraints', 'constraints'),
      AppCommand('sudoku', t.moduleSudokuTitle, t.moduleSudokuSubtitle,
          'open:sudoku', 'sudoku'),
      AppCommand('library', t.libraryTitle, t.librarySearchHint, 'library',
          'calculator library'),
      AppCommand('reference', t.settingsFunctionRef, '', 'reference:',
          'function reference'),
      AppCommand('examples', t.workedExamplesTitle, '', 'examples',
          'worked examples'),
      AppCommand('number-format', t.settingsNumberFormat, '', 'number-format',
          'number format digits decimals'),
      AppCommand('user-functions', t.settingsUserFunctions, '',
          'user-functions', 'user-defined functions'),
      for (final ref in FunctionReferences.all)
        AppCommand(
            'function-${ref.id}',
            ref.signature,
            t.functionRefDescription(ref.id) ?? ref.shortDescription,
            'reference:${ref.id}',
            ref.shortDescription),
    ];

IconData _iconOf(AppCommand command) => switch (command.id) {
      'tab-0' => Icons.calculate_outlined,
      'tab-1' => Icons.notes,
      'tab-2' => Icons.show_chart,
      'tab-3' => Icons.donut_large,
      'tab-4' => Icons.settings_outlined,
      'units' => Icons.swap_horiz,
      'constants' => Icons.science_outlined,
      'curve' => Icons.show_chart,
      'planes' => Icons.view_in_ar_outlined,
      'conics' => Icons.circle_outlined,
      'triangle' => Icons.change_history,
      'statistics' => Icons.bar_chart,
      'graph3d' => Icons.threed_rotation,
      'constraints' => Icons.account_tree_outlined,
      'sudoku' => Icons.grid_4x4,
      'library' => Icons.manage_search,
      'examples' => Icons.menu_book_outlined,
      'number-format' => Icons.numbers,
      _ => Icons.functions,
    };

class CommandPalette extends StatefulWidget {
  const CommandPalette({super.key});
  @override
  State<CommandPalette> createState() => _CommandPaletteState();
}

class _CommandPaletteState extends State<CommandPalette> {
  String query = '';
  int selected = 0;
  final _scroll = ScrollController();
  late List<AppCommand> _all;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _all = appCommandsIn(AppLocalizations.of(context));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _move(int delta, int count, double height) {
    setState(() => selected = (selected + delta).clamp(0, count - 1));
    if (!_scroll.hasClients) return;
    // The chosen one is always in sight.
    final position = _scroll.position;
    final top = selected * height;
    final to = top < position.pixels
        ? top
        : top + height > position.pixels + position.viewportDimension
            ? top + height - position.viewportDimension
            : null;
    if (to != null) {
      _scroll.animateTo(to,
          duration: const Duration(milliseconds: 100), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = searchCommands(query, _all);
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final height = MediaQuery.textScalerOf(context).scale(52);
    return AlertDialog(
      title: Text(WorkflowLocalizations.of(context)
          .text(WorkflowLabel.searchCommands)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      content: SizedBox(
          width: 560,
          height: MediaQuery.sizeOf(context).height.clamp(240, 720) * .65,
          child: Column(children: [
            Focus(
                onKeyEvent: (_, event) {
                  if (event is KeyUpEvent || results.isEmpty) {
                    return KeyEventResult.ignored;
                  }
                  final delta = switch (event.logicalKey) {
                    LogicalKeyboardKey.arrowDown => 1,
                    LogicalKeyboardKey.arrowUp => -1,
                    _ => 0,
                  };
                  if (delta == 0) return KeyEventResult.ignored;
                  _move(delta, results.length, height);
                  return KeyEventResult.handled;
                },
                child: TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                        isDense: true,
                        hintText: t.cmdPaletteHint,
                        prefixIcon: const Icon(Icons.search, size: 18),
                        border: fieldBorder(context, named: false),
                        filled: true),
                    onChanged: (value) => setState(() {
                          query = value;
                          selected = 0;
                          if (_scroll.hasClients) _scroll.jumpTo(0);
                        }),
                    onSubmitted: (_) {
                      // Input changes can arrive before the next build frame.
                      final current = searchCommands(query, _all);
                      if (current.isNotEmpty) {
                        Navigator.pop(context,
                            current[selected.clamp(0, current.length - 1)]);
                      }
                    })),
            const SizedBox(height: 8),
            Expanded(
                child: results.isEmpty
                    ? Center(child: Text(t.cmdPaletteNoResults))
                    : ListView.builder(
                        controller: _scroll,
                        itemCount: results.length,
                        itemExtent: height,
                        itemBuilder: (_, i) => MergeSemantics(
                            child: Semantics(
                                selected: i == selected,
                                button: true,
                                child: Material(
                                    color: i == selected
                                        ? theme.colorScheme.secondaryContainer
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(10),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                        onTap: () =>
                                            Navigator.pop(context, results[i]),
                                        child: _entry(
                                            results[i], theme, muted)))))),
            ),
          ])),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(t.dialogClose))
      ],
    );
  }

  Widget _entry(AppCommand command, ThemeData theme, Color muted) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          Icon(_iconOf(command), size: 20, color: muted),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(command.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge),
                  if (command.description.isNotEmpty)
                    Text(command.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            theme.textTheme.bodySmall?.copyWith(color: muted)),
                ]),
          ),
        ]),
      );
}
