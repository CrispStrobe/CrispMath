import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/screens/curve_analysis_input_screen.dart';
import 'package:crisp_math/screens/graphing_screen.dart';
import 'package:crisp_math/widgets/calculator_keypad.dart';
import 'package:crisp_math/widgets/latex_input_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
    AppState().clearAllFunctions();
  });

  final plot = find
      .byWidgetPredicate((w) => w is CustomPaint && w.painter is GraphPainter);
  GraphPainter painter(WidgetTester tester) =>
      tester.widget<CustomPaint>(plot).painter! as GraphPainter;

  /// The curves are sampled outside of the test's clock.
  Future<void> sampled(WidgetTester tester, bool Function(GraphPainter) ready) async {
    for (var i = 0; i < 40 && !ready(painter(tester)); i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(ready(painter(tester)), isTrue);
  }

  Future<void> pump(WidgetTester tester, List<String> functions,
      {Size size = const Size(390, 800), String locale = 'en'}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final (i, f) in functions.indexed) {
      AppState().updateFunction(i, f);
    }
    await tester.pumpWidget(MaterialApp(
      locale: Locale(locale),
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: [Locale(locale)],
      home: const GraphingScreen(),
    ));
    await tester.pump();
    if (functions.isNotEmpty) {
      await sampled(tester, (p) => p.samples.markers.any((m) => m.isNotEmpty) ||
          p.samples.shapes.any((s) => !s.isEmpty));
    }
  }

  String readout(WidgetTester tester) => tester
      .widget<Text>(find.byKey(const ValueKey('graph-trace-readout')))
      .data!;
  Offset at(WidgetTester tester, double x, double y) {
    final p = painter(tester), box = tester.getRect(plot);
    return box.center +
        p.offset +
        Offset(x * 25 * p.scale, -y * 25 * p.scale * p.yRatio);
  }

  testWidgets('a wide window has the functions beside the plot',
      (tester) async {
    await pump(tester, ['a*x', 'x + 2'], size: const Size(1200, 800));
    final side = tester.getRect(find.byKey(const ValueKey('graph-side')));
    expect(tester.getRect(plot).left, greaterThanOrEqualTo(side.right));
    expect(tester.getRect(plot).bottom, 800);
    Rect menu(int slot) =>
        tester.getRect(find.byKey(ValueKey('graph-function-actions-$slot')));
    expect(menu(0).top, lessThan(120));
    // The slider stands between its function and the next one.
    final slider = tester.getRect(find.byType(Slider));
    expect(slider.top, greaterThanOrEqualTo(menu(0).bottom));
    expect(slider.bottom, lessThanOrEqualTo(menu(1).top));

    tester.view.physicalSize = const Size(700, 800);
    await tester.pump();
    expect(find.byKey(const ValueKey('graph-side')), findsNothing);
    expect(menu(0).top, greaterThanOrEqualTo(tester.getRect(plot).bottom));
  });

  testWidgets('a phone on its side has functions, then keys, beside the plot',
      (tester) async {
    await pump(tester, ['x^2', 'x + 2'], size: const Size(760, 390));
    expect(tester.takeException(), isNull);
    final side = tester.getRect(find.byKey(const ValueKey('graph-side')));
    expect(tester.getRect(plot).left, greaterThanOrEqualTo(side.right));
    expect(tester.getRect(plot).height, greaterThan(300));

    await tester.tap(find.byType(LatexInputField));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('graph-side')), findsNothing);
    final keys = tester.getRect(find.byType(CalculatorKeypad));
    expect(tester.getRect(plot).right, lessThanOrEqualTo(keys.left));
    expect(tester.getRect(find.byType(LatexInputField)).right,
        lessThanOrEqualTo(keys.left));
    expect(tester.getRect(plot).height, greaterThan(150));
    expect(keys.height, greaterThan(250));
  });

  for (final size in const [Size(1200, 800), Size(390, 800)]) {
    testWidgets('the dot hides a curve and shows it again ($size)',
        (tester) async {
      await pump(tester, ['x^2', 'x + 2'], size: size);
      final dot = find.byKey(const ValueKey('graph-visible-0'));
      expect(painter(tester).functions, ['x^2', 'x + 2']);
      await tester.tap(dot);
      await tester.pump();
      expect(painter(tester).functions, ['x + 2']);
      // The second curve keeps its colour.
      expect(painter(tester).functionIndices, [1]);
      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

      // It stays hidden after a restart, and what is changed is shown.
      await AppState().load(force: true);
      await tester.pump();
      expect(AppState().hiddenGraphs, {0});
      AppState().updateFunction(0, 'x^3');
      await tester.pump();
      expect(painter(tester).functions, ['x^3', 'x + 2']);

      await tester.tap(dot);
      await tester.pump();
      await tester.tap(dot);
      await tester.pump();
      expect(painter(tester).functions, ['x^3', 'x + 2']);
    });
  }

  testWidgets('a curve is analysed with the numbers of its sliders',
      (tester) async {
    AppState().setParameter(0, 'a', 3);
    await pump(tester, ['a*x^2'], size: const Size(1200, 800));
    await tester.tap(find.byKey(const ValueKey('graph-function-actions-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.analytics_outlined).last);
    // The analysis has begun, with a circle that turns.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    final screen = tester.widget<CurveAnalysisInputScreen>(
        find.byType(CurveAnalysisInputScreen));
    expect(screen.initialFunction, isNot(contains('a')));
    expect(screen.initialFunction, contains('3'));
  });

  testWidgets('a tap on a meeting point names it, a tap beside it does not',
      (tester) async {
    await pump(tester, ['x^2', 'x + 2']);
    expect(painter(tester).named, isNull);
    await tester.tapAt(at(tester, 2, 4) + const Offset(5, 5));
    await tester.pump();
    final named = painter(tester).named!;
    expect(named.kind, 'cross');
    expect(named.x, closeTo(2, 1e-6));
    expect(named.y, closeTo(4, 1e-6));
    await tester.tapAt(at(tester, -5, -5));
    await tester.pump();
    expect(painter(tester).named, isNull);
  });

  testWidgets('the tangent follows the finger and the arrow keys',
      (tester) async {
    await pump(tester, ['x^2 - 1']);
    await tester.tap(find.byTooltip('Trace curve'));
    await tester.pump();
    await tester.tap(find.text('Tangent'));
    await tester.pump();
    await tester.tapAt(at(tester, 1, 2));
    await tester.pump();
    expect(readout(tester), 'x = 1, y = 0\nslope = 2\ny = 2x - 2');
    expect(painter(tester).slope, closeTo(2, 1e-9));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(readout(tester), startsWith('x = 1.1, y = 0.21\nslope = 2.2'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging along a curve shades and measures the area',
      (tester) async {
    await pump(tester, ['x^2', 'x + 2']);
    await tester.tap(find.byTooltip('Trace curve'));
    await tester.pump();
    await tester.ensureVisible(find.text('Area'));
    await tester.tap(find.text('Area'));
    await tester.pump();
    // Something is there before the first touch.
    expect(painter(tester).area, isNotEmpty);

    Future<void> drag(double from, double to) async {
      final gesture = await tester.startGesture(at(tester, from, -3));
      await gesture.moveTo(at(tester, to, -3));
      await gesture.up();
      await tester.pump();
    }

    await drag(-3, 0);
    expect(readout(tester), '-3 ≤ x ≤ 0\n∫ = 9');
    // The edge at 0 is taken and moved.
    await drag(0, 3);
    expect(readout(tester), '-3 ≤ x ≤ 3\n∫ = 18');

    await tester.ensureVisible(find.byKey(const ValueKey('graph-area-to')));
    await tester.tap(find.byKey(const ValueKey('graph-area-to')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('to Y2').last);
    await tester.pumpAndSettle();
    await drag(-3, -1);
    await drag(3, 2);
    expect(readout(tester), '-1 ≤ x ≤ 2\nArea = 4.5');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a slider plays, stops at a touch and takes a typed value',
      (tester) async {
    await pump(tester, ['a*x^2']);
    double a() => AppState().getParameter(0, 'a');
    expect(a(), 1);
    await tester.tap(find.byTooltip('Animate a'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final moved = a();
    expect(moved, greaterThan(1.5));
    // It turns at the end.
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(seconds: 1));
      expect(a().abs(), lessThanOrEqualTo(10));
    }
    expect(a(), lessThan(9));
    await tester.tap(find.byTooltip('Stop a'));
    await tester.pump();
    final stopped = a();
    await tester.pump(const Duration(seconds: 1));
    expect(a(), stopped);

    await tester.tap(find.byTooltip('Value of a'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '2,5');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(a(), 2.5);
    await tester.tap(find.byTooltip('Value of a'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '25');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(a(), 25);
    expect(tester.widget<Slider>(find.byType(Slider)).max, 100);
    expect(tester.takeException(), isNull);
  });

  testWidgets('points from a table are shown and get their curve',
      (tester) async {
    await pump(tester, []);
    await tester.tap(find.byTooltip('Graph options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Data points…'));
    await tester.pumpAndSettle();
    final show = find.widgetWithText(FilledButton, 'Show points');
    await tester.enterText(find.byType(TextField).last, '10\t21\n20\tx\n');
    await tester.pump();
    expect(tester.widget<FilledButton>(show).onPressed, isNull);
    expect(find.text('Each line needs one or two numbers.'), findsOneWidget);
    await tester.enterText(
        find.byType(TextField).last, '10\t21\n20\t41\n30\t61');
    await tester.pump();
    expect(find.text('3 points'), findsOneWidget);
    await tester.tap(show);
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions.first, '(10, 21), (20, 41), (30, 61)');
    // All of them are in view.
    final box = tester.getRect(plot);
    expect(box.contains(at(tester, 10, 21)), isTrue);
    expect(box.contains(at(tester, 30, 61)), isTrue);

    await tester.tap(find.byKey(const ValueKey('graph-function-actions-0')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fit a curve'));
    await tester.pumpAndSettle();
    expect(find.text('R² = 1.0000'), findsWidgets);
    await tester.tap(find.text('Line'));
    await tester.pumpAndSettle();
    expect(AppState().graphFunctions[1], '2*x + 1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('no tap action covers the plot for a screen reader',
      (tester) async {
    final handle = tester.ensureSemantics();
    // Only the whole app has the node that the action went to.
    SharedPreferences.setMockInitialValues(
        {'crisp.onboardingDismissed': true});
    await AppState().load(force: true);
    AppState().clearAllFunctions();
    AppState().updateFunction(0, 'x^2');
    await tester.pumpWidget(const CrispMathApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Graphing').last);
    await tester.pumpAndSettle();
    for (final tracing in [false, true]) {
      if (tracing) {
        await tester.tap(find.byTooltip('Trace curve'));
        await tester.pump();
      }
      final area = tester.getRect(plot);
      void look(SemanticsNode node) {
        if (node.getSemanticsData().hasAction(SemanticsAction.tap)) {
          expect(node.rect.height, lessThan(area.height),
              reason: node.toStringShort());
        }
        node.visitChildren((child) {
          look(child);
          return true;
        });
      }

      look(tester.binding.renderViews.first.debugSemantics!);
    }
    handle.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('functions have no fit', (tester) async {
    await pump(tester, ['x^2']);
    await tester.tap(find.byKey(const ValueKey('graph-function-actions-0')));
    await tester.pumpAndSettle();
    expect(find.text('Fit a curve'), findsNothing);
  });

  for (final locale in ['de', 'fr', 'es']) {
    testWidgets('the tools fit on a phone, $locale', (tester) async {
      await pump(tester, ['x^2', 'a*x + 2'],
          size: const Size(320, 640), locale: locale);
      await tester.tap(find.byIcon(Icons.gps_not_fixed));
      await tester.pump();
      for (final tool in GraphTool.values) {
        tester
            .widget<SegmentedButton<GraphTool>>(
                find.byType(SegmentedButton<GraphTool>))
            .onSelectionChanged!({tool});
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(readout(tester), contains('x'));
      }
    });
  }
}
