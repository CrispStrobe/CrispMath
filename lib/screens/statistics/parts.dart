// lib/screens/statistics/parts.dart
//
// Pieces shared by the statistics tabs: fields that say what they read, and
// the panels that hold results and charts.

part of '../statistics_screen.dart';

NumberList _readList(String text) =>
    parseNumberList(text, decimalComma: AppState().resultStyle.decimalComma);

/// The number in [controller], or null when there is none or not a finite one.
double? _readNumber(TextEditingController controller) {
  final value = parseNumber(controller.text);
  return value != null && value.isFinite ? value : null;
}

/// The input on the left and what comes of it on the right; one below the
/// other where there is no room for both.
class _Panes extends StatelessWidget {
  const _Panes({required this.input, required this.output});
  final List<Widget> input, output;

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        Widget column(List<Widget> children) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: constraints.maxWidth >= 840
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: column(input)),
                    const SizedBox(width: 24),
                    Expanded(child: column(output)),
                  ],
                )
              : column([...input, const SizedBox(height: 16), ...output]),
        );
      });
}

/// A step from the page, as in the other modules. Screen readers find its
/// contents as one group, so that labels stay with their values.
class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.padding = 12});
  final Widget child;
  final double padding;

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        child: Container(
          padding: EdgeInsets.all(padding),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
          child: child,
        ),
      );
}

/// A list of numbers. Below it stands how many were read and what was not.
class _ListField extends StatelessWidget {
  const _ListField({
    required this.controller,
    required this.label,
    required this.onChanged,
    this.helper,
    this.rows = false,
    this.minLines = 1,
    this.onPaste,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;
  final String? helper;

  /// Every line is a list of its own.
  final bool rows;
  final int minLines;

  /// Takes a pasted text that is more than this list; true when it did.
  final bool Function(String text)? onPaste;

  Future<void> _paste() async {
    final text = (await Clipboard.getData('text/plain'))?.text;
    if (text == null) return;
    if (!(onPaste?.call(text) ?? false)) controller.text = text;
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final read = [
      for (final line in rows ? controller.text.split('\n') : [controller.text])
        _readList(line)
    ];
    final skipped = read.expand((r) => r.skipped).toList();
    final count = read.fold(0, (sum, r) => sum + r.values.length);
    final shown = skipped
        .take(3)
        .map((s) => s.length > 12 ? '${s.substring(0, 12)}…' : s);
    return TextField(
      controller: controller,
      minLines: rows ? 3 : minLines,
      maxLines: 6,
      keyboardType: TextInputType.multiline,
      onChanged: (text) {
        onPaste?.call(text);
        onChanged();
      },
      decoration: InputDecoration(
        labelText: label,
        border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
        errorText: skipped.isEmpty
            ? null
            : t.statsLeftOut(
                '${shown.join(', ')}${skipped.length > 3 ? ', …' : ''}'),
        errorMaxLines: 3,
        helperText: [
          if (!rows && count > 0) t.statsValueCount(count),
          if (helper != null) helper!,
        ].join(' · '),
        helperMaxLines: 3,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (controller.text.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
              ),
            IconButton(
              icon: Icon(Icons.paste, size: 20, semanticLabel: t.statsPaste),
              tooltip: t.statsPasteFromClipboard,
              onPressed: _paste,
            ),
          ],
        ),
      ),
    );
  }
}

/// One number. Text that is not a usable one is marked, not guessed at.
class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.label,
    required this.onChanged,
    this.valid,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;

  /// Whether the number can be used here; any finite one when left out.
  final bool Function(double value)? valid;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final value = _readNumber(controller);
    final bad = controller.text.trim().isNotEmpty &&
        (value == null || !(valid?.call(value) ?? true));
    return TextField(
      controller: controller,
      keyboardType:
          const TextInputType.numberWithOptions(decimal: true, signed: true),
      onChanged: (_) => onChanged(),
      decoration: InputDecoration(
        labelText: label,
        border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
        isDense: true,
        errorText: !bad
            ? null
            : value == null
                ? t.statsNotANumber
                : t.statsOutOfRange,
        errorMaxLines: 2,
      ),
    );
  }
}

class _ResultRow extends StatelessWidget {
  const _ResultRow(this.label, this.value);
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
                child: Text(label,
                    style: TextStyle(
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant))),
            const SizedBox(width: 12),
            Text(showLocalValues(value),
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

/// What is missing or cannot be computed, in the quiet voice of a hint.
class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text,
      style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant));
}

/// The reason an engine gave, without the name of the function that gave it.
String _reason(Object error) {
  final text = '${error is ArgumentError ? error.message : error}'
      .replaceFirst(RegExp(r'^\w+\(\) '), '');
  return text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}

/// [v] as it would be typed into a field: `3`, not `3.0`.
String _typed(double v) => v == v.roundToDouble() && v.abs() < 1e15
    ? v.toStringAsFixed(0)
    : showLocalValues('$v');

String _fmt(double v) {
  if (v.isNaN) return 'Undefined';
  if (!v.isFinite) return v.toString();
  if (v == 0) return '0';
  final abs = v.abs();
  if (abs >= 1e9 || (abs > 0 && abs < 1e-4)) {
    return showLocalValues(v.toStringAsExponential(4));
  }
  return showLocalValues(_rounded(v));
}

String _rounded(double v) {
  var text = v.toStringAsFixed(6);
  if (text.contains('.')) {
    text = text.replaceAll(RegExp(r'0+$'), '');
    if (text.endsWith('.')) text = text.substring(0, text.length - 1);
  }
  return text;
}
