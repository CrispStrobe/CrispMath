// lib/widgets/steps_dialog.dart
//
// A solution step by step: what is asked at the top, the numbered steps, and
// the result, which stays in view below them.

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';

import '../engine/app_state.dart';
import '../engine/step_engine.dart';
import '../localization/app_localizations.dart';
import '../utils/math_display_utils.dart';
import '../utils/step_latex.dart';
import 'crisp_assist_dialog.dart';

class StepsDialog extends StatelessWidget {
  final String title;
  final String expression;
  final String variable;
  final List<MathStep> steps;

  /// The line above what is asked, such as "Solving for x".
  final String? subtitle;

  /// LaTeX of what is asked. Without it, the derivative of [expression].
  final String? headlineLatex;

  const StepsDialog({
    super.key,
    required this.title,
    required this.expression,
    required this.variable,
    required this.steps,
    this.subtitle,
    this.headlineLatex,
  });

  /// Steps that only write down once more what is above them already.
  static bool _says(MathStep step) {
    String plain(String s) => s.replaceAll(RegExp(r'[\s*·]'), '');
    return !const {'Original equation', 'Move all terms to one side'}
            .contains(step.rule) ||
        plain(step.before) != plain(step.after);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final result = steps.where((s) => s.rule == 'Result').lastOrNull;
    final shown = [
      for (final s in steps)
        if (s.rule != 'Result' && _says(s)) s
    ];
    return AlertDialog(
      title: Text(title),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      content: SizedBox(
        width: 560,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle != '') ...[
                      Text(subtitle ?? t.differentiationStepsHeader(variable),
                          style: TextStyle(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: 8),
                    ],
                    _formula(context,
                        headlineLatex ?? _latex('d/d$variable[$expression]'),
                        size: 20, plain: expression),
                    const SizedBox(height: 24),
                    for (final (i, s) in shown.indexed)
                      _step(context, s, i + 1, last: i == shown.length - 1),
                  ],
                ),
              ),
            ),
            if (result != null) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.stepsResult,
                        style: TextStyle(
                            fontSize: 13, color: scheme.onPrimaryContainer)),
                    const SizedBox(height: 4),
                    _formula(context, _latex(result.after),
                        size: 20,
                        plain: result.after,
                        color: scheme.onPrimaryContainer),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (AppState().crispAssistEnabled)
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              showCrispAssistNarrateDialog(
                context,
                expression: expression,
                steps: steps,
              );
            },
            icon: Icon(Icons.auto_awesome,
                size: 16, semanticLabel: t.stepsNarrateWithAi),
            label: Text(t.stepsNarrate),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.dialogClose),
        ),
      ],
    );
  }

  Widget _step(BuildContext context, MathStep step, int number,
      {required bool last}) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final note = (step.noteI18n == null ? null : t.stepNote(step.noteI18n!)) ??
        step.note ??
        '';
    // An equation follows from the one above, which need not be repeated.
    final alone = step.before.contains('=') || step.before.trim().isEmpty;
    final equal = RegExp(r'd/d[A-Za-z]\w*\[|∫').hasMatch(step.before);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: BoxShape.circle),
                child: Text('$number',
                    semanticsLabel: '${t.stepsStep} $number',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              if (!last)
                Expanded(
                    child: Container(
                        width: 2, color: scheme.surfaceContainerHighest)),
            ],
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(t.stepRule(step.rule),
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(note.replaceAll('`', ''),
                        style: TextStyle(
                            fontSize: 14, color: scheme.onSurfaceVariant)),
                  ],
                  if (step.formula.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    _formula(context, step.formula,
                        size: 14, color: scheme.onSurfaceVariant),
                  ],
                  const SizedBox(height: 10),
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (!alone)
                        _formula(context, _latex(step.before),
                            plain: step.before),
                      _formula(
                          context,
                          switch (_latex(step.after)) {
                            final latex? when !alone =>
                              '${equal ? '=' : r'\to'} $latex',
                            final latex => latex,
                          },
                          plain: step.after),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// [latex], smaller where the room does not suffice; [plain] as text where
  /// it cannot be drawn.
  Widget _formula(BuildContext context, String? latex,
      {double size = 18, String? plain, Color? color}) {
    final ink = color ?? Theme.of(context).colorScheme.onSurface;
    final words = Text(plain ?? latex ?? '',
        style: TextStyle(fontSize: size - 2, color: ink));
    if (latex == null) return words;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Math.tex(
        latex,
        textStyle: TextStyle(fontSize: size, color: ink),
        onErrorFallback: (_) => words,
      ),
    );
  }

  /// Null for a sentence.
  static String? _latex(String s) {
    final latex = stepLatex(s);
    if (latex != null) return latex;
    if (RegExp(r'[A-Za-z]{2,} [A-Za-z]{2,}|Error|:').hasMatch(s)) return null;
    return MathDisplayUtils.toHistoryDisplayLatex(
        s.replaceAll('·', r' \cdot '));
  }
}
