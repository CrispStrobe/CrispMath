import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/matrix_editor_screen.dart';
import 'package:crisp_math/widgets/math_key_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Future<String?> answer;

  Future<void> open(WidgetTester tester,
      {List<List<String>>? initial, Size size = const Size(800, 900)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [AppLocalizationsDelegate()],
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => answer = Navigator.of(context).push<String>(
              MaterialPageRoute(
                  builder: (_) => MatrixEditorScreen(initial: initial))),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder cell(int row, int col) => find.byKey(ValueKey('cell-$row-$col'));
  String text(WidgetTester tester, int row, int col) =>
      tester.widget<TextField>(cell(row, col)).controller!.text;
  bool focused(WidgetTester tester, int row, int col) =>
      tester.widget<TextField>(cell(row, col)).focusNode!.hasFocus;

  testWidgets('a phone has the signs its number pad lacks', (tester) async {
    await open(tester, size: const Size(390, 844));
    await tester.enterText(cell(0, 0), '1');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('math-key:÷')));
    await tester.pumpAndSettle();
    expect(text(tester, 0, 0), '1/');
    expect(focused(tester, 0, 0), isTrue);
    await tester.tap(cell(0, 1));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('math-key:√')));
    await tester.pumpAndSettle();
    expect((text(tester, 0, 0), text(tester, 0, 1)), ('1/', 'sqrt()'));
    // Neither means anything in a cell.
    expect(find.byKey(const ValueKey('math-key:=')), findsNothing);
    expect(find.byKey(const ValueKey('math-key:to')), findsNothing);

    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.byType(MathKeyRow), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('a computer has no such row', (tester) async {
    await open(tester);
    expect(focused(tester, 0, 0), isTrue);
    expect(find.byType(MathKeyRow), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('the numbers outlast a change of size', (tester) async {
    await open(tester);
    for (final (r, c, v) in [(0, 0, '1'), (0, 1, '2'), (1, 0, '3'), (1, 1, '4')]) {
      await tester.enterText(cell(r, c), v);
    }
    await tester.tap(find.byTooltip('More columns'));
    await tester.pump();
    await tester.tap(find.byTooltip('Fewer rows'));
    await tester.pump();
    expect(cell(1, 0), findsNothing);
    await tester.tap(find.byTooltip('More rows'));
    await tester.pump();
    await tester.tap(find.text('Insert matrix'));
    await tester.pumpAndSettle();
    expect(await answer, '[1, 2, 0; 3, 4, 0]');
  });

  testWidgets('Return and the arrows go from cell to cell', (tester) async {
    await open(tester);
    expect(focused(tester, 0, 0), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(focused(tester, 0, 1), isTrue);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    expect(focused(tester, 1, 0), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pump();
    expect(focused(tester, 0, 0), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(focused(tester, 1, 1), isTrue);
    // The browser sends Return as a line break.
    await tester.enterText(cell(1, 1), '7');
    await tester.enterText(cell(1, 1), '7\n');
    await tester.pumpAndSettle();
    expect(await answer, '[0, 0; 0, 7]');
  });

  testWidgets('a pasted table fills the matrix and gives it its size',
      (tester) async {
    await open(tester);
    await tester.enterText(cell(0, 0), '1\t2\t3\n4\t5\t6');
    await tester.pump();
    expect(text(tester, 0, 0), '1');
    expect(text(tester, 1, 2), '6');
    await tester.tap(find.text('Row-reduced form'));
    await tester.pumpAndSettle();
    expect(await answer, 'rref([1, 2, 3; 4, 5, 6])');
  });

  testWidgets('only a square matrix has a determinant', (tester) async {
    await open(tester, initial: [
      ['1', '1,5'],
      ['x', 'max(1,2)']
    ]);
    bool enabled(String label) =>
        tester
            .widget<ActionChip>(find.widgetWithText(ActionChip, label))
            .onPressed !=
        null;
    expect(enabled('Determinant'), isTrue);
    await tester.tap(find.byTooltip('More rows'));
    await tester.pump();
    expect(enabled('Determinant'), isFalse);
    expect(enabled('Transpose'), isTrue);
    await tester.tap(find.byTooltip('Fewer rows'));
    await tester.pump();
    await tester.tap(find.text('Determinant'));
    await tester.pumpAndSettle();
    // A decimal comma must not make two cells of one.
    expect(await answer, 'det([1, 1.5; x, max(1,2)])');
  });

  testWidgets('eight columns fit a phone by scrolling', (tester) async {
    await open(tester,
        initial: [List.filled(8, '1')], size: const Size(390, 844));
    expect(tester.takeException(), isNull);
    final more =
        find.ancestor(of: find.byTooltip('More columns'), matching: find.byType(IconButton));
    expect(
        tester
            .widget<IconButton>(more.evaluate().isEmpty
                ? find.byWidgetPredicate(
                    (w) => w is IconButton && w.tooltip == 'More columns')
                : more)
            .onPressed,
        isNull);
  });

  test('a matrix and a table are read', () {
    expect(parseMatrixText('[1, 2; 3, f(4,5)]'), [
      ['1', '2'],
      ['3', 'f(4,5)']
    ]);
    for (final no in ['[1, 2; 3]', '[1, 2] + [3, 4]', '1, 2', '[]', '[1,,2]', '[[1,2],[3,4]]']) {
      expect(parseMatrixText(no), isNull, reason: no);
    }
    expect(parseMatrixTable('1 2\n3 4'), [
      ['1', '2'],
      ['3', '4']
    ]);
    expect(parseMatrixTable('1,2\n3,4'), [
      ['1', '2'],
      ['3', '4']
    ]);
    expect(parseMatrixTable('1,5 2\n3 4'), [
      ['1,5', '2'],
      ['3', '4']
    ]);
    expect(parseMatrixTable('1 2\n3'), isNull);
  });
}
