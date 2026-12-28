// lib/screens/statistics/distributions_tab.dart

part of '../statistics_screen.dart';

class _DistributionsTab extends StatefulWidget {
  /// Statistics-preset follow-up (P6): optional pre-fill recipe — fills
  /// the normal / binomial parameter fields when the tab mounts, and shows
  /// the distribution they belong to.
  final StatisticsPreset? preset;
  const _DistributionsTab({this.preset});
  @override
  State<_DistributionsTab> createState() => _DistributionsTabState();
}

enum _Distribution { normal, student, binomial }

class _DistributionsTabState extends State<_DistributionsTab>
    with AutomaticKeepAliveClientMixin {
  AppLocalizations get _t => AppLocalizations.of(context);

  _Distribution _shown = _Distribution.normal;

  // Normal
  final _normMean = TextEditingController(text: '0');
  final _normSd = TextEditingController(text: '1');
  final _normX = TextEditingController(text: showLocalValues('1.96'));
  final _normP = TextEditingController(text: showLocalValues('0.975'));

  // Binomial
  final _binN = TextEditingController(text: '10');
  final _binP = TextEditingController(text: showLocalValues('0.5'));
  final _binK = TextEditingController(text: '5');

  final _tDf = TextEditingController(text: '5');
  final _tLower = TextEditingController(text: '0');
  final _tUpper = TextEditingController(text: '1');

  /// Which end of the t interval a drag has hold of.
  bool _dragsLower = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Field overrides; unknown keys are silently ignored.
    final byKey = <String, TextEditingController>{
      'normMean': _normMean,
      'normSd': _normSd,
      'normX': _normX,
      'normP': _normP,
      'binN': _binN,
      'binP': _binP,
      'binK': _binK,
    };
    widget.preset?.fields.forEach((key, value) {
      byKey[key]?.text = value;
      if (key.startsWith('bin')) _shown = _Distribution.binomial;
    });
  }

  @override
  void dispose() {
    for (final c in [
      _normMean,
      _normSd,
      _normX,
      _normP,
      _binN,
      _binP,
      _binK,
      _tDf,
      _tLower,
      _tUpper
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final (fields, results, chart, hint) = switch (_shown) {
      _Distribution.normal => _normal(),
      _Distribution.student => _student(),
      _Distribution.binomial => _binomial(),
    };
    return _Panes(
      input: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            for (final (kind, label) in [
              (_Distribution.normal, _t.statsDistNormal),
              (_Distribution.student, _t.statsDistStudent),
              (_Distribution.binomial, _t.statsDistBinomial),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _shown == kind,
                onSelected: (_) => setState(() => _shown = kind),
              ),
          ],
        ),
        const SizedBox(height: 12),
        ...fields,
        const SizedBox(height: 12),
        _Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: results,
          ),
        ),
      ],
      output: [
        if (chart != null) ...[
          _Panel(padding: 0, child: chart),
          const SizedBox(height: 8),
          Text(hint,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ],
      ],
    );
  }

  Widget _row(List<Widget> fields) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < fields.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: fields[i]),
          ],
        ],
      );

  Widget _field(TextEditingController c, String label,
          [bool Function(double value)? valid]) =>
      _NumberField(
          controller: c, label: label, onChanged: _refresh, valid: valid);

  static bool _isShare(double p) => p >= 0 && p <= 1;

  /// A whole number no smaller than [least].
  static bool Function(double) _whole(int least) =>
      (v) => v >= least && v == v.roundToDouble() && v < 1e9;

  (List<Widget>, List<Widget>, Widget?, String) _normal() {
    final mean = _readNumber(_normMean), sd = _readNumber(_normSd);
    final x = _readNumber(_normX), p = _readNumber(_normP);
    final norm = mean == null || sd == null || sd <= 0
        ? null
        : Normal(mean: mean, stddev: sd);
    final from = norm == null ? 0.0 : norm.mean - 4 * norm.stddev;
    final to = norm == null ? 0.0 : norm.mean + 4 * norm.stddev;
    return (
      [
        _row([
          _field(_normMean, _t.statsMeanMu),
          _field(_normSd, _t.statsStddevSigma, (v) => v > 0),
        ]),
        const SizedBox(height: 12),
        _row([
          _field(_normX, _t.statsXForCdf),
          _field(_normP, _t.statsPForQuantile, _isShare),
        ]),
      ],
      [
        if (norm == null)
          _Hint(_t.statsNormalPrompt)
        else ...[
          if (x != null) _ResultRow('PDF(x)', _fmt(norm.pdf(x))),
          if (x != null) _ResultRow('CDF(x) = P(X ≤ x)', _fmt(norm.cdf(x))),
          if (x != null) _ResultRow('P(X > x)', _fmt(norm.sf(x))),
          if (p != null && _isShare(p))
            _ResultRow(_t.statsQuantileP, _fmt(norm.quantile(p))),
        ],
      ],
      norm == null || !canChart(from, to)
          ? null
          : DensityChart(
              density: norm.pdf,
              min: from,
              max: to,
              shadeFrom: x == null ? null : double.negativeInfinity,
              shadeTo: x,
              caption:
                  x == null ? null : 'P(X ≤ ${_fmt(x)}) = ${_fmt(norm.cdf(x))}',
              semanticLabel: _t.statsChartDistribution,
              onDrag: (x, _) {
                _normX.text = _typed(x);
                _refresh();
              },
            ),
      _t.statsDragChart('x'),
    );
  }

  (List<Widget>, List<Widget>, Widget?, String) _student() {
    final df = _readNumber(_tDf);
    final lower = _readNumber(_tLower), upper = _readNumber(_tUpper);
    final valid = df != null && _whole(1)(df);
    final probability =
        valid && lower != null && upper != null && lower <= upper
            ? TDistribution(df: df.toInt()).intervalProbability(lower, upper)
            : null;
    return (
      [
        _field(_tDf, _t.statsDegreesOfFreedomNu, _whole(1)),
        const SizedBox(height: 12),
        _row([
          _field(_tLower, _t.statsIntervalLowerBound),
          _field(_tUpper, _t.statsIntervalUpperBound,
              (v) => lower == null || v >= lower),
        ]),
      ],
      [
        probability == null
            ? _Hint(_t.statsTPrompt)
            : _ResultRow(_t.statsTIntervalProbability, _fmt(probability)),
      ],
      !valid
          ? null
          : DensityChart(
              density: TDistribution(df: df.toInt()).pdf,
              min: -5,
              max: 5,
              shadeFrom: lower,
              shadeTo: upper,
              caption: probability == null
                  ? null
                  : 'P(${_fmt(lower!)} ≤ T ≤ ${_fmt(upper!)}) = '
                      '${_fmt(probability)}',
              semanticLabel: _t.statsChartDistribution,
              onDrag: _dragBound,
            ),
      _t.statsDragInterval,
    );
  }

  /// Moves the end of the interval that is nearer; it stops at the other one.
  void _dragBound(double x, bool start) {
    final lower = _readNumber(_tLower) ?? x, upper = _readNumber(_tUpper) ?? x;
    if (start) {
      _dragsLower = x < lower || (x < upper && x - lower < upper - x);
    }
    _dragsLower
        ? _tLower.text = _typed(x > upper ? upper : x)
        : _tUpper.text = _typed(x < lower ? lower : x);
    _refresh();
  }

  (List<Widget>, List<Widget>, Widget?, String) _binomial() {
    final n = _readNumber(_binN), p = _readNumber(_binP);
    final kValue = _readNumber(_binK);
    final k = kValue != null && _whole(0)(kValue) ? kValue.toInt() : null;
    final bin = n == null || !_whole(0)(n) || p == null || !_isShare(p)
        ? null
        : Binomial(n: n.toInt(), p: p);
    final upToK = bin == null || k == null ? null : bin.cdf(k);
    // Outcomes further out than this are too rare to be seen.
    final reach = bin == null ? 0 : (5 * bin.stddev + 5).ceil();
    return (
      [
        _row([
          _field(_binN, _t.statsTrialsN, _whole(0)),
          _field(_binP, _t.statsSuccessP, _isShare),
          _field(_binK, 'k', _whole(0)),
        ]),
      ],
      [
        if (bin == null)
          _Hint(_t.statsBinomialPrompt)
        else ...[
          if (k != null) ...[
            _ResultRow('P(X = k)', _fmt(bin.pmf(k))),
            _ResultRow('P(X ≤ k)', _fmt(upToK!)),
          ],
          _ResultRow(_t.statsDescMean, _fmt(bin.mean)),
          _ResultRow(_t.statsDescVariance, _fmt(bin.variance)),
          _ResultRow(_t.statsStddevShort, _fmt(bin.stddev)),
        ],
      ],
      bin == null
          ? null
          : ProbabilityBarChart(
              probability: bin.pmf,
              first: (bin.mean.round() - reach).clamp(0, bin.n),
              last: (bin.mean.round() + reach).clamp(0, bin.n),
              upTo: k,
              format: _fmt,
              caption: upToK == null ? null : 'P(X ≤ $k) = ${_fmt(upToK)}',
              semanticLabel: _t.statsChartDistribution,
              onPick: (k) {
                _binK.text = '$k';
                _refresh();
              },
            ),
      _t.statsDragChart('k'),
    );
  }
}
