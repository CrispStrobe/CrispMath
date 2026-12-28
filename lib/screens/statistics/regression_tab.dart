// lib/screens/statistics/regression_tab.dart

part of '../statistics_screen.dart';

class _RegressionTab extends StatefulWidget {
  /// Statistics-preset follow-up (P6): optional pre-fill recipe — fills
  /// the x / y sample fields when the tab mounts (default linear model).
  final StatisticsPreset? preset;
  const _RegressionTab({this.preset});
  @override
  State<_RegressionTab> createState() => _RegressionTabState();
}

enum _RegressionModel { linear, polynomial, exponential }

typedef _Fit = ({
  String headline,
  String formula,
  List<String> details,
  double Function(double x) at,
});

class _RegressionTabState extends State<_RegressionTab>
    with AutomaticKeepAliveClientMixin {
  AppLocalizations get _t => AppLocalizations.of(context);

  final _xs = TextEditingController(text: '1, 2, 3, 4, 5');
  final _ys = TextEditingController(
      text: showLocalValues('2.1, 3.9, 6.0, 8.1, 10.0'));
  final _predictAt = TextEditingController();
  _RegressionModel _model = _RegressionModel.linear;
  int _polyDegree = 2;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    // Field overrides; unknown keys are silently ignored.
    widget.preset?.fields.forEach((key, value) {
      if (key == 'regressionX') _xs.text = value;
      if (key == 'regressionY') _ys.text = value;
    });
  }

  @override
  void dispose() {
    _xs.dispose();
    _ys.dispose();
    _predictAt.dispose();
    super.dispose();
  }

  void _refresh() => setState(() {});

  /// Two columns copied from a spreadsheet fill both lists.
  bool _pasteColumns(String text) {
    final columns = splitColumns(text);
    if (columns == null) return false;
    _xs.text = columns.x;
    _ys.text = columns.y;
    return true;
  }

  static String _before(String factor) => switch (factor) {
        '1' => '',
        '-1' => '-',
        _ => factor,
      };

  /// `2x − 5`: signs instead of `+ -5`, and no terms that are nothing but
  /// rounding errors next to the data.
  String _polynomial(List<double> c, List<double> xs, List<double> ys) {
    double size(List<double> v) =>
        v.fold(0, (most, x) => math.max(most, x.abs()));
    final far = size(xs), least = size(ys) * 1e-12;
    final formula = StringBuffer();
    for (var i = c.length - 1; i >= 0; i--) {
      if (c[i].abs() * math.pow(far, i) <= least) continue;
      final factor = _fmt(formula.isEmpty ? c[i] : c[i].abs());
      if (formula.isNotEmpty) formula.write(c[i] < 0 ? ' − ' : ' + ');
      formula.write(switch (i) {
        0 => factor,
        // `x²`, not `1x^2`
        1 => '${_before(factor)}x',
        _ => '${_before(factor)}x${superscript(i)}',
      });
    }
    return formula.isEmpty ? '0' : '$formula';
  }

  _Fit _fit(List<double> xs, List<double> ys) {
    switch (_model) {
      case _RegressionModel.linear:
        final fit = Statistics.linearFit(xs, ys);
        return (
          headline: _t.statsBestFitLine,
          formula: 'y = ${_polynomial([fit.intercept, fit.slope], xs, ys)}',
          details: [
            _t.statsSlopeA(_fmt(fit.slope)),
            _t.statsInterceptB(_fmt(fit.intercept)),
            'R² = ${_fmt(fit.rSquared)}',
            'n = ${fit.count}',
          ],
          at: (x) => fit.slope * x + fit.intercept,
        );
      case _RegressionModel.polynomial:
        final fit = Statistics.polynomialFit(xs, ys, _polyDegree);
        final c = fit.coefficients;
        return (
          headline: _t.statsBestFitPolynomial(fit.degree),
          formula: 'y = ${_polynomial(c, xs, ys)}',
          details: [
            for (var i = 0; i < c.length; i++) 'c$i = ${_fmt(c[i])}',
            'R² = ${_fmt(fit.rSquared)}',
            'n = ${fit.count}',
          ],
          at: fit.evaluate,
        );
      case _RegressionModel.exponential:
        final fit = Statistics.expFit(xs, ys);
        return (
          headline: _t.statsBestFitExponential,
          formula: 'y = ${_fmt(fit.a)}·exp(${_fmt(fit.b)}x)',
          details: [
            'a = ${_fmt(fit.a)}',
            'b = ${_fmt(fit.b)}',
            _t.statsRSquaredLogSpace(_fmt(fit.rSquared)),
            'n = ${fit.count}',
          ],
          at: fit.evaluate,
        );
    }
  }

  /// Why there is no curve yet, in words that say what to change.
  String? _missing(List<double> xs, List<double> ys) {
    final least = _model == _RegressionModel.polynomial ? _polyDegree + 1 : 2;
    if (xs.length < least && ys.length < least) {
      return _t.statsNeedValues(least);
    }
    if (xs.length != ys.length) {
      return _t.statsLengthMismatch(xs.length, ys.length);
    }
    if (xs.every((x) => x == xs.first)) return _t.statsXMustDiffer;
    if (_model == _RegressionModel.exponential && ys.any((y) => y <= 0)) {
      return _t.statsYPositive;
    }
    return null;
  }

  // A regression-model selector chip that also opens its Function
  // Reference popover in help mode (mirrors the Tests tab's _testChip).
  Widget _modelChip(String label, _RegressionModel model, String refId) {
    final chip = ChoiceChip(
      label: Text(label),
      selected: _model == model,
      onSelected: (_) => setState(() => _model = model),
    );
    return HelpTarget(
      onHelpTap: () => showFunctionRefHelpPopover(context, refId),
      child: chip,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final xs = _readList(_xs.text).values;
    final ys = _readList(_ys.text).values;
    final missing = _missing(xs, ys);
    _Fit? fit;
    String? err;
    if (missing == null) {
      try {
        fit = _fit(xs, ys);
      } catch (e) {
        err = _reason(e);
      }
    }
    final at = _readNumber(_predictAt);
    final predicted = at == null ? null : fit?.at(at);

    return _Panes(
      input: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _modelChip(_t.statsModelLinear, _RegressionModel.linear, 'linreg'),
            _modelChip(_t.statsModelPolynomial, _RegressionModel.polynomial,
                'poly_fit'),
            _modelChip(_t.statsModelExponential, _RegressionModel.exponential,
                'exp_fit'),
          ],
        ),
        if (_model == _RegressionModel.polynomial) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Text(_t.statsDegreeLabel),
              DropdownButton<int>(
                value: _polyDegree,
                items: [
                  for (final d in const [2, 3, 4, 5])
                    DropdownMenuItem(value: d, child: Text('$d')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _polyDegree = v);
                },
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        _ListField(
          controller: _xs,
          label: _t.statsXValues,
          onChanged: _refresh,
          onPaste: _pasteColumns,
        ),
        const SizedBox(height: 12),
        _ListField(
          controller: _ys,
          label: _t.statsYValues,
          onChanged: _refresh,
          onPaste: _pasteColumns,
        ),
        const SizedBox(height: 16),
        if (missing != null)
          _Hint(missing)
        else if (err != null)
          Text(_t.statsError(err),
              style: TextStyle(color: Theme.of(context).colorScheme.error))
        else if (fit != null)
          _Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(fit.headline,
                    style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                Text(fit.formula,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 18)),
                const SizedBox(height: 10),
                for (final d in fit.details)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 1),
                    child: Text(d),
                  ),
              ],
            ),
          ),
      ],
      output: [
        if (missing == null) ...[
          _Panel(
            padding: 0,
            child: ScatterChart(
              xs: xs,
              ys: ys,
              fit: fit?.at,
              format: _fmt,
              predictAt: at,
              semanticLabel: _t.statsChartScatter,
            ),
          ),
          if (fit != null) ...[
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 230,
                  child: _NumberField(
                    controller: _predictAt,
                    label: _t.statsPredictAt,
                    onChanged: _refresh,
                  ),
                ),
                const SizedBox(width: 16),
                if (predicted != null)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text('y ≈ ${_fmt(predicted)}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 18)),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
