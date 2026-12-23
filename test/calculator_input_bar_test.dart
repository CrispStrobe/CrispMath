// test/calculator_input_bar_test.dart
//
// The calculator input: on touch devices a row of editing keys below the
// field, on a computer one box with the field, its value and `=`. There is one
// key for the result on screen, so it leaves the bar where the keypad has it.

import 'package:crisp_math/controllers/latex_controller.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:crisp_math/widgets/latex_input_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Size size,
    {required LatexController controller,
    VoidCallback? onEvaluate,
    VoidCallback? onResetFocus,
    VoidCallback? onFieldTap,
    bool? webInputForTesting,
    bool Function(double width)? evaluateBelow,
    String preview = ''}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Column(
        children: [
          CalculatorInputBar(
            controller: controller,
            onResetFocus: onResetFocus ?? () {},
            onEvaluate: onEvaluate ?? () {},
            onFieldTap: onFieldTap,
            resultPreview: preview,
            webInputForTesting: webInputForTesting,
            evaluateBelow: evaluateBelow,
          ),
        ],
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('clicking the math field asks the screen for keyboard focus',
      (tester) async {
    final controller = LatexController();
    addTearDown(controller.dispose);
    var taps = 0;
    await _pump(tester, const Size(1024, 768),
        controller: controller, onFieldTap: () => taps++);
    controller.insert('12');
    await tester.pump();
    await tester.tap(find.byType(LatexInputField));
    expect(taps, 1);
  });

  testWidgets('web submission keeps its text client for the next entry',
      (tester) async {
    final controller = LatexController();
    addTearDown(controller.dispose);
    final submissions = <String>[];
    await _pump(tester, const Size(375, 812),
        controller: controller,
        webInputForTesting: true,
        onEvaluate: () {
          submissions.add(controller.text);
          controller.clear();
        });
    await tester.tap(find.byTooltip('Edit expression'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '1+1');
    final action = tester.widget<TextField>(find.byType(TextField)).textInputAction!;
    tester.testTextInput.log.clear();
    await tester.testTextInput.receiveAction(action);
    await tester.pump();
    expect(submissions, ['1+1']);
    expect(
        tester.testTextInput.log.where((call) => call.method == 'TextInput.setClient'),
        isEmpty,
        reason: 'restarting the web semantics input client loses later input');
    tester.testTextInput.updateEditingValue(const TextEditingValue(
      text: '2+2',
      selection: TextSelection.collapsed(offset: 3),
    ));
    await tester.pump();
    expect(controller.text, '2+2');
    await tester.testTextInput.receiveAction(action);
    await tester.pump();
    expect(submissions, ['1+1', '2+2']);
  });

  test('browser input tracing requires explicit debug web opt-in', () {
    final enabled = Uri.parse('https://example.test/?crispInputTrace=1');
    final disabled = Uri.parse('https://example.test/');
    expect(inputTraceEnabledFor(true, true, enabled), isTrue);
    expect(inputTraceEnabledFor(false, true, enabled), isFalse);
    expect(inputTraceEnabledFor(true, false, enabled), isFalse);
    expect(inputTraceEnabledFor(true, true, disabled), isFalse);
    expect(inputTraceEnabledFor(true, true,
        Uri.parse('https://example.test/?crispInputTrace=0')), isFalse);
  });

  testWidgets('editor keeps a synchronous calculator rewrite before more typing',
      (tester) async {
    final controller = LatexController();
    addTearDown(controller.dispose);
    void chainPreviousAnswer() {
      if (controller.text == '/') {
        controller.setEditingValue(const TextEditingValue(
          text: 'Ans/',
          selection: TextSelection.collapsed(offset: 4),
        ));
      }
    }
    controller.addListener(chainPreviousAnswer);
    addTearDown(() => controller.removeListener(chainPreviousAnswer));
    await _pump(tester, const Size(375, 812), controller: controller);
    await tester.tap(find.byTooltip('Edit expression'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '/');
    expect(controller.text, 'Ans/');
    final editor = tester.widget<TextField>(find.byType(TextField)).controller!;
    expect(editor.text, 'Ans/');
    expect(editor.selection, const TextSelection.collapsed(offset: 4));
    tester.testTextInput.updateEditingValue(const TextEditingValue(
      text: 'Ans/2',
      selection: TextSelection.collapsed(offset: 5),
    ));
    await tester.pump();
    expect(controller.text, 'Ans/2');
  });

  testWidgets(
      'phone text entry preserves selections, keypad edits and submission',
      (tester) async {
    final controller = LatexController();
    addTearDown(controller.dispose);
    var submitted = '';
    var restoredFocus = 0;
    await _pump(tester, const Size(375, 812),
        controller: controller,
        onEvaluate: () => submitted = controller.text,
        onResetFocus: () => restoredFocus++);
    await tester.tap(find.byTooltip('Edit expression'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '(3+4)*5');
    expect(controller.text, '(3+4)*5');
    controller.moveCursor(-1);
    controller.insert('2');
    await tester.pump();
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
        '(3+4)*25');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(submitted, '(3+4)*25');
    await tester.tap(find.byTooltip('Math preview'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(controller.text, submitted);
    expect(restoredFocus, 1);
    expect(tester.takeException(), isNull);
  });
  final evaluate = find.byKey(const ValueKey('evaluate'));

  testWidgets('touch: the editing keys are below the field', (tester) async {
    for (final size in const [Size(375, 812), Size(1000, 800)]) {
      final controller = LatexController();
      addTearDown(controller.dispose);
      await _pump(tester, size, controller: controller);
      final field = tester.getBottomLeft(find.byType(LatexInputField)).dy;
      for (final key in [
        evaluate,
        find.byIcon(Icons.backspace_outlined),
        find.byIcon(Icons.chevron_left),
        find.byIcon(Icons.chevron_right),
      ]) {
        expect(tester.getTopLeft(key).dy, greaterThanOrEqualTo(field));
      }
    }
  });

  testWidgets('computer: only the field, its value and one key', (tester) async {
    final controller = LatexController();
    addTearDown(controller.dispose);
    await _pump(tester, const Size(1000, 800),
        controller: controller, preview: '4');
    expect(find.byType(IconButton), findsNothing);
    final field = tester.getRect(find.byType(LatexInputField));
    expect(tester.getTopLeft(evaluate).dx, greaterThan(field.left + 500));
    final value = tester.getRect(find.text('= 4'));
    expect(value.left, moreOrLessEquals(field.left, epsilon: 1));
    expect(value.top, greaterThanOrEqualTo(field.bottom));
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('the key for the result leaves the bar to the keypad',
      (tester) async {
    final controller = LatexController();
    addTearDown(controller.dispose);
    var evaluated = 0;
    await _pump(tester, const Size(375, 812),
        controller: controller,
        onEvaluate: () => evaluated++,
        evaluateBelow: (width) => width > 500);
    await tester.tap(evaluate);
    expect(evaluated, 1);
    await _pump(tester, const Size(600, 812),
        controller: controller, evaluateBelow: (width) => width > 500);
    expect(evaluate, findsNothing);
  });
}
