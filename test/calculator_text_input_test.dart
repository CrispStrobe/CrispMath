// The calculator input as a text field on computers: the formula beside it,
// earlier calculations on the arrow keys, and closing brackets.

import 'package:crisp_math/controllers/latex_controller.dart';
import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/utils/expression_editing.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:crisp_math/widgets/latex_input_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _computers = TargetPlatformVariant({
  TargetPlatform.linux,
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

TextEditingValue _at(String text) => TextEditingValue(
    text: text.replaceFirst('|', ''),
    selection: TextSelection.collapsed(offset: text.indexOf('|')));

String _typed(String text, String c) {
  final old = _at(text);
  final at = old.selection.start;
  final now = const BracketFormatter().formatEditUpdate(
      old,
      TextEditingValue(
          text: old.text.replaceRange(at, at, c),
          selection: TextSelection.collapsed(offset: at + 1)));
  return now.text.replaceRange(now.selection.start, now.selection.start, '|');
}

void main() {
  group('brackets', () {
    test('open as a pair only where nothing follows', () {
      expect(_typed('2*|', '('), '2*(|)');
      expect(_typed('sin(|)', '('), 'sin((|))');
      expect(_typed('[|]', '['), '[[|]]');
      expect(_typed('|2+3', '('), '(|2+3');
      expect(_typed('|2+3)', '('), '(|2+3)');
      expect(_typed('2*|)', '('), '2*(|)', reason: 'it was missing');
    });

    test('a closing bracket is typed over only when it is there already', () {
      expect(_typed('(2+3|)', ')'), '(2+3)|');
      expect(_typed('((2+3|)', ')'), '((2+3)|)');
      expect(_typed('(2+3|', ')'), '(2+3)|');
      expect(_typed('[1|)', ')'), '[1)|)');
    });

    test('backspace removes an empty pair and nothing else', () {
      String erase(String text) {
        final old = _at(text), at = old.selection.start;
        final now = const BracketFormatter().formatEditUpdate(
            old,
            TextEditingValue(
                text: old.text.replaceRange(at - 1, at, ''),
                selection: TextSelection.collapsed(offset: at - 1)));
        return now.text;
      }

      expect(erase('2*(|)'), '2*');
      expect(erase('(2|)'), '()');
      expect(erase('((|)'), '()');
    });

    test('a selection is wrapped; composing text is left alone', () {
      const old = TextEditingValue(
          text: '1+2*3', selection: TextSelection(baseOffset: 0, extentOffset: 3));
      expect(
          const BracketFormatter()
              .formatEditUpdate(
                  old,
                  const TextEditingValue(
                      text: '(*3',
                      selection: TextSelection.collapsed(offset: 1)))
              .text,
          '(1+2)*3');
      const composing = TextEditingValue(
          text: '(',
          selection: TextSelection.collapsed(offset: 1),
          composing: TextRange(start: 0, end: 1));
      expect(
          const BracketFormatter().formatEditUpdate(
              const TextEditingValue(
                  selection: TextSelection.collapsed(offset: 0)),
              composing),
          composing);
    });

    test('missing ones are supplied at the end', () {
      expect(closeBrackets('(2+3'), '(2+3)');
      expect(closeBrackets('mean([1, 2'), 'mean([1, 2])');
      for (final text in ['(2+3)', '2+3)', '[0, 1)', '(0, 1]', '(2]', r'\sqrt{(2']) {
        expect(closeBrackets(text), text, reason: text);
      }
    });
  });

  test('keys insert text instead of LaTeX', () {
    final c = LatexController()..plainText = true;
    c.insert(r'\sin()', cursorOffsetFromEnd: -1);
    c.insert(r'\pi');
    expect(c.textWithCursor, 'sin(pi|)');
    c.clear();
    c.insert(r'\frac{}{}', cursorOffsetFromEnd: -3);
    expect(c.textWithCursor, '(|)/()');
    c.clear();
    c.insert('x');
    c.insert('^{}', cursorOffsetFromEnd: -1);
    c.insert('2');
    c.insert(r'\cdot ');
    c.insert(r'\sqrt{}', cursorOffsetFromEnd: -1);
    expect(c.textWithCursor, 'x^2*sqrt(|)');
    c.clear();
    c.insert(r'\int_{0}^{1} x^2 \, dx');
    expect(c.text, 'integrate(x^2, (x, 0, 1))');
    c.dispose();
  });

  test('the formula is drawn when it shows more than the text', () {
    expect(drawnFormula('sqrt(2)+1/2'), r'\sqrt{2}+\frac{1}{2}');
    expect(drawnFormula('sqrt(2'), r'\sqrt{2}');
    expect(drawnFormula('3*5 km to mi'), r'3\cdot 5~\mathrm{km}~\mathrm{to}~\mathrm{mi}');
    expect(drawnFormula('2*50%'), r'2\cdot 50\%');
    expect(drawnFormula('2+3'), isNull);
    expect(drawnFormula('int x^2 dx'), r'\int x^{2}\,dx');
    expect(drawnFormula('sum 1/k^2 from k=1 to 100'),
        r'\sum_{k=1}^{100} \frac{1}{k^{2}}');
    expect(drawnFormula('limit sin(x)/x as x to 0'),
        startsWith(r'\lim_{x \to 0} '));
    // No index, no sigma.
    expect(drawnFormula('sum(1, 2, 3, 4)') ?? '', isNot(contains(r'\sum')));
    expect(drawnFormula('5 km to mi'), isNull);
    expect(drawnFormula('gcd(12,18)'), isNull);
    expect(drawnFormula(''), isNull);
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(1200, 900)}) async {
    await tester.binding.setSurfaceSize(size);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CalculatorScreen())));
    await tester.pumpAndSettle();
  }

  final expression = find.descendant(
      of: find.byType(CalculatorInputBar), matching: find.byType(TextField));
  TextEditingController editor(WidgetTester tester) =>
      tester.widget<TextField>(expression).controller!;
  Future<void> type(WidgetTester tester, String text) async {
    tester.testTextInput.updateEditingValue(TextEditingValue(
        text: text, selection: TextSelection.collapsed(offset: text.length)));
    await tester.pump();
  }

  Future<void> enter(WidgetTester tester, String text) async {
    await type(tester, text);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
  });

  testWidgets('a computer starts with the focused text field', (tester) async {
    await open(tester);
    expect(expression, findsOneWidget);
    expect(find.byType(LatexInputField), findsNothing);
    expect(tester.widget<TextField>(expression).focusNode!.hasFocus, isTrue);
    await type(tester, 'sqrt(2)/3');
    expect(find.byKey(const ValueKey('drawn-formula')), findsOneWidget);
    await type(tester, '2+3');
    expect(find.byKey(const ValueKey('drawn-formula')), findsNothing);
    expect(tester.takeException(), isNull);
  }, variant: _computers);

  testWidgets('in a browser the first key wakes the editor and is typed once',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: CalculatorScreen(webInputForTesting: true))));
    await tester.pumpAndSettle();
    final focus = tester.widget<TextField>(expression).focusNode!;
    expect(SemanticsBinding.instance.semanticsEnabled, isFalse);
    expect(focus.hasFocus, isFalse);
    final used =
        await tester.sendKeyEvent(LogicalKeyboardKey.keyQ, character: '^');
    await tester.pump();
    expect(used, isTrue, reason: 'or the browser types it again');
    expect(focus.hasFocus, isTrue);
    expect(editor(tester).text, '^');
    expect(editor(tester).selection.start, 1);
    await tester.pump(const Duration(seconds: 2));
  }, variant: _computers, semanticsEnabled: false);

  testWidgets('a phone keeps the math field', (tester) async {
    await open(tester, size: const Size(390, 844));
    expect(expression, findsNothing);
    expect(find.byType(LatexInputField), findsOneWidget);
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('the choice of the math field is remembered', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Calculator menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Write as a formula'));
    await tester.pumpAndSettle();
    expect(find.byType(LatexInputField), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
    await tester.pumpWidget(const SizedBox());
    await AppState().load(force: true);
    expect(AppState().calculatorAsText, isFalse);
    await open(tester);
    expect(find.byType(LatexInputField), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('arrows bring back earlier input and then the draft',
      (tester) async {
    await open(tester);
    await enter(tester, '-1 km to m');
    await enter(tester, '0xFF + 1');
    await enter(tester, '0xFF + 1');
    await type(tester, '2 + s');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await type(tester, '2 +');
    Future<String> press(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump();
      final value = editor(tester);
      expect(value.selection.start, value.text.length);
      return value.text;
    }

    const up = LogicalKeyboardKey.arrowUp, down = LogicalKeyboardKey.arrowDown;
    expect(await press(up), '0xFF + 1');
    expect(await press(up), '-1 km to m', reason: 'repetitions count once');
    expect(await press(up), '-1 km to m', reason: 'there is nothing older');
    expect(await press(down), '0xFF + 1');
    expect(await press(down), '2 +');
    expect(await press(down), '2 +');
    // An edited entry is a new draft.
    expect(await press(up), '0xFF + 1');
    await type(tester, '0xFF + 2');
    expect(await press(up), '0xFF + 1');
    expect(await press(down), '0xFF + 2');
    await tester.pump(const Duration(seconds: 2));
  }, variant: _computers);

  testWidgets('a recalled entry is no continuation of the last answer',
      (tester) async {
    await open(tester);
    await enter(tester, '-1 km to m');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump(const Duration(seconds: 2));
    expect(editor(tester).text, '-1 km to m');
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('what is pasted with a sign is no continuation either',
      (tester) async {
    await open(tester);
    await enter(tester, '0xFF + 1');
    await type(tester, '-7 + 2');
    expect(editor(tester).text, '-7 + 2');
    await enter(tester, '0xFF + 1');
    // A single key goes on with the answer.
    await type(tester, '-');
    expect(editor(tester).text, 'Ans-');
    await tester.pump(const Duration(seconds: 2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('definitions and a question in one line are done one by one',
      (tester) async {
    await open(tester);
    await enter(tester, 'width = 5 km; width * 2');
    await tester.pump(const Duration(seconds: 1));
    expect(AppState().userVariables['width'], '5 km');
    expect([for (final e in AppState().history.take(2)) e.expression],
        ['width * 2', 'width = 5 km']);
    expect(AppState().history.first.result, '10 km');
    expect(editor(tester).text, isEmpty);
    await tester.pump(const Duration(seconds: 2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('a date is a date and no subtraction', (tester) async {
    await open(tester);
    await enter(tester, '2026-12-26');
    expect(AppState().history.first.result, '2026-12-26');
    expect(find.textContaining('Saturday'), findsOneWidget);
    await enter(tester, '1234-56-78');
    expect(AppState().history.first.result, '1100');
    await tester.pump(const Duration(seconds: 2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('arrows choose in the open list before they recall',
      (tester) async {
    await open(tester);
    await enter(tester, '0xFF + 1');
    await type(tester, 'std');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(editor(tester).text, 'std');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(editor(tester).text, startsWith('std'));
    expect(editor(tester).text.length, greaterThan(3));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(seconds: 2));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('the keypad types text at the cursor and keeps the focus',
      (tester) async {
    AppState().setCalculatorKeypad(true);
    await open(tester);
    await type(tester, '12');
    editor(tester).selection = const TextSelection.collapsed(offset: 1);
    await tester.pump();
    await tester.tap(find.text('7').last);
    await tester.pumpAndSettle();
    expect(editor(tester).text, '172');
    expect(tester.widget<TextField>(expression).focusNode!.hasFocus, isTrue);
    await type(tester, '172+(1');
    await tester.pump(const Duration(seconds: 2));
  }, variant: _computers);

  testWidgets('a missing bracket is supplied and shown', (tester) async {
    await open(tester);
    await enter(tester, 'mean([1, 2, 6');
    expect(AppState().history.first.expression, 'mean([1, 2, 6])');
    expect(AppState().history.first.result, '3');
    await enter(tester, 'mean([1, 2)');
    expect(AppState().history.first.expression, 'mean([1, 2)');
    expect(AppState().history.first.result, startsWith('Error'));
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('the math field has the same keys', (tester) async {
    await open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ, character: '7');
    await tester.sendKeyEvent(LogicalKeyboardKey.keyW, character: '8');
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ, character: '%');
    final bar =
        tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
    expect(bar.controller.text, '8%');
    bar.controller.clear();
    bar.controller.insert('0xFF + 1');
    bar.onEvaluate();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    expect(bar.controller.text, '0xFF + 1');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    expect(bar.controller.text, '');
    await tester.pump(const Duration(seconds: 2));
  });
}
