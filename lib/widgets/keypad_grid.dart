// lib/widgets/keypad_grid.dart:

import 'package:flutter/material.dart';

import '../engine/calc/calc_functions.dart' show calcFunctions;
import '../engine/function_reference.dart';
import '../localization/app_localizations.dart';
import '../localization/calc_library_texts.dart';
import 'calculator_button.dart';
import 'help_target.dart';

/// Hover / long-press delay for keypad and keypad-tab tooltips.
const Duration kKeypadTooltipWait = Duration(milliseconds: 500);

/// Physical-keyboard equivalents shown in keypad tooltips.
const Map<String, String> _keypadShortcuts = {'C': 'Esc'};

final Map<String, FunctionRef> _functionRefsById = {
  for (final ref in FunctionReferences.all) ref.id: ref,
};

/// Tooltip text for a keypad key: what it does (the localized
/// [FunctionRef] description when [refId] has a catalog entry, otherwise
/// [AppLocalizations.keypadKeyHint]), the signature and first example,
/// and the keyboard shortcut if there is one. Null for keys with nothing
/// useful to say (digits).
String? keypadTooltipMessage(BuildContext context, String key, String? refId) {
  final t = AppLocalizations.of(context);
  final lines = <String>[];
  final ref = refId == null ? null : _functionRefsById[refId];
  if (ref != null) {
    lines.add(_firstSentence(
        t.functionRefDescription(ref.id) ?? ref.shortDescription));
    lines.add(ref.signature);
    if (ref.examples.isNotEmpty) {
      final example = ref.examples.first;
      final shown = example.expected.isEmpty || example.expected.length > 40
          ? example.input
          : '${example.input} = ${example.expected}';
      if (shown != ref.signature) lines.add(t.keypadTooltipExample(shown));
    }
  } else {
    final hint = t.keypadKeyHint(key);
    final function = hint == null ? calcFunctions[key] : null;
    if (hint != null) {
      lines.add(hint);
    } else if (function != null) {
      lines
        ..add(_firstSentence(libraryText(context, function.description)))
        ..add(function.signature)
        ..add(t.keypadTooltipExample(
            '${function.example} = ${function.expected}'));
    }
  }
  final shortcut = _keypadShortcuts[key];
  if (shortcut != null) lines.add(t.keypadTooltipShortcut(shortcut));
  return lines.isEmpty ? null : lines.join('\n');
}

/// First sentence of a catalog description, without Markdown backticks.
String _firstSentence(String text) {
  final plain = text.replaceAll('`', '').trim();
  final end = plain.indexOf('. ');
  return end < 0 ? plain : plain.substring(0, end + 1);
}

/// A widget that arranges calculator buttons in a responsive grid.
///
/// Round 102 (P6): when [helpRefIdFor] AND [onHelpTap] are both
/// supplied, every button is wrapped in a [HelpTarget]. While help
/// mode is on, tapping a button whose `helpRefIdFor(text)` returns a
/// non-null id calls `onHelpTap(id)` instead of the normal press
/// handler. Buttons without a matching id still render the
/// help-mode outline but stay functional on tap.
class KeypadGrid extends StatefulWidget {
  final List<String> buttons;
  final void Function(String) onButtonPressed;

  /// Round 102: per-button glyph→FunctionRef-id resolver. Returns
  /// `null` for buttons without a catalogued help entry.
  final String? Function(String buttonText)? helpRefIdFor;

  /// Round 102: invoked with the resolved FunctionRef id when a
  /// button is tapped in help mode.
  final void Function(String refId)? onHelpTap;

  /// Keys per row. A null value means 4, or more when there are many keys and
  /// room for them.
  final int? columns;

  /// Headings over the keys: how many of [buttons] follow each. Without them
  /// all keys are one block.
  final List<({String title, int keys})> groups;

  /// Whether fewer than five rows take the height of five.
  final bool fill;

  const KeypadGrid({
    super.key,
    required this.buttons,
    this.groups = const [],
    this.fill = false,
    required this.onButtonPressed,
    this.helpRefIdFor,
    this.onHelpTap,
    this.columns,
  });

  @override
  State<KeypadGrid> createState() => _KeypadGridState();
}

class _KeypadGridState extends State<KeypadGrid> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Up to five rows fill the available space. More rows scroll, and the last
    // visible one is cut in half to show that there are more.
    final buttons = widget.buttons;
    final helpRefIdFor = widget.helpRefIdFor;
    final onHelpTap = widget.onHelpTap;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Scale spacing and padding down when the available area is tight
        // (e.g. graphing screen where the keypad shares space with the plot).
        final compact = constraints.maxHeight < 280;
        final columns = widget.columns ??
            (buttons.length <= 20
                ? 4
                : (constraints.maxWidth / 110).floor().clamp(4, 10));
        final narrow = constraints.maxWidth < columns * 90;
        final double crossAxisSpacing = compact || narrow ? 5 : 8;
        final double mainAxisSpacing = compact ? 5 : 8;
        final double pad = compact ? 4 : 12;
        final double sidePad = narrow ? 4 : 12;

        final cellWidth = (constraints.maxWidth -
                sidePad * 2 -
                (columns - 1) * crossAxisSpacing) /
            columns;
        final rows = (buttons.length / columns).ceil();
        final scrolls = rows > 5 || widget.groups.isNotEmpty;
        final fitted = scrolls
            ? (constraints.maxHeight - pad - 4 * mainAxisSpacing) / 4.5
            : widget.fill
                ? (constraints.maxHeight -
                        pad * 2 -
                        (rows - 1) * mainAxisSpacing) /
                    rows
                : (constraints.maxHeight - pad * 2 - 4 * mainAxisSpacing) / 5;
        final cellHeight = fitted.isFinite && fitted > 1 ? fitted : 1.0;

        final layout = SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          crossAxisSpacing: crossAxisSpacing,
          mainAxisSpacing: mainAxisSpacing,
          mainAxisExtent: cellHeight,
        );
        Widget key(BuildContext context, int index) {
          final buttonText = buttons[index];
          final refId = helpRefIdFor?.call(buttonText);
          Widget button = CalculatorButton(
            text: buttonText,
            compact: cellWidth < 70,
            onPressed: () =>
                widget.onButtonPressed(CalculatorButton.typed(buttonText)),
          );
          final tooltip = keypadTooltipMessage(context, buttonText, refId);
          if (tooltip != null) {
            // The button already carries a spoken Semantics label; keep
            // the tooltip visual-only so screen readers and semantics
            // finders see the same node as before.
            button = Tooltip(
              message: tooltip,
              waitDuration: kKeypadTooltipWait,
              excludeFromSemantics: true,
              child: button,
            );
          }
          if (helpRefIdFor == null || onHelpTap == null) return button;
          return HelpTarget(
            padding: EdgeInsets.zero,
            borderRadius: const Radius.circular(10),
            onHelpTap: refId == null ? null : () => onHelpTap(refId),
            child: button,
          );
        }

        final Widget grid;
        if (widget.groups.isEmpty) {
          grid = GridView.builder(
            controller: _scroll,
            padding: EdgeInsets.symmetric(horizontal: sidePad, vertical: pad),
            physics: scrolls ? null : const NeverScrollableScrollPhysics(),
            gridDelegate: layout,
            itemCount: buttons.length,
            itemBuilder: key,
          );
        } else {
          final theme = Theme.of(context);
          final slivers = <Widget>[];
          var first = 0;
          for (final group in widget.groups) {
            final from = first;
            slivers
              ..add(SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                      sidePad + 4, from == 0 ? pad : pad + 8, sidePad, 6),
                  child: Semantics(
                    header: true,
                    child: Text(group.title,
                        style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ),
                ),
              ))
              ..add(SliverPadding(
                padding: EdgeInsets.symmetric(horizontal: sidePad),
                sliver: SliverGrid.builder(
                  gridDelegate: layout,
                  itemCount: group.keys,
                  itemBuilder: (context, i) => key(context, from + i),
                ),
              ));
            first += group.keys;
          }
          grid = CustomScrollView(controller: _scroll, slivers: [
            ...slivers,
            SliverPadding(padding: EdgeInsets.only(bottom: pad)),
          ]);
        }
        return scrolls
            ? Scrollbar(
                controller: _scroll, thumbVisibility: true, child: grid)
            : grid;
      },
    );
  }
}
