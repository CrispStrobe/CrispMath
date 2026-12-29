// Units with the capitals of a phone keyboard, `3 KM in M` and `2 kw`, were
// letters of algebra, and `€/kwh` lost its kilowatt-hours without a word.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/local_words.dart';
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:crisp_math/utils/typed_units.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('capitals that make sense', () {
    const cases = {
      '3 KM in M': '3 km in m', '3 KG in G': '3 kg in g', //
      '5 Kw in W': '5 kW in W', '5 mw in w': '5 mW in W',
      '5 cm to IN': '5 cm to in', '3 T to kg': '3 t to kg',
      '2 H in MIN': '2 h in min', '25 NM in km': '25 nmi in km',
      '500 Ml in L': '500 mL in L', '100 KM/H in M/S': '100 km/h in m/s',
      '230 v * 16 a': '230 V * 16 A', '2000 w * 3 h': '2000 W * 3 h',
      '12 v / 3 a': '12 V / 3 A', '1.5 kW + 300 w': '1.5 kW + 300 W',
    };
    cases.forEach((typed, read) =>
        expect(readUnitCapitals(typed), read, reason: typed));
  });

  test('what is right already stays, and so does algebra', () {
    for (final typed in [
      '5 MW in kW', '5 mW in W', '1 Cal in J', '1 cal in J', '100 Mg in g', //
      '5 T', '5 G', '100 K in C', '3 v + 2', '5 w * x', '2 a * b', '3 M',
      '5 m in mi', '2 v / 3 x',
    ]) {
      expect(readUnitCapitals(typed), typed, reason: typed);
    }
  });

  test('the answers', () {
    const cases = {
      '2 kw * 3 h * 0.35 €/kwh': '2.1 EUR', '120 mmhg in kpa': '15.9986864898 kPa', //
      '70 KG * 9.81 m/s²': '686.7 N', '5 Lbs to KG': '2.26796185 kg',
      '10 Mb in MB': '1.25 MB', '10 mb in kb': '10000 kB',
      '2 GB / 100 Mb/s': '160 s', '25 Nm': '25 Nm', '50 N m in Nm': '50 Nm',
      '500 MB at 50 Mb/s': '1 min + 20 s', '3 GB mit 50 Mbit/s': '8 min',
    };
    cases.forEach((typed, result) => expect(
        ExtendedCalculator.evaluate(readNotation(typed)).text, result,
        reason: typed));
  });

  test('a time with a point', () {
    expect(readNotation('12.30 Uhr'), contains('12:30'));
    expect(readNotation('7.45 pm'), contains('19:45'));
    for (final typed in ['12.30', '12.75 pm', '1.12.30 Uhr', '12.30 €']) {
      expect(readNotation(typed), isNot(contains(':')), reason: typed);
    }
  });

  test('a unit is not what is counted', () {
    bool never(String _) => false;
    expect(withoutCounted('180 € / 4 nights', never), '180 € / 4');
    for (final typed in [
      '3500 kwh * 0.32 €', '3 Stunden * 12 €', '5 Liter * 2 €', '4 heures * 9 €',
    ]) {
      expect(withoutCounted(typed, never), typed, reason: typed);
    }
    expect(isUnitWord('nights') || isUnitWord('pizzas'), isFalse);
  });

  test('the rate that was meant', () {
    const cases = {
      '5 h * 12 €': '5 h * 12 €/h', '12 € * 5 h': '12 €/h * 5 h', //
      '3 days * 8 h': '3 days * 8 h/day', '8 h * 3 days': '8 h/day * 3 days',
      '45 km * 0.30 €': '45 km * 0.30 €/km', '3 h * 60 km': '3 h * 60 km/h',
      '60 km * 3 h': '60 km/h * 3 h',
    };
    cases.forEach((typed, meant) => expect(
         rateMeant(typed, ExtendedCalculator.evaluate(readNotation(typed)).text), meant,
        reason: typed));
    for (final typed in [
      '2 kW * 3 h', '5 h * 12 €/h', '3 m * 4 m', '5 N * 3 s', '5 * 12 €', //
      '3 h + 2 h', '3 h * 2 h', '3 x * 2 y',
    ]) {
      expect(rateMeant(typed, '6 x·y'), isNull, reason: typed);
    }
    expect(rateMeant('3 days * 8 h', '7.464960e+9 s^2'), '3 days * 8 h/day');
    // A name of the page, or no answer
    expect(rateMeant('5 h * 12 €', '180 EUR'), isNull);
    expect(rateMeant('5 h * 12 €', 'Error: 5·h'), isNull);
    expect(bytesMeant('5 Gb in MB'), '5 GB in MB');
    expect(bytesMeant('100 Mb/s in MB/s'), isNull);
    expect(bytesMeant('5 GB in MB'), isNull);
  });
}
