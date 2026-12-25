import 'package:crisp_math/utils/spoken_math.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('phrases', () {
    const cases = {
      '15% off 80': '(80 - 15%)',
      '20 percent off 50': '(50 - 20%)',
      '20% Rabatt auf 50': '(50 - 20%)',
      '20 percent of 50': '20% of 50',
      '20 Prozent von 50': '20% of 50',
      '20% de 50': '20% of 50',
      'half of 30': '1/2 * 30',
      'die Hälfte von 30': '1/2 * 30',
      'twice 7': '2 * 7',
      'a quarter of 8': '1/4 * 8',
      'square root of 2': 'sqrt(2)',
      'Wurzel aus 16': 'sqrt(16)',
      'racine de 9': 'sqrt(9)',
      'raíz cuadrada de 9': 'sqrt(9)',
      'cube root of 27': 'cbrt(27)',
      'what is 5 plus 3?': '5 + 3',
      'was ist 5 mal 3': '5 * 3',
      'combien font 6 fois 7 ?': '6 * 7',
      'cuánto es 6 por 7': '6 * 7',
      '10 divided by 4': '10 / 4',
      '3 to the power of 4': '3^4',
      '3 hoch 4': '3^4',
      '5 squared plus 2': '5^2 + 2',
      'average of 3, 4, 8': 'mean(3, 4, 8)',
      'average of 3, 4 and 8': 'mean(3, 4, 8)',
      'Durchschnitt von 3, 4 und 8': 'mean(3, 4, 8)',
      'sum of 3 and 4': '3 + 4',
      'minus 5 plus 3': '-5 + 3',
      '100 usd to eur': '100 USD to EUR',
      '100 eur in usd': '100 EUR in USD',
      '72 F to C': '72 °F to °C',
      '20c in f': '20 °C in °F',
    };
    cases.forEach(
        (typed, read) => expect(readPhrases(typed), read, reason: typed));
  });

  test('other input stays', () {
    for (final s in [
      '2 + 3', 'sin(x)', 'x^2 - 5x + 6 = 0', '5 km to mi', '10 F + 3 F', //
      'f(x) = x^2', 'mean(3, 4)', 'sum(k, k, 1, 9)', '5 min to s',
      'today + 3 days', 'solve x^2=4 for x', 'plus',
      'median', 'half', 'on', '3 m / 2 s', '10 min on', 'x mod 3',
    ]) {
      expect(readPhrases(s), s);
    }
    // Names of one's own
    expect(readPhrases('3 mal 4', known: {'mal'}), '3 mal 4');
  });

  test('words without a meaning', () {
    bool known(String w) => {'km', 'to', 'pi', 'price'}.contains(w);
    expect(unknownWords('what is love', known), ['what', 'is', 'love']);
    expect(unknownWords('30*half of', known), ['half', 'of']);
    expect(unknownWords('5 km to pi', known), isEmpty);
    // Algebra and things that are counted
    expect(unknownWords('speed*time', known), isEmpty);
    expect(unknownWords('3 apples + 2 apples', known), isEmpty);
    expect(unknownWords('x y', known), isEmpty);
    expect(unknownWords('foo sin(x)', known), isEmpty);
  });

  test('the imaginary unit', () {
    expect(readImaginary('(3+4i)*(1-2i)'), '(3+4I)*(1-2I)');
    expect(readImaginary('e^(i*pi)'), 'e^(I*pi)');
    expect(readImaginary('x^2 = i'), 'x^2 = I');
    expect(readImaginary('sum(i, i, 1, 9)'), 'sum(i, i, 1, 9)');
    expect(readImaginary('diff(i^2, i)'), 'diff(i^2, i)');
    expect(readImaginary('2i = 6'), '2i = 6');
    expect(readImaginary('2i', known: {'i'}), '2i');
    expect(readImaginary('sin(pi) + in'), 'sin(pi) + in');
  });

  test('π has its name in the algebra', () {
    const cases = {
      'πr^2': 'pi*r^2', 'π r^2': 'pi* r^2', '2πr': '2*pi*r', 'xπ': 'x*pi',
      '2ππ': '2*pi*pi', 'π(x+1)': 'pi*(x+1)', 'π/4 + π': 'pi/4 + pi',
      'π to deg': 'pi to deg', '2 + x': '2 + x',
    };
    cases.forEach((typed, read) => expect(spellOutPi(typed), read));
  });

  test('thousands with an apostrophe, and feet', () {
    expect(readPhrases("1'000 + 5"), '1000 + 5');
    expect(readPhrases('1’234’567 * 2'), '1234567 * 2');
    expect(readPhrases('5\'11" to cm'), '5 ft 11 in to cm');
  });
}
