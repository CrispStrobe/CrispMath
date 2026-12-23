// The searchable library: examples hold, search finds, the dialog inserts.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/calc_library.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/widgets/calculator_library_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

  Future<void> open(WidgetTester tester, {Locale? locale}) async {
    await tester.pumpWidget(MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('de')],
        localizationsDelegates: const [
          AppLocalizationsDelegate(),
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => const CalculatorLibraryDialog()),
                child: const Text('Open')))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
  });

  testWidgets('the entry itself is inserted at the cursor', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), 'geodistance');
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(find.byType(CalculatorLibraryDialog), findsNothing);
    expect(AppState().pendingInsertAtCursor, isTrue);
    expect(AppState().consumePendingInsert(), 'geodistance(|)');
    // An example still replaces the input.
    AppState().requestInsertExpression('1 + 1');
    expect(AppState().pendingInsertAtCursor, isFalse);
    AppState().consumePendingInsert();
  });

  testWidgets('used entries come first the next time', (tester) async {
    await open(tester);
    expect(find.text('Recently used'), findsNothing);
    await tester.enterText(find.byType(TextField), 'planck_length');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile).first);
    await tester.pumpAndSettle();
    expect(AppState().consumePendingInsert(), 'l_P');
    await AppState().load(force: true);
    await open(tester);
    expect(find.text('Recently used'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(ListTile).first,
            matching: find.text('l_P')),
        findsOneWidget);
  });

  test('the list of used entries is short and has no repeats', () {
    for (var i = 0; i < 30; i++) {
      AppState().rememberLibraryEntry('units:$i');
    }
    AppState().rememberLibraryEntry('units:25');
    expect(AppState().libraryRecents, hasLength(10));
    expect(AppState().libraryRecents.take(3), ['units:25', 'units:29', 'units:28']);
  });

  testWidgets('descriptions follow the language', (tester) async {
    await open(tester, locale: const Locale('de'));
    await tester.enterText(find.byType(TextField), 'Seemeile');
    await tester.pumpAndSettle();
    expect(find.textContaining('Seemeile · Länge'), findsOneWidget);
  });
}
