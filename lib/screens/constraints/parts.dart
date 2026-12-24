// lib/screens/constraints/parts.dart
//
// Small pieces shared by the constraint tabs.

part of '../constraints_screen.dart';

/// What a tab is for. Code between backticks is set as code.
class _Intro extends StatelessWidget {
  final String text;
  const _Intro(this.text);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final parts = text.split('`');
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isOdd
                ? TextStyle(
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface)
                : null,
          ),
      ]),
      style: Theme.of(context)
          .textTheme
          .bodyMedium
          ?.copyWith(color: scheme.onSurfaceVariant),
    );
  }
}

/// Behind results: one step from the page, as in the other modules.
BoxDecoration _panel(ColorScheme scheme) => BoxDecoration(
      color: scheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
    );

typedef _MenuEntry = ({IconData? icon, String label, VoidCallback onSelected});

Future<void> _openMenu(BuildContext context, List<_MenuEntry> entries) async {
  final button = context.findRenderObject()! as RenderBox;
  final overlay =
      Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  final area = button.localToGlobal(Offset(0, button.size.height + 4),
          ancestor: overlay) &
      Size(button.size.width, 0);
  final chosen = await showMenu<_MenuEntry>(
    context: context,
    position: RelativeRect.fromRect(area, Offset.zero & overlay.size),
    items: [
      for (final entry in entries)
        PopupMenuItem(
          value: entry,
          child: entry.icon == null
              ? Text(entry.label)
              : Row(children: [
                  Icon(entry.icon,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant),
                  const SizedBox(width: 12),
                  Flexible(child: Text(entry.label)),
                ]),
        ),
    ],
  );
  chosen?.onSelected();
}

/// Programs to start from.
class _ExamplesButton extends StatelessWidget {
  final List<_MenuEntry> examples;
  const _ExamplesButton(this.examples);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Tooltip(
      message: t.constraintsDslExamplesTooltip,
      excludeFromSemantics: true,
      child: Builder(
        builder: (context) => OutlinedButton.icon(
          onPressed: () => _openMenu(context, examples),
          icon: const Icon(Icons.menu_book_outlined, size: 18),
          label: Text(t.constraintsDslExamplesButton),
        ),
      ),
    );
  }
}

/// What is needed less often.
class _MoreButton extends StatelessWidget {
  final List<_MenuEntry> entries;
  const _MoreButton(this.entries);

  @override
  Widget build(BuildContext context) => Builder(
        builder: (context) => IconButton(
          key: const ValueKey('constraints-more'),
          tooltip: MaterialLocalizations.of(context).moreButtonTooltip,
          onPressed: () => _openMenu(context, entries),
          icon: const Icon(Icons.more_vert),
        ),
      );
}
