import 'package:crisp_math/screens/statistics_screen.dart';
import 'package:crisp_math/widgets/stat_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Finder field(String label) => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.labelText == label);
  const data = 'Data (comma, space, or newline-separated)';

  Future<void> open(WidgetTester tester, String tab,
      {Size size = const Size(1280, 900)}) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: StatisticsScreen()));
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String label, String text) async {
    await tester.enterText(field(label), text);
    await tester.pumpAndSettle();
  }

  testWidgets('says how many values it read and what it left out',
      (tester) async {
    await open(tester, 'Descriptive');
    expect(find.text('8 values'), findsOneWidget);
    expect(find.byType(HistogramChart), findsOneWidget);
    await type(tester, data, '1, 2, abc, 4');
    expect(find.text('Not a number, left out: abc'), findsOneWidget);
    await type(tester, data, '5, 5');
    expect(find.byType(HistogramChart), findsNothing);
  });

  testWidgets('what was typed is still there after visiting another tab',
      (tester) async {
    await open(tester, 'Descriptive');
    await type(tester, data, '10, 20, 30');
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descriptive'));
    await tester.pumpAndSettle();
    expect(find.text('10, 20, 30'), findsOneWidget);
  });

  testWidgets('regression says what is missing instead of an engine error',
      (tester) async {
    await open(tester, 'Regression');
    await type(tester, 'y values', '1, 2, 3');
    expect(
        find.text('Both lists need the same number of values (now 5 and 3).'),
        findsOneWidget);
    await type(tester, 'x values', '2, 2, 2');
    expect(find.textContaining('there is no slope'), findsOneWidget);
    await type(tester, 'x values', '1, 2, 3');
    await type(tester, 'y values', '3, 1, -1');
    expect(find.text('y = -2·x + 5'), findsOneWidget);
    await type(tester, 'y values', '-3, -1, 1');
    expect(find.text('y = 2·x − 5'), findsOneWidget);
    await type(tester, 'Predict y at x', '10');
    expect(find.text('y ≈ 15'), findsOneWidget);
    await tester.tap(find.text('Exponential'));
    await tester.pumpAndSettle();
    expect(find.textContaining('needs y values above 0'), findsOneWidget);
  });

  testWidgets('two pasted columns fill x and y', (tester) async {
    await open(tester, 'Regression');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? {'text': 'time\tdistance\n1\t2,5\n2\t5\n4\t10'}
            : null);
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await tester.tap(find.byTooltip('Paste from clipboard').first);
    await tester.pumpAndSettle();
    expect(find.text('1, 2, 4'), findsOneWidget);
    expect(find.text('2.5, 5, 10'), findsOneWidget);
    expect(find.text('y = 2.5·x'), findsOneWidget);
  });

  testWidgets('dragging in the normal curve moves x', (tester) async {
    await open(tester, 'Distributions');
    final chart = tester.getRect(find.byType(DensityChart));
    await tester.tapAt(chart.center);
    await tester.pumpAndSettle();
    expect(find.text('0.5'), findsNWidgets(2));
    await tester.tap(find.text('Binomial'));
    await tester.pumpAndSettle();
    expect(find.byType(ProbabilityBarChart), findsOneWidget);
    expect(find.text('0.623047'), findsOneWidget);
    await tester.tap(find.text('Student t'));
    await tester.pumpAndSettle();
    expect(find.text('0.318391'), findsOneWidget);
    // Beyond the upper bound, the upper bound is what moves.
    final t = tester.getRect(find.byType(DensityChart));
    await tester.tapAt(Offset(t.left + 12 + (t.width - 24) * .8, t.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('3.0'), findsNothing);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('0.48495'), findsOneWidget);
  });

  testWidgets('a test leads with its verdict and needs a usable level',
      (tester) async {
    await open(tester, 'Tests');
    const no = 'Not statistically significant at α = 0.05';
    expect(find.text('p = 0.116117'), findsOneWidget);
    expect(tester.getTopLeft(find.text(no)).dy,
        lessThan(tester.getTopLeft(find.text('Sample mean x̄')).dy));
    await type(tester, 'Significance level α', '0,2');
    expect(find.text('Statistically significant at α = 0.2'), findsOneWidget);
    await type(tester, 'Significance level α', '5');
    expect(find.text('Out of range'), findsOneWidget);
    expect(find.textContaining('significant at'), findsNothing);
  });

  testWidgets('a phone picks the test from a list', (tester) async {
    await open(tester, 'Descriptive', size: const Size(390, 844));
    await tester.ensureVisible(find.text('Tests'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tests'));
    await tester.pumpAndSettle();
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.tap(find.text('One-sample t'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paired t').last);
    await tester.pumpAndSettle();
    expect(field('Before'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('mismatched pairs are explained', (tester) async {
    await open(tester, 'Tests');
    await tester.tap(find.text('Paired t'));
    await tester.pumpAndSettle();
    await type(tester, 'After', '1, 2');
    expect(
        find.text('Both lists need the same number of values (now 10 and 2).'),
        findsOneWidget);
  });
}
