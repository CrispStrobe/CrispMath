// The extended calculator language against independent implementations.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calc_reference_cases.dart';

void main() {
  const months = {
    'hebrew': [
      'Nisan', 'Iyar', 'Sivan', 'Tammuz', 'Av', 'Elul', 'Tishrei', //
      'Cheshvan', 'Kislev', 'Tevet', 'Shevat', 'Adar', 'Adar II',
    ],
    'islamic': [
      'Muharram', 'Safar', "Rabi' al-Awwal", "Rabi' al-Thani", //
      'Jumada al-Awwal', 'Jumada al-Thani', 'Rajab', "Sha'ban", 'Ramadan', //
      'Shawwal', "Dhu al-Qi'dah", 'Dhu al-Hijjah',
    ],
    'coptic': [
      'Thout', 'Paopi', 'Hathor', 'Koiak', 'Tobi', 'Meshir', 'Paremhat', //
      'Parmouti', 'Pashons', 'Paoni', 'Epip', 'Mesori', 'Pi Kogi Enavot',
    ],
    'indian': [
      'Chaitra', 'Vaishakha', 'Jyaishtha', 'Ashadha', 'Shravana', 'Bhadra', //
      'Ashvin', 'Kartika', 'Agrahayana', 'Pausha', 'Magha', 'Phalguna',
    ],
  };

  test('numbers', () {
    final wrong = <String>[];
    for (final (input, expected, tolerance) in calcNumberReferences) {
      final text = ExtendedCalculator.evaluate(input).text;
      final got = double.tryParse(text.split(' ').first);
      final limit = tolerance < 0
          ? -tolerance
          : tolerance * (expected == 0 ? 1 : expected.abs());
      if (got == null || (got - expected).abs() > limit + 1e-300) {
        wrong.add('$input = $text, expected $expected');
      }
    }
    expect(wrong.join('\n'), '');
  });

  test('exact text', () {
    final wrong = <String>[];
    for (final (input, reference) in calcTextReferences) {
      var expected = reference;
      final calendar = input.split(' ').last;
      if (calendar == 'julian') expected = '$reference (Julian)';
      final names = months[calendar];
      if (names != null) {
        final p = reference.split('/').map(int.parse).toList();
        var month = names[p[1] - 1];
        if (calendar == 'hebrew' && p[1] == 12 && p[3] == 1) month = 'Adar I';
        expected = '${p[2]} $month ${p[0]}';
      }
      final got = ExtendedCalculator.evaluate(input).text;
      if (got != expected) wrong.add('$input = $got, expected $expected');
    }
    expect(wrong.join('\n'), '');
  });

  test('distributions by their names on graphing calculators', () {
    double value(String s) => double.parse(ExtendedCalculator.evaluate(s).text);
    // From mpmath.
    for (final (input, expected) in [
      ('normalcdf(-1.96, 1.96)', 0.950004209703559),
      ('normalcdf(-1E99, -2)', 0.0227501319481792),
      ('normalcdf(10, 1E99)', 7.61985302416053e-24),
      ('normalcdf(85, 115, 100, 15)', 0.682689492137086),
      ('normalcdf(1)', 0.841344746068543),
      ('normalpdf(0)', 0.398942280401433),
      ('tcdf(-2, 2, 10)', 0.92661196522926),
      ('poissonpdf(2, 3)', 0.180447044315484),
      ('poissoncdf(2, 3)', 0.857123460498547),
      ('binompdf(10, 0.5, 3)', 0.1171875),
      // Either order of arguments.
      ('binomcdf(10, 0.5, 3)', 0.171875),
      ('binomcdf(3, 10, 0.5)', 0.171875),
      ('geometcdf(0.5, 3)', 0.875),
      ('invNorm(0.841344746068543, 100, 15)', 115.0),
      ('stddev(2, 4, 4, 4, 5, 5, 7, 9)', 2.13808993529939),
      ('variance(1, 2, 3)', 1.0),
    ]) {
      expect(value(input), closeTo(expected, expected.abs() * 1e-10),
          reason: input);
    }
    expect(() => value('normalcdf(2, 1)'), throwsFormatException);
  });

  test('the comparison can fail', () {
    expect(ExtendedCalculator.evaluate('normdistinv(0.975)').text,
        isNot(startsWith('1.96')));
    expect(ExtendedCalculator.evaluate('fibonacci(90)').text,
        isNot('2880067194370816121'));
  });
}
