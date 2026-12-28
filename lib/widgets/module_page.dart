// lib/widgets/module_page.dart
//
// What the analysis modules share: a centred page, groups of labelled values
// and fields for numbers that say when they cannot be read.

import '../utils/logarithms.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../engine/numeric_fallback.dart';
import '../utils/number_separators.dart';

/// The number in [text], which may be calculated: `-2`, `0,5`, `1/3`,
/// `sqrt(2)`. Null if it is none, so that nobody goes on with a wrong one.
double? readModuleNumber(String text) {
  final trimmed = text.trim().replaceAll('−', '-');
  // `1 2` is a slip, not a product.
  if (trimmed.isEmpty || RegExp(r'\d\s+\d').hasMatch(trimmed)) return null;
  final read = readNumbers(readLocalNumbers(trimmed));
  if (read.problem != null) return null;
  final value = NumericFallbackEvaluator.evalNumeric(readLogarithms(
      read.text.replaceAllMapped(
          RegExp(r'(\d),(\d)'), (m) => '${m[1]}.${m[2]}')));
  return value != null && value.isFinite ? value : null;
}

/// [v] to six digits, without the zeros that say nothing.
String formatModuleNumber(double v) {
  if ((v - v.roundToDouble()).abs() < 1e-9 && v.abs() < 1e15) {
    return v.round().toString();
  }
  final text = v.toStringAsPrecision(6);
  final power = text.indexOf('e');
  final digits = power < 0 ? text : text.substring(0, power);
  if (!digits.contains('.')) return text;
  return digits.replaceFirst(RegExp(r'\.?0+$'), '') +
      (power < 0 ? '' : text.substring(power));
}

/// `2x² − 3x + 5`: coefficients with what they belong to.
String formatModuleTerms(List<(double, String)> terms) {
  final text = StringBuffer();
  for (final (value, name) in terms) {
    if (value == 0) continue;
    text.write(
        text.isEmpty ? (value < 0 ? '-' : '') : (value < 0 ? ' - ' : ' + '));
    final size = formatModuleNumber(value.abs());
    text.write(size == '1' && name.isNotEmpty ? name : '$size$name');
  }
  return text.isEmpty ? '0' : '$text';
}

class ModulePage extends StatelessWidget {
  final List<Widget> children;
  const ModulePage({super.key, required this.children});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children),
            ),
          ),
        ),
      );
}

class ModuleGroup extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  const ModuleGroup({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
            child: Semantics(
              header: true,
              child: Text(title!,
                  style: theme.textTheme.labelLarge
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          )
        else
          const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children),
          ),
        ),
      ],
    );
  }
}

/// A name and its value, or several.
class ModuleValue extends StatelessWidget {
  final String? label;

  /// Shown as text that can be selected.
  final String? text;

  /// Shown as formulas; [plain] is what a screen reader says.
  final List<String> latex;
  final String? plain;

  const ModuleValue(this.label, {super.key, this.text})
      : latex = const [],
        plain = null;
  const ModuleValue.math(this.label, this.latex,
      {super.key, required this.plain})
      : text = null;

  /// A sentence such as `Type: Circle` or `Unit normal n̂ = (1, 0, 0)`.
  factory ModuleValue.sentence(String sentence, {Key? key}) {
    final match =
        RegExp(r'^(.+?)(?:\s*:|\s+=)\s+(.+)$').firstMatch(sentence.trim());
    return match == null
        ? ModuleValue(null, key: key, text: sentence.trim())
        : ModuleValue(match[1], key: key, text: match[2]);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const size = 16.0;
    final value = text != null
        ? SelectableText(showLocalValues(text!), style: const TextStyle(fontSize: size))
        : Semantics(
            label: plain == null ? null : showLocalValues(plain!),
            excludeSemantics: true,
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 20,
              runSpacing: 8,
              children: [
                for (final formula in latex)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Math.tex(showLocalLatex(formula),
                        textStyle: const TextStyle(fontSize: size + 1),
                        onErrorFallback: (_) => Text(plain ?? formula)),
                  ),
              ],
            ),
          );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
      child: label == null
          ? value
          : LayoutBuilder(builder: (context, constraints) {
              final name = Text(label!,
                  style: TextStyle(color: scheme.onSurfaceVariant));
              if (constraints.maxWidth < 420) {
                return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [name, const SizedBox(height: 4), value]);
              }
              return Row(
                children: [
                  SizedBox(width: 232, child: name),
                  const SizedBox(width: 12),
                  Expanded(child: value),
                ],
              );
            }),
    );
  }
}

class ModuleNumberField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final VoidCallback onChanged;
  const ModuleNumberField(this.controller, this.label,
      {super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final readable = controller.text.trim().isEmpty ||
        readModuleNumber(controller.text) != null;
    final wrong = BorderSide(color: Theme.of(context).colorScheme.error);
    return TextField(
      controller: controller,
      // Not a number pad: 1/3 and sqrt(2) are numbers too.
      keyboardType: TextInputType.text,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.next,
      onChanged: (_) => onChanged(),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(),
        enabledBorder: readable ? null : OutlineInputBorder(borderSide: wrong),
        focusedBorder: readable
            ? null
            : OutlineInputBorder(borderSide: wrong.copyWith(width: 2)),
      ),
    );
  }
}

/// An equation as it is written, with [hint] below when it cannot be read.
class ModuleEquationField extends StatelessWidget {
  final TextEditingController controller;
  final String label, hint;
  final bool readable;
  final VoidCallback onChanged;
  const ModuleEquationField(this.controller,
      {super.key,
      required this.label,
      required this.hint,
      required this.readable,
      required this.onChanged});

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: TextInputType.text,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontSize: 18),
        onChanged: (_) => onChanged(),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          helperText: controller.text.trim().isEmpty ? hint : null,
          helperMaxLines: 3,
          errorText: readable || controller.text.trim().isEmpty ? null : hint,
          errorMaxLines: 3,
          suffixIcon: controller.text.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
                  onPressed: () {
                    controller.clear();
                    onChanged();
                  },
                ),
        ),
      );
}
