// lib/widgets/result_format_bar.dart
//
// Buttons under the newest result that show it in another form: `255` in
// hexadecimal, binary or as prime factors, `5 km` in miles.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../engine/calc/calc_completion.dart';
import '../localization/app_localizations.dart';
import '../localization/calc_library_texts.dart';

class ResultFormatBar extends StatefulWidget {
  const ResultFormatBar(
      {super.key,
      required this.entry,
      required this.onConvert,
      this.onGraph,
      this.atStart = false});
  final CalculationEntry entry;
  final void Function(ResultFormat format) onConvert;

  /// Shows the calculation as a graph, where there is one.
  final VoidCallback? onGraph;

  /// Under a result at the start of the line instead of at its end.
  final bool atStart;

  @override
  State<ResultFormatBar> createState() => _ResultFormatBarState();
}

class _ResultFormatBarState extends State<ResultFormatBar> {
  static final _vector = RegExp(r'cross|vector|normal\b|unitvec', caseSensitive: false);
  late List<ResultFormat> _formats = _find();

  List<ResultFormat> _find() {
    try {
      // Nobody adds up the parts of a vector.
      if (_vector.hasMatch(widget.entry.expression)) return const [];
      return resultFormats(widget.entry.ansValue, shown: widget.entry.result);
    } catch (e, s) {
      // An extra must not take the whole history off the screen.
      FlutterError.reportError(FlutterErrorDetails(
          exception: e, stack: s, library: 'result formats'));
      return const [];
    }
  }

  @override
  void didUpdateWidget(ResultFormatBar old) {
    super.didUpdateWidget(old);
    if (!identical(old.entry, widget.entry)) _formats = _find();
  }

  @override
  Widget build(BuildContext context) {
    if (_formats.isEmpty && widget.onGraph == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    ActionChip chip(String key, String label, VoidCallback onPressed,
            {String? tooltip, IconData? icon}) =>
        ActionChip(
          key: ValueKey('result-format:$key'),
          avatar: icon == null ? null : Icon(icon, color: scheme.primary),
          label: Text(label),
          tooltip: tooltip,
          labelStyle: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          side: BorderSide.none,
          backgroundColor: scheme.surfaceContainer,
          visualDensity: VisualDensity.compact,
          onPressed: onPressed,
        );
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: AppLocalizations.of(context).resultFormats,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            alignment:
                widget.atStart ? WrapAlignment.start : WrapAlignment.end,
            spacing: 8,
            children: [
              if (widget.onGraph case final onGraph?)
                chip('graph', AppLocalizations.of(context).resultGraph, onGraph,
                    icon: Icons.show_chart),
              for (final f in _formats)
                if (AppState().showResult(briefResult(f.outcome.text)) case final value
                    // A number is short enough to stand there: `sum 15`.
                    when f.isFunction && value.length <= 12)
                  chip(f.target, '${libraryText(context, f.label)} $value',
                      () => widget.onConvert(f))
                else
                  chip(f.target, libraryText(context, f.label),
                      () => widget.onConvert(f),
                      tooltip: '= ${AppState().showResult(f.outcome.text)}'),
            ],
          ),
        ),
      ),
    );
  }
}
