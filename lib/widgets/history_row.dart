// lib/widgets/history_row.dart
//
// One past calculation. A click on the expression or on the result puts it at
// the cursor; the mouse also shows buttons to copy, edit and delete.

import '../engine/currency_evaluator.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../engine/app_state.dart';
import '../engine/calc/calc_evaluator.dart';
import '../engine/closed_form.dart';
import '../engine/numeric_fallback.dart';
import '../localization/app_localizations.dart';
import '../services/exchange_rates.dart';
import '../utils/error_formatter.dart';
import '../utils/exact_integer.dart';
import '../utils/formula_latex.dart';
import '../utils/line_note.dart';
import '../utils/math_display_utils.dart';
import '../utils/number_separators.dart';
import '../utils/result_latex.dart';
import '../utils/result_style.dart';
import '../utils/user_function_definition.dart';
import 'angle_mode_button.dart';
import 'boolean_chip.dart';
import 'fitted_result_text.dart';
import 'help_target.dart';

class HistoryRow extends StatefulWidget {
  const HistoryRow({
    super.key,
    required this.entry,
    required this.expression,
    required this.style,
    required this.angleMode,
    this.secondForm = SecondResult.none,
    this.atStart = false,
    required this.onMenu,
    required this.onHelp,
    required this.onUseExpression,
    this.onUseResult,
    this.onUseExact,
    required this.onCopy,
    required this.onEdit,
    required this.onDelete,
  });

  final CalculationEntry entry;

  /// The drawn expression.
  final Widget expression;
  final ResultStyle style;

  /// The angle unit in use now; a result that used another one says so.
  final CalcAngleMode angleMode;
  final SecondResult secondForm;

  /// Lines start at the left, like the text editor of a computer.
  final bool atStart;
  final VoidCallback onMenu, onHelp, onUseExpression, onCopy, onEdit, onDelete;

  /// Null if there is no value to insert.
  final VoidCallback? onUseResult;

  /// Takes `5*sqrt(2)` where 5√2 stands below a decimal.
  final ValueChanged<String>? onUseExact;

  @override
  State<HistoryRow> createState() => _HistoryRowState();
}

class _HistoryRowState extends State<HistoryRow> {
  bool _hover = false;
  final _row = GlobalKey(), _expression = GlobalKey(), _result = GlobalKey(), _secondKey = GlobalKey();

  static const double _buttonsWidth = 120;

  /// Beside the text, or over its beginning if it takes the whole row.
  ({double? left, double? right}) _buttonsPlace() {
    final row = _row.currentContext?.findRenderObject();
    if (row is! RenderBox || !row.hasSize) return (left: null, right: 0);
    final most = math.max(0.0, row.size.width - _buttonsWidth);
    if (widget.atStart) {
      var end = 0.0;
      for (final key in [_expression, _result]) {
        final text = key.currentContext?.findRenderObject();
        if (text is RenderBox && text.hasSize) {
          end = math.max(
              end,
              text.localToGlobal(Offset(text.size.width, 0), ancestor: row).dx);
        }
      }
      if (_entry.angleMode != null) end += 48;
      return (left: (end + 12).clamp(0.0, most), right: null);
    }
    var left = row.size.width;
    for (final key in [_expression, _result]) {
      final text = key.currentContext?.findRenderObject();
      if (text is RenderBox && text.hasSize) {
        final start = text.localToGlobal(Offset.zero, ancestor: row).dx;
        if (start < left) left = start;
      }
    }
    if (_entry.angleMode != null) left -= 48;
    return (left: null, right: (row.size.width - left + 12).clamp(0.0, most));
  }

  Object? _secondFor;
  String? _second;
  ClosedForm? _exact;

  CalculationEntry get _entry => widget.entry;

  String? _secondLine() {
    final wanted =
        (_entry, widget.secondForm, widget.style.digits, widget.style.exactIntegers,
            widget.style.grouping, widget.style.decimalComma);
    if (wanted != _secondFor) {
      _secondFor = wanted;
      _second = secondResult(_entry.ansValue, widget.secondForm,
          style: widget.style, shown: _entry.result);
      _exact = _second == null ? _closedForm() : null;
      if (_exact case final exact?) _second = '= ${exact.text}';
      _second ??= approximateLine(_entry.result, widget.style);
    }
    return _second;
  }

  ClosedForm? _closedForm() {
    final value = NumericFallbackEvaluator.evalNumeric(_entry.ansValue);
    return value == null
        ? null
        : closedForm(splitNote(_entry.expression).$1, value,
            mode: _entry.angleMode ?? CalcAngleMode.radians);
  }

  static String _angleName(CalcAngleMode mode, AppLocalizations t) =>
      switch (mode) {
        CalcAngleMode.radians => t.angleRadians,
        CalcAngleMode.degrees => t.angleDegrees,
        CalcAngleMode.gradians => t.angleGradians,
      };

  Widget _clickable(
          Widget child, VoidCallback? onTap, String key, GlobalKey place) =>
      onTap == null
          ? KeyedSubtree(key: place, child: child)
          : MouseRegion(
              key: place,
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                  key: ValueKey(key),
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: child),
            );

  /// The date in words, with its weekday
  static String? _weekday(String result, MaterialLocalizations dates) {
    if (!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(result)) return null;
    final date = DateTime.tryParse(result);
    return date == null ? null : dates.formatFullDate(date);
  }

  /// A matrix with its rows below each other. A wide one scrolls.
  Widget _matrix(
          List<List<String>> cells, String shown, ColorScheme scheme,
          {String? name}) =>
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Math.tex(
            '${name == null ? '' : r'\text{' '$name} '}= ${matrixLatex(cells, show: widget.style.show)}',
            textStyle: TextStyle(fontSize: 20, color: scheme.onSurface),
            onErrorFallback: (_) => Text(name == null ? '= $shown' : shown,
                style: TextStyle(fontSize: 18, color: scheme.onSurface)),
          ),
        ),
      );

  /// A formula, in several lines if it is long.
  Widget _formula(String latex, String shown, ColorScheme scheme) =>
      LayoutBuilder(builder: (context, constraints) {
        final size = widget.atStart ? 22.0 : 24.0;
        final wide = MediaQuery.textScalerOf(context).scale(size) * 0.52;
        final fits = latexWidth(latex) * wide <= constraints.maxWidth;
        final lines = fits
            ? [latex]
            : latexLines(latex, constraints.maxWidth ~/ (wide * 0.9));
        return Column(
          crossAxisAlignment: widget.atStart
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.end,
          children: [
            for (final line in lines)
              Padding(
                // Fractions below each other keep apart.
                padding: EdgeInsets.symmetric(
                    vertical:
                        lines.length > 1 && line.contains(r'\frac') ? 5 : 2),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Math.tex(
                    line,
                    textStyle: TextStyle(
                        fontSize: fits ? size : size * 0.9,
                        color: scheme.onSurface),
                    onErrorFallback: (_) => Text(
                        lines.length == 1 ? shown : line,
                        style:
                            TextStyle(fontSize: 18, color: scheme.onSurface)),
                  ),
                ),
              ),
          ],
        );
      });

  /// `f(x) = x²`: a definition says what is defined.
  String? _definition() {
    final function = readUserFunction(_entry.expression).function;
    final body =
        function == null ? null : formulaLatex(function.body, textbook: true);
    // More than one letter is a name and no product.
    String name(String text) => text.length == 1 ? text : '\\mathrm{$text}';
    return body == null
        ? null
        : '${name(function!.name)}(${function.params.map(name).join(',')})=$body';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final result = _entry.result;
    final isError = EngineErrorFormatter.isError(result);
    final isValue = !isError &&
        !EngineErrorFormatter.isStatus(result) &&
        !EngineErrorFormatter.isWithoutSolution(result);
    // Arbitrary-precision integers (100! has 158 digits) are shortened in the
    // middle, explained by a tooltip, and copied in full by a click.
    final digitCount = isError ? 0 : ExactInteger.digitCount(result);
    final isBigInt = digitCount > 20;
    final flag = switch (result.trim()) {
      'true' => true,
      'false' => false,
      _ => null,
    };
    final shown = isValue
        ? widget.style.show(isBigInt ? ExactInteger.abbreviate(result) : result)
        : EngineErrorFormatter.format(result, t);
    final dates = MaterialLocalizations.of(context);
    final rateDay =
        isValue && CurrencyEvaluator.isConverted(_entry.expression, result)
            ? CurrencyEvaluator.dayOf(
                _entry.expression, result, _entry.lastModified)
            : null;
    final second = isValue
        ? _secondLine() ??
            _weekday(result, dates) ??
            (rateDay == null
                ? null
                : t.currencyRateNote(rateDay == CurrencyEvaluator.ratesOf
                    ? dates.formatMonthYear(rateDay)
                    : dates.formatMediumDate(rateDay)))
        : null;
    // Old rates can be renewed right where they are used.
    final renew = rateDay != null &&
        DateTime.now().difference(rateDay).inDays > 7 &&
        (CurrencyEvaluator.current == null ||
            rateDay != CurrencyEvaluator.ratesOf);
    final angle = _entry.angleMode;
    final angleHint = angle == null
        ? null
        : '${t.settingsAngleMode}: ${_angleName(angle, t)}';

    // `A = ` and the matrix that is kept under that name
    final stored = RegExp(r'^Stored (.+?) = (\[\[.*|Matrix\(.*)$').firstMatch(result);
    final matrix = isValue || stored != null
        ? matrixResultCells(stored?[2] ?? result)
        : null;
    final latex = isValue && matrix == null
        ? resultLatex(result,
            show: (text) => widget.style.show(widget.style.format(text)))
        : result.startsWith('Defined ')
            ? _definition()
            : null;
    // `x = 2` says it all; `= x = 2` only repeats a sign.
    final equation = !isValue || speaksForItself(result);
    Widget value = flag != null
        ? BooleanChip(value: flag)
        : matrix != null
            ? _matrix(matrix, matrixInLine(shown), scheme, name: stored?[1])
        : latex != null
            ? _formula(equation ? latex : '=$latex', isValue ? '= $shown' : shown, scheme)
        : FittedResultText(
            isValue && !equation ? '= $shown' : shown,
            sizes: isError
                ? const [16]
                : isBigInt
                    ? const [18]
                    : widget.atStart
                        ? const [24, 20, 17]
                        : const [28, 22, 18],
            textAlign: widget.atStart ? TextAlign.left : TextAlign.right,
            style: TextStyle(
              color: isError ? scheme.error : scheme.onSurface,
              fontStyle: isError ? FontStyle.italic : FontStyle.normal,
            ),
          );
    if (isBigInt) {
      value = Tooltip(
          message:
              '${t.exactIntegerBadge(digitCount)} · ${t.exactIntegerTapToCopy}',
          child: value);
    }

    // Every digit is there for whoever wants it.
    if (isValue && widget.style.shortens(result)) {
      value = Tooltip(message: showLocalValues(result), child: value);
    }

    final row = Semantics(
      container: true,
      // Activating the accessible button opens the same menu as a long press.
      button: true,
      onTap: widget.onMenu,
      excludeSemantics: true,
      // One deterministic label; merging the child texts would make the name
      // depend on which children happen to be mounted.
      label: [
        _entry.expression,
        '= $shown',
        if (second != null) second,
      ].join('\n'),
      hint: angleHint,
      child: Column(
        crossAxisAlignment: widget.atStart
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          Row(
            // The angle unit goes on the free side of the expression.
            mainAxisAlignment: MainAxisAlignment.end,
            textDirection:
                widget.atStart ? TextDirection.rtl : TextDirection.ltr,
            children: [
              if (angle != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Tooltip(
                    message: angleHint,
                    child: Text(
                      AngleModeButton.abbreviation(angle),
                      key: const ValueKey('history-angle'),
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: angle == widget.angleMode
                              ? FontWeight.normal
                              : FontWeight.bold,
                          color: angle == widget.angleMode
                              ? scheme.onSurfaceVariant
                              : scheme.tertiary),
                    ),
                  ),
                ),
              Flexible(
                  child: _clickable(widget.expression, widget.onUseExpression,
                      'history-expression', _expression)),
            ],
          ),
          const SizedBox(height: 2),
          _clickable(
              value,
              isBigInt ? widget.onCopy : widget.onUseResult,
              'history-result',
              _result),
          if (second != null)
            _clickable(
                Text(second,
                    key: const ValueKey('history-second'),
                    textAlign:
                        widget.atStart ? TextAlign.left : TextAlign.right,
                    style: TextStyle(
                        fontSize: _exact == null ? 15 : 17,
                        color: scheme.onSurfaceVariant)),
                switch ((_exact, widget.onUseExact)) {
                  (final exact?, final use?) => () => use(exact.input),
                  _ => null,
                },
                'history-exact',
                _secondKey),
          if (renew)
            TextButton(
                style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    minimumSize: const Size(0, 36),
                    padding: EdgeInsets.zero),
                onPressed: () => ExchangeRateService.update(context),
                child: Text(t.ratesUpdate)),
        ],
      ),
    );

    final place = _hover ? _buttonsPlace() : (left: null, right: 0.0);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Stack(
        key: _row,
        children: [
          HelpTarget(
            onHelpTap: widget.onHelp,
            child: GestureDetector(
              onLongPress: widget.onMenu,
              onSecondaryTap: widget.onMenu,
              behavior: HitTestBehavior.opaque,
              child: SizedBox(width: double.infinity, child: row),
            ),
          ),
          if (_hover)
            Positioned(
              left: place.left,
              right: place.right,
              top: 0,
              child: Material(
                elevation: 2,
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (icon, label, action) in [
                      (Icons.copy, t.historyEntryCopyResult, widget.onCopy),
                      (Icons.edit_outlined, t.historyEntryReuse, widget.onEdit),
                      (Icons.delete_outline, t.historyEntryDelete, widget.onDelete),
                    ])
                      IconButton(
                        icon: Icon(icon, size: 18),
                        tooltip: label,
                        visualDensity: VisualDensity.compact,
                        onPressed: action,
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
