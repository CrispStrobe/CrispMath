// Figures, counting, samples, solutions and shopping asked for in words.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/numeric_fallback.dart';
import 'package:crisp_math/engine/usual_units.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/school_questions.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the calculator makes of [typed].
String answer(String typed) {
  final read = readNotation(readNumbers(typed).text);
  if (read.startsWith('"')) return read.replaceAll('"', '');
  final value = ExtendedCalculator.evaluate(read);
  if (!value.isError) return value.text;
  return '${NumericFallbackEvaluator.evalNumeric(read)}';
}

void near(String typed, double value, {String unit = ''}) {
  final text = answer(typed);
  final m = RegExp(r'^(-?[\d.]+(?:e[-+]?\d+)?) ?(.*)$').firstMatch(text);
  expect(m, isNotNull, reason: '$typed: $text');
  expect(double.parse(m![1]!), closeTo(value, value.abs() * 1e-9 + 1e-12), reason: '$typed: $text');
  expect(m[2], unit, reason: typed);
}

void main() {
  test('figures', () {
    near('sector area radius 5 angle 60', 13.08996938995747);
    near('area of a sector r = 5 cm, angle = 60°', 13.08996938995747, unit: 'cm²');
    near('arc length radius 5 angle 60 degrees', 5.235987755982989);
    near('arc length radius 5 angle 2 rad', 10);
    near('area of trapezoid 3 5 height 4', 16);
    near('Fläche Trapez 3 5 Höhe 4', 16);
    near('area of ellipse 3 2', 18.84955592153876);
    near('area of regular hexagon side 4', 41.569219381653056);
    near('Umfang Sechseck Seite 4', 24);
    near('area of a rhombus with diagonals 6 cm and 8 cm', 24, unit: 'cm²');
    near('volume of pyramid base 5 height 6', 50);
    near('volume of pyramid base area 20 height 6', 40);
    near('volume of torus 5 2', 394.78417604357434);
    near('radius of circle with area 50', 3.989422804014327);
    near('radius of a circle circumference 31.4', 4.997465213085514);
    near('side of cube with volume 27', 3);
    near('height of triangle area 20 base 5', 8);
    near('diagonal of 1920 x 1080', 2202.9071700822983);
    near('volume 30x20x10 cm', 6000, unit: 'cm³');
    expect(answer('sum of angles in a hexagon'), '720°');
    expect(answer('interior angle of regular pentagon'), '108°');
    near('diagonals of an octagon', 20);
  });

  test('values that do not fit are not guessed at', () {
    for (final s in [
      'radius of circle 50', 'area of trapezoid 3 height 4', 'area of ellipse 3 height 2', //
      'confidence interval 50 10 100', 'which is cheaper 500 g for 3 or 1 l for 4',
      'weighted average 90 80 70', 'atoms in 18 g H2O', 'ideal gas law n=1 T=300',
      'margin of error 1000',
    ]) {
      final read = readNotation(s);
      expect(read.startsWith('"') || !ExtendedCalculator.evaluate(read).isError, isFalse, reason: '$s -> $read');
    }
  });

  test('counting and chance', () {
    near('how many ways to arrange 5 books', 120);
    near('how many ways to choose 3 from 10', 120);
    near('permutations of MISSISSIPPI', 34650);
    near('anagrams of BANANA', 60);
    near('probability of rolling a 6 twice', 1 / 36);
    near('probability of 3 heads in a row', 1 / 8);
    near('probability of at least one 6 in 4 rolls', 671 / 1296);
    near('probability of sum 7 with two dice', 1 / 6);
    near('probability of at least 10 with 2 dice', 1 / 6);
    near('probability of 10 with 3 dice', 27 / 216);
  });

  test('samples', () {
    near('P(Z > 1.96)', 0.024997895148220435);
    near('normal distribution P(X < 85) mean 70 sd 10', 0.9331927987311419);
    near('P(60 < X < 85) mean 70 sd 10', 0.7745375447996848);
    near('margin of error sd 10 n 100', 1.959963984540054);
    near('margin of error n=1000', 3.0989751615228, unit: '%');
    expect(answer('99% confidence interval mean 50 sd 10 n 100'), startsWith('[47.424'));
    near('standard error sd 10 n 25', 2);
    near('geometric mean 2 8', 4);
    near('harmonic mean 2 8', 3.2);
    near('weighted average 90 30% 80 70%', 83);
    near('percent error 9.5 10', 5, unit: '%');
  });

  test('chemistry and physics', () {
    near('pH of 0.001 M', 3);
    near('grams in 2 mol NaCl', 116.87953856, unit: 'g');
    near('ideal gas law n=1 T=300 P=101325', 24.6172098243, unit: 'L');
    near('free fall 3 s', 44.129925, unit: 'm');
    near('projectile range 20 m/s 45 degrees', 40.7886485191, unit: 'm');
    near('resistors 100 220 parallel', 68.75, unit: 'Ω');
    near('resistors in series 1k, 220', 1220, unit: 'Ω');
    near('voltage divider 12 V 1k 2k', 8, unit: 'V');
  });

  test('shopping, money and running', () {
    expect(answer('which is cheaper 500 g for 3.99 or 750 g for 5.49'), '750 g, 8.3% cheaper');
    expect(answer('which is cheaper 1 kg for €9 or 500 g for €5'), '1 kg, 10.0% cheaper');
    near('unit price 3.99 for 500 g', 7.98);
    near('fuel cost 500 km 7 l/100km 1.80', 63);
    near('roi 100 150', 50, unit: '%');
    near('cagr 100 to 200 in 5 years', 14.8698354997, unit: '%');
    near('break even fixed 1000 price 10 cost 6', 250);
    near('break even 1000 fixed 10 price 6 cost', 250);
    near('half life 5730 years 25%', 11460, unit: 'yr');
    near('tiles 30x30 cm for 12 m2', 134);
    expect(answer('pace 10k in 50:00'), '5:00/km');
    expect(answer('5 km in 27:30'), '5:30/km');
    expect(answer('marathon at 5:00/km'), '3:30:59');
    expect(answer('marathon in 4:00'), '5:41/km');
    near('celsius to fahrenheit 37', 98.6, unit: '°F');
  });

  test('areas come in the unit that was typed', () {
    expect(inUsualUnit('6 cm * 8 cm', '0.0048 m²'), '48 cm²');
    expect(inUsualUnit('30 cm * 20 cm * 10 cm', '0.006 m³'), '6000 cm³');
    expect(inUsualUnit('1200 g / 300 cm^3', '4000 kg/m^3'), '4 g/cm³');
    // Two units, or one that was asked for: as it is.
    expect(inUsualUnit('2 m * 50 cm', '1 m²'), '1 m²');
    expect(inUsualUnit('6 cm * 8 cm in m^2', '0.0048 m²'), '0.0048 m²');
  });

  test('hours at work, trips, recipes, speeds and scores', () {
    const cases = {
      'from 9:30 to 17:15 minus 30 min': '7 h + 15 min',
      '9:30 - 17:15 - 45 min': '7 h',
      '8:00 to 16:30 with 1 h lunch': '7 h + 30 min',
      '22:00 to 6:00 minus 30 min': '7 h + 30 min',
      '87.50 € + 15% tip split 3 ways': '33.5416666667 EUR',
      '350 km at 6.5 l/100km': '22.75 L',
      '350 km at 6.5 l/100km * 1.75 €/l': '39.8125 EUR',
      '250 g flour for 4 servings, for 6': '375 g',
      '2 kg potatoes for 5 people for 8': '3.2 kg',
      '3 eggs for 4 people to 8': '6',
      '80 km/h for 45 min': '60 km',
      '3 h at 80 km/h': '240 km',
      '60 mph for 2 h': '120 mi',
      '100 mi in 2 h': '50 mph',
      '12 m in 3 s': '4 m/s',
      'score 45 out of 60 points': '75%',
      'radius of the moon': '1737.4 km',
      '80 kg * gravity on the moon': '129.6 N',
    };
    cases.forEach((typed, result) => expect(answer(typed), result, reason: typed));
    // A sum of times as it stands, and a change of unit
    expect(readSchoolQuestion('17:15 - 8:30 - 30 min'), isNull);
    expect(readSchoolQuestion('3 km in m'), isNull);
    expect(readSchoolQuestion('250 g for 4 servings'), isNull);
  });
}
