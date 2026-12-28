// lib/widgets/math_key_row.dart
//
// The signs of mathematics above the keyboard of a phone, which hides them on
// its second and third page.

import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';
import '../utils/expression_editing.dart';
import 'calculator_input_bar.dart' show typesOnKeyboard;
import 'calc_suggestions.dart' show insertSnippet;

class MathKeyRow extends StatelessWidget {
  const MathKeyRow(
      {super.key,
      required this.onKey,
      this.onLibrary,
      this.without = const {}});

  /// What the key puts into the line, with `|` where the cursor goes.
  final ValueChanged<String> onKey;
  final VoidCallback? onLibrary;

  /// Keys that mean nothing here.
  final Set<String> without;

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
    final to = AppLocalizations.of(context).keypadFace('to');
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
                if (!without.contains(label))
                  key(Text(label == 'to' ? to : label,
                          style: const TextStyle(fontSize: 18)),
                      () => onKey(label == 'to' ? ' $to ' : insert), label),
              if (onLibrary case final VoidCallback open)
                key(
                    Icon(Icons.functions,
                        size: 20,
                        semanticLabel:
                            AppLocalizations.of(context).libraryTitle),
                    open,
                    'library'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Has a [MathKeyRow] below [child] on a touch device while a text field in
/// it is edited. The keys go to that field as if they were typed.
class MathKeys extends StatefulWidget {
  const MathKeys({super.key, required this.child, this.equation = false})
      : dialog = false;

  /// Around a dialog. A dialog keeps itself above the keyboard; here it has to
  /// be above the keys, and these above the keyboard.
  const MathKeys.dialog({super.key, required this.child, this.equation = true})
      : dialog = true;

  final Widget child;

  /// Whether `=` can be part of the input.
  final bool equation;
  final bool dialog;

  @override
  State<MathKeys> createState() => _MathKeysState();
}

class _MathKeysState extends State<MathKeys> {
  bool _editing = false, _waiting = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_focusMoved);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_focusMoved);
    super.dispose();
  }

  /// The focus can move while the page is built, when the field with the focus
  /// may be on its way to another place. So looks for it after that.
  void _focusMoved() {
    if (_waiting || typesOnKeyboard) return;
    _waiting = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _waiting = false;
        if (!mounted) return;
        final editing = _edited() != null;
        if (editing != _editing) setState(() => _editing = editing);
      })
      ..scheduleFrame();
  }

  /// The field on this page that has the focus.
  EditableTextState? _edited() {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null || !focused.mounted) return null;
    final field = focused.findAncestorStateOfType<EditableTextState>();
    if (field == null) return null;
    var inside = false;
    field.context.visitAncestorElements((element) {
      inside = element == context;
      return !inside;
    });
    return inside ? field : null;
  }

  void _type(String key) {
    final field = _edited();
    field?.userUpdateTextEditingValue(
        MathKeyRow.apply(field.textEditingValue, key),
        SelectionChangedCause.keyboard);
  }

  @override
  Widget build(BuildContext context) {
    if (typesOnKeyboard) return widget.child;
    final page = Column(children: [
      Expanded(child: widget.child),
      if (_editing)
        MathKeyRow(
            without: {':', 'to', '%', if (!widget.equation) '='},
            onKey: _type),
    ]);
    if (!widget.dialog) return page;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: MediaQuery.removeViewInsets(
          context: context, removeBottom: true, child: page),
    );
  }
}
