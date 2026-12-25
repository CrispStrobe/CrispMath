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
    await tester.tap(find.text('Graphing').first);
    await tester.pumpAndSettle();
  }

  Future<void> edit(WidgetTester tester, int slot) async {
    final dot = find.byKey(ValueKey('graph-visible-$slot'));
    await tester.tapAt(tester.getTopRight(dot) + const Offset(12, 20));
    await tester.pumpAndSettle();
  }

  final field = find.descendant(
      of: find.byType(FunctionTextField), matching: find.byType(TextField));
  String typed(WidgetTester tester) =>
      tester.widget<TextField>(field).controller!.text;

  testWidgets('a phone has keys to type and to change a function',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    expect(find.byKey(const ValueKey('graph-visible-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('graph-visible-1')), findsNothing);
    await edit(tester, 0);
    expect(find.byType(CalculatorKeypad), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit4, character: '4');
    await tester.pump();
    await tester.tap(find.byTooltip('Plot'));
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions[0], 'sin(x)4');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'looking at a linked function keeps the link, changing it does not',
      (tester) async {
    await open(tester, linked: true);
    await edit(tester, 2);
    expect(typed(tester), 'x^2-2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(typed(tester), isEmpty);
    expect(AppState().graphLinks, contains(2));

    await edit(tester, 2);
    await tester.enterText(field, 'x^2-21');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(AppState().graphLinks, isNot(contains(2)));
    expect(AppState().graphFunctions[2], 'x^2-21');
  }, variant: computer);

  testWidgets('the keyboard stays with the input', (tester) async {
    await open(tester);
    Future<void> type(String text) async {
      // Without `enterText`, which would connect the field itself.
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText(text);
      await tester.pump();
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await edit(tester, 0);
    await type('cos(x)');
    expect(AppState().graphFunctions[0], 'cos(x)');
    AppState().clearAllFunctions();
    await tester.pumpAndSettle();
    // The examples of the empty list go away with the first function.
    await type('x+1');
    await type('x+2');
    expect(AppState().graphFunctions.take(3), ['x+1', 'x+2', '']);
    // From beside the graph to below it.
    tester.view.physicalSize = const Size(600, 900) * tester.view.devicePixelRatio;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    await type('x+3');
    expect(AppState().graphFunctions[2], 'x+3');
  }, variant: computer);

  testWidgets('a function typed halfway is there after another tab',
      (tester) async {
    await open(tester);
    await tester.enterText(field, 'x^3/');
    await tester.tap(find.text('Settings').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Graphing').first);
    await tester.pumpAndSettle();
    expect(typed(tester), 'x^3/');
  }, variant: computer);

  testWidgets('a function is typed as text below the graph', (tester) async {
    await open(tester);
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
