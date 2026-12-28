import 'package:crisp_math/utils/everyday_questions.dart';
import 'package:crisp_math/utils/number_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void says(String language, Map<String, String?> cases) =>
      cases.forEach((n, words) =>
          expect(numberInWords(n, language), words, reason: '$language $n'));

  test('what is written out is read back', () {
    for (final language in ['en', 'de', 'fr', 'es']) {
      for (final n in [
        for (var n = 21; n < 1000; n++) n, //
        1001, 1100, 31000, 101000, 1999, 2005, 2026, 12345, 21021, 80000, 100001, 200080, 999999,
        1000001, 3200000, 45006007, 999999999,
      ]) {
        final words = numberInWords('$n', language)!;
        // `thirty`, `cien`, `mille`: one word is read where it is calculated with.
        if (!words.contains(RegExp('[ -]')) && language != 'de') continue;
        // Money in English, 600 in French: it is left alone.
        if (words == 'six cents') continue;
        if (words == 'einhundert' || n < 100 && language == 'de') continue;
        expect(readNumberWords(words), '$n', reason: '$language $words');
      }
    }
  });

  test('words that are no such number stay', () {
    for (final s in ['two and three', 'six cents', '5 cent', 'mil', 'once', 'cent', 'dix', 'twenty minutes', 'percent of', 'thousands', 'x + mille']) {
      expect(readNumberWords(s), s);
    }
    expect(readNumberWords('cent vingt', known: {'cent'}), 'cent vingt');
    expect(readNumberWords('cent vingt plus deux cents'), '120 plus 200');
    expect(readNumberWords('a hundred and five km'), '105 km');
  });

  test('English', () => says('en', {
        '0': 'zero',
        '13': 'thirteen',
        '40': 'forty',
        '101': 'one hundred one',
        '12345': 'twelve thousand three hundred forty-five',
        '1000000': 'one million',
        '2000000019': 'two billion nineteen',
        '-3.05': 'minus three point zero five',
        '1e5': null,
        '1000000000000000': null,
      }));

  test('German', () => says('de', {
        '1': 'eins',
        '21': 'einundzwanzig',
        '101': 'einhunderteins',
        '1001': 'eintausendeins',
        '12345': 'zwölftausenddreihundertfünfundvierzig',
        '101000': 'einhunderteintausend',
        '1000000': 'eine Million',
        '2300017': 'zwei Millionen dreihunderttausendsiebzehn',
        '1000000000': 'eine Milliarde',
        '2.5': 'zwei Komma fünf',
      }));

  test('French', () => says('fr', {
        '21': 'vingt et un',
        '71': 'soixante et onze',
        '80': 'quatre-vingts',
        '81': 'quatre-vingt-un',
        '91': 'quatre-vingt-onze',
        '200': 'deux cents',
        '201': 'deux cent un',
        '1000': 'mille',
        '80000': 'quatre-vingt mille',
        '200000': 'deux cent mille',
        '280000': 'deux cent quatre-vingt mille',
        '200000000': 'deux cents millions',
        '1994': 'mille neuf cent quatre-vingt-quatorze',
      }));

  test('Spanish', () => says('es', {
        '16': 'dieciséis',
        '31': 'treinta y uno',
        '100': 'cien',
        '101': 'ciento uno',
        '555': 'quinientos cincuenta y cinco',
        '1000': 'mil',
        '21000': 'veintiún mil',
        '31000': 'treinta y un mil',
        '1000000': 'un millón',
        '21000000': 'veintiún millones',
        '1000000000': 'mil millones',
        '1000000000000': 'un billón',
      }));

  test('asked for in the calculator', () {
    const cases = {
      '12345 in words': '"twelve thousand three hundred forty-five"',
      '12 in Worten': '"zwölf"',
      '80 en toutes lettres': '"quatre-vingts"',
      '16 en letras': '"dieciséis"',
      'spell out 42': '"forty-two"',
      '1,234.5 in words': '"one thousand two hundred thirty-four point five"',
    };
    cases.forEach((asked, answer) =>
        expect(readQuestion(asked), answer, reason: asked));
    expect(readQuestion('5 km in words'), isNull);
  });
}
