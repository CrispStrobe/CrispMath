// The searchable library: examples hold, search finds, the dialog inserts.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/calc_library.dart';
import 'package:crisp_math/widgets/calculator_library_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('syntax examples and unit examples hold', () {
    for (final e in calcLibrary) {
      if (e.kind == LibraryKind.functions) continue; // calc_catalogue_test
      final got = ExtendedCalculator.tryEvaluate(e.example);
      expect(got, isNotNull, reason: e.example);
      expect(got!.isError, isFalse, reason: '${e.example}: ${got.text}');
      if (e.kind == LibraryKind.syntax) {
        expect(got.text, e.result, reason: e.example);
      }
    }
  });

  test('every unit names the quantity it measures', () {
    expect([
      for (final e in calcLibrary)
        if (e.kind == LibraryKind.units && e.group.isEmpty) e.title
    ], isEmpty);
  });

  test('search ranks names before descriptions', () {
    expect(searchCalcLibrary('parsec').first.title, 'pc');
    expect(searchCalcLibrary('bessely').first.title, startsWith('bessely('));
    expect(searchCalcLibrary('planck', LibraryKind.constants).first.title,
        'planck');
    expect(searchCalcLibrary('no-such-thing'), isEmpty);
    expect(searchCalcLibrary(''), hasLength(calcLibrary.length));
  });

  testWidgets('a result is inserted into the calculator', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const CalculatorLibraryDialog()),
                child: const Text('Open')))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'geodistance');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    await tester.tap(find.byIcon(Icons.input));
    await tester.pumpAndSettle();
    expect(find.byType(CalculatorLibraryDialog), findsNothing);
    expect(AppState().consumePendingInsert(), startsWith('round(geodistance('));
  });
}
