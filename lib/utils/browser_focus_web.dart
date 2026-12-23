// lib/utils/browser_focus_web.dart
//
// The browser side of browser_focus.dart.

import 'dart:js_interop';

import 'package:web/web.dart' as web;

void Function() keepBrowserFocus(bool Function() active) {
  void onMouseDown(web.MouseEvent event) {
    final path = event.composedPath().toDart;
    if (path.isEmpty) return;
    final target = path.first;
    if (!target.instanceOfString('Element')) return;
    // Text fields take the focus themselves; other elements get it from
    // Flutter if it moves there.
    final name = (target as web.Element).tagName.toLowerCase();
    if (name.startsWith('flt-semantics') && active()) event.preventDefault();
  }

  final listener = onMouseDown.toJS;
  web.document.addEventListener('mousedown', listener, true.toJS);
  return () =>
      web.document.removeEventListener('mousedown', listener, true.toJS);
}

bool browserTypesText() {
  var element = web.document.activeElement;
  while (element?.shadowRoot?.activeElement != null) {
    element = element!.shadowRoot!.activeElement;
  }
  return const {'input', 'textarea'}.contains(element?.tagName.toLowerCase());
}
