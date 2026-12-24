// lib/widgets/menu_keys.dart
//
// In a browser Flutter scrolls with the arrow keys, also in an open menu,
// where they should move through the entries as they do everywhere else.

import 'package:flutter/material.dart';

class MenuArrowKeys extends ScrollAction {
  static bool _inMenu(BuildContext? context) {
    if (context == null || !context.mounted) return false;
    final route = ModalRoute.of(context);
    return route is PopupRoute &&
        route is! RawDialogRoute &&
        route is! ModalBottomSheetRoute;
  }

  @override
  bool isEnabled(ScrollIntent intent, [BuildContext? context]) =>
      _inMenu(context) || super.isEnabled(intent, context);

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) {
    if (!_inMenu(context)) return super.invoke(intent, context);
    FocusManager.instance.primaryFocus?.focusInDirection(switch (
        intent.direction) {
      AxisDirection.up => TraversalDirection.up,
      AxisDirection.down => TraversalDirection.down,
      AxisDirection.left => TraversalDirection.left,
      AxisDirection.right => TraversalDirection.right,
    });
  }
}
