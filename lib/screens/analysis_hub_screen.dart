// lib/screens/analysis_hub_screen.dart
// A menu for selecting different advanced analysis modules. Puzzle and
// scene tools are grouped under Labs at the end.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import '../widgets/constants_dialog.dart';
import '../widgets/help_target.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/unit_converter_dialog.dart';
import 'conic_section_screen.dart';
import 'constraints_screen.dart';
import 'curve_analysis_input_screen.dart';
import 'graphing_3d_screen.dart';
import 'plane_analysis_screen.dart';
import 'scene_3d_screen.dart';
import 'statistics_screen.dart';
import 'triangle_screen.dart';
import 'sudoku_screen.dart';

class AnalysisHubScreen extends StatelessWidget {
  const AnalysisHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final appState = AppState();
    return ListenableBuilder(
      listenable: appState,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: Text(t.navAnalysis),
            actions: [
              IconButton(
                icon: Icon(appState.helpMode ? Icons.help : Icons.help_outline),
                tooltip: appState.helpMode
                    ? t.helpModeDisableTooltip
                    : t.helpModeEnableTooltip,
                onPressed: () => appState.toggleHelpMode(),
              ),
            ],
          ),
          body: LayoutBuilder(builder: (context, constraints) {
            // Two or three modules side by side where there is room.
            final columns =
                ((constraints.maxWidth - 24) / 340).floor().clamp(1, 3);
            Widget grid(List<Widget> cards) => Column(children: [
                  for (var i = 0; i < cards.length; i += columns)
                    Padding(
                      padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var j = i; j < i + columns; j++) ...[
                              if (j > i) const SizedBox(width: 12),
                              Expanded(
                                  child: j < cards.length
                                      ? cards[j]
                                      : const SizedBox.shrink()),
                            ],
                          ],
                        ),
                      ),
                    ),
                ]);
            return ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              children: [
                grid([
                  _helpCard(
                    context,
                    helpKind: ModuleHelpKind.curveSketching,
                    child: _ModuleCard(
                      icon: Icons.show_chart,
                      title: t.moduleCurveSketching,
                      subtitle: t.moduleCurveSketchingSubtitle,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) =>
                              const CurveAnalysisInputScreen(),
                        ));
                      },
                    ),
                  ),
                  _helpCard(
                    context,
                    helpKind: ModuleHelpKind.planes,
                    child: _ModuleCard(
                      icon: Icons.view_in_ar,
                      title: t.modulePlanes,
                      subtitle: t.modulePlanesSubtitle,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const PlaneAnalysisScreen(),
                        ));
                      },
                    ),
                  ),
                  _helpCard(
                    context,
                    helpKind: ModuleHelpKind.conicSections,
                    child: _ModuleCard(
                      icon: Icons.circle_outlined,
                      title: t.moduleConics,
                      subtitle: t.moduleConicsSubtitle,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const ConicSectionScreen(),
                        ));
                      },
                    ),
                  ),
                  _helpCard(
                    context,
                    helpKind: ModuleHelpKind.triangle,
                    child: _ModuleCard(
                      icon: Icons.change_history,
                      title: t.moduleTriangle,
                      subtitle: t.moduleTriangleSubtitle,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const TriangleScreen(),
                        ));
                      },
                    ),
                  ),
                  _helpCard(
                    context,
                    helpKind: ModuleHelpKind.statistics,
                    child: _ModuleCard(
                      icon: Icons.bar_chart,
                      title: t.moduleStatistics,
                      subtitle: t.moduleStatisticsSubtitle,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const StatisticsScreen(),
                        ));
                      },
                    ),
                  ),
                  _helpCard(
                    context,
                    helpKind: ModuleHelpKind.graphing3D,
                    child: _ModuleCard(
                      icon: Icons.threed_rotation,
                      title: t.module3DTitle,
                      subtitle: t.module3DSubtitle,
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => const Graphing3DScreen(),
                        ));
                      },
                    ),
                  ),
                  // Unit converter + Constants have no ModuleHelpKind — pass
                  // through without a help wrapper.
                  _ModuleCard(
                    icon: Icons.swap_horiz,
                    title: t.moduleUnitConverterTitle,
                    subtitle: t.moduleUnitConverterSubtitle,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => const UnitConverterDialog(),
                      );
                    },
                  ),
                  _ModuleCard(
                    icon: Icons.science_outlined,
                    title: t.settingsConstants,
                    subtitle: t.settingsConstantsSubtitle,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => const ConstantsDialog(),
                      );
                    },
                  ),
                ]),
                // Puzzle and scene tools come last, so the hub leads with
                // curriculum analysis.
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
                  child: Text(t.analysisLabsTitle,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color:
                              Theme.of(context).colorScheme.onSurfaceVariant)),
                ),
                      grid([
                        _helpCard(
                          context,
                          helpKind: ModuleHelpKind.constraints,
                          child: _ModuleCard(
                            icon: Icons.account_tree_outlined,
                            title: t.moduleConstraintsTitle,
                            subtitle: t.moduleConstraintsSubtitle,
                            onTap: () {
                              Navigator.of(context).push(MaterialPageRoute(
                                builder: (context) => const ConstraintsScreen(),
                              ));
                            },
                          ),
                        ),
                        _helpCard(
                          context,
                          helpKind: ModuleHelpKind.sudoku,
                          child: _ModuleCard(
                            icon: Icons.grid_4x4,
                            title: t.moduleSudokuTitle,
                            subtitle: t.moduleSudokuSubtitle,
                            onTap: () {
                              Navigator.of(context).push(MaterialPageRoute(
                                builder: (context) => const SudokuScreen(),
                              ));
                            },
                          ),
                        ),
                        _helpCard(
                          context,
                          helpKind: ModuleHelpKind.scene3D,
                          child: _ModuleCard(
                            icon: Icons.deblur,
                            title: t.module3DScene,
                            subtitle: t.module3DSceneSubtitle,
                            onTap: () {
                              Navigator.of(context).push(MaterialPageRoute(
                                builder: (context) => const Scene3DScreen(),
                              ));
                            },
                          ),
                        ),
                      ]),
              ],
            );
          }),
        );
      },
    );
  }

  /// Wrap a module card in a [HelpTarget] that, in help mode, opens
  /// the [ModuleHelpDialog] for the given kind instead of navigating.
  static Widget _helpCard(
    BuildContext context, {
    required ModuleHelpKind helpKind,
    required Widget child,
  }) {
    return HelpTarget(
      onHelpTap: () => showDialog<void>(
        context: context,
        builder: (_) => ModuleHelpDialog(kind: helpKind),
      ),
      child: child,
    );
  }
}

class _ModuleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ModuleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      // A row, and not a ListTile: that one reports too small a height for
      // text that takes two lines.
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 80),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                child: Row(children: [
                  Icon(icon, size: 26, color: scheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.bodyLarge),
                        Text(subtitle,
                            style: text.bodyMedium
                                ?.copyWith(color: scheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
