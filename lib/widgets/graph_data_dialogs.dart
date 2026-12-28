import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import 'field_border.dart';
import '../engine/graph_tools.dart';
import '../localization/app_localizations.dart';
import '../utils/math_display_utils.dart';
import '../utils/number_separators.dart';

/// Asks for a table of points; the result is their text for a graph slot.
Future<String?> askDataPoints(BuildContext context) =>
    showDialog<String>(context: context, builder: (_) => const _DataPoints());

class _DataPoints extends StatefulWidget {
  const _DataPoints();
  @override
  State<_DataPoints> createState() => _DataPointsState();
}

class _DataPointsState extends State<_DataPoints> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final points = readDataPoints(_text.text);
    // 200 points are as many as the names below the graph can bear.
    final usable = points != null && points.length <= 200;
    return AlertDialog(
      title: Text(t.graphDataPoints.replaceFirst('…', '')),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 6,
            maxLines: 10,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(fontFamily: 'monospace'),
            decoration: InputDecoration(
              border: fieldBorder(context, named: false), filled: true,
              hintText: '1, 2.1\n2, 3.9\n3, 6.2',
              helperText: _text.text.trim().isEmpty || points == null
                  ? t.graphDataHint
                  : t.graphDataCount(points.length),
              helperMaxLines: 3,
              // Not while the first number is being typed.
              errorText: !usable && _text.text.contains('\n')
                  ? t.graphDataInvalid
                  : null,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
            onPressed: usable
                ? () => Navigator.pop(context, pointsText(points))
                : null,
            child: Text(t.graphDataShow)),
      ],
    );
  }
}

/// Offers the curves through [points]; the result is a function of x.
Future<String?> askFit(BuildContext context, List<(double, double)> points) {
  final t = AppLocalizations.of(context);
  String name(FitKind kind) => switch (kind) {
        FitKind.linear => t.graphFitLinear,
        FitKind.quadratic => t.graphFitQuadratic,
        FitKind.cubic => t.graphFitCubic,
        FitKind.exponential => t.graphFitExponential,
        FitKind.logarithmic => t.graphFitLogarithmic,
        FitKind.power => t.graphFitPower,
      };
  final fits = fitsFor(points);
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(t.graphFitCurve,
                  style: Theme.of(context).textTheme.titleMedium),
            ),
            for (final fit in fits)
              ListTile(
                title: Text(name(fit.kind)),
                subtitle: Semantics(
                  label: fit.formula,
                  excludeSemantics: true,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Math.tex(
                      showLocalLatex(
                          MathDisplayUtils.toHistoryDisplayLatex(fit.formula)),
                      textStyle: const TextStyle(fontSize: 15),
                      onErrorFallback: (_) => Text(fit.formula),
                    ),
                  ),
                ),
                trailing: Text(showLocalValues(
                    'R² = ${fit.rSquared.toStringAsFixed(4)}')),
                onTap: () => Navigator.pop(context, fit.formula),
              ),
          ],
        ),
      ),
    ),
  );
}

/// Asks for the value of a slider.
Future<double?> askParameter(
    BuildContext context, String name, double value) async {
  final t = AppLocalizations.of(context);
  final text = shortNumber(value);
  return showDialog<double>(
    context: context,
    builder: (_) => _NumberDialog(title: t.graphParameterValue(name), text: text),
  );
}

class _NumberDialog extends StatefulWidget {
  const _NumberDialog({required this.title, required this.text});
  final String title, text;
  @override
  State<_NumberDialog> createState() => _NumberDialogState();
}

class _NumberDialogState extends State<_NumberDialog> {
  late final _text = TextEditingController(text: widget.text)
    ..selection =
        TextSelection(baseOffset: 0, extentOffset: widget.text.length);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  double? get _value {
    final v = double.tryParse(
        _text.text.trim().replaceAll('−', '-').replaceFirst(',', '.'));
    return v != null && v.isFinite && v.abs() <= 1e9 ? v : null;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _text,
        autofocus: true,
        keyboardType:
            const TextInputType.numberWithOptions(decimal: true, signed: true),
        decoration: InputDecoration(border: fieldBorder(context, named: false), filled: true),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) {
          if (_value != null) Navigator.pop(context, _value);
        },
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
            onPressed:
                _value == null ? null : () => Navigator.pop(context, _value),
            child: Text(MaterialLocalizations.of(context).okButtonLabel)),
      ],
    );
  }
}
