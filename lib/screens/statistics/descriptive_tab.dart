// lib/screens/statistics/descriptive_tab.dart

part of '../statistics_screen.dart';

class _DescriptiveTab extends StatefulWidget {
  /// Statistics-preset follow-up (P6): optional pre-fill recipe — fills
  /// the sample field when the tab mounts.
  final StatisticsPreset? preset;
  const _DescriptiveTab({this.preset});

  @override
  State<_DescriptiveTab> createState() => _DescriptiveTabState();
}

class _DescriptiveTabState extends State<_DescriptiveTab>
    with AutomaticKeepAliveClientMixin {
  AppLocalizations get _t => AppLocalizations.of(context);

  final _input = TextEditingController(text: '2, 4, 4, 4, 5, 5, 7, 9');

  /// What was typed stays when another tab is looked at.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Field overrides; unknown keys are silently ignored.
    widget.preset?.fields.forEach((key, value) {
      if (key == 'descriptiveData') _input.text = value;
    });
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _showFullPrecision(DescriptiveStats stats) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_t.statsFullPrecisionTitle),
          content: Text(_t.statsFullPrecisionBody(
              '${stats.mean}', '${stats.median}', '${stats.sampleStddev}')),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(_t.dialogClose))
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final data = _readList(_input.text).values;
    DescriptiveStats? stats;
    String? err;
    try {
      if (data.isNotEmpty) stats = Statistics.describe(data);
    } catch (e) {
      err = _reason(e);
    }
    final bins = stats == null ? null : HistogramBins.of(data, iqr: stats.iqr);
    return _Panes(
      input: [
        _ListField(
          controller: _input,
          label: _t.statsDataLabel,
          helper: _input.text.trim().isEmpty ? _t.statsDataSeparators : null,
          onChanged: () => setState(() {}),
        ),
        if (stats != null && bins != null) ...[
          const SizedBox(height: 12),
          _Panel(
            padding: 0,
            child: HistogramChart(
              bins: bins,
              quartiles: [
                stats.min,
                stats.q1,
                stats.median,
                stats.q3,
                stats.max
              ],
              countLabel: _t.statsValueCount,
              semanticLabel: _t.statsChartHistogram,
            ),
          ),
        ],
      ],
      output: [
        if (err != null)
          Text(_t.statsError(err),
              style: TextStyle(color: Theme.of(context).colorScheme.error))
        else if (stats case final stats?) ...[
          _StatsTable(stats),
          TextButton.icon(
            icon: const Icon(Icons.more_horiz),
            label: Text(_t.statsFullPrecision),
            onPressed: () => _showFullPrecision(stats),
          ),
        ] else
          _Hint(_t.statsEnterAtLeastOne),
      ],
    );
  }
}

class _StatsTable extends StatelessWidget {
  final DescriptiveStats s;
  const _StatsTable(this.s);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _Panel(
      child: Column(
        children: [
          _ResultRow(t.statsDescCount, s.count.toString()),
          _ResultRow(t.statsDescSum, _fmt(s.sum)),
          _ResultRow(t.statsDescMean, _fmt(s.mean)),
          _ResultRow(t.statsDescMedian, _fmt(s.median)),
          _ResultRow(t.statsDescMode,
              s.modes.isEmpty ? '—' : s.modes.map(_fmt).join(', ')),
          _ResultRow(t.statsDescMin, _fmt(s.min)),
          _ResultRow(t.statsDescMax, _fmt(s.max)),
          _ResultRow(t.statsDescRange, _fmt(s.range)),
          _ResultRow('${t.statsDescQ1} (25%)', _fmt(s.q1)),
          _ResultRow('${t.statsDescQ3} (75%)', _fmt(s.q3)),
          _ResultRow(t.statsDescIqr, _fmt(s.iqr)),
          _ResultRow('${t.statsDescVariance} (n−1)', _fmt(s.sampleVariance)),
          _ResultRow('${t.statsDescStddev} (n−1)', _fmt(s.sampleStddev)),
          _ResultRow('${t.statsDescVariance} (n)', _fmt(s.populationVariance)),
          _ResultRow('${t.statsDescStddev} (n)', _fmt(s.populationStddev)),
        ],
      ),
    );
  }
}
