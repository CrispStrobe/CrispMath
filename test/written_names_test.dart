// `monthly rent`, `Größe`, `α`: names as people write them, and units in words.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_completion.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/engine/usual_units.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:crisp_math/utils/everyday_questions.dart';
import 'package:crisp_math/utils/local_words.dart';
import 'package:crisp_math/utils/result_style.dart';
import 'package:crisp_math/utils/written_names.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _engine = CalculatorEngine();
final _evaluator = NotepadEvaluator(
    dispatcher: NotepadDispatcher(
            yieldLocalWork: false,
            formatNumber: const ResultStyle(digits: ResultStyle.maxDigits).format,
            evaluateExpression: (e) async => _engine.evaluate(e))
        .evaluate);

NotepadDocument _doc(List<String> lines) => NotepadDocument.fresh(name: 'n')
  ..lines.clear()
  ..lines.addAll([for (final s in lines) NotepadLine.fresh(source: s)]);

String _shown(NotepadLine l) => l.cachedResult == null
    ? l.cachedError ?? ''
    : const ResultStyle().format(l.cachedResult!);

Future<String> last(List<String> lines) async {
  final doc = _doc(lines);
  await _evaluator.evaluateAll(doc);
  return _shown(doc.lines.last);
}

void main() {
  test('names of several words', () async {
    expect(await last(['monthly rent = 950', '12 monthly rent']), '11400');
    expect(await last(['monthly rent = 950', 'Monthly Rent / 2']), '475');
    expect(await last(['food per day = 40 €', 'food per day * 3']), '120 EUR');
    expect(await last(['number of days = 30', 'number of days * 2']), '60');
    expect(await last(['price after tax = 100 + 19%', 'price after tax / 2']), '59.5');
    expect(await last(['Miete für Mai = 950', 'Miete für Mai / 2']), '475');
    expect(await last(['let monthly rent = 900', 'monthly rent / 3']), '300');
    expect(await last(['second number = 5', '2 second number']), '10');
    expect(await last(['net pay = 2000', 'savings = 20% of net pay']), '400');
    // Further down on the page, too
    expect(await last(['x = 1', 'hourly rate = 25', 'hourly rate + x']), '26');
    expect((await last(['unknown rent * 2'])), contains('unknown'));
  });

  test('the label of an amount is a name', () async {
    expect(await last(['Food per day: 40 €', 'food per day * 7']), '280 EUR');
    expect(await last(['Total price: 40 €', 'total price * 2']), '80 EUR');
  });

  test('letters with accents, Greek letters and small numbers', () async {
    expect(await last(['Größe = 5', '2 Größe']), '10');
    expect(await last(['β = 3', '2β + 1']), '7');
    expect(await last(['α = 30', 'sin(α°)']), '0.5');
    expect(await last(['v₀ = 3 m/s', 'Δt = 5 s', 'v₀ * Δt']), '15 m');
    expect(identifierOf('Größe'), 'Groesse');
    // `beta` is a function.
    expect(identifierOf('β'), 'beta_');
  });

  test('what is no name', () {
    for (final s in [
      'x y = 5', 'x of y = 5', 'solve y = 3', 'sin theta = 0.5', 'a = 5', //
      'line y = 2', '2 pi = 6', 'a b == 3', 'plot height = 3',
    ]) {
      expect(writtenDefinition(s), isNull, reason: s);
    }
    // A unit after a number is one.
    expect(withIdentifiers('12 miles per day', ['miles_per_day']), '12 miles per day');
    expect(withIdentifiers('3 * miles per day', ['miles_per_day']), '3 * miles_per_day');
    expect(withIdentifiers('a rent', ['monthly_rent']), 'a rent');
  });

  test('a new name reaches the lines that use it', () async {
    final doc = _doc(['pay = 5', 'hourly rate * 2']);
    await _evaluator.evaluateAll(doc);
    expect(doc.lines.last.cachedResult, isNull);
    doc.lines.first.source = 'hourly rate = 5';
    await _evaluator.evaluateAll(doc);
    expect(_shown(doc.lines.last), '10');
    doc.lines.first.source = 'hourly rate = 6';
    await _evaluator.evaluateFrom(doc, 0);
    expect(_shown(doc.lines.last), '12');
  });

  test('areas, volumes and speeds in words', () async {
    for (final (asked, answer) in [
      ('5 square meters in cm^2', '50000 cm²'),
      ('5 square feet to square meters', '0.4645152 m²'),
      ('3 cubic meters in liters', '3000 L'),
      ('20 Quadratmeter in cm^2', '200000 cm²'),
      ('5 mètres carrés en cm^2', '50000 cm²'),
      ('5 metros cuadrados en pies cuadrados', '53.8195520835 ft²'),
      ('100 Kilometer pro Stunde in m/s', '27.7777777778 m/s'),
      ("100 kilomètres à l'heure en m/s", '27.7777777778 m/s'),
      ('12 € pro Stunde * 8 Stunden', '96 EUR'),
      ('2 pouces en cm', '5.08 cm'),
      ('5 por 3', '15'),
    ]) {
      expect(await last([asked]), answer, reason: asked);
    }
    expect(readLocalWords('square root of 16'), 'square root of 16');
  });

  test('parentheses with units keep their meaning', () async {
    expect(await last(['70 kg / (1.80 m)^2']), '21.6049382716 kg/m²');
    expect(await last(['(3 km + 200 m) * 2']), '6.4 km');
    expect(await last(['(8 km) in miles']), startsWith('4.97'));
    expect(await last(['(2 m)^3']), '8 m³');
  });

  test('a conversion gives the unit that was asked for', () async {
    for (final (asked, answer) in [
      ('1 kWh to W*h', '1000 W·h'),
      ('1 kPa to N/cm^2', '0.1 N/cm²'),
      ('(3 L + 2 L)/(100 km) to L/km', '0.05 L/km'),
      ('5 J to N*m', '5 N·m'),
      ('3 kg*m/s^2 to N', '3 N'),
    ]) {
      expect(ExtendedCalculator.evaluate(asked).text, answer, reason: asked);
    }
  });

  test('a rate has the units that were typed', () {
    expect(inUsualUnit('8 L / 100 km', '8e-8 m²'), '0.08 L/km');
    expect(rateAsTyped('100 g/day', '1.15740740741e-6 kg/s'), '100 g/day');
    expect(rateAsTyped('12 V / 3 A', '4 Ω'), isNull);
    expect(rateAsTyped('10 m / 2 s', '5 m/s'), isNull);
  });

  test('suggestions show a name as it was written', () {
    rememberName('Größe');
    for (final (text, start, label) in [
      ('mon', 0, 'monthly rent'),
      ('3 * monthly re', 4, 'monthly rent'),
      ('Grö', 0, 'Größe'),
    ]) {
      final list = completeCalc(text, text.length, names: {'monthly_rent', 'Groesse'});
      expect(list?.items.first.insert, label, reason: text);
      expect(list?.start, start, reason: text);
    }
    expect(completeCalc('monthly rent', 12, names: {'monthly_rent'}), isNull);
    // One that is no name in words
    expect(asWritten('x_1'), 'x_1');
  });

  test('dates have names', () async {
    expect(await last(['start = 10 July 2027', 'start + 2 weeks']), '2027-07-24');
    expect(await last(['trip start = 2027-07-10', 'trip end = 2027-07-24', 'days between trip start and trip end']),
        '14 days');
    // Counted from today
    final day = DateTime.now().add(const Duration(days: 40));
    final iso = day.toIso8601String().substring(0, 10);
    expect(await last(['start = $iso', 'days until start']), '40 days');
    expect(readWrittenDay('5 km'), isNull);
    expect(readWrittenDay('24.12.2027'), '2027-12-24');
  });

  testWidgets('the calculator does the same', (tester) async {
    SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
    final app = AppState();
    await app.load(force: true);
    app.clearHistory();
    await tester.pumpWidget(const CrispMathApp());
    await tester.pumpAndSettle();
    Future<String> ask(String line) async {
      final before = app.history.length;
      await tester.enterText(find.byType(TextField).first, line);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      for (var i = 0; i < 60 && app.history.length == before; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      return app.history.length == before ? '' : app.history.first.result;
    }

    expect(await ask('hourly rate = 25'), 'Stored hourly rate = 25');
    expect(await ask('Hourly rate * 8'), '200');
    // As the math field of a phone writes it
    expect(await ask(r'hourly rate\cdot 8'), '200');
    expect(await ask(r'\frac{hourly rate}{5}'), '5');
    expect(await ask('Größe = 5'), 'Stored Größe = 5');
    expect(await ask('2 Größe'), '10');
    await ask('first number = 3; second number = 5');
    expect(await ask('first number + second number'), '8');
    expect(await ask('first number in % of 60'), '5%');
    expect(await ask('start = 2027-03-01'), 'Stored start = 2027-03-01');
    expect(await ask('start'), '2027-03-01');
    expect(await ask('start + 2 weeks'), '2027-03-15');
    expect(await ask('fuel use = 7 L/100 km'), 'Stored fuel use = 0.07 L/km');
    expect(await ask('fuel use * 420 km'), '29.4 L');
    app.clearHistory();
    for (final n in ['hourly_rate', 'Groesse', 'first_number', 'second_number', 'start', 'fuel_use']) {
      expect(app.userVariables, contains(n));
      app.removeVariable(n);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
}
