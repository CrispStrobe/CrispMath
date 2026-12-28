import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'field_border.dart';
import '../engine/graph_inspection.dart';
import '../localization/app_localizations.dart';
import '../services/graph_sampling_service.dart';
import '../utils/number_separators.dart';
import 'module_page.dart';

/// Values of the plotted functions side by side. The table is there from the start and
/// follows what is typed.
class GraphValueTableDialog extends StatefulWidget {
  final Map<int, String> functions;

  /// The colour of the curve of a function
  final Color Function(int slot)? colorOf;
  const GraphValueTableDialog(
      {super.key, required this.functions, this.colorOf});
  @override
  State<GraphValueTableDialog> createState() => _GraphValueTableDialogState();
}

class _GraphValueTableDialogState extends State<GraphValueTableDialog> {
  AppLocalizations get _t => AppLocalizations.of(context);
  final _from = TextEditingController(text: '-5');
  final _to = TextEditingController(text: '5');
  final _step = TextEditingController(text: '1');
  late final _slots = widget.functions.keys.toList();
  List<List<double?>>? _rows;
  String Function(AppLocalizations)? _error;
  Timer? _timer;

  /// Only the latest request may fill the table.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _calculate();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _from.dispose();
    _to.dispose();
    _step.dispose();
    super.dispose();
  }

  void _onTyped(String _) {
    _timer?.cancel();
    // What was asked for before must not arrive as the answer to this.
    _request++;
    _timer = Timer(const Duration(milliseconds: 250), _calculate);
  }

  Future<void> _calculate() async {
    final request = ++_request;
    final from = readModuleNumber(_from.text);
    final to = readModuleNumber(_to.text);
    final step = readModuleNumber(_step.text);
    void fail(String Function(AppLocalizations) error) => setState(() {
          _error = error;
          _rows = null;
        });
    if (from == null || to == null || step == null || step <= 0 || to < from) {
      return fail((t) => t.valueTableBadInterval);
    }
    final List<double> xs;
    try {
      xs = graphTableCoordinates(from, to, step);
    } on ArgumentError {
      return fail((t) => t.valueTableTooManyRows);
    }
    try {
      final columns = <List<List<double?>>?>[];
      Object? problem;
      for (final slot in _slots) {
        try {
          columns.add(
              await GraphSamplingService.values(widget.functions[slot]!, xs));
        } catch (e) {
          // The others still have values.
          problem = e;
          columns.add(null);
        }
      }
      if (columns.every((c) => c == null)) throw problem!;
      if (!mounted || request != _request) return;
      final rows = [
        for (final (i, x) in xs.indexed)
          <double?>[x, for (final column in columns) column?[i][1]]
      ];
      setState(() {
        _error = null;
        _rows = rows;
      });
    } catch (_) {
      if (!mounted || request != _request) return;
      fail((t) => t.valueTableGenerateFailed);
    }
  }

  /// Short enough to read; the copies carry every digit.
  String _number(double value) {
    final text = value.toStringAsPrecision(_slots.length > 1 ? 7 : 10);
    if (value == 0) return '0';
    final e = text.indexOf('e');
    final digits = e < 0 ? text : text.substring(0, e);
    return (digits.contains('.')
            ? digits.replaceFirst(RegExp(r'\.?0+$'), '')
            : digits) +
        (e < 0 ? '' : text.substring(e));
  }

  /// One function keeps the plain `y` of a table of x and y.
  List<String> get _names => _slots.length == 1
      ? const ['y']
      : [for (final slot in _slots) 'Y${slot + 1}'];

  Future<void> _copy(String text, String message) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(message), duration: const Duration(seconds: 2)));
  }

  Widget _field(TextEditingController c, String label) => Expanded(
      child: TextField(
          controller: c,
          onChanged: _onTyped,
          keyboardType: const TextInputType.numberWithOptions(
              signed: true, decimal: true),
          decoration: InputDecoration(
              labelText: label,
              isDense: true,
              border: fieldBorder(context), filled: true, contentPadding: fieldPadding)));

  Widget _row(List<Widget> cells) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          child: Row(children: [
            for (final (i, cell) in cells.indexed)
              Expanded(
                  // The numbers of x are short.
                  flex: i == 0 ? 2 : 3,
                  child: Align(alignment: Alignment.centerRight, child: cell)),
        ]),
      );

  Widget _name(int slot) => Tooltip(
        message: 'Y${slot + 1} = ${widget.functions[slot]}',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (widget.colorOf case final color?) ...[
            Container(
                width: 8,
                height: 8,
                decoration:
                    BoxDecoration(color: color(slot), shape: BoxShape.circle)),
            const SizedBox(width: 6),
          ],
          Text('Y${slot + 1}'),
        ]),
      );

  Widget _table(List<List<double?>> rows) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    const tabular = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
    final table = Column(children: [
      DefaultTextStyle.merge(
        style: TextStyle(color: muted, fontWeight: FontWeight.w600),
        child: _row([const Text('x'), for (final slot in _slots) _name(slot)]),
      ),
      const Divider(height: 1),
      Expanded(
        child: ListView.builder(
          key: const ValueKey('value-table-rows'),
          itemCount: rows.length,
          itemBuilder: (_, i) => MergeSemantics(
            child: _row([
              for (final value in rows[i])
                value == null
                    ? Text(_t.graphUndefined, style: TextStyle(color: muted))
                    : Text(showLocalValues(_number(value)), style: tabular),
            ]),
          ),
        ),
      ),
    ]);
    // Many functions do not fit side by side on a phone.
    return LayoutBuilder(
      builder: (_, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
            width: math.max(
                box.maxWidth,
                MediaQuery.textScalerOf(context)
                    .scale(80 + 100.0 * _slots.length)),
            child: table),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    return AlertDialog(
        title: Text(_t.valueTableTitle),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        content: SizedBox(
            width: 480,
            height: 460,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The floating labels need room above the fields.
                  const SizedBox(height: 6),
                  Row(children: [
                    _field(_from, _t.valueTableFrom),
                    const SizedBox(width: 8),
                    _field(_to, _t.valueTableTo),
                    const SizedBox(width: 8),
                    _field(_step, _t.valueTableStep)
                  ]),
                  const SizedBox(height: 8),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      child: Text(_error!(_t),
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.error)),
                    ),
                  Expanded(
                      child:
                          rows == null ? const SizedBox.shrink() : _table(rows)),
                ])),
        actions: [
          TextButton(
              onPressed: rows == null
                  ? null
                  : () => _copy(
                      graphValuesText(rows, separator: '\t', names: _names),
                      _t.valueTableCopied),
              child: Text(_t.valueTableCopyTable)),
          TextButton(
              onPressed: rows == null
                  ? null
                  : () => _copy(graphValuesText(rows, names: _names), _t.valueTableCsvCopied),
              child: Text(_t.valueTableCopyCsv)),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_t.dialogClose)),
        ]);
  }
}
