// Suggestions, cursor insertion and result buttons on the real calculator
// screen and in the notepad.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:crisp_math/widgets/calculator_library_dialog.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _list = find.byKey(const ValueKey('calc-suggestions'));
final _guide = find.byKey(const ValueKey('calc-arguments'));

final _entries = find.descendant(
    of: find.byType(CalculatorLibraryDialog), matching: find.byType(ListTile));

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
    await AppState().load(force: true);
  });

  CalculatorInputBar bar(WidgetTester tester) =>
      tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
  String text(WidgetTester tester) => bar(tester).controller.text;

  Future<void> open(WidgetTester tester, {bool plain = false}) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: CalculatorScreen())));
    await tester.pumpAndSettle();
    if (plain) {
      await tester.tap(find.byTooltip('Edit expression'));
    } else {
      bar(tester).onFieldTap!();
    }
    await tester.pumpAndSettle();
  }

  // Keys as a hardware keyboard sends them to the math field.
  Future<void> type(WidgetTester tester, String input) async {
    for (final c in input.split('')) {
      await tester.sendKeyEvent(LogicalKeyboardKey(c.codeUnitAt(0)),
          physicalKey: PhysicalKeyboardKey.keyA, character: c);
    }
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
  }

  testWidgets('math field: Tab completes a function and shows its arguments',
      (tester) async {
    await open(tester);
    await type(tester, '2+normd');
    expect(_list, findsOneWidget);
    expect(find.text('normdist(x[, mean, stdev, cumulative])'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(text(tester), '2+normdist()');
    expect(bar(tester).controller.selection.baseOffset, 11);
    expect(_list, findsNothing);
    expect(_guide, findsOneWidget);
    // Focus stayed, so typing continues between the brackets.
    await type(tester, '1');
    expect(text(tester), '2+normdist(1)');
  });

  testWidgets('math field: Enter calculates unless a suggestion was chosen',
      (tester) async {
    await open(tester);
    await type(tester, '5 km to m');
    expect(_list, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(AppState().history.first.result, '5000 m');
    expect(_list, findsNothing);

    await type(tester, '5 km to m');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(AppState().history, hasLength(1), reason: 'Enter only accepted');
    expect(text(tester), '5 km to mi');
  });

  testWidgets('math field: Escape closes the list before it clears the input',
      (tester) async {
    await open(tester);
    await type(tester, 'norm');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(_list, findsNothing);
    expect(text(tester), 'norm');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(text(tester), isEmpty);
  });

  testWidgets('text editor: a tap completes and keeps the text client',
      (tester) async {
    await open(tester, plain: true);
    await tester.enterText(find.byType(TextField), '5 km to ');
    await tester.pump();
    expect(find.descendant(of: _list, matching: find.text('mi')), findsOneWidget);
    expect(find.descendant(of: _list, matching: find.text('kg')), findsNothing);
    await tester.tap(find.descendant(of: _list, matching: find.text('mi')),
        kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(text(tester), '5 km to mi');
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(AppState().history.first.result, '3.10685596119 mi');
  });

  testWidgets('the list stays on a small screen', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester);
    await type(tester, '5 km to ');
    expect(tester.getRect(_list).top, greaterThanOrEqualTo(0));
    expect(tester.getRect(_list).left, greaterThanOrEqualTo(0));
    expect(tester.getRect(_list).right, lessThanOrEqualTo(360));
    expect(find.descendant(of: _list, matching: find.text('m')).hitTestable(),
        findsOneWidget);
    expect(bar(tester).resultPreview, isEmpty, reason: 'nothing to show yet');
  });

  testWidgets('"Ans to" offers units of the last result', (tester) async {
    await open(tester, plain: true);
    bar(tester).controller.setEditingValue(const TextEditingValue(
        text: '3 kg', selection: TextSelection.collapsed(offset: 4)));
    bar(tester).onEvaluate();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'Ans to ');
    await tester.pump();
    expect(find.descendant(of: _list, matching: find.text('lb')), findsOneWidget);
    expect(find.descendant(of: _list, matching: find.text('m')), findsNothing);
  });

  testWidgets('the library adds to what is typed', (tester) async {
    await open(tester);
    await type(tester, '2+3');
    bar(tester).controller.moveCursor(-1);
    Future<void> pick(String query) async {
      await tester.tap(find.byKey(const ValueKey('calculator-library')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(CalculatorLibraryDialog),
              matching: find.byType(TextField)),
          query);
      await tester.pumpAndSettle();
      await tester.tap(_entries.first);
      await tester.pumpAndSettle();
    }

    await pick('normdist');
    expect(text(tester), '2+normdist()3');
    expect(bar(tester).controller.selection.baseOffset, 11);
    bar(tester).controller.setEditingValue(const TextEditingValue(
        text: '5', selection: TextSelection.collapsed(offset: 1)));
    await pick('parsec');
    expect(text(tester), '5 pc');
  });

  testWidgets('a button draws an equation, in place of the example curves',
      (tester) async {
    await open(tester);
    final graph = find.byKey(const ValueKey('result-format:graph'));
    AppState().addHistoryEntry('2+2', '4');
    await tester.pumpAndSettle();
    expect(graph, findsNothing);
    // A graph is in radians.
    AppState().setAngleMode(CalcAngleMode.degrees);
    AppState().addHistoryEntry('sin(x) = 1/2', 'x = 30');
    await tester.pumpAndSettle();
    expect(graph, findsNothing);
    AppState().setAngleMode(CalcAngleMode.radians);
    await tester.pumpAndSettle();
    expect(graph, findsOneWidget);
    AppState().addHistoryEntry('x^2 = 2x+3', 'x = {-1, 3}');
    await tester.pumpAndSettle();
    await tester.tap(graph);
    await tester.pump();
    List<String> drawn() =>
        AppState().graphFunctions.where((f) => f.isNotEmpty).toList();
    expect(drawn(), ['x^2', '2x+3']);
    // What somebody has drawn stays.
    AppState().openInGraph(['x^3']);
    expect(drawn(), ['x^2', '2x+3', 'x^3']);
  });

  testWidgets('buttons under the newest result convert it', (tester) async {
    final semantics = tester.ensureSemantics();
    await open(tester);
    Finder button(String target) => find.byKey(ValueKey('result-format:$target'));
    Future<void> submit(String input) async {
      bar(tester).controller.setEditingValue(TextEditingValue(
          text: input,
          selection: TextSelection.collapsed(offset: input.length)));
      bar(tester).onEvaluate();
      await tester.pumpAndSettle();
    }

    await submit('255');
    expect(button('hex'), findsOneWidget);
    expect(button('factors'), findsOneWidget);
    expect(find.semantics.byLabel('hexadecimal'), findsOne);
    // Typing is not disturbed.
    bar(tester).controller.insert('1+');
    await tester.tap(button('hex'));
    await tester.pumpAndSettle();
    expect(AppState().history.first.expression, '255 to hex');
    expect(AppState().history.first.result, '0xFF');
    expect(text(tester), '1+');
    // Only the newest result has buttons, and none for the form it is in.
    expect(button('hex'), findsNothing);
    expect(button('bin'), findsOneWidget);
    await tester.tap(button('decimal'));
    await tester.pumpAndSettle();
    expect(AppState().history.first.result, '255');
    bar(tester).controller.clear();
    await submit('5 km');
    await tester.tap(button('mi'));
    await tester.pumpAndSettle();
    expect(AppState().history.first.result, '3.10685596119 mi');
    await submit('5 km + 3 s');
    expect(AppState().history.first.result, startsWith('Error'));
    expect(find.byType(ActionChip), findsNothing);
    semantics.dispose();
  });

  group('notepad', () {
    Future<void> start(WidgetTester tester, Size size) async {
      await tester.binding.setSurfaceSize(size);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.binding.setSurfaceSize(null);
      });
      await tester.pumpWidget(const CrispMathApp());
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Notepad').first);
      await tester.pumpAndSettle();
    }

    TextEditingController line(WidgetTester tester, int i) =>
        tester.widgetList<TextField>(find.byType(TextField)).elementAt(i).controller!;

    for (final size in const [Size(1280, 900), Size(360, 740)]) {
      testWidgets('completes and Enter starts a line at ${size.width}',
          (tester) async {
        await start(tester, size);
        await tester.enterText(find.byType(TextField).first, 'd = 5 km');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        // Prose is never replaced by Enter.
        expect(line(tester, 0).text, 'd = 5 km');
        await tester.enterText(find.byType(TextField).at(1), 'd to ');
        await tester.pump();
        expect(find.descendant(of: _list, matching: find.text('mi')),
            findsOneWidget);
        expect(find.descendant(of: _list, matching: find.text('kg')),
            findsNothing);
        await tester.tap(find.descendant(of: _list, matching: find.text('mi')));
        await tester.pump();
        expect(line(tester, 1).text, 'd to mi');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump();
        final state = AppState();
final lines = state.notepadDocuments[state.currentNotepadDocId]!.lines;
        expect(lines.last.source, 'd to mi', reason: 'the line was updated');
        expect(lines.last.cachedResult, '3.10685596119 mi');
        await tester.pumpAndSettle();
      });
    }

    testWidgets('a finished line does not cover the next one', (tester) async {
      await start(tester, const Size(1280, 900));
      await tester.enterText(find.byType(TextField).first, '2+2');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byType(TextField).first, '2026-10-01 + 2 da');
      await tester.pump();
      expect(_list, findsOneWidget);
      await tester.enterText(
          find.byType(TextField).first, '2026-10-01 + 2 days');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(_list, findsNothing);
      await tester.tap(find.byType(TextField).at(1));
      await tester.pumpAndSettle();
      expect(
          tester
              .widget<TextField>(find.byType(TextField).at(1))
              .focusNode!
              .hasFocus,
          isTrue);
      expect(line(tester, 0).text, '2026-10-01 + 2 days');
    });

    testWidgets('the library inserts at the cursor of the line',
        (tester) async {
      await start(tester, const Size(1280, 900));
      await tester.enterText(find.byType(TextField).first, '2+3');
      line(tester, 0).selection = const TextSelection.collapsed(offset: 2);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Calculator library…'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(CalculatorLibraryDialog),
              matching: find.byType(TextField)),
          'geodistance');
      await tester.pumpAndSettle();
      await tester.tap(_entries.first);
      await tester.pumpAndSettle();
      expect(line(tester, 0).text, '2+geodistance()3');
      expect(line(tester, 0).selection.baseOffset, 14);
      expect(find.byType(CalculatorScreen), findsNothing,
          reason: 'stays in the notepad');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
    });
  });
}
