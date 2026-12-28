// lib/widgets/one_line_paste.dart
//
// Pastes several lines into a field of one line, see [asOneLine]. A browser
// pastes by itself and puts spaces between them.

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/pasted_rows.dart';

/// Around a [TextField]: the shortcut that pastes
class OneLinePaste extends StatelessWidget {
  const OneLinePaste({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
        actions: {
          PasteTextIntent: CallbackAction<PasteTextIntent>(onInvoke: (intent) {
            final editor = primaryFocus?.context
                ?.findAncestorStateOfType<EditableTextState>();
            return editor == null ? null : _paste(editor, intent.cause);
          }),
        },
        child: child,
      );

  /// The menu of the field, whose entry for pasting does the same.
  static Widget menu(BuildContext context, EditableTextState editor) {
    // The menu that iOS draws may paste without asking.
    if (!kIsWeb && SystemContextMenu.isSupportedByField(editor)) {
      return SystemContextMenu.editableText(editableTextState: editor);
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editor.contextMenuAnchors,
      buttonItems: [
        for (final item in editor.contextMenuButtonItems)
          item.type == ContextMenuButtonType.paste
              ? item.copyWith(
                  onPressed: () =>
                      _paste(editor, SelectionChangedCause.toolbar))
              : item,
      ],
    );
  }

  static Future<void> _paste(
      EditableTextState editor, SelectionChangedCause cause) async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    if (text == null || !editor.mounted) return;
    if (!text.trim().contains(RegExp(r'[\r\n]'))) return editor.pasteText(cause);
    final value = editor.textEditingValue;
    final into = value.selection.isValid
        ? value.selection
        : TextSelection.collapsed(offset: value.text.length);
    editor
      ..userUpdateTextEditingValue(
          value.replaced(
              TextRange(start: into.start, end: into.end), asOneLine(text)),
          cause)
      ..hideToolbar();
  }
}
