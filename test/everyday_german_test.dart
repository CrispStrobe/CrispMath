// German as it is typed into a calculator, and what must stay as it is.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:crisp_math/utils/everyday_german.dart';

String answer(String typed) {
  final read = readNotation(readNumbers(typed).text);
  if (read.startsWith('"')) return read.replaceAll('"', '');
  final value = ExtendedCalculator.evaluate(read);
  if (!value.isError) return value.text;
  return '${NumericFallbackEvaluator.evalNumeric(read)}';
}

void main() {
  test('everyday German', () {
    const cases = {
      '100 durch 8': '12.5',
      '200 € auf 4 Personen': '50 EUR',
      '87,50 € mit 10% Trinkgeld durch 3': '32.0833333333 EUR',
      '10% Trinkgeld auf 87,50 €': '8.75 EUR',
      '12 Eier für 3,48 €': '0.29 EUR',
      '12 eggs for 3.48 €': '0.29 EUR',
      // Spoons, no exalitres
      '3 EL in ml': '45 mL',
      '1 TL in ml': '5 mL',
      '2 Pfund in g': '1000 g',
      'ein halbes Pfund in g': '250 g',
      '5 kg in Pfund': '10 Pfund',
      '30 Grad in Fahrenheit': '86 °F',
      '45 von 60 sind wieviel Prozent': '75%',
      '850 €/Monat in €/Jahr': '10200 EUR/yr',
      '350 km mit 6,5 l/100km zu 1,75 €/l': '39.8125 EUR',
      '350 km bei 6,5 l auf 100 km': '22.75 L',
      'Kredit 20000 € 4,5% 5 Jahre': '372.86 EUR per month',
      'BMI 80 kg 2,00 m': '20',
      'Mittelwert 3, 5, 10': '6',
      'Notendurchschnitt 1,3 2,0 2,7': '2',
      'ggT 12 18': '6',
      'kgV 4 6': '12',
      'gcd 12, 18': '6',
      'Kubikwurzel aus 27': '3',
    };
    cases.forEach((typed, result) => expect(answer(typed), result, reason: typed));
  });

  test('what has another meaning stays', () {
    for (final s in [
      'max(1,5)', 'mean 3,4', '[1,5 2]', 'solve 2x = 4 for x', //
      '60 € for 4 people', '100 km for 2 h', 'E = m c^2', '3 lb in kg',
      '10000 € for 5 years', 'x für x > 2',
    ]) {
      expect(readEverydayGerman(s), s);
    }
    // A name with a value is no word.
    expect(readEverydayGerman('2 EL', known: {'EL'}), '2 EL');
  });
}
