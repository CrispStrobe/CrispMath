// The arrow keys in menus on the web, and the unit converter and the constants
// opened from the Analysis tab.

import 'dart:math' as math;

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/converter_units.dart';
import 'package:crisp_math/engine/currency_evaluator.dart';
import 'package:crisp_math/localization/calc_library_texts.dart';
import 'package:crisp_math/widgets/calculator_library_dialog.dart';
import 'package:crisp_math/widgets/function_reference_dialog.dart';
import 'package:crisp_math/widgets/worked_examples_dialog.dart';
import 'package:crisp_math/widgets/list_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/widgets/constants_dialog.dart';
import 'package:crisp_math/widgets/menu_keys.dart';
import 'package:crisp_math/widgets/unit_converter_dialog.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget body) =>
      tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizationsDelegate()],
        supportedLocales: const [Locale('en')],
        // What the arrow keys mean in a browser.
        shortcuts: {
          ...WidgetsApp.defaultShortcuts,
          const SingleActivator(LogicalKeyboardKey.arrowDown):
              const ScrollIntent(direction: AxisDirection.down),
          const SingleActivator(LogicalKeyboardKey.arrowUp):
              const ScrollIntent(direction: AxisDirection.up),
        },
        actions: {
          ...WidgetsApp.defaultActions,
          ScrollIntent: MenuArrowKeys(),
        },
        home: Scaffold(body: body),
      ));

  testWidgets('arrow keys choose in a menu where they would scroll',
      (tester) async {
    String? chosen;
    await pump(
        tester,
        PopupMenuButton<String>(
          onSelected: (value) => chosen = value,
          itemBuilder: (_) => [
            for (final name in ['one', 'two', 'three'])
              PopupMenuItem(value: name, child: Text(name)),
          ],
        ));
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    for (final key in [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.enter,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(chosen, 'two');
  });

  testWidgets('arrow keys still scroll a page', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pump(
        tester,
        ListView(controller: scroll, children: [
          const TextButton(
              autofocus: true, onPressed: _nothing, child: Text('first')),
          for (var i = 0; i < 80; i++) Text('$i'),
        ]));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('the unit converter reads calculated numbers', (tester) async {
    await pump(tester, const UnitConverterDialog());
    String result() => tester
        .widget<SelectableText>(find.byKey(const ValueKey('unit-result')))
        .data!;
    expect(double.parse(result()), closeTo(0.621371, 1e-6));
    for (final (input, expected) in [
      ('1.609344', '1'),
      ('0,804672', '0.5'),
      ('1.609344/4', '0.25'),
      // No number, so no result either.
      ('1 2', '–'),
      ('abc', '–'),
      ('', '–'),
    ]) {
      await tester.enterText(find.byType(TextField), input);
      await tester.pump();
      expect(result(), expected, reason: input);
    }
    await tester.enterText(find.byType(TextField), '2');
    await tester.tap(find.byIcon(Icons.swap_vert));
    await tester.pump();
    expect(result(), '3.218688');

    // Every kind starts with a pair people ask for.
    for (final (kind, expected) in [
      ('Temperature', '35.6'),
      ('Time', '120'),
      ('Velocity', '1.242742'),
    ]) {
      await tester.tap(find.text(kind));
      await tester.pumpAndSettle();
      expect(double.parse(result()), closeTo(double.parse(expected), 1e-6),
          reason: kind);
    }
  });

  testWidgets('long lists take the whole screen of a phone', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    for (final dialog in const <Widget>[
      CalculatorLibraryDialog(),
      FunctionReferenceDialog(),
      WorkedExamplesDialog(),
      ConstantsDialog(),
    ]) {
      await pump(
          tester,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () =>
                      showDialog<void>(context: context, builder: (_) => dialog),
                  child: const Text('open'))));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      final list = tester.getSize(find.byType(Scrollable).last);
      expect(list.width, greaterThan(340), reason: '$dialog');
      expect(list.height, greaterThan(500), reason: '$dialog');
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Close'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byType(ListDialog), findsNothing);
    }
  });

  testWidgets('the unit converter has money, data, energy and fuel',
      (tester) async {
    CurrencyEvaluator.current = null;
    addTearDown(() => CurrencyEvaluator.current = null);
    await pump(tester, const UnitConverterDialog());
    String result() => tester
        .widget<SelectableText>(find.byKey(const ValueKey('unit-result')))
        .data!;
    Future<void> kind(String name) async {
      await tester.ensureVisible(find.text(name));
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField), '10');
    await kind('Currency');
    expect(result(), '9.20');
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    for (final (name, expected) in [
      ('Data', 10e9 / math.pow(2, 30)),
      ('Energy', 36.0),
      ('Power', 10000 / 735.49875),
      ('Pressure', 145.0377377),
      // Ten litres are 23.5 miles to the gallon, and the other way round.
      ('Fuel', 23.5214583),
    ]) {
      await kind(name);
      expect(double.parse(result()), closeTo(expected, 1e-6), reason: name);
      expect(find.byIcon(Icons.refresh), findsNothing);
    }
    await tester.tap(find.byIcon(Icons.swap_vert));
    await tester.pump();
    expect(double.parse(result()), closeTo(23.5214583, 1e-6));
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    expect(result(), '–');
  });

  test('the converter agrees with the calculator, in every unit', () {
    for (final kind in ConverterKind.values) {
      final (units, from, to) = converterUnits(kind);
      expect(units, containsAll([from, to]), reason: '$kind');
      for (final unit in units) {
        expect(unit.fromBase(unit.toBase(7)), closeTo(7, 1e-9),
            reason: unit.symbol);
        final name = unit.name
            .replaceAll('metre', 'meter')
            .replaceAll('litre', 'liter');
        // Translated, though it may be the same word.
        expect(
            libraryTexts.containsKey(name) || libraryTextFor('de', name) != name,
            isTrue,
            reason: name);
      }
      if (const {
        ConverterKind.currency, ConverterKind.data, ConverterKind.energy, //
        ConverterKind.power, ConverterKind.pressure,
      }.contains(kind)) {
        for (final unit in units) {
          final own = double.parse(ExtendedCalculator.evaluate(
                  '3 ${from.symbol} to ${unit.symbol}')
              .text
              .split(' ')
              .first);
          expect(unit.fromBase(from.toBase(3)),
              closeTo(own, own.abs() * 1e-6),
              reason: unit.symbol);
        }
      }
    }
  });

  testWidgets('constants show every digit and copy with a tap',
      (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await pump(tester, const ConstantsDialog());
    await tester.enterText(find.byType(TextField), 'speed of light');
    await tester.pumpAndSettle();
    // Exact by definition; a rounded 2.997925 is a different number.
    final light = find.text('2.99792458 × 10⁸ m/s');
    expect(light, findsOneWidget);
    await tester.tap(light);
    await tester.pump();
    expect(double.parse(copied.single), 299792458);
    await tester.pump(const Duration(seconds: 3));
  });
}

void _nothing() {}
