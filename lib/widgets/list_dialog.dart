import 'package:flutter/material.dart';

import '../localization/app_localizations.dart';

/// A long list to choose from: a dialog, or on a phone the whole screen.
class ListDialog extends StatelessWidget {
  const ListDialog(
      {super.key,
      required this.title,
      required this.child,
      this.width = 560,
      this.actions = const []});

  final String title;
  final Widget child;
  final double width;

  /// Beside the button that closes it.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    void close() => Navigator.of(context).pop();
    // A phone, held upright or sideways
    if (MediaQuery.sizeOf(context).shortestSide < 600) {
      return Dialog.fullscreen(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
              child: Row(children: [
                Expanded(
                    child: Text(title,
                        style: Theme.of(context).textTheme.titleLarge)),
                IconButton(
                    onPressed: close,
                    tooltip: t.dialogClose,
                    icon: const Icon(Icons.close)),
              ]),
            ),
            Expanded(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: child)),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: OverflowBar(
                    alignment: MainAxisAlignment.end, children: actions),
              ),
          ]),
        ),
      );
    }
    return AlertDialog(
      title: Text(title),
      content: SizedBox(width: width, height: 480, child: child),
      actions: [
        ...actions,
        TextButton(onPressed: close, child: Text(t.dialogClose)),
      ],
    );
  }
}
