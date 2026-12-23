// lib/widgets/angle_mode_button.dart
//
// The current angle unit as a coloured label that opens the choice.

import 'package:flutter/material.dart';

import '../engine/calc/calc_evaluator.dart';
import '../localization/app_localizations.dart';

class AngleModeButton extends StatelessWidget {
  const AngleModeButton(
      {super.key,
      required this.mode,
      required this.onChanged,
      this.strong = false});

  final CalcAngleMode mode;
  final ValueChanged<CalcAngleMode> onChanged;

  /// Next to an input whose result depends on the unit.
  final bool strong;

  static String abbreviation(CalcAngleMode mode) => switch (mode) {
        CalcAngleMode.radians => 'RAD',
        CalcAngleMode.degrees => 'DEG',
        CalcAngleMode.gradians => 'GRAD',
      };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    String name(CalcAngleMode mode) => switch (mode) {
          CalcAngleMode.radians => t.angleRadians,
          CalcAngleMode.degrees => t.angleDegrees,
          CalcAngleMode.gradians => t.angleGradians,
        };
    final ink = strong ? scheme.onTertiary : scheme.onSecondaryContainer;
    return Material(
        type: MaterialType.transparency,
        child: PopupMenuButton<CalcAngleMode>(
          tooltip: '${t.settingsAngleMode}: ${name(mode)}',
          initialValue: mode,
          onSelected: onChanged,
          itemBuilder: (_) => [
            for (final m in CalcAngleMode.values)
              CheckedPopupMenuItem(
                key: ValueKey('angle:${m.name}'),
                value: m,
                checked: m == mode,
                child: Text('${name(m)} (${abbreviation(m)})'),
              ),
          ],
          child: Container(
            height: strong ? 26 : 32,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: strong ? scheme.tertiary : scheme.secondaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.square_foot, size: 16, color: ink),
                const SizedBox(width: 4),
                Text(abbreviation(mode),
                    style: TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold, color: ink)),
              ],
            ),
          ),
        ));
  }
}
