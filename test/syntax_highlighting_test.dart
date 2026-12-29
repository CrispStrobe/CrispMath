// test/syntax_highlighting_test.dart
//
// Tests for the SyntaxHighlightingController's token pattern.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:crisp_math/widgets/syntax_highlighting_controller.dart';

void main() {
  group('SyntaxHighlightingController', () {
    test('can be constructed with empty text', () {
      final c = SyntaxHighlightingController(text: '');
      expect(c.text, '');
      c.dispose();
    });

    test('can be constructed with math text', () {
      final c = SyntaxHighlightingController(text: 'sin(x) + 42');
      expect(c.text, 'sin(x) + 42');
      c.dispose();
    });

    test('setting text works', () {
      final c = SyntaxHighlightingController();
      c.text = 'solve(x^2 - 1, x)';
      expect(c.text, 'solve(x^2 - 1, x)');
      c.dispose();
    });

    testWidgets('min after a number is a unit', (tester) async {
      late BuildContext context;
      await tester.pumpWidget(Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }));
      Set<Color?> coloursOf(String text, String word) {
        final c = SyntaxHighlightingController(text: text);
        addTearDown(c.dispose);
        final found = <Color?>{};
        c.buildTextSpan(context: context, withComposing: false).visitChildren((s) {
          if (s is TextSpan && s.text == word) found.add(s.style?.color);
          return true;
        });
        return found;
      }

      expect(coloursOf('min(3, 4)', 'min'), hasLength(1));
      expect(coloursOf('45 min', 'min'), isEmpty);
      expect(coloursOf('2 h in min', 'min'), isEmpty);
    });
  });
}
