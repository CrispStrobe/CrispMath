// lib/screens/triangle_screen.dart
//
// Three values of a triangle give all the others, and a drawing of it.

import 'package:flutter/material.dart';

import '../widgets/field_border.dart';
import '../engine/triangle_solver.dart';
import '../localization/app_localizations.dart';
import '../widgets/module_help_dialog.dart';
import '../widgets/module_page.dart';
import '../widgets/start_examples.dart';
import '../widgets/triangle_plot.dart';
import '../utils/number_separators.dart';

class TriangleScreen extends StatefulWidget {
  const TriangleScreen({super.key, this.initial});

  /// `{'a': '3', 'b': '4', 'C': '90'}`
  final Map<String, String>? initial;

  @override
  State<TriangleScreen> createState() => _TriangleScreenState();
}

class _TriangleScreenState extends State<TriangleScreen> {
  static const _examples = {
    'a = 3, b = 4, c = 5': {'a': '3', 'b': '4', 'c': '5'},
    'a = 7, b = 5, C = 60°': {'a': '7', 'b': '5', 'C': '60'},
    'c = 10, A = 45°, B = 60°': {'c': '10', 'A': '45', 'B': '60'},
    'a = 6, b = 8, A = 40°': {'a': '6', 'b': '8', 'A': '40'},
  };

  late final Map<String, TextEditingController> _fields = {
    for (final n in triangleNames)
      n: TextEditingController(
          text: (widget.initial ?? _examples.values.first)[n] ?? '')
  };

  /// Which one is shown where two fit
  int _choice = 0;

  @override
  void dispose() {
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _fill(Map<String, String> values) => setState(() {
        _choice = 0;
        for (final n in triangleNames) {
          _fields[n]!.text = values[n] ?? '';
        }
      });

  static double? _read(String text) =>
      readModuleNumber(text.replaceAll('°', ''));

  Widget _field(String name, Triangle? shown) {
    final controller = _fields[name]!, angle = name.compareTo('a') < 0;
    final empty = controller.text.trim().isEmpty;
    final wrong = !empty && _read(controller.text) == null;
    final scheme = Theme.of(context).colorScheme;
    final value = shown == null
        ? null
        : showLocalValues(formatModuleNumber(shown[name]));
    return TextField(
      controller: controller,
      keyboardType: TextInputType.text,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.next,
      onChanged: (_) => setState(() => _choice = 0),
      decoration: InputDecoration(
        labelText: name,
        isDense: true,
        border: fieldBorder(context), filled: true, contentPadding: fieldPadding,
        // What follows from the others stands where it could be typed.
        floatingLabelBehavior: FloatingLabelBehavior.always,
        hintText: value,
        hintStyle: TextStyle(color: scheme.primary),
        suffixText: angle && (!empty || value != null) ? '°' : null,
        errorText: wrong ? '' : null,
        errorStyle: const TextStyle(height: .01, fontSize: 1),
      ),
    );
  }

  String _kind(AppLocalizations t, TriangleKind kind) => switch (kind) {
        TriangleKind.acute => t.triangleAcute,
        TriangleKind.obtuse => t.triangleObtuse,
        TriangleKind.right => t.triangleRight,
        TriangleKind.isosceles => t.triangleIsosceles,
        TriangleKind.equilateral => t.triangleEquilateral,
      };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final given = <String, double>{};
    for (final n in triangleNames) {
      if (_read(_fields[n]!.text) case final value?) given[n] = value;
    }
    final readable = _fields.values
        .every((f) => f.text.trim().isEmpty || _read(f.text) != null);
    final (:found, :problem) = solveTriangle(given);
    final shown = found.isEmpty || !readable
        ? null
        : found[_choice.clamp(0, found.length - 1)];
    const f = formatModuleNumber;
    Widget row(List<String> names) => Row(children: [
          for (final (i, n) in names.indexed) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: _field(n, shown)),
          ]
        ]);

    return Scaffold(
      appBar: AppBar(
        title: Text(t.moduleTriangle),
        actions: [
          if (_fields.values.any((f) => f.text.isNotEmpty))
            IconButton(
              icon: const Icon(Icons.close),
              tooltip: MaterialLocalizations.of(context).clearButtonTooltip,
              onPressed: () => _fill(const {}),
            ),
          const ModuleHelpButton(kind: ModuleHelpKind.triangle),
        ],
      ),
      body: ModulePage(children: [
        const SizedBox(height: 8),
        row(const ['a', 'b', 'c']),
        const SizedBox(height: 14),
        row(const ['A', 'B', 'C']),
        const SizedBox(height: 14),
        if (shown == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              switch (problem) {
                TriangleProblem.impossible => t.triangleImpossible,
                TriangleProblem.conflict => t.triangleConflict,
                _ => t.trianglePrompt,
              },
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: readable &&
                          problem != null &&
                          problem != TriangleProblem.tooFew
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant),
            ),
          ),
        StartExamples(
          examples: _examples.keys.toList(),
          onExample: (example) => _fill(_examples[example]!),
        ),
        if (shown != null) ...[
          const SizedBox(height: 16),
          if (found.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(t.triangleTwo),
                  for (final (i, one) in found.indexed)
                    ChoiceChip(
                      label: Text(_difference(given, one)),
                      selected: identical(one, shown),
                      onSelected: (_) => setState(() => _choice = i),
                    ),
                ],
              ),
            ),
          TrianglePlot(
              triangle: shown,
              given: given.keys.toSet(),
              label: t.trianglePlotLabel),
          ModuleGroup(children: [
            ModuleValue(t.triangleKind,
                text: shown.kinds.map((k) => _kind(t, k)).join(', ')),
            ModuleValue(t.triangleArea, text: f(shown.area)),
            ModuleValue(t.trianglePerimeter, text: f(shown.perimeter)),
            ModuleValue(t.triangleHeights,
                text: [
                  for (final n in const ['a', 'b', 'c'])
                    'h$n = ${f(shown.heightOn(shown[n]))}'
                ].join(',  ')),
            ModuleValue(t.triangleInradius, text: f(shown.inradius)),
            ModuleValue(t.triangleCircumradius, text: f(shown.circumradius)),
          ]),
        ],
      ]),
    );
  }

  /// `c = 11.4` tells one of two triangles from the other.
  static String _difference(Map<String, double> given, Triangle one) {
    final side = const ['a', 'b', 'c'].firstWhere((n) => !given.containsKey(n));
    return '$side = ${showLocalValues(formatModuleNumber(one[side]))}';
  }
}
