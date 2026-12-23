import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/linked_graph.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/widgets/calculator_keypad.dart';
import 'package:crisp_math/widgets/function_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final add = find.byKey(const ValueKey('add-function'));
  final done = find.byKey(const ValueKey('finish-function'));
  const computer =
      TargetPlatformVariant(<TargetPlatform>{TargetPlatform.linux});

  Future<void> open(WidgetTester tester, {bool linked = false}) async {
    SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
    final state = AppState();
    await state.load(force: true);
    state.clearAllFunctions();
    state.updateFunction(0, 'sin(x)');
    state.updateFunction(2, 'x^2-2');
    if (linked) {
      state.graphLinks[2] = const LinkedGraphSource('doc', 'line');
    }
    await tester.pumpWidget(const CrispMathApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Functions').first);
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key,
      [String? character]) async {
    await tester.sendKeyEvent(key, character: character);
    await tester.pump();
  }

  final field = find.descendant(
      of: find.byType(FunctionTextField), matching: find.byType(TextField));
  String typed(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!.text;

  testWidgets('only functions in use are listed, and keys only while editing',
      (tester) async {
    await open(tester);
    expect(find.text('Y1'), findsOneWidget);
    expect(find.text('Y2'), findsNothing);
    expect(find.text('Y3'), findsOneWidget);
    expect(find.byType(CalculatorKeypad), findsNothing);

    await tester.tap(add);
    await tester.pumpAndSettle();
    expect(find.text('Y2'), findsOneWidget);
    expect(find.byType(CalculatorKeypad), findsOneWidget);
    await press(tester, LogicalKeyboardKey.digit4, '4');
    await press(tester, LogicalKeyboardKey.digit2, '2');
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions[1], '4');
    expect(find.byType(CalculatorKeypad), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('typing starts a function and leaving the tab keeps it',
      (tester) async {
    await open(tester);
    expect(done, findsNothing);
    await press(tester, LogicalKeyboardKey.keyX, 'x');
    expect(done, findsOneWidget);
    expect(find.byType(CalculatorKeypad), findsNothing);
    expect(typed(tester), 'x');
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    await tester.enterText(field, 'x^3/4');
    await tester.tap(find.text('Graphing').first);
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions[1], 'x^3/4');
  }, variant: computer);

  testWidgets('an empty new function leaves no trace', (tester) async {
    await open(tester);
    await tester.tap(add);
    await tester.pumpAndSettle();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Y2'), findsNothing);
    expect(add, findsOneWidget);
  }, variant: computer);

  testWidgets(
      'looking at a linked function keeps the link, changing it does not',
      (tester) async {
    await open(tester, linked: true);
    final row = find.byKey(const ValueKey('function:2'));
    await tester.tap(find.text('Y3'));
    await tester.pumpAndSettle();
    expect(row, findsNothing);
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(AppState().graphLinks, contains(2));
    expect(AppState().graphFunctions[2], 'x^2-2');

    await tester.tap(find.text('Y3'));
    await tester.pumpAndSettle();
    await tester.enterText(field, 'x^2-21');
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(AppState().graphLinks, isNot(contains(2)));
    expect(AppState().graphFunctions[2], 'x^2-21');
  }, variant: computer);

  testWidgets('a function is typed as text below the graph', (tester) async {
    await open(tester);
    await tester.tap(find.text('Graphing').first);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    await tester.enterText(field, 'sqrt(x)+x^3/4');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(AppState().graphFunctions[1], 'sqrt(x)+x^3/4');
    expect(typed(tester), isEmpty);
    expect(find.byType(CalculatorKeypad), findsNothing);
    // The next one can be typed at once.
    await tester.enterText(field, '2x');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(AppState().graphFunctions[3], '2x');
    await tester.enterText(field, 'x+');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(typed(tester), isEmpty);
  }, variant: computer);
}
