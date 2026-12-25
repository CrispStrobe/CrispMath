// Past calculations as a source for new ones, the value of a selection, and
// help for the word at the cursor.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_completion.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/screens/notepad_screen.dart';
import 'package:crisp_math/utils/expression_editing.dart';
import 'package:crisp_math/utils/result_style.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:crisp_math/widgets/calculator_library_dialog.dart';
import 'package:crisp_math/widgets/function_reference_dialog.dart';
import 'package:crisp_math/widgets/history_row.dart';
import 'package:crisp_math/widgets/number_format_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _computer = TargetPlatformVariant.only(TargetPlatform.linux);

String _used(String at, String operand) {
  final start = at.indexOf('|'), end = at.lastIndexOf('|');
  final now = insertOperand(
      TextEditingValue(
          text: at.replaceAll('|', ''),
          selection: TextSelection(
              baseOffset: start,
              extentOffset: end == start ? start : end - 1)),
      operand);
  return now.text
      .replaceRange(now.selection.start, now.selection.start, '|');
}

List<String> _clipboard(WidgetTester tester) {
  final copied = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
  return copied;
}

void main() {
  group('a past value keeps its value where it is inserted', () {
    test('beside operators', () {
      expect(_used('|', '2+3'), '2+3|');
      expect(_used('4*|', '2+3'), '4*(2+3)|');
      expect(_used('|^2', '-3'), '(-3)|^2');
      expect(_used('4*|', '7'), '4*7|');
      expect(_used('2^|', '1.5e+3'), '2^1.5e+3|');
      expect(_used('1+|', 'sqrt(2)+1'), '1+(sqrt(2)+1)|');
      expect(_used('2*|', '5 km'), '2*(5 km)|');
    });

    test('beside numbers and names it is a factor, not more digits', () {
      expect(_used('4|', '7'), '4*7|');
      expect(_used('4 |', '7'), '4 *7|');
      expect(_used('(1+2)|', '3'), '(1+2)*3|');
      expect(_used('|5', '7'), '7*|5');
      expect(_used('|sin(1)', '2+3'), '(2+3)*|sin(1)');
      expect(_used('pi|', '7'), 'pi*7|');
      expect(_used('| to mi', '5 km'), '(5 km)| to mi');
    });

    test('as an argument, over a selection, and as a definition', () {
      expect(_used('sin(|)', '2+3'), 'sin(2+3|)');
      expect(_used('max(1, |)', '2+3'), 'max(1, 2+3|)');
      expect(_used('2*|3+4|', '5+6'), '2*(5+6)|');
      expect(_used('|3+4|', '5+6'), '5+6|');
      expect(_used('|', 'a = 5'), 'a = 5|');
    });
  });

  test('help is about the word at the cursor, else the call around it', () {
    String? at(String text) =>
        helpTopicAt(text.replaceFirst('|', ''), text.indexOf('|'));
    expect(at('2+si|n(30)'), 'sin');
    expect(at('sin|(30)'), 'sin');
    expect(at('sin(3|0)'), 'sin');
    expect(at('max(1, (2+3)|)'), 'max');
    expect(at('max(1, sin(2), |3)'), 'max');
    expect(at('5 k|m'), 'km');
    expect(at('integrate(|x^2, x)'), 'integrate');
    expect(at('2*(3|+4)'), isNull);
    expect(at('|'), isNull);
    expect(at('12|3'), isNull);
  });

  group('calculator', () {
    final s = AppState();

    Future<void> open(WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(
          {'crisp.onboardingDismissed': true});
      await s.load(force: true);
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(const MaterialApp(
          home: Scaffold(body: CalculatorScreen())));
      await tester.pump();
    }

    CalculatorInputBar bar(WidgetTester tester) =>
        tester.widget(find.byType(CalculatorInputBar));
    String input(WidgetTester tester) => bar(tester).controller.text;
    Future<void> settle(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
    }

    testWidgets('a click inserts the expression or the full value',
        (tester) async {
      await open(tester);
      s.setDecimalPlaces(2);
      s.addHistoryEntry('1+7/3', '3.33333333333333');
      await tester.pump();
      expect(find.text('= 3.33'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '2*');
      await tester.tap(find.byKey(const ValueKey('history-expression')));
      await tester.pump();
      expect(input(tester), '2*(1+7/3)');
      await tester.enterText(find.byType(TextField), '3*');
      await tester.tap(find.byKey(const ValueKey('history-result')));
      await tester.pump();
      expect(input(tester), '3*3.33333333333333');
      expect(tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus,
          isTrue);
      await settle(tester);
    }, variant: _computer);

    testWidgets('a negative value starts a calculation, not "Ans-5"',
        (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), '1-6');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 100));
      expect(s.history.first.result, '-5');
      await tester.tap(find.byKey(const ValueKey('history-result')));
      await tester.pump();
      expect(input(tester), '-5');
      await settle(tester);
    }, variant: _computer);

    testWidgets('results without one value are not inserted', (tester) async {
      await open(tester);
      for (final (expression, result) in [
        ('solve(x^2=4,x)', 'x = 2, x = -2'),
        ('2>1', 'true'),
        ('1/0', 'Error: division by zero'),
      ]) {
        s.addHistoryEntry(expression, result);
        await tester.pump();
        final row = find.byWidgetPredicate(
            (w) => w is HistoryRow && w.entry == s.history.first);
        expect(tester.widget<HistoryRow>(row).onUseResult, isNull,
            reason: expression);
      }
      s.addHistoryEntry('solve(2*x=5,x)', 'x = 2.5');
      s.addHistoryEntry('255 to hex', '0xFF', ansValue: '255');
      await tester.pump();
      final rows = tester.widgetList<HistoryRow>(find.byType(HistoryRow));
      rows.firstWhere((r) => r.entry == s.history.first).onUseResult!();
      expect(input(tester), '0xFF');
      rows.firstWhere((r) => r.entry == s.history[1]).onUseResult!();
      expect(input(tester), '0xFF*2.5');
      await settle(tester);
    }, variant: _computer);

    testWidgets('the mouse shows buttons to copy, edit and delete',
        (tester) async {
      await open(tester);
      final copied = _clipboard(tester);
      s.setDecimalComma(true);
      s.setDigitGrouping(DigitGrouping.separator);
      s.addHistoryEntry('4000/3', '1333.33333333333');
      s.addHistoryEntry('5+5', '10');
      await tester.pumpAndSettle();
      expect(find.text('= 1.333,33333333'), findsOneWidget);
      expect(find.byTooltip('Delete'), findsNothing);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      Future<void> hover() async {
        await mouse.moveTo(tester.getCenter(find.text('4000/3')));
        await tester.pump();
      }

      await hover();
      expect(find.byTooltip('Delete'), findsOneWidget);
      // Beside the text rather than at the other end of a wide window.
      final gap = tester.getTopLeft(find.byTooltip('Copy result')).dx -
          tester.getTopRight(find.text('= 1.333,33333333')).dx;
      expect(gap, inInclusiveRange(4, 40));
      await tester.tap(find.byTooltip('Copy result'));
      await tester.pump();
      expect(copied, ['1333,33333333']);
      await tester.enterText(find.byType(TextField), '99');
      await tester.tap(find.byTooltip('Reuse expression'));
      await tester.pump();
      expect(input(tester), '4000/3');

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect([for (final e in s.history) e.expression], ['5+5']);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect([for (final e in s.history) e.expression], ['5+5', '4000/3']);
    }, variant: _computer);

    testWidgets('a big integer is still copied in full by a click',
        (tester) async {
      await open(tester);
      final copied = _clipboard(tester);
      final value = '9' * 90;
      s.addHistoryEntry('big', value);
      await tester.pump();
      final row = tester.widget<HistoryRow>(find.byType(HistoryRow));
      expect(row.entry.result, value);
      await tester.tap(find.byKey(const ValueKey('history-result')));
      await tester.pump();
      expect(input(tester), isEmpty);
      expect(copied, [value]);
      await tester.pumpAndSettle(const Duration(seconds: 1));
    }, variant: _computer);

    testWidgets('second line and angle unit', (tester) async {
      await open(tester);
      s.setAngleMode(CalcAngleMode.degrees);
      s.setSecondResult(SecondResult.fraction);
      s.addHistoryEntry('sin(30)', '0.5');
      s.addHistoryEntry('5/3', '1.66666666666667');
      s.addHistoryEntry('2+3', '5');
      await tester.pump();
      expect(find.text('= 1/2'), findsOneWidget);
      expect(find.text('≈ 5/3'), findsOneWidget);
      expect(find.byKey(const ValueKey('history-second')), findsNWidgets(2));
      final angle = find.byKey(const ValueKey('history-angle'));
      expect(tester.widget<Text>(angle).data, 'DEG');
      expect(tester.widget<Text>(angle).style!.fontWeight, FontWeight.normal);
      s.setAngleMode(CalcAngleMode.radians);
      await tester.pump();
      expect(tester.widget<Text>(angle).data, 'DEG');
      expect(tester.widget<Text>(angle).style!.fontWeight, FontWeight.bold);
      await settle(tester);
    }, variant: _computer);

    testWidgets('the exact value stands below a decimal, and can be used',
        (tester) async {
      await open(tester);
      s.setSecondResult(SecondResult.none);
      s.addHistoryEntry('sqrt(50)', '7.0710678118654755');
      s.addHistoryEntry('sqrt(2)', '1.4142135623730951');
      s.addHistoryEntry('0.1*7', '0.7');
      await tester.pump();
      expect(find.byKey(const ValueKey('history-second')), findsOneWidget);
      expect(find.text('= 5√2'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('history-exact')));
      await tester.pump();
      expect(input(tester), '5*sqrt(2)');
      // Another form that was asked for comes first.
      s.addHistoryEntry('sqrt(5000000)', '2236.06797749979');
      await tester.pump();
      expect(find.text('= 1000√5'), findsOneWidget);
      s.setSecondResult(SecondResult.scientific);
      await tester.pump();
      expect(find.text('= 1000√5'), findsNothing);
      s.setSecondResult(SecondResult.none);
      await settle(tester);
    }, variant: _computer);

    testWidgets('a phone draws past input as it drew it', (tester) async {
      await open(tester);
      s.addHistoryEntry('x^{2-3x}', 'x^(2 - 3x)');
      s.addHistoryEntry('5 km/h * 2 h', '10 km');
      s.addHistoryEntry('3+4', '7');
      await tester.pump();
      final drawn = find.descendant(
          of: find.byKey(const ValueKey('history-expression')),
          matching: find.byType(Math));
      expect(drawn, findsOneWidget);
      expect(find.text('x^{2-3x}'), findsNothing);
      expect(find.text('5 km/h * 2 h'), findsOneWidget);
      expect(find.text('3+4'), findsOneWidget);
      await settle(tester);
    });

    testWidgets('a computer shows it as text, without braces', (tester) async {
      await open(tester);
      s.addHistoryEntry('x^{2-3x}', 'x^(2 - 3x)');
      await tester.pump();
      expect(find.text('x^(2-3x)'), findsOneWidget);
      await settle(tester);
    }, variant: _computer);

    testWidgets('a selection shows its own value', (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), '2*(13+4)+1');
      await settle(tester);
      expect(bar(tester).resultPreview, '35');
      expect(bar(tester).previewOf, '');
      final c = bar(tester).controller;
      Future<void> select(int from, int to) async {
        c.setEditingValue(TextEditingValue(
            text: c.text,
            selection: TextSelection(baseOffset: from, extentOffset: to)));
        await settle(tester);
      }

      await select(3, 7);
      expect(find.text('13+4 = 17'), findsOneWidget);
      await select(8, 0);
      expect(find.text('2*(13+4) = 34'), findsOneWidget);
      // Half a number, half a pair of brackets, and an operator are no part.
      for (final (from, to) in [(4, 7), (2, 7), (8, 9), (0, 10), (3, 5)]) {
        await select(from, to);
        expect(bar(tester).previewOf, '', reason: '$from-$to');
        expect(bar(tester).resultPreview, '35');
      }
    }, variant: _computer);

    testWidgets('F1 explains the function or unit at the cursor',
        (tester) async {
      await open(tester);
      final field = find.byType(TextField);
      await tester.tap(field);
      Future<void> help(String text) async {
        await tester.enterText(field, text);
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.f1);
        await tester.pumpAndSettle();
      }

      Future<void> close() async {
        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();
      }

      await help('gcd(4, 6');
      expect(tester
              .widget<FunctionReferenceDialog>(
                  find.byType(FunctionReferenceDialog))
              .initialSearch, 'gcd');
      await close();
      await help('5 km');
      CalculatorLibraryDialog library() =>
          tester.widget(find.byType(CalculatorLibraryDialog));
      expect(library().initialSearch, 'km');
      await close();
      await help('2+3');
      expect(library().initialSearch, '');
      await close();
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
    }, variant: _computer);
  });

  testWidgets('the format dialog changes past results at once', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final s = AppState();
    await s.load(force: true);
    s.addHistoryEntry('10^7/3', '3333333.33333333');
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => showResultFormatDialog(context),
                    child: const Text('open'))))));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    Future<void> press(String key) async {
      await tester.ensureVisible(find.byKey(ValueKey(key)));
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pumpAndSettle();
    }

    String shown() => s.showResult(s.history.first.result);
    await press('number-format:fixed');
    expect(shown(), '3333333.33');
    expect(find.text('Decimal places: 2'), findsOneWidget);
    await press('digit-grouping:separator');
    await press('decimal-comma');
    expect(shown(), '3.333.333,33');
    expect(find.text('= 1.234.567,89'), findsOneWidget);
    await press('number-format:scientific');
    expect(shown(), '3,33333333333 × 10⁶');
    await press('second-result:fraction');
    expect(s.secondResultForm, SecondResult.fraction);
    await press('number-format:automatic');
    expect(s.decimalPlaces, -1);
    expect(shown(), '3.333.333,33333');
  });

  testWidgets('a worksheet rounds what it shows, not what it uses',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final s = AppState();
    await s.load(force: true);
    final doc = s.notepadDocuments.values.first;
    doc.lines
      ..clear()
      ..addAll([
        NotepadLine.fresh(source: 'a = 2 m / 3'),
        NotepadLine.fresh(source: 'a*3000'),
      ]);
    // A slow machine calculates in slices and shows no result in between.
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(const MaterialApp(home: NotepadScreen()));
    await tester.pump();
    s.setDecimalPlaces(2);
    await settle();
    final semantics = tester.ensureSemantics();
    String label(int i) => tester
        .widget<Semantics>(
            find.byKey(ValueKey('notepad-result:${doc.lines[i].id}')))
        .properties
        .label!;
    expect(label(0), '0.67 m');
    expect(doc.lines[0].cachedResult, startsWith('0.6666666'));
    expect(label(1), '2000.00 m', reason: '0.67*3000 would be 2010');
    s.setDigitGrouping(DigitGrouping.separator);
    s.setDecimalPlaces(1);
    await settle();
    expect(label(1), '2,000.0 m');
    semantics.dispose();
  });
}
