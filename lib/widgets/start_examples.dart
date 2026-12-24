// lib/widgets/start_examples.dart
//
// What an empty calculator shows: a few inputs to try. They say more about
// what can be typed than a description would.

import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';

class StartExamples extends StatelessWidget {
  const StartExamples({
    super.key,
    required this.onExample,
    this.onTour,
    this.tourLabel,
    this.examples = calculatorExamples,
    this.alignment = WrapAlignment.start,
    this.crossAlignment,
  });

  /// Puts an example into the input.
  final ValueChanged<String> onExample;
  final VoidCallback? onTour;

  /// What [onTour] opens, if not the tour.
  final String? tourLabel;
  final List<String> examples;
  final WrapAlignment alignment;

  /// Of the heading; next to the first example if null.
  final CrossAxisAlignment? crossAlignment;

  static const calculatorExamples = [
    '20% of 150',
    '5 km to mi',
    'sqrt(2)*3',
    'solve(x^2-5x+6=0, x)',
    '0xFF to bin',
  ];

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final start = alignment == WrapAlignment.start;
    // At the bottom, next to the input; scrolls where there is no room.
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
      reverse: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: crossAlignment ??
            (start ? CrossAxisAlignment.start : CrossAxisAlignment.end),
        children: [
          Text(t.startTry,
              style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 8),
          Wrap(
            alignment: alignment,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final example in examples)
                ActionChip(
                  key: ValueKey('example:$example'),
                  label: Text(example),
                  side: BorderSide.none,
                  backgroundColor: scheme.surfaceContainer,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  onPressed: () => onExample(example),
                ),
            ],
          ),
          if (onTour != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton(
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact),
                onPressed: onTour,
                child: Text(tourLabel ?? t.startTour),
              ),
            ),
        ],
      ),
    ));
  }
}
