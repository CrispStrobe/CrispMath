// German, French and Spanish as they are typed into a calculator, what must
// stay as it is, and the language and comma of the device.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:crisp_math/engine/app_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crisp_math/utils/local_questions.dart';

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

  test('everyday French and Spanish', () {
    const cases = {
      '850 €/mois en €/an': '10200 EUR/yr',
      '850 €/mes en €/año': '10200 EUR/yr',
      'pgcd 12 18': '6',
      'mcm 4 6': '12',
      'moyenne de 12,5 et 14': '13.25',
      'media 3, 5, 10': '6',
      '87,50 € partagé en 2': '43.75 EUR',
      '30 degrés en fahrenheit': '86 °F',
      '12 huevos por 3,48 €': '0.29 EUR',
      '9h30 à 17h15': '7:45',
      'halb 8 bis 17 uhr': '9:30',
      'von 8 bis viertel nach 5 uhr': '9:15',
      '9 to 17:30': '8:30',
      '8h à 17h': '9:00',
      'de 8:30 a 17 h': '8:30',
      '2 Pfund Kartoffeln in kg': '1 kg',
      '3 hours sleep in min': '180 min',
      '120 € TTC TVA 20%': '100 EUR',
      '100 € HT 20% TVA': '120 EUR',
      '121 € IVA incluido 21%': '100 EUR',
      '100 € sin IVA 21%': '121 EUR',
      '2 c. à soupe en ml': '30 mL',
      '2 cuillères à café en ml': '10 mL',
      '3 Esslöffel in ml': '45 mL',
      '45 of 60': '75%',
      '5 ft 3 in in ft': '5.25 ft',
    };
    cases.forEach((typed, result) => expect(answer(typed), result, reason: typed));
  });

  test('the device decides language and comma until a person does', () async {
    final app = AppState();
    final real = AppState.deviceLocales;
    addTearDown(() async {
      AppState.deviceLocales = real;
      SharedPreferences.setMockInitialValues({});
      await app.load(force: true);
    });
    Future<void> start(List<Locale> device, [Map<String, Object> stored = const {}]) async {
      AppState.deviceLocales = () => device;
      SharedPreferences.setMockInitialValues(stored);
      await app.load(force: true);
    }

    await start(const [Locale('ja'), Locale('de', 'AT'), Locale('en')]);
    expect(app.locale.languageCode, 'de');
    expect(app.showResult('32.08 EUR'), '32,08 €');
    expect(readNumbers('1.500 € * 12').text, '1500 € * 12');
    expect(readNumbers('1.759 €/l * 40 l').text, '1.759 €/l * 40 l');
    app.setDecimalComma(false);
    expect(app.showResult('32.08 EUR'), '32.08 €');
    expect(readNumbers('1.500 €').text, '1.500 €');

    await start(const [Locale('ja')]);
    expect(app.locale.languageCode, 'en');
    expect(app.showResult('32.08 EUR'), '32.08 €');
    app.setLocale(const Locale('fr'));
    expect(app.showResult('32.08 EUR'), '32,08 €');

    // What is stored counts, whatever the device says.
    await start(const [Locale('de')], {'crisp.locale': 'en'});
    expect(app.locale.languageCode, 'en');
    expect(app.showResult('32.08 EUR'), '32.08 €');
    await start(const [Locale('de')], {'crisp.decimalComma': false});
    expect(app.showResult('32.08 EUR'), '32.08 €');
  });

  test('money, powers and days without a year', () {
    const cases = {
      '87,50 € geteilt durch 5': '17.5 EUR',
      '87.50 € divided by 5': '17.5 EUR',
      '80 € entre 4': '20 EUR',
      '5 Freunde teilen 87,50 €': '17.5 EUR',
      '2 friends share 80 €': '40 EUR',
      '19% MwSt von 250 €': '47.5 EUR',
      'VAT of 250 € at 19%': '47.5 EUR',
      'TVA de 250 € à 20%': '50 EUR',
      'IVA de 250 € al 21%': '52.5 EUR',
      '3% Zinsen auf 5000 € für 10 Jahre': '1719.58 EUR',
      '45 l à 1.759 €': '79.155 EUR',
      '3 Äpfel à 0.50 €': '1.5 EUR',
      '2 elevado a 10': '1024',
      '2 raised to the power of 10': '1024',
      '2 elevado al cubo': '8',
      '5 weniger 3': '2',
      'was sind 5 Meilen in km': '8.04672 km',
      'quel est 15% de 80': '12',
    };
    cases.forEach(
        (typed, expected) => expect(answer(typed), expected, reason: typed));
    expect(readLocalQuestions('Tage bis 24.12.'), 'Tage bis 24 december');
    expect(readLocalQuestions('days until 24/12'), 'days until 24 december');
    expect(readLocalQuestions('days until 12/24'), 'days until 24 december');
    expect(readLocalQuestions('heute bis 1.4.'), 'days until 1 april');
    // Either way round, no such day, a price of a gram, a numbered line
    for (final s in ['days until 5/6', '31.2.', '100 g à 3.20 €', '1.2. Miete 500', '3 a 2']) {
      expect(readLocalQuestions(s), s);
    }
  });

  test('shares, sides and clocks', () {
    const cases = {
      '15 of 60 €': '25%', '45 von 60': '75%', //
      '80 auf 100 in Prozent': '25%', '80 to 60 in %': '-25%',
      '850 € per month per year': '10200 EUR',
      '2.5 x 1.8 m': '4.5 m²', '3 x 1.8 m': '5.4 m',
      '20% off 60 € shoes': '48 EUR',
      'split 120 € 3 ways with 15% tip': '46 EUR',
      '120 € TTC en HT 20%': '100 EUR',
      '100 € netto in brutto 19%': '119 EUR',
      'half past 8 to 5pm': '8:30', 'quarter to 5 - half past 1': '3:15',
      '60 miles per hour': '60 mph',
      '1 in 5': '20%', '1 in 5 chance': '20%', '5 in in cm': '12.7 cm',
      'odds 3 to 1': '75%', '3 to 1 against': '25%',
      'from 80 to 100': '25%', '2 to the 8th': '256', '2 to the power 8': '256',
      '4 nights 85 €/night': '340 EUR', '3 days 45 €/day': '135 EUR',
      '4 Nächte 85 €/Nacht': '340 EUR',
      'from 2 to 4 pm': '2:00', '9 to 5 pm': '8:00', 'from 8 to 11 am': '3:00',
      'last day of february 2028': '2028-02-29',
      'Ende März 2027': '2027-03-31', 'fin février 2028': '2028-02-29',
      'partager 87.50 € entre 5 personnes': '17.5 EUR',
      '120 km en 1h30': '80 km/h', '3 au cube': '27', '3 al cubo': '27',
      'IMC 80 kg 2 m': '20', 'Primzahl 91': 'false',
      'welcher Tag war der 14.7.1998': 'Dienstag',
    };
    cases.forEach(
        (typed, expected) => expect(answer(typed), expected, reason: typed));
    expect(readLocalQuestions('time until 17:30'),
        matches(r'^(\d+ h )?\d+ min$'));
    expect(readLocalQuestions('wie spät ist es in 90 min'),
        matches(r'^\d+:\d\d \+ 90 min$'));
    for (final s in ['time until friday', 'time * 2', 'half of 30', '3 x 1.8 m']) {
      expect(readLocalQuestions(s), s);
    }
  });

  test('what has another meaning stays', () {
    for (final s in [
      '5 square feet in m^2', '1 cup butter in g', '17h15 - 9h30',
      'max(1,5)', 'mean 3,4', '[1,5 2]', 'solve 2x = 4 for x', //
      '60 € for 4 people', '100 km for 2 h', 'E = m c^2', '3 lb in kg',
      '10000 € for 5 years', 'x für x > 2',
    ]) {
      expect(readLocalQuestions(s), s);
    }
    // A name with a value is no word.
    expect(readLocalQuestions('2 EL', known: {'EL'}), '2 EL');
  });
}
