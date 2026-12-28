// What a module shows first, and that its controls look and act usable.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/csp_solver.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/constraints_screen.dart';
import 'package:crisp_math/screens/sudoku_screen.dart';
import 'package:crisp_math/widgets/graph_value_table_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _open(WidgetTester tester, Widget page,
    {Size size = const Size(1280, 900)}) async {
  SharedPreferences.setMockInitialValues({});
  await AppState().load(force: true);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [AppLocalizationsDelegate()], home: page));
  await tester.pumpAndSettle();
}

/// Waits for work outside the test's clock.
Future<void> _until(WidgetTester tester, bool Function() done) async {
  for (var i = 0; i < 100 && !done(); i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 50));
  }
  expect(done(), isTrue);
}

void main() {
  bool shows(String text) => find.text(text).evaluate().isNotEmpty;

  group('value table', () {
    Future<void> openTable(WidgetTester tester, {Size? size}) => _open(
        tester,
        const Scaffold(
            body: GraphValueTableDialog(
                functions: {0: 'x^2+1', 1: '1/x', 2: 'x/3'})),
        size: size ?? const Size(1280, 900));

    testWidgets('is filled when it opens and follows the interval',
        (tester) async {
      await openTable(tester);
      await _until(tester, () => shows('26'));
      expect(find.text('Generate table'), findsNothing);
      expect(shows('17'), isTrue);
      await tester.enterText(find.widgetWithText(TextField, 'From'), '10');
      await tester.enterText(find.widgetWithText(TextField, 'To'), '12');
      await tester.pump(const Duration(milliseconds: 300));
      await _until(tester, () => shows('145'));
      expect(shows('101'), isTrue);
      expect(shows('26'), isFalse);
    });

    testWidgets('names undefined values and rounds only what it shows',
        (tester) async {
      await openTable(tester);
      await _until(tester, () => shows('undefined'));
      // All functions are side by side: 1/x at -3 and x/3 at -1
      expect(find.text('-0.3333333'), findsNWidgets(2));
      expect(shows('Y1'), isTrue);
      expect(shows('Y3'), isTrue);
      // The copy names the columns and has every digit.
      final copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await tester.tap(find.widgetWithText(TextButton, 'Copy CSV'));
      await tester.pump();
      expect(copied.single, startsWith('x,Y1,Y2,Y3\n'));
      expect(copied.single, contains('0.3333333333333333'));
      expect(copied.single, contains('0.0,1.0,undefined,0.0'));
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('says what is wrong with an interval and recovers',
        (tester) async {
      await openTable(tester);
      final step = find.widgetWithText(TextField, 'Step');
      final copy = find.widgetWithText(TextButton, 'Copy CSV');
      await tester.enterText(step, '-1');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.textContaining('Step > 0'), findsOneWidget);
      expect(tester.widget<TextButton>(copy).onPressed, isNull);
      await tester.enterText(step, '0.001');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(find.textContaining('501'), findsOneWidget);
      await tester.enterText(step, '2.5');
      await tester.pump(const Duration(milliseconds: 300));
      await _until(tester, () => shows('7.25'));
      expect(find.textContaining('501'), findsNothing);
      expect(tester.widget<TextButton>(copy).onPressed, isNotNull);
    });

    testWidgets('fits a phone', (tester) async {
      await openTable(tester, size: const Size(360, 640));
      await _until(tester, () => shows('26'));
      expect(tester.takeException(), isNull);
    });
  });

  group('constraint problems', () {
    testWidgets('a solved cryptarithm shows the sum', (tester) async {
      await _open(tester, const ConstraintsScreen());
      await tester.tap(find.byType(Tab).at(1));
      await tester.pumpAndSettle();
      await tester.showKeyboard(find.byType(TextField));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await _until(tester, () => shows('9567 + 1085 = 10652'));
      // Editing the puzzle leaves the solved one alone.
      await tester.enterText(find.byType(TextField), 'A + B = C');
      await tester.pump();
      expect(shows('9567 + 1085 = 10652'), isTrue);
    });

    test('the cryptarithm examples have solutions', () async {
      for (final puzzle in [
        'BASE + BALL = GAMES',
        'CROSS + ROADS = DANGER',
        'TWO + TWO = FOUR',
      ]) {
        final result = await CspSolver.solveCryptarithm(puzzle);
        expect(result.ok, isTrue, reason: puzzle);
        final numbers = RegExp('[A-Z]+')
            .allMatches(puzzle)
            .map((m) => int.parse(
                m[0]!.split('').map((c) => result.assignment[c]).join()))
            .toList();
        expect(numbers[0] + numbers[1], numbers[2], reason: puzzle);
      }
    });

    testWidgets('examples can be chosen in every language tab',
        (tester) async {
      await _open(tester, const ConstraintsScreen(),
          size: const Size(400, 900));
      for (final tab in [2, 3]) {
        await tester.ensureVisible(find.byType(Tab).at(tab));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(Tab).at(tab));
        await tester.pumpAndSettle();
        String program() =>
            tester.widget<TextField>(find.byType(TextField)).controller!.text;
        final before = program();
        final button = find.widgetWithText(OutlinedButton, 'Examples');
        expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
        await tester.ensureVisible(button);
        await tester.pumpAndSettle();
        await tester.tap(button);
        await tester.pumpAndSettle();
        await tester.tap(find.byWidgetPredicate((w) => w is PopupMenuItem).at(1));
        await tester.pumpAndSettle();
        expect(program(), isNot(before));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('less common actions sit in one menu', (tester) async {
      await _open(tester, const ConstraintsScreen());
      await tester.tap(find.byType(Tab).at(2));
      await tester.pumpAndSettle();
      expect(find.text('Export as FlatZinc'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('constraints-more')));
      await tester.pumpAndSettle();
      expect(find.text('Compare strategies'), findsOneWidget);
      expect(find.text('Show structure'), findsOneWidget);
      await tester.tap(find.text('Export as FlatZinc'));
      await tester.pumpAndSettle();
      expect(find.textContaining('solve satisfy'), findsOneWidget);
    });

    testWidgets('code in the introduction is set as code', (tester) async {
      await _open(tester, const ConstraintsScreen());
      await tester.tap(find.byType(Tab).at(2));
      await tester.pumpAndSettle();
      expect(find.textContaining('vars: x, y in 1..9'), findsOneWidget);
      expect(find.textContaining('`'), findsNothing);
    });
  });

  testWidgets('sudoku: solving comes first and its replay is in sight',
      (tester) async {
    await _open(tester, const SudokuScreen(), size: const Size(1280, 800));
    double top(Finder f) => tester.getTopLeft(f).dy;
    expect(top(find.text('Solve')), lessThan(top(find.text('Generate'))));
    expect(top(find.text('Solve')), lessThan(top(find.text('Regular'))));
    await tester.tap(find.text('Solve'));
    await _until(
        tester, () => find.byTooltip('Next step').evaluate().isNotEmpty);
    expect(tester.getRect(find.byTooltip('Next step')).bottom, lessThan(500));
    // The reasons differ in length; the button stays under the pointer.
    final place = tester.getRect(find.byTooltip('Next step'));
    for (var i = 0; i < 6; i++) {
      await tester.tapAt(place.center);
      await tester.pumpAndSettle();
      expect(tester.getRect(find.byTooltip('Next step')), place);
    }
    expect(find.text('7 / 53'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
