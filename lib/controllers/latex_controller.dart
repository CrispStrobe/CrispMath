// lib/controllers/latex_controller.dart
// A custom controller to manage the state of the LaTeX input field.
// This version is "structure-aware" for better editing of math expressions.

import 'package:flutter/material.dart';

import '../utils/expression_editing.dart';

class LatexController extends ChangeNotifier {
  String _text = '';
  TextSelection _selection = const TextSelection.collapsed(offset: 0);

  String get text => _text;
  TextSelection get selection => _selection;

  String get textWithCursor {
    if (_selection.isCollapsed) {
      final offset = _selection.baseOffset.clamp(0, _text.length);
      return '${_text.substring(0, offset)}|${_text.substring(offset)}';
    }
    return _text;
  }

  /// Update from a native text editor, preserving its selection for keypad edits.
  void setEditingValue(TextEditingValue value) {
    final start = value.selection.baseOffset.clamp(0, value.text.length);
    final end = value.selection.extentOffset.clamp(0, value.text.length);
    final selection = TextSelection(baseOffset: start, extentOffset: end);
    if (_text == value.text && _selection == selection) return;
    _text = value.text;
    _selection = selection;
    notifyListeners();
  }

  /// The input is edited as text: what keys and dialogs insert as LaTeX
  /// arrives as `sin()` rather than `\sin()`.
  bool plainText = false;

  /// Turns LaTeX that is already there into text.
  void toPlainText() {
    if (!_text.contains(r'\') && !_text.contains('^{')) return;
    final plain = plainInsertion(_text, _text.length);
    setEditingValue(TextEditingValue(
        text: plain.text,
        selection: TextSelection.collapsed(offset: plain.text.length)));
  }

  /// Deletes the selection or the visible unit after the cursor.
  void delete() {
    if (!_selection.isValid) return;
    if (!_selection.isCollapsed) return insert('');
    final offset = _selection.baseOffset.clamp(0, _text.length);
    if (offset == _text.length) return;
    _text = _text.replaceRange(
        offset, offset + _commandWidthAfter(offset), '');
    notifyListeners();
  }

  void moveToStart() => _moveTo(0);
  void moveToEnd() => _moveTo(_text.length);
  void _moveTo(int offset) => setEditingValue(TextEditingValue(
      text: _text, selection: TextSelection.collapsed(offset: offset)));

  /// Inserts text and optionally positions the cursor relative to the end of the insertion.
  void insert(String textToInsert, {int? cursorOffsetFromEnd}) {
    if (!_selection.isValid) return;
    if (plainText) {
      final plain = plainInsertion(
          textToInsert, textToInsert.length + (cursorOffsetFromEnd ?? 0));
      textToInsert = plain.text;
      cursorOffsetFromEnd = plain.offset - plain.text.length;
    } else if (textToInsert == ' ') {
      _leaveExponent();
    }

    final start = _selection.start.clamp(0, _text.length);
    final end = _selection.end.clamp(0, _text.length);
    final insertionLength = textToInsert.length;

    _text = _text.replaceRange(start, end, textToInsert);

    // Position cursor: either at the end of insertion or at a custom offset.
    int newOffset = start + insertionLength;
    if (cursorOffsetFromEnd != null) {
      newOffset = (start + insertionLength + cursorOffsetFromEnd)
          .clamp(0, _text.length);
    }

    _selection = TextSelection.collapsed(offset: newOffset);
    notifyListeners();
  }

  /// A space ends an exponent: `x^2 + 1`, `5 m^2 to cm^2`.
  void _leaveExponent() {
    final at = _selection.baseOffset;
    if (!_selection.isCollapsed || at < 1 || at >= _text.length) return;
    if (_text[at] != '}') return;
    var depth = 0;
    for (var i = at - 1; i >= 0; i--) {
      if (_text[i] == '}') depth++;
      if (_text[i] != '{' || depth-- > 0) continue;
      // `x^{2+ }` still waits for a number.
      if (i > 0 &&
          _text[i - 1] == '^' &&
          RegExp(r'[\w)}\]!]$').hasMatch(_text.substring(i + 1, at))) {
        _selection = TextSelection.collapsed(offset: at + 1);
      }
      return;
    }
  }

  /// A "smarter" backspace that can delete matched pairs or function blocks.
  void backspace() {
    if (!_selection.isValid || _text.isEmpty) return;

    if (_selection.isCollapsed) {
      if (_selection.baseOffset > 0) {
        final offset = _selection.baseOffset;
        final charBefore = _text[offset - 1];

        // Smart delete for bracket pairs
        const pairs = {'}': '{', ')': '(', ']': '['};
        if (pairs.containsKey(charBefore) && offset >= 2) {
          final openBracket = pairs[charBefore];

          // Check if text ends with `\func{}`
          final funcPattern = RegExp(r'(\\\w+)\{$');
          final match = funcPattern.firstMatch(_text.substring(0, offset - 1));

          if (match != null) {
            // Delete the entire function block, e.g., \sqrt{}
            final funcName = match.group(1)!;
            final deleteStart = offset - funcName.length - 2;
            if (deleteStart >= 0) {
              _text = _text.substring(0, deleteStart) + _text.substring(offset);
              _selection = TextSelection.collapsed(offset: deleteStart);
            }
          } else if (offset >= 2 && _text[offset - 2] == openBracket) {
            // Just delete the bracket pair, e.g., {}
            _text = _text.substring(0, offset - 2) + _text.substring(offset);
            _selection = TextSelection.collapsed(offset: offset - 2);
          } else {
            // Standard single character delete
            _text = _text.substring(0, offset - 1) + _text.substring(offset);
            _selection = TextSelection.collapsed(offset: offset - 1);
          }
        } else {
          // A LaTeX command (`\cdot `, `\pi`) renders as one symbol, so
          // delete it as one unit instead of leaving `\cdo` behind.
          final width = _commandWidthBefore(offset);
          _text = _text.substring(0, offset - width) + _text.substring(offset);
          _selection = TextSelection.collapsed(offset: offset - width);
        }
      }
    } else {
      // If there's a selection, backspace deletes the selection
      insert('');
    }
    notifyListeners();
  }

  void clear() {
    _text = '';
    _selection = const TextSelection.collapsed(offset: 0);
    notifyListeners();
  }

  static final _commandAtEnd = RegExp(r'\\[A-Za-z]+ ?$');
  static final _commandAtStart = RegExp(r'^\\[A-Za-z]+ ?');

  /// Width of the unit ending at [offset]: a whole LaTeX command such as
  /// `\cdot ` (with its separating space), otherwise one character.
  int _commandWidthBefore(int offset) {
    final m = _commandAtEnd.firstMatch(_text.substring(0, offset));
    return m == null ? 1 : offset - m.start;
  }

  int _commandWidthAfter(int offset) {
    final m = _commandAtStart.firstMatch(_text.substring(offset));
    return m == null ? 1 : m.end;
  }

  /// Moves by [amount] visible units; a LaTeX command counts as one.
  void moveCursor(int amount) {
    var newOffset = _selection.baseOffset.clamp(0, _text.length);
    for (var i = 0; i < amount.abs(); i++) {
      if (amount < 0 && newOffset > 0) {
        newOffset -= _commandWidthBefore(newOffset);
      } else if (amount > 0 && newOffset < _text.length) {
        newOffset += _commandWidthAfter(newOffset);
      } else {
        break;
      }
    }
    if (_selection.baseOffset != newOffset) {
      _selection = TextSelection.collapsed(offset: newOffset);
      notifyListeners();
    }
  }
}
