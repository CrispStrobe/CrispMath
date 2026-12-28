// lib/screens/statistics_screen.dart
//
// Statistics workspace, one file per tab in lib/screens/statistics/:
//   1. Descriptive: paste/type numbers, get a histogram and count/mean/...
//   2. Regression: paste paired x,y data, get the curve and slope/R²/...
//   3. Distributions: normal, Student t and binomial probabilities.
//   4. Tests: hypothesis tests, verdict first.
//
// All math lives in lib/engine/ — these files are just the chrome.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/field_border.dart';
import '../engine/calc/calc_format.dart' show superscript;
import '../engine/app_state.dart';
import '../engine/distributions.dart';
import '../engine/hypothesis_tests.dart';
import '../engine/statistics.dart';
import '../engine/statistics_presets.dart';
import '../localization/app_localizations.dart';
import '../utils/number_list.dart';
import '../widgets/function_ref_help_popover.dart';
import '../widgets/help_target.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/stat_charts.dart';
import '../utils/number_separators.dart';

part 'statistics/descriptive_tab.dart';
part 'statistics/distributions_tab.dart';
part 'statistics/parts.dart';
part 'statistics/regression_tab.dart';
part 'statistics/tests_tab.dart';

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;

  /// Round 95 follow-up (P6): a resolved pre-fill preset stashed by an
  /// `open:statistics?preset=<id>` sentinel, handed to the Tests tab so
  /// it can pre-select a test kind and fill its input fields. Null when
  /// the screen was opened without (or with an unknown) preset.
  StatisticsPreset? _preset;

  static int _tabIndexFor(String? id) {
    switch (id) {
      case 'descriptive':
        return 0;
      case 'regression':
        return 1;
      case 'distributions':
        return 2;
      case 'tests':
        return 3;
      default:
        return 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    // Round 95 (P6): drain a pending tab id stashed by a
    // worked-example `open:statistics?tab=<id>` sentinel. Unknown
    // ids fall through to the default (Descriptive) tab.
    final pendingTab = AppState().consumePendingStatisticsTab();
    if (pendingTab != null) {
      _tabs.index = _tabIndexFor(pendingTab);
    }
    // Round 95 follow-up (P6): drain a pending pre-fill preset id. The
    // preset both picks the tab (overriding any `tab=` above) and — on
    // the Tests tab — pre-selects a test and fills its fields. An
    // unknown id is consumed but otherwise ignored (graceful degrade).
    final pendingPreset = AppState().consumePendingStatisticsPresetId();
    if (pendingPreset != null) {
      final preset = StatisticsPresets.all[pendingPreset];
      if (preset != null) {
        _preset = preset;
        _tabs.index = _tabIndexFor(preset.tab);
      }
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.statisticsTitle),
        actions: const [ModuleHelpButton(kind: ModuleHelpKind.statistics)],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabAlignment: TabAlignment.center,
          tabs: [
            Tab(text: t.statsTabDescriptive),
            Tab(text: t.statsTabRegression),
            Tab(text: t.statsTabDistributions),
            Tab(text: t.statsTabTests),
          ],
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: TabBarView(
            controller: _tabs,
            children: [
              // Each tab gets the resolved preset only when it is the one the
              // preset targets, so a Tests preset never leaks into the
              // Descriptive controllers (and vice-versa).
              _DescriptiveTab(
                  preset: _preset?.tab == 'descriptive' ? _preset : null),
              _RegressionTab(
                  preset: _preset?.tab == 'regression' ? _preset : null),
              _DistributionsTab(
                  preset: _preset?.tab == 'distributions' ? _preset : null),
              _TestsTab(preset: _preset?.tab == 'tests' ? _preset : null),
            ],
          ),
        ),
      ),
    );
  }
}
