// lib/widgets/math_key_row.dart
//
// The signs of mathematics above the keyboard of a phone, which hides them on
// its second and third page.

import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../utils/expression_editing.dart';
import 'calc_suggestions.dart' show insertSnippet;

class MathKeyRow extends StatelessWidget {
  const MathKeyRow({super.key, required this.onKey, required this.onLibrary});

  /// What the key puts into the line, with `|` where the cursor goes.
  final ValueChanged<String> onKey;
  final VoidCallback onLibrary;

  static const _keys = [
    ('+', '+'), ('−', '-'), ('×', '*'), ('÷', '/'), ('=', '='), //
    ('(', '('), (')', ')'), ('^', '^'), ('√', 'sqrt(|)'), ('%', '%'),
    ('π', 'pi'), (':', ': '), ('to', ' to '),
  ];

  /// [value] after a key. Brackets behave as if they were typed.
  static TextEditingValue apply(TextEditingValue value, String key) {
    final length = value.text.length;
    final old = value.selection.isValid && value.selection.end <= length
        ? value.copyWith(composing: TextRange.empty)
        : TextEditingValue(
            text: value.text,
            selection: TextSelection.collapsed(offset: length));
    if (key.length > 1) return insertSnippet(old, key);
    final start = old.selection.start;
    return const BracketFormatter().formatEditUpdate(
        old,
        TextEditingValue(
            text: old.text.replaceRange(start, old.selection.end, key),
            selection: TextSelection.collapsed(offset: start + 1)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget key(Widget child, VoidCallback onTap, [String? name]) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
          child: Material(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              key: name == null ? null : ValueKey('math-key:$name'),
              borderRadius: BorderRadius.circular(8),
              // The line keeps the focus, and with it the keyboard.
              canRequestFocus: false,
              onTap: onTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                child: Center(widthFactor: 1, child: child),
              ),
            ),
          ),
        );
    return TextFieldTapRegion(
      child: Material(
        color: scheme.surfaceContainer,
        child: SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            children: [
              for (final (label, insert) in _keys)
                key(Text(label, style: const TextStyle(fontSize: 18)),
                    () => onKey(insert), label),
              key(
                  Icon(Icons.functions,
                      size: 20,
                      semanticLabel: AppLocalizations.of(context).libraryTitle),
                  onLibrary,
                  'library'),
            ],
          ),
        ),
      ),
    );
  }
}
