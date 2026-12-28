// Amounts as they stand on a page: prices per night, notes after a number,
// stored percentages and days, paces, and units nobody wants to lose.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/engine/usual_units.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('per something that is counted, and per unit', () {
    const cases = {
      '120 € per night': '120 €',
      '35 € per person per day': '35 € per day',
      '12 €/person * 4': '12 €* 4',
      '1.5 kg x 2.99 €/kg': '1.5 kg * 2.99 €/kg',
      '2% per year': '2%',
      '1000 € * 3% p.a.': '1000 €* 3%',
      'sales / budget - 1 in %': 'sales / budget - 1 to %',
      'pace = 5:30 min/km': 'pace = 5.5 min/km',
      '10 km at 5:30 min/km': '10 km * 5.5 min/km',
      '80 km per hour': '80 km/h',
    };
    cases.forEach((typed, read) =>
        expect(readNotation(typed).replaceAll('€ *', '€*'), read, reason: typed));
    // Units keep their place, in whatever case they are written.
    for (final s in [
      '60 W * 5 h * 0.32 €/kWh', '15 €/m^2', '80 km/h', '3 €/GB', //
      '2 mg/ml', '5 €/month', '3 in + 2 cm',
    ]) {
      expect(readNotation(s), s);
    }
  });

  test('a note after an amount', () {
    bool known(String w) => const {'h', 'km', 'kg', 'rate', 'min'}.contains(w);
    expect(withoutRemarks('7 h + 2 h break', known), '7 h + 2 h');
    expect(withoutRemarks('40 € deposit + 12 €', known), '40 € + 12 €');
    // A name of the page is multiplied.
    expect(withoutRemarks('2 h rate', known), '2 h rate');
    expect(withoutRemarks('3 foo bar', known), '3 foo bar');
    // No attoseconds and no inches
    expect(withoutRemarks('0.75 as fraction', (w) => w == 'as'), '0.75 as fraction');
    expect(withoutRemarks('3/8 in decimal', (w) => w == 'in'), '3/8 in decimal');
  });

  test('a label before a colon, and a question before one', () {
    expect(readNotation('one third'), '1/3');
    expect(withoutTermLabels('rent 850 + electricity 60', (_) => false), '850 + 60');
    expect(withoutTermLabels('rent 850 € - discount 10%', (_) => false), '850 € - 10%');
    // One name is no list, and a name with a value is no label.
    expect(withoutTermLabels('rent 850 + 60', (_) => false), isNull);
    expect(withoutTermLabels('rent 850 + tax 60', (w) => w == 'tax'), isNull);
    expect(withoutTermLabels('rent 850 * tax 60', (_) => false), isNull);
    expect(withoutAmountLabel('exam 1: 78', (_) => false), '78');
    expect(withoutAmountLabel('Wed: 2:45', (_) => false), '2:45');
    expect(withoutAmountLabel('prime factors: 60', (_) => false), isNull);
  });

  test('stored percentages', () {
    const percents = {'VAT': '19%', 'fee': '2%'};
    expect(withPercentages('net + VAT', percents), 'net + 19%');
    expect(withPercentages('VAT * net', percents), 'VAT * net');
    expect(withPercentages('VAT + fee', percents), 'VAT + fee');
  });

  test('days under a name are days', () {
    const scope = CalcScope(variables: {'start': '2027-03-01', 'end': '2027-06-15', 'x': '2027'});
    expect(ExtendedCalculator.tryEvaluate('end - start', scope: scope)!.text, '106 d');
    expect(ExtendedCalculator.evaluate('x - 3', scope: scope).text, '2024');
  });

  test('temperatures', () {
    expect(ExtendedCalculator.evaluate('85 °C - 20 °C').text, '65 K');
    expect(ExtendedCalculator.evaluate('20 °C + 5 K').text, '25 °C');
    // Could be 25 °C or 571 K.
    expect(ExtendedCalculator.evaluate('20 °C + 5 °C').isError, isTrue);
    expect(ExtendedCalculator.evaluate('5 K - 20 °C').isError, isTrue);
  });

  test('rates and speeds as they are read', () {
    expect(inUsualUnit('5 l per 100 km', '5e-8 m²'), '5 L/100 km');
    expect(inUsualUnit('5 km / 25 min', '0.2 km/min'), '12 km/h');
    expect(inUsualUnit('60 miles per gallon', '25508622.4458 m^-2'), '60 miles/gallon');
  });

  test('titles and comments', () {
    expect(isNotepadTitle('# Trip to Rome'), isTrue);
    expect(isNotepadTitle('# 2027'), isTrue);
    expect(isNotepadTitle('# python style'), isFalse);
    expect(isNotepadTitle('# X = 5'), isFalse);
  });
}
