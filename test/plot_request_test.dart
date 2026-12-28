import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/graph_expression.dart';
import 'package:crisp_math/engine/plot_request.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/screens/graphing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('what is drawn, and where', () {
    void reads(String typed, List<String>? plots, [double? from, double? to]) {
      final read = readPlotRequest(typed);
      expect(read?.plots, plots, reason: typed);
      if (plots == null) return;
      expect(read!.from, from == null ? isNull : closeTo(from, 1e-12), reason: typed);
      expect(read.to, to == null ? isNull : closeTo(to, 1e-12), reason: typed);
    }

    reads('plot x^2', ['x^2']);
    reads('Plot y = 2x + 1', ['y = 2x + 1']);
    reads('graph sin(x), cos(x)', ['sin(x)', 'cos(x)']);
    reads('plot sin(x) and cos(x)', ['sin(x)', 'cos(x)']);
    reads('plot the graph of x^2', ['x^2']);
    reads('graph of x^2', ['x^2']);
    reads('zeichne die Funktion x^2 von -2 bis 2', ['x^2'], -2, 2);
    reads('plot sin(x) from 0 to 2pi', ['sin(x)'], 0, 6.283185307179586);
    reads('plot sin(x) from -pi to pi', ['sin(x)'], -3.141592653589793,
        3.141592653589793);
    reads('plot sin(x), x/2 from-2pi to 2pi', ['sin(x)', 'x/2'],
        -6.283185307179586, 6.283185307179586);
    reads('plot x from -3 to-1', ['x'], -3, -1);
    reads('trace x^2 de 0 à 3', ['x^2'], 0, 3);
    reads('dibuja x^2 desde 0 hasta 3', ['x^2'], 0, 3);
    reads('plot(x^2)', ['x^2']);
    reads('plot(x^2, x, -5, 5)', ['x^2'], -5, 5);
    reads('plot(max(x, 1), -5, 5)', ['max(x, 1)'], -5, 5);
    reads('plot (x+1)(x-1)', ['(x+1)(x-1)']);
    reads('plot x^2 + y^2 = 9', ['x^2 + y^2 = 9']);
    reads('plot (1, 2), (3, 4)', ['(1, 2), (3, 4)']);
    reads('plot x^2, x > 0', ['x^2, x > 0']);

    // Everything else stays with the calculator.
    reads('plot', null);
    reads('plot = 5', null);
    reads('plotted', null);
    reads('trace([[1, 2], [3, 4]])', null);
    reads('trace M', null);
    reads('sin(x)', null);
    reads('2 + 2', null);
    // From high to low is no range; the words then are reported.
    expect(readPlotRequest('plot x from 5 to 1')!.from, isNull);
    for (final text in ['x/2 from 5 to 1', 'x from a to b', 'sin(x) von 2']) {
      expect(GraphExpression.read(text).problem, GraphProblem.unknownWords,
          reason: text);
    }
  });

  test('a function of the calculator is drawn by its name', () {
    String? body(String name) => name == 'f' ? 'x^2 + 1' : null;
    expect(readPlotRequest('plot f', body: body)!.plots, ['x^2 + 1']);
    expect(readPlotRequest('plot f(x), x', body: body)!.plots, ['x^2 + 1', 'x']);
    expect(readPlotRequest('plot g(x)', body: body)!.plots, ['g(x)']);
  });

  group('in the app', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues(
          {'crisp.onboardingDismissed': true});
      await AppState().load(force: true);
      AppState()
        ..clearAllFunctions()
        ..clearHistory();
    });

    Future<void> type(WidgetTester tester, String text) async {
      for (final c in text.split('')) {
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: c);
      }
      await tester.pump(const Duration(milliseconds: 400));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 30)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('plot opens the graph with its range and its letters',
        (tester) async {
      AppState().setVariable('a', '3');
      await tester.pumpWidget(const CrispMathApp());
      await tester.pumpAndSettle();
      await type(tester, 'plot a*x^2 from 0 to 4');
      expect(AppState().graphFunctions.first.replaceAll(' ', ''), 'a*x^2');
      expect(AppState().getParameter(0, 'a'), 3);
      expect(find.byType(GraphingScreen), findsOneWidget);
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((p) => p.painter)
          .whereType<GraphPainter>()
          .single;
      final box = tester.getSize(find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is GraphPainter));
      final unit = 25 * painter.scale;
      expect((-box.width / 2 - painter.offset.dx) / unit, closeTo(0, 1e-6));
      expect((box.width / 2 - painter.offset.dx) / unit, closeTo(4, 1e-6));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('what cannot be drawn says why and stays here',
        (tester) async {
      await tester.pumpWidget(const CrispMathApp());
      await tester.pumpAndSettle();
      await type(tester, 'plot hello world');
      expect(AppState().graphFunctions.every((f) => f.isEmpty), isTrue);
      expect(AppState().history.single.result, contains('hello'));
      expect(find.byType(GraphingScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  test('the curves of a calculation', () {
    const cases = {
      ('sin(x)/x', 'sin(x)/x'): ['sin(x)/x'],
      // Both sides meet at the solutions.
      ('x^2 = 2x+3', 'x = {-1, 3}'): ['x^2', '2x+3'],
      ('x^2-5x+6=0', 'x = {2, 3}'): ['x^2-5x+6'],
      ('solve x^2 = 9', 'x = {-3, 3}'): ['x^2', 'y = 9'],
      ('sin(x)=1/2', 'x = pi/6'): ['sin(x)', 'y = 1/2'],
      ('sqrt(x)=4', 'x = 16'): ['sqrt(x)', 'y = 4'],
      ('f(x)=x^2+1', 'Defined f(x)'): ['x^2+1'],
      // Numbers, areas, values, two unknowns, letters with a value of their own
      ('2+2', '4'): <String>[],
      ('4 m x 5 m', '20 m²'): <String>[],
      ('5 x 3', '15'): <String>[],
      ('x+1', '6'): <String>[],
      ('x=5', 'Stored x = 5'): <String>[],
      ('x + y = 3', 'y = 3 - x'): <String>[],
      ('a*x^2', 'a*x^2'): <String>[],
      ('x>2', 'x > 2'): <String>[],
    };
    cases.forEach((asked, curves) =>
        expect(curvesOf(asked.$1, asked.$2), curves, reason: asked.$1));
  });
}
