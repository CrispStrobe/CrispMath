// lib/widgets/calculator_button.dart:

import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../localization/workflow_localizations.dart';
import '../utils/number_separators.dart' show commaIsDecimal;

/// A styled button for the calculator keypad.
class CalculatorButton extends StatelessWidget {
  /// Names the key; [face] is what it shows.
  final String text;
  final VoidCallback onPressed;

  /// Less space around the label, for narrow keys.
  final bool compact;

  const CalculatorButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.compact = false,
  });

  /// The key that evaluates the input.
  static const String evaluate = 'EXE';

  /// What a key shows, where that differs from its name.
  static String face(String text) =>
      const {
        evaluate: '=',
        '/': '÷',
        '*': '×',
        '-': '−',
        'sqrt': '√',
        'frac': 'a/b',
      }[text] ??
      text.replaceAll(_steps, '');

  /// Ends the name of a key that shows how the result is found.
  static const _steps = '⌄';

  /// [face] in the language and with the comma of the app.
  String _faceHere(BuildContext context) => switch (text) {
        '.' when commaIsDecimal => ',',
        ',' when commaIsDecimal => ';',
        'to' || 'units' => AppLocalizations.of(context).keypadFace(text),
        _ => face(text),
      };

  /// What the key [text] types.
  static String typed(String text) => !commaIsDecimal
      ? text
      : switch (text) { '.' => ',', ',' => ';', _ => text };

  // Glyph-only buttons get a spoken description for screen readers
  // (VoiceOver / TalkBack would otherwise announce "√" as nothing or
  // "u+221A"); see AppLocalizations.keypadSpokenLabel. Plain digits and
  // recognizable function names (`sin`, `solve`) pass through their own text.

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, ink) = _colors(scheme);
    final digit = RegExp(r'^[0-9.]$').hasMatch(text);
    return Semantics(
      // Override the auto-derived label with a screen-reader-friendly
      // form for glyph-only buttons; fall back to the visible text
      // for digits and named functions where the literal is fine.
      label: text == evaluate
          ? WorkflowLocalizations.of(context).text(WorkflowLabel.evaluate)
          : AppLocalizations.of(context).keypadSpokenLabel(typed(text)) ??
              typed(text),
      button: true,
      excludeSemantics: true,
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          backgroundColor: background,
          foregroundColor: ink,
          // High contrast has no shades of the surface to tell keys apart.
          side: scheme.surfaceContainer == scheme.surface
              ? BorderSide(color: scheme.outline)
              : null,
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: EdgeInsets.all(compact ? 4 : 8),
        ),
        // Fills the cell, so that the whole key is the target.
        child: SizedBox.expand(
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(text: _faceHere(context)),
                  if (text.endsWith(_steps))
                    TextSpan(
                      text: '\n${AppLocalizations.of(context).keypadStepsCaption}',
                      style: TextStyle(
                          fontSize: 11,
                          height: 1.1,
                          color: scheme.onSurfaceVariant),
                    ),
                ]),
                style: TextStyle(
                    fontSize: digit || _operators.contains(text) ? 20 : 16,
                    fontWeight: FontWeight.w500),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static const _operators = {'/', '*', '-', '+', evaluate};

  /// Digits stand out from functions by a lighter key, operators by the
  /// accent as ink. Only the key that gives the result is filled with it.
  (Color, Color) _colors(ColorScheme scheme) {
    if (text == evaluate) return (scheme.primary, scheme.onPrimary);
    if (_operators.contains(text)) {
      return (scheme.surfaceContainerHigh, scheme.primary);
    }
    if (text == 'C') return (scheme.surfaceContainer, scheme.error);
    if (RegExp(r'^[0-9.]$').hasMatch(text)) {
      return (scheme.surfaceContainerHighest, scheme.onSurface);
    }
    return (scheme.surfaceContainer, scheme.onSurface);
  }
}
