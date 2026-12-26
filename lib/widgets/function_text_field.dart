// lib/widgets/function_text_field.dart
//
// Types a function of x as text on a computer, with everything a text field
// can do. Touch devices have the math field and its keypad instead.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controllers/latex_controller.dart';
import '../utils/expression_editing.dart';
import '../utils/keyboard_input_handler.dart';

class FunctionTextField extends StatefulWidget {
  const FunctionTextField(
      {super.key,
      required this.controller,
      required this.focusNode,
      required this.onSubmitted,
      this.hint = '',
      this.wraps = true});

  final LatexController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmitted;

  /// Shown while the field is empty.
  final String hint;

  /// Whether a bracket goes around what is selected, or takes its place.
  final bool wraps;

  /// Uses a key that arrives while the screen has the keyboard and not the
  /// field. Consumed, or a browser would type it into the field once more.
  static KeyEventResult type(KeyEvent event, LatexController controller,
      FocusNode field, VoidCallback onSubmitted) {
    if (field.hasFocus) return KeyEventResult.ignored;
    final used = KeyboardInputHandler.handleKeyboardInput(
        event,
        controller.insert,
        controller.backspace,
        controller.clear,
        onSubmitted,
        controller.moveCursor,
        multiplicationAsCdot: false,
        powerAsBraces: false);
    if (used && event.logicalKey != LogicalKeyboardKey.enter) {
      field.requestFocus();
    }
    return used ? KeyEventResult.handled : KeyEventResult.ignored;
  }

  @override
  State<FunctionTextField> createState() => _FunctionTextFieldState();
}

class _FunctionTextFieldState extends State<FunctionTextField> {
  final _editor = TextEditingController();
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    widget.controller.plainText = true;
    _fromController();
    widget.controller.addListener(_fromController);
    _editor.addListener(_toController);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_fromController);
    _editor.dispose();
    super.dispose();
  }

  void _fromController() {
    if (_syncing) return;
    _syncing = true;
    _editor.value = TextEditingValue(
        text: widget.controller.text, selection: widget.controller.selection);
    _syncing = false;
  }

  void _toController() {
    if (_syncing) return;
    _syncing = true;
    widget.controller.setEditingValue(_editor.value);
    _syncing = false;
  }

  @override
  Widget build(BuildContext context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) {
          if (event is! KeyDownEvent ||
              event.logicalKey != LogicalKeyboardKey.escape ||
              _editor.text.isEmpty) {
            return KeyEventResult.ignored;
          }
          widget.controller.clear();
          return KeyEventResult.handled;
        },
        child: TextField(
          controller: _editor,
          focusNode: widget.focusNode,
          style: const TextStyle(fontSize: 18),
          autocorrect: false,
          enableSuggestions: false,
          inputFormatters: [BracketFormatter(wraps: widget.wraps)],
          selectAllOnFocus: false,
          onTapOutside: (_) {},
          // As in the calculator: `done` would restart the input on the web.
          textInputAction: kIsWeb ? TextInputAction.none : TextInputAction.done,
          onEditingComplete: () {},
          onSubmitted: (_) => widget.onSubmitted(),
          decoration: InputDecoration.collapsed(
              hintText: widget.hint,
              hintStyle: TextStyle(
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.6))),
        ),
      );
}
