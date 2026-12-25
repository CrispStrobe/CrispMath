import 'package:crisp_math/widgets/stat_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ticks stand on round numbers', () {
    expect(niceTicks(0, 10, 5), [0, 2, 4, 6, 8, 10]);
    expect(niceTicks(-1, 1, 4), [-1, -.5, 0, .5, 1]);
    expect(tickLabel(.30000000000000004, .1), '0.3');
    expect(tickLabel(1500, 500), '1500');
    expect(tickLabel(1.5e12, 5e11), '1.5e12');
  });

  test('every value is counted once', () {
    for (final (data, iqr) in [
      (<double>[2, 4, 4, 4, 5, 5, 7, 9], 1.5),
      (<double>[1, 1, 4, 4, 5], 3.0),
      (<double>[0, .1, .2, .25, 10], .2),
      (<double>[1e12, 1e12 + 1e6, 1e12 + 2e6], 1e6),
      ([for (var i = 0; i < 1000; i++) (i * 37 % 101) / 7], 7.0),
    ]) {
      final bins = HistogramBins.of(data, iqr: iqr)!;
      expect(bins.counts.fold(0, (a, b) => a + b), data.length);
      expect(bins.counts.length, lessThan(40));
      expect(bins.start, lessThanOrEqualTo(data.first));
      for (var i = 0; i < bins.counts.length; i++) {
        final from = bins.start + i * bins.width, to = from + bins.width;
        expect(bins.counts[i],
            data.where((v) => v >= from - 1e-9 && v < to - 1e-9).length,
            reason: bins.label(i));
      }
    }
  });

  test('a larger sample gets enough bars to show its shape', () {
    final data = [for (var i = 0; i < 80; i++) 30 + (i * 37 % 80) / 2 + .25];
    final bins = HistogramBins.of(data, iqr: 12.5)!;
    expect(bins.width, 5);
    expect(bins.counts, [10, 10, 10, 10, 10, 10, 10, 10]);
  });

  test('small whole numbers each get a bar', () {
    final bins = HistogramBins.of([2, 4, 4, 4, 5, 5, 7, 9], iqr: 1.5)!;
    expect(bins.counts, [1, 0, 3, 2, 0, 1, 0, 1]);
    expect(bins.label(2), '4');
  });

  test('nothing to lay out makes no histogram', () {
    expect(HistogramBins.of([3, 3, 3], iqr: 0), isNull);
    expect(HistogramBins.of([3], iqr: 0), isNull);
    expect(HistogramBins.of([1e200, 2e200], iqr: 1e200), isNull);
    expect(HistogramBins.of([1e-200, 2e-200], iqr: 1e-200), isNull);
  });

  testWidgets('dragging gives the number under the pointer', (tester) async {
    final dragged = <double>[];
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: SizedBox(
          width: 424,
          child: DensityChart(
            density: (x) => 1,
            min: -4,
            max: 4,
            shadeFrom: double.negativeInfinity,
            shadeTo: 1,
            semanticLabel: 'chart',
            onDrag: (x, _) => dragged.add(x),
          ),
        ),
      ),
    ));
    final box = tester.getRect(find.byType(DensityChart));
    await tester.tapAt(Offset(box.left + 12 + 300, box.center.dy));
    expect(dragged.last, 2);
    await tester.tapAt(Offset(box.left + 1, box.center.dy));
    expect(dragged.last, -4);
  });

  testWidgets('a bar is picked for each whole number', (tester) async {
    final picked = <int>[];
    await tester.pumpWidget(MaterialApp(
      home: Center(
        child: SizedBox(
          width: 424,
          child: ProbabilityBarChart(
            probability: (k) => .1,
            first: 3,
            last: 12,
            upTo: 5,
            format: (v) => '$v',
            semanticLabel: 'chart',
            onPick: picked.add,
          ),
        ),
      ),
    ));
    final box = tester.getRect(find.byType(ProbabilityBarChart));
    for (final x in [13.0, 12 + 60.0, 423.0]) {
      await tester.tapAt(Offset(box.left + x, box.center.dy));
    }
    expect(picked, [3, 4, 12]);
    expect(tester.takeException(), isNull);
  });
}
