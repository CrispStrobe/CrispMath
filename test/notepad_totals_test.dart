// Notes as people write them: labels, prices, totals in formulas.

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final engine = CalculatorEngine();
  NotepadEvaluator evaluator() => NotepadEvaluator(
      dispatcher: NotepadDispatcher(
          yieldLocalWork: false,
          formatNumber: (v) => v,
          evaluateExpression: (e) async => engine.evaluate(e)).evaluate);

  NotepadDocument note(Iterable<String> sources) =>
      NotepadDocument.fresh(name: 'n')
        ..lines.clear()
        ..lines.addAll([for (final s in sources) NotepadLine.fresh(source: s)]);

  String? shown(NotepadLine l) => l.cachedResult ?? l.cachedError;

  Future<void> check(Map<String, Object?> lines) async {
    final doc = note(lines.keys);
    await evaluator().evaluateAll(doc);
    for (final l in doc.lines) {
      expect(shown(l), lines[l.source], reason: l.source);
      if (l.cachedResult != null) {
        expect(l.cachedFreeVars, isEmpty, reason: l.source);
      }
    }
  }

  test('questions about a curve', () => check({
        'x = 4': '4',
        'f(x) = x^3 - 3x': 'x^3 - 3x',
        // x is the axis here, whatever it is elsewhere.
        'extrema of f': 'max (-1, 2), min (1, -2)',
        'tangent to f at 2': 'y = 9x - 16',
        'roots of f': 'x = {-sqrt(3), 0, sqrt(3)}',
        'minimum of x^2 - 4x + 1': 'x = 2, y = -3',
        'domain of ln(x - 1)': 'x > 1',
        'k = max of 3, 8': '8',
        'k + 1': '9',
        'x^2 + 1 for x = 3': '10',
        'x + 1': '5',
      }));

  test('a date in words is calculated with', () => check({
        'd = 2026-12-26': 'Saturday, 26 December 2026',
        'd + 3 days': '2026-12-29',
        'd - 2026-12-01': '25 days',
        '2026-10-01': 'Thursday, 1 October 2026',
        'Ans + 1 day': '2026-10-02',
      }));

  test('labels name an amount', () => check({
        'Groceries:': null,
        'Rent: 900 eur': '900 EUR',
        'Flight to Rome 450 €': '450 EUR',
        'Hotel 3 nights * 120 €': '360 EUR',
        '3 pizzas à 9 €': '27 EUR',
        'Hours 9:00-17:30': '8:30',
        'r = 3': '3',
        'πr^2': '28.2743338823081',
        '* Taxi 20 €': '20 EUR',
        'Refund -30 €': '-30 EUR',
        'Rent * 12': '10800 EUR',
        'Work: 17:15 - 8:30': '8:45',
        'buy milk and bread': null,
        'foo(3)': 'evaluation:Error: unknown function foo',
      }));

  test('an amount with a name is known to other lines', () => check({
        'Loan 250000 €': '250000 EUR',
        'rate = 3.5%': '0.035',
        'interest: Loan * rate': '8750 EUR',
        'Größe 180 cm': '180 cm',
        'Größe in m': '1.8 m',
        'Start 9:00': '9:00',
        'End 17:30': '17:30',
        'End - Start': '8:30',
        'median 3 5 8': '5',
        'Call 9:30 delhi in tokyo': '13:00',
        'Shirt 20% off 80 €': '64 EUR',
      }));

  test('an index and a count of days are no unknowns', () => check({
        'sum k^2 from 1 to 10': '385',
        'product k from 1 to 4': '24',
        '17 / 5 with remainder': '3 R 2',
        'molar mass of H2O': '18.015 g/mol',
        '1 cup flour in grams': '125 g',
        '2026-12-25T21:00 + 4 hours': '2026-12-26 01:00',
        '2026-12-25 + 3 days': '2026-12-28',
      }));

  test('an unknown beside an index stays unknown', () async {
    final doc = note(['sum(k*q, k, 1, 3)', 'sum(q, 2, 3, 4)']);
    await evaluator().evaluateAll(doc);
    expect([for (final l in doc.lines) l.cachedFreeVars], [
      ['q'],
      ['q']
    ]);
  });

  test('lists', () => check({
        '1. Milk 1.20 €': '1.2 EUR',
        '- [ ] Bread 2.50 €': '2.5 EUR',
        '3x beer 4 €': '12 EUR',
        '2 x white coffee à 3.50 €': '7 EUR',
        'Pizza 2 x 9.90 €': '19.8 EUR',
        'total': '42.5 EUR',
      }));

  test('totals of prices', () => check({
        'persons = 4': '4',
        'Lunch 12.50 €': '12.5 EUR',
        'Dinner 30': '30',
        'Hotel 2 nights': '2',
        'total': '44.5 EUR',
        'average': '14.83333333 EUR',
        'total / persons': '11.125 EUR',
        'tip = 10% of total': '4.45 EUR',
        'Total:': '48.95 EUR',
      }));

  test('totals without a line that shows them', () => check({
        'Miete 900 €': '900 EUR',
        'Lampe 1/0': 'evaluation:Error: division by zero',
        'Strom 80 €': '80 EUR',
        '10% of total': '98 EUR',
        'Summe / 2': '539 EUR',
      }));

  test('a page about a trip, as it is typed', () => check({
        '# Trip to Rome': null,
        'people = 4': '4',
        'nights = 5': '5',
        'hotel = 120 € per night': '120 EUR',
        'flights: 180 € * people': '720 EUR',
        '# Car': null,
        'distance = 1300 km': '1300 km',
        'speed = 100 km/h': '100 km/h',
        'distance / speed + 2 h break': '15 h',
        'arrival = 8:00 + distance / 110 km/h': '19:49:05',
        '# Shopping': null,
        '2 x milk 1.19 €': '2.38 EUR',
        'apples 1.5 kg x 2.99 €/kg': '4.485 EUR',
        // Of the shopping, not of the trip
        'sum': '6.865 EUR',
        'discount = 15%': '0.15',
        'sum - discount': '5.83525 EUR',
        'average': '3.4325 EUR',
        'grand total': '846.865 EUR',
      }));

  test('a unit that is asked for is no name of the page', () => check({
        'm = 2.5 g': '2.5 g',
        'V = 2 ml': '2 mL',
        'density = m / V': '1.25 g/mL',
        'density in kg/m^3': '1250 kg/m³',
      }));

  test('temperatures differ by kelvins', () => check({
        'T1 = 20 °C': '20 °C',
        'T2 = 85 °C': '85 °C',
        'T2 - T1': '65 K',
        'T1 + 5 K': '25 °C',
        '# python style': null,
      }));

  test('hours at work, with what else the page knows', () => check({
        'lunch 12 €': '12 EUR',
        'weight = 72 kg': '72 kg',
        'height = 1.8 m': '1.8 m',
        'pay = 85 €/h': '85 EUR/h',
        'mon: 3.5 h': '3.5 h',
        'tue: 4 h 15 min': '4 h 15 min',
        'wed: 2:45': '2:45',
        'total hours': '10 h 30 min',
        'total hours * pay': '892.5 EUR',
      }));

  test('what electricity costs', () => check({
        'power = 60 W': '60 W',
        'power * 5 h': '300 Wh',
        'power * 5 h * 30 * 0.32 €/kWh': '2.88 EUR',
        'paint = 0.1 l/m^2': '0.1 L/m²',
        '32 m^2 * paint': '3.2 L',
      }));

  test('totals of lengths and times', () => check({
        'Walk 3 km': '3 km',
        'Run 500 m': '500 m',
        'total': '3.5 km',
        '2 h': '2 h',
        'subtotal': '2 h',
        'Total': 'evaluation:Error: cannot add 2.0 h to 3.0 km',
      }));

  test('a name that the note defines keeps its meaning', () => check({
        'summe = 9': '9',
        '5': '5',
        'summe': '9',
        'summe * 2': '18',
        'total': '41',
      }));

  test('rates', () => check({
        'tax = 19%': '0.19',
        'fee = 5%': '0.05',
        'Net: 100 €': '100 EUR',
        'Net + tax': '119 EUR',
        'Net - fee': '95 EUR',
        'Net * tax': '19 EUR',
        'tax + fee': '0.24',
      }));

  test('the line above', () => check({
        '12': '12',
        'prev * 2': '24',
        '/ 3': '8',
        'ans + 1': '9',
        'line 1 + 1': '13',
      }));

  test('an edit reaches the totals and rates that depend on it', () async {
    final doc = note(['tax = 10%', 'Rent: 100 €', 'half: total / 2', 'Rent + tax']);
    await evaluator().evaluateAll(doc);
    expect(doc.lines.map(shown), ['0.1', '100 EUR', '50 EUR', '110 EUR']);
    doc.lines[1].source = 'Rent: 200 €';
    await evaluator().evaluateFrom(doc, 1);
    expect(doc.lines.map(shown), ['0.1', '200 EUR', '100 EUR', '220 EUR']);
    doc.lines[0].source = 'tax = 20%';
    await evaluator().evaluateFrom(doc, 0);
    expect(shown(doc.lines[3]), '240 EUR');
  });
}
