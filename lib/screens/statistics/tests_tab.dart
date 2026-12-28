// lib/screens/statistics/tests_tab.dart

part of '../statistics_screen.dart';

enum _TestKind {
  oneSampleT,
  twoSampleT,
  pairedT,
  anovaOneWay,
  chiSquareGof,
  chiSquareIndep,
  fisherExact,
  pairedSign,
  wilcoxonRankSum,
}

/// What a test found: its [pValue] and the numbers behind it.
typedef _Outcome = ({
  double pValue,
  bool Function(double alpha) rejectsAt,
  List<(String label, String value)> rows,
});

/// The fields of a test. [missing] says what they still need; without it,
/// [run] can be called.
typedef _TestForm = ({
  List<Widget> fields,
  String? missing,
  _Outcome Function() run,
});

class _TestsTab extends StatefulWidget {
  /// Round 95 follow-up (P6): optional pre-fill recipe — selects a test
  /// kind and fills the relevant controllers when the tab mounts.
  final StatisticsPreset? preset;
  const _TestsTab({this.preset});
  @override
  State<_TestsTab> createState() => _TestsTabState();
}

class _TestsTabState extends State<_TestsTab>
    with AutomaticKeepAliveClientMixin {
  AppLocalizations get _t => AppLocalizations.of(context);

  _TestKind _kind = _TestKind.oneSampleT;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final preset = widget.preset;
    if (preset == null) return;
    // [StatisticsPreset.testId] carries the name of the enum value.
    _kind = _TestKind.values.asNameMap()[preset.testId] ?? _kind;
    // Field overrides. Keys match the controller names below; unknown
    // keys are silently ignored so a typo degrades gracefully.
    preset.fields.forEach((key, value) => _controllers[key]?.text = showLocalValues(value));
  }

  static TextEditingController _with(String text) =>
      TextEditingController(text: showLocalValues(text));

  // One-sample t-test inputs.
  final _oneSampleData = _with('172, 174, 168, 180, 176');
  final _oneSampleMu = _with('170');

  // Two-sample t-test inputs.
  final _twoSampleA = _with('8, 9, 10, 10, 11, 12');
  final _twoSampleB = _with('10, 11, 12, 12, 13, 14');

  // ANOVA inputs: each line is a group's space/comma-separated samples.
  final _anovaGroups = _with('6, 7, 8, 7, 7\n7, 8, 9, 8, 8\n9, 10, 11, 10, 10');

  // Paired t-test inputs.
  final _pairedBefore = _with('10, 12, 14, 13, 15, 11, 14, 10, 13, 12');
  final _pairedAfter = _with('7, 11, 10, 11, 12, 9, 10, 9, 10, 10');

  // Chi-square GOF inputs.
  final _gofObserved = _with('9, 11, 10, 12, 9, 9');
  final _gofExpected = _with('10, 10, 10, 10, 10, 10');

  // Chi-square independence inputs. One row per line, columns
  // separated by commas/spaces.
  final _indepTable = _with('10, 20\n20, 10\n15, 15');

  // Fisher's exact inputs — a single line "a, b, c, d" where the 2×2
  // table is [[a, b], [c, d]].
  final _fisherTable = _with('3, 1, 1, 3');

  // Paired sign test inputs. Reuses the paired t-test layout (before /
  // after) but treats the differences nonparametrically — robust to
  // outliers and non-normality at the cost of statistical power.
  final _signBefore = _with('10, 12, 14, 13, 15, 11, 14, 10, 13, 12');
  final _signAfter = _with('7, 11, 10, 11, 12, 9, 10, 9, 10, 10');

  // Wilcoxon rank-sum (Mann-Whitney U) inputs.
  final _wilcoxonA = _with('8, 9, 10, 10, 11, 12');
  final _wilcoxonB = _with('10, 11, 12, 12, 13, 14');

  // Significance level.
  final _alpha = _with('0.05');

  /// By the names that [StatisticsPreset.fields] uses.
  late final Map<String, TextEditingController> _controllers = {
    'oneSampleData': _oneSampleData,
    'oneSampleMu': _oneSampleMu,
    'twoSampleA': _twoSampleA,
    'twoSampleB': _twoSampleB,
    'anovaGroups': _anovaGroups,
    'pairedBefore': _pairedBefore,
    'pairedAfter': _pairedAfter,
    'gofObserved': _gofObserved,
    'gofExpected': _gofExpected,
    'indepTable': _indepTable,
    'fisherTable': _fisherTable,
    'signBefore': _signBefore,
    'signAfter': _signAfter,
    'wilcoxonA': _wilcoxonA,
    'wilcoxonB': _wilcoxonB,
    'alpha': _alpha,
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  List<double> _values(TextEditingController c) => _readList(c.text).values;

  /// Each line of [c] is a list of its own.
  List<List<double>> _table(TextEditingController c) => [
        for (final line in c.text.split('\n'))
          if (line.trim().isNotEmpty) _readList(line).values
      ];

  Widget _list(TextEditingController c, String label,
          {String? helper, bool rows = false}) =>
      _ListField(
          controller: c,
          label: label,
          helper: helper,
          rows: rows,
          onChanged: _refresh);

  /// What two lists of the same length still need.
  String? _pairs(List<double> a, List<double> b, int least) {
    if (a.length < least && b.length < least) return _t.statsNeedValues(least);
    return a.length == b.length
        ? null
        : _t.statsLengthMismatch(a.length, b.length);
  }

  _TestForm _oneSample() {
    final data = _values(_oneSampleData);
    final mu0 = _readNumber(_oneSampleMu);
    return (
      fields: [
        _list(_oneSampleData, _t.statsSampleData),
        _NumberField(
            controller: _oneSampleMu,
            label: _t.statsHypothesizedMeanLabel,
            onChanged: _refresh),
      ],
      missing: data.length < 2
          ? _t.statsNeedValues(2)
          : mu0 == null
              ? '${_t.statsHypothesizedMeanLabel}?'
              : null,
      run: () {
        final r =
            HypothesisTests.oneSampleT(data: data, hypothesizedMean: mu0!);
        return (
          pValue: r.pValueTwoSided,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsSampleMean, _fmt(r.sampleMean)),
            (_t.statsSampleStddev, _fmt(r.sampleStddev)),
            (_t.statsSampleSize, '${r.sampleSize}'),
            (_t.statsHypothesizedMu, _fmt(r.hypothesizedMean)),
            (_t.statsTStatistic, _fmt(r.statistic)),
            (_t.statsDegreesOfFreedom, '${r.df}'),
            (_t.statsPValueTwoSided, _fmt(r.pValueTwoSided)),
            (_t.statsPValueUpperTail, _fmt(r.pValueOneSidedUpper)),
            (_t.statsPValueLowerTail, _fmt(r.pValueOneSidedLower)),
          ],
        );
      },
    );
  }

  _TestForm _twoSample() {
    final a = _values(_twoSampleA), b = _values(_twoSampleB);
    return (
      fields: [
        _list(_twoSampleA, _t.statsSampleN(1)),
        _list(_twoSampleB, _t.statsSampleN(2)),
      ],
      missing: a.length < 2 || b.length < 2 ? _t.statsNeedValues(2) : null,
      run: () {
        final r = HypothesisTests.welchT(sample1: a, sample2: b);
        return (
          pValue: r.pValueTwoSided,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsMean1, _fmt(r.mean1)),
            (_t.statsMean2, _fmt(r.mean2)),
            (_t.statsStddev1, _fmt(r.stddev1)),
            (_t.statsStddev2, _fmt(r.stddev2)),
            (_t.statsSizes, '${r.n1}, ${r.n2}'),
            (_t.statsTStatisticWelch, _fmt(r.statistic)),
            (_t.statsDfWelch, _fmt(r.df)),
            (_t.statsPValueTwoSided, _fmt(r.pValueTwoSided)),
            (_t.statsPValueUpperTail, _fmt(r.pValueOneSidedUpper)),
            (_t.statsPValueLowerTail, _fmt(r.pValueOneSidedLower)),
          ],
        );
      },
    );
  }

  _TestForm _paired() {
    final before = _values(_pairedBefore), after = _values(_pairedAfter);
    return (
      fields: [
        _list(_pairedBefore, _t.statsBefore),
        _list(_pairedAfter, _t.statsAfter),
      ],
      missing: _pairs(before, after, 2),
      run: () {
        final r = HypothesisTests.pairedT(before: before, after: after);
        return (
          pValue: r.pValueTwoSided,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsMeanDifference, _fmt(r.sampleMean)),
            (_t.statsStddevOfDiffs, _fmt(r.sampleStddev)),
            (_t.statsPairsN, '${r.sampleSize}'),
            (_t.statsTStatistic, _fmt(r.statistic)),
            (_t.statsDegreesOfFreedom, '${r.df}'),
            (_t.statsPValueTwoSided, _fmt(r.pValueTwoSided)),
          ],
        );
      },
    );
  }

  _TestForm _anova() {
    final groups = _table(_anovaGroups);
    return (
      fields: [
        _list(_anovaGroups, _t.statsGroupsLabel,
            helper: _t.statsGroupsHelper, rows: true),
      ],
      missing: groups.length < 2 || groups.any((g) => g.isEmpty)
          ? _t.statsGroupsHelper
          : null,
      run: () {
        final r = HypothesisTests.anovaOneWay(groups);
        return (
          pValue: r.pValue,
          rejectsAt: r.rejectsAt,
          rows: [
            for (var i = 0; i < r.groupMeans.length; i++)
              (
                _t.statsGroupLabel(i + 1, r.groupSizes[i]),
                _t.statsGroupMean(_fmt(r.groupMeans[i]))
              ),
            (_t.statsGrandMean, _fmt(r.grandMean)),
            (_t.statsSsBetween, _fmt(r.ssBetween)),
            (_t.statsSsWithin, _fmt(r.ssWithin)),
            (_t.statsDfBetweenWithin, '${r.dfBetween}, ${r.dfWithin}'),
            (_t.statsMsBetween, _fmt(r.msBetween)),
            (_t.statsMsWithin, _fmt(r.msWithin)),
            (_t.statsFStatistic, _fmt(r.fStatistic)),
            (_t.statsPValueUpperTail, _fmt(r.pValue)),
          ],
        );
      },
    );
  }

  _TestForm _goodnessOfFit() {
    final observed = _values(_gofObserved), expected = _values(_gofExpected);
    return (
      fields: [
        _list(_gofObserved, _t.statsObservedCounts),
        _list(_gofExpected, _t.statsExpectedCounts),
      ],
      missing: _pairs(observed, expected, 2),
      run: () {
        final r = HypothesisTests.chiSquareGof(
            observed: observed, expected: expected);
        return (
          pValue: r.pValue,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsChiSquareStatistic, _fmt(r.statistic)),
            (_t.statsDegreesOfFreedom, '${r.df}'),
            (_t.statsPValueUpperTail, _fmt(r.pValue)),
          ],
        );
      },
    );
  }

  _TestForm _independence() {
    final table = _table(_indepTable);
    return (
      fields: [
        _list(_indepTable, _t.statsContingencyLabel,
            helper: _t.statsContingencyHelper, rows: true),
      ],
      missing: table.length < 2 ||
              table.first.length < 2 ||
              table.any((row) => row.length != table.first.length)
          ? _t.statsContingencyHelper
          : null,
      run: () {
        final r = HypothesisTests.chiSquareIndependence(table);
        return (
          pValue: r.pValue,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsChiSquareStatistic, _fmt(r.statistic)),
            (_t.statsDegreesOfFreedom, '${r.df}'),
            (_t.statsGrandTotal, _fmt(r.grandTotal)),
            (_t.statsPValueUpperTail, _fmt(r.pValue)),
          ],
        );
      },
    );
  }

  _TestForm _fisher() {
    final cells = _values(_fisherTable);
    return (
      fields: [
        _list(_fisherTable, _t.statsFisherCellsLabel,
            helper: _t.statsFisherCellsHelper),
      ],
      missing: cells.length != 4 ||
              cells.any((v) => !v.isFinite || v != v.roundToDouble())
          ? _t.statsFisherCellsHelper
          : null,
      run: () {
        final [a, b, c, d] = cells.map((v) => v.toInt()).toList();
        final r = HypothesisTests.fisherExact2x2(a, b, c, d);
        return (
          pValue: r.pValueTwoSided,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsCell('a', 1, 1), '${r.a}'),
            (_t.statsCell('b', 1, 2), '${r.b}'),
            (_t.statsCell('c', 2, 1), '${r.c}'),
            (_t.statsCell('d', 2, 2), '${r.d}'),
            (_t.statsPObserved, _fmt(r.pObserved)),
            (_t.statsPValueTwoSided, _fmt(r.pValueTwoSided)),
            (_t.statsPValueUpper, _fmt(r.pValueOneSidedUpper)),
            (_t.statsPValueLower, _fmt(r.pValueOneSidedLower)),
          ],
        );
      },
    );
  }

  _TestForm _sign() {
    final before = _values(_signBefore), after = _values(_signAfter);
    return (
      fields: [
        _list(_signBefore, _t.statsBefore),
        _list(_signAfter, _t.statsAfter, helper: _t.statsSignHelper),
      ],
      missing: _pairs(before, after, 1),
      run: () {
        final r = HypothesisTests.pairedSign(before: before, after: after);
        return (
          pValue: r.pValueTwoSided,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsPositives, '${r.positives}'),
            (_t.statsNegatives, '${r.negatives}'),
            (_t.statsTies, '${r.zeros}'),
            (_t.statsEffectiveN, '${r.n}'),
            (_t.statsPValueTwoSided, _fmt(r.pValueTwoSided)),
          ],
        );
      },
    );
  }

  _TestForm _wilcoxon() {
    final a = _values(_wilcoxonA), b = _values(_wilcoxonB);
    return (
      fields: [
        _list(_wilcoxonA, _t.statsSampleN(1)),
        _list(_wilcoxonB, _t.statsSampleN(2), helper: _t.statsWilcoxonHelper),
      ],
      missing: a.isEmpty || b.isEmpty ? _t.statsEnterAtLeastOne : null,
      run: () {
        final r = HypothesisTests.wilcoxonRankSum(sample1: a, sample2: b);
        return (
          pValue: r.pValueTwoSided,
          rejectsAt: r.rejectsAt,
          rows: [
            (_t.statsRankSum, _fmt(r.rankSum1)),
            ('U₁', _fmt(r.u1)),
            ('U₂', _fmt(r.u2)),
            ('n₁ / n₂', '${r.n1} / ${r.n2}'),
            (_t.statsZStatistic, _fmt(r.z)),
            (_t.statsPValueTwoSided, _fmt(r.pValueTwoSided)),
          ],
        );
      },
    );
  }

  /// Every test with its name and its Function Reference entry.
  List<(_TestKind, String label, String refId)> get _tests => [
        (_TestKind.oneSampleT, _t.statsTestOneSampleT, 'one_sample_t'),
        (_TestKind.twoSampleT, _t.statsTestTwoSampleT, 'welch_t'),
        (_TestKind.pairedT, _t.statsTestPairedT, 'paired_t'),
        (_TestKind.anovaOneWay, _t.statsTestAnova, 'anova_1'),
        (_TestKind.chiSquareGof, _t.statsTestChiSquareGof, 'chi2_goodness'),
        (
          _TestKind.chiSquareIndep,
          _t.statsTestChiSquareIndependence,
          'chi2_independence'
        ),
        (_TestKind.fisherExact, _t.statsTestFisherExact, 'fisher_exact'),
        (_TestKind.pairedSign, _t.statsTestPairedSign, 'sign_test'),
        (_TestKind.wilcoxonRankSum, _t.statsTestWilcoxon, 'wilcoxon'),
      ];

  /// All tests side by side, or a list to open where they would take up half
  /// of the screen. In help mode a tap explains the test instead.
  Widget _picker(bool compact) {
    if (compact) {
      final current = _tests.firstWhere((test) => test.$1 == _kind);
      return HelpTarget(
        onHelpTap: () => showFunctionRefHelpPopover(context, current.$3),
        child: DropdownButtonFormField<_TestKind>(
          key: ValueKey(_kind),
          initialValue: _kind,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: _t.statsTestPicker,
            border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
          ),
          items: [
            for (final (kind, label, _) in _tests)
              DropdownMenuItem(value: kind, child: Text(label)),
          ],
          onChanged: (kind) {
            if (kind != null) setState(() => _kind = kind);
          },
        ),
      );
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (kind, label, refId) in _tests)
          HelpTarget(
            onHelpTap: () => showFunctionRefHelpPopover(context, refId),
            child: ChoiceChip(
              label: Text(label),
              selected: _kind == kind,
              onSelected: (_) => setState(() => _kind = kind),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final form = switch (_kind) {
      _TestKind.oneSampleT => _oneSample(),
      _TestKind.twoSampleT => _twoSample(),
      _TestKind.pairedT => _paired(),
      _TestKind.anovaOneWay => _anova(),
      _TestKind.chiSquareGof => _goodnessOfFit(),
      _TestKind.chiSquareIndep => _independence(),
      _TestKind.fisherExact => _fisher(),
      _TestKind.pairedSign => _sign(),
      _TestKind.wilcoxonRankSum => _wilcoxon(),
    };
    bool isLevel(double a) => a > 0 && a < 1;
    final level = _readNumber(_alpha);
    final alpha = level != null && isLevel(level) ? level : null;
    _Outcome? outcome;
    String? err;
    if (form.missing == null) {
      try {
        outcome = form.run();
      } catch (e) {
        err = _reason(e);
      }
    }

    return _Panes(
      input: [
        _picker(MediaQuery.sizeOf(context).width < 600),
        const SizedBox(height: 16),
        for (final field in form.fields) ...[
          field,
          const SizedBox(height: 12),
        ],
        _NumberField(
          controller: _alpha,
          label: _t.statsSignificanceLevel,
          valid: isLevel,
          onChanged: _refresh,
        ),
      ],
      output: [
        if (form.missing case final missing?)
          _Hint(missing)
        else if (err != null)
          Text(err,
              style: TextStyle(color: Theme.of(context).colorScheme.error))
        else if (outcome != null)
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (alpha != null) ...[
                  _Verdict(
                    pValue: outcome.pValue,
                    alpha: alpha,
                    rejects: outcome.rejectsAt(alpha),
                  ),
                  const SizedBox(height: 12),
                ],
                for (final (label, value) in outcome.rows)
                  _ResultRow(label, value),
              ],
            ),
          ),
      ],
    );
  }
}

/// What the test comes to, before the numbers behind it.
class _Verdict extends StatelessWidget {
  const _Verdict(
      {required this.pValue, required this.alpha, required this.rejects});

  final double pValue, alpha;
  final bool rejects;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final ink = rejects ? scheme.onPrimaryContainer : scheme.onSurface;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color:
            rejects ? scheme.primaryContainer : scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(rejects ? Icons.check_circle : Icons.remove_circle_outline,
              color: ink),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  rejects
                      ? t.statsSignificant(_fmt(alpha))
                      : t.statsNotSignificant(_fmt(alpha)),
                  style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text('p = ${_fmt(pValue)}',
                    style: TextStyle(
                        color: ink, fontWeight: FontWeight.w600, fontSize: 20)),
                const SizedBox(height: 4),
                Text(rejects ? t.statsRejectH0 : t.statsFailToRejectH0,
                    style: TextStyle(color: ink)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
