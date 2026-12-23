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
      {super.key, required this.entry, required this.onConvert});
  final CalculationEntry entry;
  final void Function(ResultFormat format) onConvert;

  @override
  State<ResultFormatBar> createState() => _ResultFormatBarState();
}

class _ResultFormatBarState extends State<ResultFormatBar> {
  late List<ResultFormat> _formats = _find();

  List<ResultFormat> _find() =>
      resultFormats(widget.entry.ansValue, shown: widget.entry.result);

  @override
  void didUpdateWidget(ResultFormatBar old) {
    super.didUpdateWidget(old);
    if (!identical(old.entry, widget.entry)) _formats = _find();
  }

  @override
  Widget build(BuildContext context) {
    if (_formats.isEmpty) return const SizedBox.shrink();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: AppLocalizations.of(context).resultFormats,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            children: [
              for (final f in _formats)
                ActionChip(
                  key: ValueKey('result-format:${f.target}'),
                  label: Text(libraryText(context, f.label)),
                  tooltip: '= ${AppState().showResult(f.outcome.text)}',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => widget.onConvert(f),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
