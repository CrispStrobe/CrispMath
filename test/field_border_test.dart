// One look for the text fields of every page.

import 'package:crisp_math/widgets/field_border.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the name stands inside, colours tell what is going on', (tester) async {
    Future<InputBorder> border({String? error, bool named = true}) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextField(
              decoration: InputDecoration(
                labelText: named ? 'Equation' : null,
                errorText: error,
                filled: true,
                border: fieldBorder(context, named: named),
                contentPadding: fieldPadding,
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return WidgetStateProperty.resolveAs<InputBorder>(
          tester.widget<InputDecorator>(find.byType(InputDecorator)).decoration.border!, {
        if (error != null) WidgetState.error,
        if (tester.widget<InputDecorator>(find.byType(InputDecorator)).isFocused) WidgetState.focused,
      });
    }

    ColorScheme scheme() => Theme.of(tester.element(find.byType(TextField))).colorScheme;
    final calm = await border();
    expect(calm.isOutline, isFalse);
    expect(calm.borderSide.color, scheme().outlineVariant);

    await tester.enterText(find.byType(TextField), 'x = 1');
    await tester.pumpAndSettle();
    final box = tester.getRect(find.byType(TextField));
    final name = tester.getRect(find.text('Equation'));
    expect(name.top, greaterThan(box.top + 2));
    expect(name.bottom, lessThanOrEqualTo(tester.getRect(find.byType(EditableText)).top + 1));

    final typed = await border();
    expect(typed.borderSide.color, scheme().primary);
    expect(typed.borderSide.width, 2);
    expect((await border(error: 'no')).borderSide.color, scheme().error);
    expect((await border(named: false)).isOutline, isTrue);
  });
}
