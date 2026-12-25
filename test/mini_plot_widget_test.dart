import 'dart:async';
import 'dart:ui' as ui;

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/graph_sampling.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/widgets/mini_plot_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoUiEvaluationEngine extends CalculatorEngine {
  int calls = 0;

  @override
  String evaluate(String expression) {
    calls++;
    throw StateError('Inline sampling must not evaluate on the UI thread.');
  }

  @override
  String substitute(String expression, String variable, String value) {
    calls++;
    throw StateError('Inline sampling must not substitute on the UI thread.');
  }
}

void main() {
  late _NoUiEvaluationEngine engine;
  setUp(() => engine = _NoUiEvaluationEngine());

  PlotSpec spec({String expression = 't^2', double lo = -2, double hi = 2}) =>
      PlotSpec(expression: expression, variable: 't', lo: lo, hi: hi);

  const curve = GraphSamples(curves: [
    [(x: -2, y: 4, ok: true), (x: 0, y: 0, ok: true), (x: 2, y: 4, ok: true)]
  ]);

  Widget app(
    PlotSpec plot,
    Future<GraphSamples> Function(Map<String, dynamic>) sampler, {
    VoidCallback? onOpenGraph,
    double width = 260,
    bool enabled = true,
  }) =>
      MaterialApp(
        localizationsDelegates: const [AppLocalizationsDelegate()],
        theme: ThemeData(colorScheme: const ColorScheme.light(primary: Colors.red)),
        home: Scaffold(
          body: TickerMode(
            enabled: enabled,
            child: Center(
              child: SizedBox(
                width: width,
                child: MiniPlotWidget(
                  spec: plot,
                  engine: engine,
                  sampler: sampler,
                  onOpenGraph: onOpenGraph,
                ),
              ),
            ),
          ),
        ),
      );

  testWidgets('marked points get most of the height', (tester) async {
    Future<GraphSamples> cubic(Map<String, dynamic> _) async =>
        GraphSamples(curves: [
          [
            for (var x = -5.0; x <= 5; x += 0.25)
              (x: x, y: x * x * x - 3 * x, ok: true)
          ]
        ]);
    Widget plot(List<Offset> marks) => MaterialApp(
          localizationsDelegates: const [AppLocalizationsDelegate()],
          home: Center(
            child: SizedBox(
              width: 200,
              child: MiniPlotWidget(
                  key: ValueKey(marks.length),
                  spec: spec(expression: 't^3 - 3*t', lo: -5, hi: 5),
                  engine: engine,
                  sampler: cubic,
                  marks: marks),
            ),
          ),
        );
    PaintPatternPredicate dot(Offset at) => (method, arguments) =>
        method == #drawCircle &&
        ((arguments.first as Offset) - at).distance < 0.01;
    final canvas = find.descendant(
        of: find.byKey(const ValueKey('notepad-mini-plot-canvas')),
        matching: find.byType(CustomPaint));
    await tester.pumpWidget(plot(const [Offset(-1, 2), Offset(1, -2)]));
    await tester.pumpAndSettle();
    // 60 % of their distance above and below them, on a height of 96.
    expect(
        canvas,
        paints
          ..something(dot(const Offset(80, 96 * 2.4 / 8.8)))
          ..something(dot(const Offset(120, 96 * 6.4 / 8.8))));

    // A single point has no height of its own; the whole curve is shown.
    await tester.pumpWidget(plot(const [Offset(0, 0)]));
    await tester.pumpAndSettle();
    expect(canvas, paints..something(dot(const Offset(100, 48))));
  });

  testWidgets('sampling is asynchronous and unchanged rebuilds reuse geometry',
      (tester) async {
    final pending = Completer<GraphSamples>();
    final requests = <Map<String, dynamic>>[];
    Future<GraphSamples> sample(Map<String, dynamic> request) {
      requests.add(request);
      return pending.future;
    }

    await tester.pumpWidget(app(spec(), sample));
    expect(find.text('Updating graph'), findsOneWidget);
    expect(requests, hasLength(1));
    expect(requests.single['functions'], ['x^2']);
    expect(requests.single['xMin'], -2);
    expect(requests.single['xMax'], 2);
    expect(find.text('-2 ≤ t ≤ 2'), findsOneWidget);
    await tester.pumpWidget(app(spec(), sample));
    expect(requests, hasLength(1));

    pending.complete(curve);
    await tester.pump();
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsOneWidget);
    expect(find.text('Updating graph'), findsNothing);
    await tester.pumpWidget(app(spec(), sample));
    expect(requests, hasLength(1));
    expect(engine.calls, 0);
  });

  testWidgets('a previous request cannot draw over a changed expression',
      (tester) async {
    final first = Completer<GraphSamples>();
    final second = Completer<GraphSamples>();
    var requests = 0;
    Future<GraphSamples> sample(Map<String, dynamic> _) =>
        ++requests == 1 ? first.future : second.future;

    await tester.pumpWidget(app(spec(), sample));
    await tester.pumpWidget(app(spec(expression: 'sqrt(-t^2-1)'), sample));
    expect(requests, 2);
    first.complete(curve);
    await tester.pump();
    expect(find.text('Updating graph'), findsOneWidget);
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsNothing);

    second.complete(const GraphSamples(curves: [
      [(x: -2, y: 0, ok: false), (x: 2, y: 0, ok: false)]
    ]));
    await tester.pump();
    expect(find.textContaining('No real values in this range'), findsOneWidget);
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('hidden plots defer changed expressions until visible',
      (tester) async {
    final requests = <Map<String, dynamic>>[];
    Future<GraphSamples> sample(Map<String, dynamic> request) async {
      requests.add(request);
      return curve;
    }

    await tester.pumpWidget(app(spec(), sample));
    await tester.pumpAndSettle();
    expect(requests, hasLength(1));
    await tester.pumpWidget(app(spec(), sample, enabled: false));
    // Hiding a completed chart does not discard its useful geometry.
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsOneWidget);
    await tester.pumpWidget(app(spec(), sample));
    expect(requests, hasLength(1));
    // Changing both visibility and expression in one frame must also defer.
    await tester.pumpWidget(app(spec(expression: '3*t^2'), sample, enabled: false));
    expect(requests, hasLength(1));
    await tester.pumpWidget(app(spec(expression: '3*t^2'), sample));
    await tester.pumpAndSettle();
    expect(requests, hasLength(2));
    expect(requests.last['functions'], ['3*x^2']);
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invalid intervals fail visibly without starting a worker',
      (tester) async {
    var requests = 0;
    Future<GraphSamples> sample(Map<String, dynamic> _) async {
      requests++;
      return curve;
    }

    await tester.pumpWidget(app(spec(lo: 2, hi: -2), sample));
    await tester.pump();
    expect(requests, 0);
    expect(find.text('Could not update the graph.'), findsOneWidget);
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('finite values beyond display limits are not labelled undefined',
      (tester) async {
    Future<GraphSamples> sample(Map<String, dynamic> _) async =>
        const GraphSamples(curves: [
          [(x: -2, y: 1e13, ok: true), (x: 2, y: 1e13, ok: true)]
        ]);
    var opened = 0;
    await tester.pumpWidget(app(spec(expression: '10000000000000'), sample,
        onOpenGraph: () => opened++));
    await tester.pumpAndSettle();
    expect(find.text('Values are outside the supported plot range.'),
        findsOneWidget);
    expect(find.textContaining('No real values'), findsNothing);
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('notepad-mini-plot-open')));
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('worker failure is visible and Retry starts a fresh request',
      (tester) async {
    final first = Completer<GraphSamples>();
    final second = Completer<GraphSamples>();
    var requests = 0;
    Future<GraphSamples> sample(Map<String, dynamic> _) =>
        ++requests == 1 ? first.future : second.future;

    await tester.pumpWidget(app(spec(), sample));
    first.completeError(StateError('Worker failed'));
    await tester.pump();
    expect(find.text('Could not update the graph.'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(requests, 2);
    expect(find.text('Updating graph'), findsOneWidget);
    second.complete(curve);
    await tester.pump();
    expect(find.byKey(const ValueKey('notepad-mini-plot-canvas')), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('tap and keyboard can open the connected full graph',
      (tester) async {
    var opened = 0;
    Future<GraphSamples> sample(Map<String, dynamic> _) async => curve;
    await tester.pumpWidget(app(spec(), sample, onOpenGraph: () => opened++));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notepad-mini-plot-canvas')));
    expect(opened, 1);
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(opened, 2);
    expect(find.text('View linked graph'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a plotted image owns its label and chart-sized semantic bounds',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      Future<GraphSamples> sample(Map<String, dynamic> _) async => curve;
      await tester.pumpWidget(app(spec(), sample, onOpenGraph: () {}));
      await tester.pumpAndSettle();

      final chart = tester.getSemantics(
          find.byKey(const ValueKey('notepad-mini-plot-semantics')));
      expect(chart.label, 'Graphing: t^2; -2 ≤ t ≤ 2');
      expect(chart.flagsCollection.isImage, isTrue);
      expect(chart.rect.width, closeTo(260, 0.01));
      expect(chart.rect.height, closeTo(96, 0.01));
      final action = tester.getSemantics(
          find.byKey(const ValueKey('notepad-mini-plot-open')));
      expect(action.label, 'View linked graph');
      expect(action.flagsCollection.isButton, isTrue);
      expect(action.id, isNot(chart.id),
          reason: 'The graph description and navigation action are separate.');
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('late worker failure after removing a row is ignored',
      (tester) async {
    final pending = Completer<GraphSamples>();
    await tester.pumpWidget(app(spec(), (_) => pending.future));
    await tester.pumpWidget(const SizedBox.shrink());
    pending.completeError(StateError('Late worker failure'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('undefined samples leave a visible gap between valid segments',
      (tester) async {
    Future<GraphSamples> sample(Map<String, dynamic> _) async =>
        const GraphSamples(curves: [
          [
            (x: 0, y: 1, ok: true),
            (x: 1, y: 1, ok: true),
            (x: 2, y: 0, ok: false),
            (x: 3, y: 1, ok: true),
            (x: 4, y: 1, ok: true),
          ]
        ]);
    await tester.pumpWidget(app(spec(lo: 0, hi: 4), sample, width: 200));
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('notepad-mini-plot-canvas')));
    final pixels = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
          .buffer
          .asUint8List();
      List<int> pixel(int x) {
        final offset = ((image.height ~/ 2) * image.width + x) * 4;
        return bytes.sublist(offset, offset + 4);
      }

      final result = [pixel(image.width ~/ 8), pixel(image.width ~/ 2)];
      image.dispose();
      return result;
    });
    final curvePixel = pixels![0], gapPixel = pixels[1];
    expect(curvePixel[0], greaterThan(curvePixel[1]));
    expect(curvePixel[3], greaterThan(0));
    expect(gapPixel[3], 0,
        reason: 'No curve segment may bridge an undefined sample.');
  });
}
