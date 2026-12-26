// lib/widgets/calc_suggestions.dart
//
// Suggestions while typing, shared by the calculator and the notepad: a list
// of names that continue the word at the cursor, of units that fit after
// `5 km to`, and, inside a call, the arguments of the function.
//
// Tab or a tap accepts the first suggestion and the arrows choose another
// one. Enter accepts only a suggestion chosen with the arrows, so that it
// keeps meaning "calculate" and "next line".

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/calc/calc_completion.dart';
import '../engine/calc/calc_evaluator.dart';
import '../localization/app_localizations.dart';
import '../localization/calc_library_texts.dart';

/// [value] with [snippet] at its cursor or in place of its selection. `|`
/// marks where the cursor goes; words are kept apart by a space.
TextEditingValue insertSnippet(TextEditingValue value, String snippet) {
  final length = value.text.length;
  final selection = value.selection;
  final valid = selection.isValid && selection.end <= length;
  final before = value.text.substring(0, valid ? selection.start : length);
  final after = value.text.substring(valid ? selection.end : length);
  final word = RegExp(r'[\p{L}\p{N}_°)\]]', unicode: true);
  var text = snippet;
  if (before.isEmpty || before.endsWith(' ')) {
    text = text.trimLeft();
  } else if (word.hasMatch(before[before.length - 1]) &&
      RegExp(r'^[\p{L}\p{N}_°]', unicode: true).hasMatch(text)) {
    text = ' $text';
  }
  if (after.isNotEmpty &&
      word.hasMatch(after[0]) &&
      RegExp(r'[\p{L}\p{N}_°]$', unicode: true).hasMatch(text)) {
    text = '$text ';
  }
  final at = text.contains('|') ? text.indexOf('|') : text.length;
  return TextEditingValue(
    text: '$before${text.replaceFirst('|', '')}$after',
    selection: TextSelection.collapsed(offset: before.length + at),
  );
}

/// Lets a screen that receives the keys itself offer them to the open list.
class SuggestionKeys {
  _CalcSuggestionsState? _state;

  /// Whether the list used [event].
  bool handle(KeyEvent event) =>
      _state?._onKey(event) == KeyEventResult.handled;

  /// Makes an edit the user did not type and that needs no suggestions.
  void quietly(VoidCallback edit) {
    final state = _state;
    if (state == null) return edit();
    state._quiet = true;
    edit();
    state._quiet = false;
    state._close();
  }
}

class CalcSuggestions extends StatefulWidget {
  const CalcSuggestions({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.child,
    this.scopeNames = const {},
    this.scope,
    this.prepare,
    this.onAccepted,
    this.above = false,
    this.fromRight = false,
    this.keys,
  });

  final TextEditingController controller;

  /// The list shows only while this node has focus.
  final FocusNode focusNode;
  final Widget child;

  /// Names defined elsewhere, such as in earlier notepad lines.
  final Set<String> scopeNames;

  /// Variables, functions and settings for reading what precedes `to`.
  final CalcScope Function()? scope;

  /// Applied to what precedes `to`, e.g. to replace `Ans`.
  final String Function(String source)? prepare;

  /// The new text after a suggestion was accepted; a [TextField] reports
  /// only what the user typed to its own `onChanged`.
  final ValueChanged<String>? onAccepted;

  /// Open upwards.
  final bool above;

  /// Below or above the right end of the field, for text that is written there.
  final bool fromRight;
  final SuggestionKeys? keys;

  @override
  State<CalcSuggestions> createState() => _CalcSuggestionsState();
}

class _CalcSuggestionsState extends State<CalcSuggestions> {
  final FocusNode _keyboardFocusNode = FocusNode(skipTraversal: true);
  final LayerLink _link = LayerLink();
  OverlayEntry? _entry;
  CompletionList? _list;
  ({String before, String argument, String after})? _call;

  /// Chosen with the arrow keys; null until then.
  int? _chosen;
  TextEditingValue _last = TextEditingValue.empty;
  bool _quiet = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onEdit);
    widget.focusNode.addListener(_onFocus);
    widget.keys?._state = this;
    _last = widget.controller.value;
  }

  @override
  void didUpdateWidget(CalcSuggestions old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onEdit);
      widget.controller.addListener(_onEdit);
      _last = widget.controller.value;
    }
    if (old.focusNode != widget.focusNode) {
      old.focusNode.removeListener(_onFocus);
      widget.focusNode.addListener(_onFocus);
    }
    if (old.keys != widget.keys) {
      if (old.keys?._state == this) old.keys!._state = null;
      widget.keys?._state = this;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onEdit);
    widget.focusNode.removeListener(_onFocus);
    if (widget.keys?._state == this) widget.keys!._state = null;
    _close();
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (!widget.focusNode.hasFocus) _close();
  }

  void _onEdit() {
    final value = widget.controller.value;
    final moved = value.text == _last.text;
    if (moved && value.selection == _last.selection) return;
    _last = value;
    final cursor = value.selection;
    if (_quiet || !widget.focusNode.hasFocus || !cursor.isValid || !cursor.isCollapsed) {
      _close();
      return;
    }
    // Moving the cursor explains a call but proposes no edit.
    _list = moved
        ? null
        : completeCalc(value.text, cursor.start,
            names: widget.scopeNames,
            scope: widget.scope?.call() ?? const CalcScope(),
            prepare: widget.prepare);
    // Below a notepad line the list covers the next one, where a click would
    // turn a finished `bar` into `barye`.
    if (!widget.above && (_list?.finished ?? false)) _list = null;
    _call = _list == null ? callAt(value.text, cursor.start) : null;
    _chosen = null;
    if (_list == null && _call == null) {
      _close();
    } else if (_entry != null) {
      _entry!.markNeedsBuild();
    } else {
      _entry = OverlayEntry(builder: _popup);
      Overlay.of(context).insert(_entry!);
    }
  }

  void _close() {
    _entry?.remove();
    _entry?.dispose();
    _entry = null;
    _list = null;
    _call = null;
    _chosen = null;
  }

  void _accept(Completion c) {
    final value = widget.controller.value;
    final start = _list!.start;
    final after = value.text.substring(value.selection.start);
    // Brackets that are already there are not typed again.
    final insert = after.startsWith('(') && c.insert.endsWith('(|)')
        ? c.insert.substring(0, c.insert.length - 3)
        : c.insert;
    final text = insert.replaceFirst('|', '');
    final at = insert.contains('|') ? insert.indexOf('|') : text.length;
    _close();
    widget.controller.value = TextEditingValue(
      text: '${value.text.substring(0, start)}$text$after',
      selection: TextSelection.collapsed(offset: start + at),
    );
    // What was accepted is complete; only the arguments are still open.
    if (_list != null) {
      _list = null;
      _call = callAt(widget.controller.text, start + at);
      _call == null ? _close() : _entry?.markNeedsBuild();
    }
    widget.onAccepted?.call(widget.controller.text);
  }

  KeyEventResult _onKey(KeyEvent event) {
    final list = _list;
    if (list == null || event is KeyUpEvent) return KeyEventResult.ignored;
    final last = list.items.length - 1;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.tab
          when !HardwareKeyboard.instance.isShiftPressed:
        _accept(list.items[_chosen ?? 0]);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter:
        final chosen = _chosen;
        if (chosen == null) {
          _close();
          return KeyEventResult.ignored;
        }
        _accept(list.items[chosen]);
      // The list opens towards the arrow that enters it.
      case LogicalKeyboardKey.arrowDown when _chosen != null || !widget.above:
        _choose(_chosen == null ? 0 : (_chosen! + 1).clamp(0, last));
      case LogicalKeyboardKey.arrowUp when _chosen != null || widget.above:
        _choose(_chosen == null ? 0 : (_chosen! - 1).clamp(0, last));
      case LogicalKeyboardKey.escape:
        _close();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _choose(int index) {
    _chosen = index;
    _entry?.markNeedsBuild();
  }

  Widget _popup(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final width = (screen.width - 32).clamp(160.0, 420.0);
    // Never past the top of the screen, where the first entries would be lost.
    final field = this.context.findRenderObject();
    final room = widget.above && field is RenderBox && field.hasSize
        ? field.localToGlobal(Offset.zero).dy -
            MediaQuery.paddingOf(context).top -
            8
        : 220.0;
    return Positioned(
      left: 0,
      top: 0,
      child: CompositedTransformFollower(
        link: _link,
        showWhenUnlinked: false,
        targetAnchor:
            Alignment(widget.fromRight ? 1 : -1, widget.above ? -1 : 1),
        followerAnchor:
            Alignment(widget.fromRight ? 1 : -1, widget.above ? 1 : -1),
        // Part of the text field, so that a click does not take its focus.
        child: TextFieldTapRegion(
          child: Material(
            elevation: 4,
            clipBehavior: Clip.antiAlias,
            borderRadius: BorderRadius.circular(8),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: room.clamp(80.0, 220.0), maxWidth: width),
              child: _list == null
                  ? IgnorePointer(child: _arguments(context))
                  : ListView.builder(
                      key: const ValueKey('calc-suggestions'),
                      padding: EdgeInsets.zero,
                      shrinkWrap: true,
                      itemCount: _list!.items.length,
                      itemBuilder: _row,
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _arguments(BuildContext context) {
    final call = _call;
    if (call == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('calc-arguments'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Text.rich(
        TextSpan(children: [
          TextSpan(text: call.before),
          TextSpan(
              text: call.argument,
              style: TextStyle(
                  fontWeight: FontWeight.bold, color: scheme.primary)),
          TextSpan(text: call.after),
        ]),
        style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
      ),
    );
  }

  Widget _row(BuildContext context, int index) {
    final item = _list!.items[index];
    final scheme = Theme.of(context).colorScheme;
    final muted = TextStyle(fontSize: 11, color: scheme.onSurfaceVariant);
    final detail = item.detail.isEmpty || item.detail == item.label
        ? ''
        : libraryText(context, item.detail);
    final tab = index == (_chosen ?? 0) &&
        const {TargetPlatform.linux, TargetPlatform.macOS, TargetPlatform.windows}
            .contains(defaultTargetPlatform);
    return InkWell(
      canRequestFocus: false,
      onTap: () => _accept(item),
      child: Container(
        color:
            index == _chosen ? scheme.primary.withValues(alpha: 0.12) : null,
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            _icon(item.kind, context),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.label,
                      style: const TextStyle(
                          fontFamily: 'monospace', fontSize: 13)),
                  if (detail.isNotEmpty)
                    Text(detail,
                        style: muted,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
            if (tab) Text('Tab', style: muted),
          ],
        ),
      ),
    );
  }

  Widget _icon(CompletionKind kind, BuildContext context) {
    final t = AppLocalizations.of(context);
    final (icon, label) = switch (kind) {
      CompletionKind.variable => (Icons.abc, t.notepadKindVariable),
      CompletionKind.function => (Icons.functions, t.notepadKindFunction),
      CompletionKind.constant => (Icons.looks_one, t.notepadKindConstant),
      CompletionKind.unit => (Icons.straighten, t.libraryUnits),
      CompletionKind.format => (Icons.swap_horiz, t.resultFormats),
    };
    return Icon(icon,
        size: 16,
        color: Theme.of(context).colorScheme.primary,
        semanticLabel: label);
  }

  @override
  Widget build(BuildContext context) => CompositedTransformTarget(
        link: _link,
        child: Focus(
          focusNode: _keyboardFocusNode,
          // Keys the list acts on are reported as handled, so accepting a
          // suggestion does not also insert a line break or start a row.
          onKeyEvent: (_, event) => _onKey(event),
          child: widget.child,
        ),
      );
}
