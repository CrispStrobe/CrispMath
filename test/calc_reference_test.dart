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

  test('the comparison can fail', () {
    expect(ExtendedCalculator.evaluate('normdistinv(0.975)').text,
        isNot(startsWith('1.96')));
    expect(ExtendedCalculator.evaluate('fibonacci(90)').text,
        isNot('2880067194370816121'));
  });
}
