// lib/widgets/number_format_settings.dart
//
// How results look: notation, precision, digit groups, decimal comma and a
// second form. Part of the settings, and a dialog in the calculator.

import 'package:flutter/material.dart';

import '../engine/app_state.dart';
import '../localization/app_localizations.dart';
import '../localization/calc_library_texts.dart';
import '../utils/result_style.dart';

Future<void> showResultFormatDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (context) {
        final t = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(t.settingsNumberFormat),
          content: const SizedBox(
              width: 420,
              child: SingleChildScrollView(child: NumberFormatSettings())),
          actions: [
            TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(t.dialogClose)),
          ],
        );
      },
    );

enum _Form { automatic, fixed, scientific, engineering }

class NumberFormatSettings extends StatelessWidget {
  const NumberFormatSettings({super.key});

  static const _examples = ['1234567.89125', '0.00012345678'];

  /// How a number looks with the chosen format.
  static String example(AppState state) => state.resultStyle
      .show(state.resultStyle.format(_examples.first));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: AppState().settingsChanges,
      builder: (context, _) => _build(context, AppState()));

  Widget _build(BuildContext context, AppState state) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final style = state.resultStyle;
    final form = switch (style.notation) {
      ResultNotation.scientific => _Form.scientific,
      ResultNotation.engineering => _Form.engineering,
      ResultNotation.automatic =>
        style.decimalPlaces < 0 ? _Form.automatic : _Form.fixed,
    };
    void choose(_Form form) {
      state.setResultNotation(switch (form) {
        _Form.scientific => ResultNotation.scientific,
        _Form.engineering => ResultNotation.engineering,
        _ => ResultNotation.automatic,
      });
      if (form == _Form.fixed && style.decimalPlaces < 0) {
        state.setDecimalPlaces(2);
      } else if (form == _Form.automatic) {
        state.setDecimalPlaces(-1);
      }
    }

    Widget chips<T>(String title, String key, T selected,
            List<(T, String)> options, void Function(T) onSelected) =>
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title.isNotEmpty) Text(title),
              const SizedBox(height: 4),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final (value, label) in options)
                    ChoiceChip(
                      key: ValueKey('$key:${(value as Enum).name}'),
                      label: Text(label),
                      selected: value == selected,
                      onSelected: (_) => onSelected(value),
                    ),
                ],
              ),
            ],
          ),
        );

    final fixed = form == _Form.fixed;
    final point = style.decimalComma ? ',' : '.';
    final thousands = style.decimalComma ? '.' : ',';
    final amount = fixed
        ? t.settingsNumberFormatDecimalPlaces(style.decimalPlaces)
        : t.settingsSignificantDigits(style.digits);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final value in _examples)
          Text('= ${style.show(style.format(value))}',
              key: ValueKey('number-format-example:$value'),
              style: theme.textTheme.titleMedium
                  ?.copyWith(color: theme.colorScheme.primary)),
        chips(
            '',
            'number-format',
            form,
            [
              (_Form.automatic, t.numberFormatAutomatic),
              (_Form.fixed, t.numberFormatFixed),
              (_Form.scientific, t.numberFormatScientific),
              (_Form.engineering, t.numberFormatEngineering),
            ],
            choose),
        const SizedBox(height: 12),
        Text(amount),
        Slider(
          key: const ValueKey('number-format-digits'),
          value: fixed
              ? style.decimalPlaces.clamp(0, 10).toDouble()
              : style.digits.toDouble(),
          min: fixed ? 0 : ResultStyle.minDigits.toDouble(),
          max: fixed ? 10 : ResultStyle.maxDigits.toDouble(),
          divisions:
              fixed ? 10 : ResultStyle.maxDigits - ResultStyle.minDigits,
          label: '${fixed ? style.decimalPlaces : style.digits}',
          semanticFormatterCallback: (_) => amount,
          onChanged: (v) => fixed
              ? state.setDecimalPlaces(v.round())
              : state.setResultDigits(v.round()),
        ),
        chips(
            t.settingsDigitGrouping,
            'digit-grouping',
            style.grouping,
            [
              (DigitGrouping.none, '1234567'),
              (DigitGrouping.space, '1\u202F234\u202F567'),
              (DigitGrouping.separator, '1${thousands}234${thousands}567'),
            ],
            state.setDigitGrouping),
        const SizedBox(height: 4),
        SwitchListTile(
          key: const ValueKey('decimal-comma'),
          contentPadding: EdgeInsets.zero,
          title: Text(t.settingsDecimalComma),
          subtitle: Text('1${point}5'),
          value: style.decimalComma,
          onChanged: state.setDecimalComma,
        ),
        chips(
            t.settingsSecondResult,
            'second-result',
            state.secondResultForm,
            [
              (SecondResult.none, t.settingsSecondResultNone),
              for (final (form, name) in const [
                (SecondResult.decimal, 'decimal'),
                (SecondResult.fraction, 'fraction'),
                (SecondResult.scientific, 'scientific'),
                (SecondResult.engineering, 'engineering'),
                (SecondResult.hexadecimal, 'hexadecimal'),
                (SecondResult.binary, 'binary'),
              ])
                (form, libraryText(context, name)),
            ],
            state.setSecondResult),
      ],
    );
  }
}
