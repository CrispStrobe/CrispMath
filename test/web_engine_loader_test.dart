import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the engine loader unwinds the stack when a call throws', () {
    // web/symengine.js is generated. Emscripten's own ccall leaves the stack
    // as it was at the exception; a few hundred unreadable formulas, one graph
    // of `foo(x)`, then crashed the page. Put this back after regenerating.
    final loader = File('web/symengine.js').readAsStringSync();
    expect(
        loader,
        matches(RegExp(
            r'try\{ret=func\(\.\.\.cArgs\)\}catch\(e\)\{.*?stackRestore\(.*?throw e\}')));
  });
}
