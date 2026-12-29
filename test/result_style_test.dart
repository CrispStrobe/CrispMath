// How results look: the text the history keeps must stay calculable, and what
// is shown must not claim another value.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/engine/notepad_export.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:crisp_math/services/workspace_backup.dart';
import 'package:crisp_math/utils/expression_preprocessing_utils.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:crisp_math/utils/result_style.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('an amount without end is shown to a few digits', () {
    const cases = {
      '33.3333333333%': '33.33%', '-33.3333333333%': '-33.33%', //
      '5.90551181102 ft': '5.9055 ft', '176.666666667 °C': '176.6667 °C',
      '[23.5325395024 in, 13.2370534701 in]': '[23.5325 in, 13.2371 in]', '[1, 2.5]': '[1, 2.5]',
      '5.905511811 ft': '5.9055 ft', '0.6213711922 mi': '0.62137 mi',
      '0.000000125 m': '0.000000125 m',
      '30.9637565321°': '30.9638°', '0.0333333333333 m': '0.033333 m',
      '1.99999999997 m': '2 m',
      // Exact, known to so many digits, asked for, too small, no amount
      '8.04672 km': '8.04672 km', '473.176473 mL': '473.176473 mL',
      '938.2720894 MeV': '938.2720894 MeV', '0.66666667 m': '0.66666667 m',
      '0.00000123456789012 m': '0.0000012346 m',
      '78.5398163397': '78.5398163397', '1.23456789012e-7 m': '1.23456789012 × 10⁻⁷ m',
      '3.14159265359*x': '3.14159265359*x',
    };
    cases.forEach((stored, shown) =>
        expect(const ResultStyle().show(stored), shown, reason: stored));
    // Who asks for a number of digits gets them.
    for (final style in const [ResultStyle(digits: 13), ResultStyle(decimalPlaces: 6), ResultStyle(notation: ResultNotation.engineering)]) {
      expect(style.show('5.90551181102 ft'), '5.90551181102 ft');
      expect(style.shortens('5.90551181102 ft'), isFalse);
    }
    expect(const ResultStyle().shortens('5.90551181102 ft'), isTrue);
    expect(const ResultStyle().shortens('8.04672 km'), isFalse);
    expect(const ResultStyle().show('5.90551181102 ft', typed: true), '5.90551181102 ft');
  });

  test('money has cents and counted things no asterisk', () {
    const style = ResultStyle();
    expect(style.show('108.695652174 USD'), r'$108.70');
    expect(style.show('92 EUR'), '92 €');
    expect(style.show('1086.95652 JPY'), '¥1087');
    // A rate is no price.
    expect(style.show('0.00092 EUR'), '0.00092 €');
    expect(style.show('1.23456 ABC'), '1.23456 ABC');
    expect(style.show('2.82842712474619i'), '2.82842712475i');
    expect(style.show('11 - 2i'), '11 - 2i');
    // Lines that go on with it need all digits.
    expect(style.format('2.82842712474619i'), '2.82842712474619i');
    expect(style.show('5*apples'), '5 apples');
    expect(style.show('5*pi'), '5*pi');
    expect(style.show('5*a*b'), '5*a*b');
  });

  test('amounts look the way they are written', () {
    const style = ResultStyle();
    const german = ResultStyle(
        decimalComma: true, grouping: DigitGrouping.separator);
    const cases = {
      '29.1666666667 EUR': '29.17 €',
      '-3 USD': r'-$3',
      '1234.5 GBP': '£1234.50',
      '4333.33333333 EUR/month': '4333.33 €/month',
      '0.3245 EUR/kWh': '0.3245 €/kWh',
      '10200 EUR/yr': '10200 €/year',
      '372.86 EUR per month': '372.86 € per month',
      '2*EUR/3': '0.67 €',
      '12 CHF': '12 CHF',
      '5 ft + 10.8661417323 in': '5 ft 10.87 in',
      '7 h + 15 min': '7 h 15 min',
      // Algebra and powers of ten stay.
      '2 a + 3 b': '2 a + 3 b',
      '3 EUR²': '3 EUR²',
      '3.5e+20 USD': '3.5 × 10²⁰ USD',
    };
    cases.forEach((stored, shown) => expect(style.show(stored), shown));
    expect(german.show('4333.33333333 EUR/month'), '4.333,33 €/month');
    // What is typed, copied and calculated with keeps the code and the digits.
    for (final stored in cases.keys) {
      expect(style.show(stored, typed: true), isNot(contains('€')));
      expect(style.copy(stored), stored);
      expect(style.format(stored), stored);
    }
  });

  const scientific = ResultStyle(notation: ResultNotation.scientific);
  const engineering = ResultStyle(notation: ResultNotation.engineering);

  group('format', () {
    test('automatic', () {
      const style = ResultStyle();
      for (final (input, output) in [
        ('8.00000000000001', '8'),
        ('2.66666666666667', '2.66666666667'),
        ('255', '255'),
        ('1e20', '1e+20'),
        ('-1.5e300', '-1.5e+300'),
        ('1.50000000000000e-10', '1.5e-10'),
        ('NaN', 'NaN'),
        ('Infinity', 'Infinity'),
        ('1' * 40, '1' * 40),
        ('sqrt(2)', 'sqrt(2)'),
        ('27.7777777778 m/s', '27.7777777778 m/s'),
      ]) {
        expect(style.format(input), output, reason: input);
      }
    });

    test('fixed decimals', () {
      const style = ResultStyle(decimalPlaces: 2);
      for (final (input, output) in [
        ('2', '2.00'),
        ('2.675000001', '2.68'),
        ('-0.001', '0.00'),
        ('1e20', '1e+20'),
        ('27.7777777778 m/s', '27.78 m/s'),
        ('20 °C', '20.00 °C'),
        ('12.345%', '12.35%'),
        ('5 ft + 10.8661417323 in', '5 ft + 10.8661417323 in'),
        ('1°30′0″', '1°30′0″'),
        ('0xFF', '0xFF'),
        ('x = 1.234567', 'x = 1.234567'),
      ]) {
        expect(style.format(input), output, reason: input);
      }
      expect(const ResultStyle(decimalPlaces: 0).format('1e20'), '1e+20');
      expect(const ResultStyle(decimalPlaces: 0).format('2.5'), '3');
    });

    test('scientific and engineering', () {
      for (final (input, sci, eng) in [
        ('0', '0', '0'),
        ('7', '7', '7'),
        ('12345.678', '1.2345678e+4', '12.345678e+3'),
        ('100', '1e+2', '100'),
        ('0.00012', '1.2e-4', '120e-6'),
        ('-255', '-2.55e+2', '-255'),
        ('999999999999999999999', '1e+21', '1e+21'),
        ('27.5 km', '2.75e+1 km', '27.5 km'),
        ('1${'0' * 400}', '1e+400', '10e+399'),
        ('x^2', 'x^2', 'x^2'),
      ]) {
        expect(scientific.format(input), sci, reason: input);
        expect(engineering.format(input), eng, reason: input);
      }
    });

    test('the text reads back as the same number', () {
      for (final style in [
        const ResultStyle(digits: 15),
        const ResultStyle(notation: ResultNotation.scientific, digits: 15),
        const ResultStyle(notation: ResultNotation.engineering, digits: 15),
      ]) {
        for (final x in [
          1.0, -2.5, 1234567.891, 6.02214076e23, 1.602176634e-19, 999.5, //
          1e15, 123456789012345.0, 0.1, 1 / 3, 1e-300, 12e100,
        ]) {
          final back = double.parse(style.format('$x'));
          expect((back - x).abs() <= x.abs() * 1e-14, isTrue,
              reason: '$x became ${style.format('$x')}');
        }
      }
    });
  });

  group('show', () {
    const german = ResultStyle(
        grouping: DigitGrouping.separator, decimalComma: true);
    const spaced = ResultStyle(grouping: DigitGrouping.space);

    test('digit groups and decimal comma', () {
      expect(german.show('1234567.891'), '1.234.567,891');
      expect(german.show('-1234.5 km'), '-1.234,5 km');
      expect(spaced.show('1234567.8912'), '1\u202F234\u202F567.8912');
      expect(const ResultStyle(grouping: DigitGrouping.separator).show('1234.5'),
          '1,234.5');
      expect(german.show('x = 1.5, x = 1000'), 'x = 1,5; x = 1.000');
      expect(german.show('2.5 + 1.5i'), '2,5 + 1,5i');
    });

    test('names, dates, other bases and quoted text stay', () {
      for (final text in [
        '2026-12-23', '2026-12-23T10:30:00', '0xFFFF1234', '0b11110000', //
        '"1234.5"', '1°30′0.5″', 'x1234', '123456…123456',
      ]) {
        expect(german.show(text), text);
      }
    });

    test('i stands alone', () {
    const style = ResultStyle();
    expect(style.show('{0 + 1i, 0 - 1i}'), '{i, -i}');
    expect(style.show('{2 + 1i, 2 - 1i}'), '{2 + i, 2 - i}');
    expect(style.show('{10 + 1i, 2 - 11i}'), '{10 + i, 2 - 11i}');
  });

  test('so many in a minute', () {
    const style = ResultStyle();
    expect(style.show('5*apples/2'), '2.5 apples');
    expect(style.show('5*apples/2', typed: true), '5*apples/2');
    expect(style.show('60 1/min'), '60/min');
    // What is copied can be typed.
    expect(style.show('60 1/min', typed: true), '60 1/min');
  });

  test('powers of ten', () {
      expect(scientific.show('1.5e+6'), '1.5 × 10⁶');
      expect(scientific.show('-1.5e-12 m'), '-1.5 × 10⁻¹² m');
      expect(const ResultStyle().show('8.98e+13 J'), '8.98 × 10¹³ J');
      // Hexadecimal digits and Euler's number are none.
      expect(const ResultStyle().show('0x1e3'), '0x1e3');
      expect(const ResultStyle().show('2e'), '2e');
      // What is copied can be typed.
      expect(const ResultStyle().copy('1.5e+6'), '1.5e+6');
      expect(german.copy('1.5e+6 cm^-1'), '1,5e+6 cm^-1');
    });

    test('a shown number with several separators reads back', () {
      for (final style in [german, spaced]) {
        final read = readNumbers(style.show('1234567.25'));
        expect(read.problem, isNull);
        expect(double.parse(read.text), 1234567.25);
      }
    });

    test('copies carry the comma but no groups', () {
      expect(german.copy('1234567.5'), '1234567,5');
      expect(german.copy('[1.5, 2]'), '[1.5, 2]');
      expect(spaced.copy('1234567.5'), '1234567.5');
    });
  });

  group('second line', () {
    String? of(String value, SecondResult form, {String? shown}) =>
        secondResult(value, form, shown: shown ?? value);

    test('fractions only where there is one', () {
      expect(of('0.75', SecondResult.fraction), '= 3/4');
      expect(of('2.66666666666667', SecondResult.fraction), '≈ 8/3');
      expect(of('-0.142857142857143', SecondResult.fraction), '≈ -1/7');
      for (final value in [
        '3.14159265358979', '1.4142135623731', '0.3333333333', //
        '0.333333333333', '2', '1/3', 'x = 0.5', 'true', '2026-12-23',
      ]) {
        expect(of(value, SecondResult.fraction), isNull, reason: value);
      }
    });

    test('other forms', () {
      expect(of('sqrt(2)', SecondResult.decimal), '≈ 1.41421356237');
      expect(of('1/4', SecondResult.decimal), '= 0.25');
      expect(of('2^100', SecondResult.decimal),
          '= 1267650600228229401496703205376');
      expect(of('0.25', SecondResult.decimal), isNull);
      expect(of('1500000', SecondResult.scientific), '= 1.5 × 10⁶');
      expect(of('1500000', SecondResult.scientific, shown: '1.5e+6'), isNull);
      expect(of('27500 m', SecondResult.engineering), '= 27.5 × 10³ m');
      expect(of('255', SecondResult.hexadecimal), '= 0xFF');
      expect(of('255', SecondResult.binary), '= 0b11111111');
      expect(of('0.1', SecondResult.hexadecimal), isNull);
      expect(of('x^2', SecondResult.hexadecimal), isNull);
      expect(of('7', SecondResult.none), isNull);
    });

    test('says when it is rounded', () {
      expect(
          secondResult('1234567', SecondResult.scientific,
              style: const ResultStyle(digits: 3)),
          '≈ 1.23 × 10⁶');
      expect(
          secondResult('1234.5', SecondResult.scientific,
              style: const ResultStyle(decimalComma: true)),
          '= 1,2345 × 10³');
    });
  });

  group('AppState', () {
    final s = AppState();
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await s.load(force: true);
    });

    test('the style applies to past results and keeps their full value', () {
      s.addHistoryEntry('8/3', '2.66666666666667');
      s.addHistoryEntry('100 km/h to m/s', '27.7777777778 m/s');
      s.addHistoryEntry('255 to hex', '0xFF', ansValue: '255');
      s.addHistoryEntry('30!', '265252859812191058636308480000000');
      List<String> shown() => [for (final e in s.history) e.result];
      final before = shown();

      s.setDecimalPlaces(1);
      expect(shown(),
          ['265252859812191058636308480000000', '0xFF', '27.8 m/s', '2.7']);
      s.setResultNotation(ResultNotation.scientific);
      s.setResultDigits(4);
      expect(shown(), ['2.653e+32', '0xFF', '2.778e+1 m/s', '2.667']);
      s.setResultDigits(2);
      expect(s.history.last.ansValue, '2.66666666666667');
      s.setResultNotation(ResultNotation.automatic);
      s.setDecimalPlaces(-1);
      s.setResultDigits(ResultStyle.defaultDigits);
      expect(shown(), before);
      expect(s.history[2].ansValue, '27.7777777778 m/s');
    });

    test('Ans ignores the format', () {
      s.setResultDigits(2);
      s.setDecimalComma(true);
      s.setDigitGrouping(DigitGrouping.separator);
      s.addHistoryEntry('10000/3', '3333.33333333333');
      expect(s.history.first.result, '3.3e+3');
      expect(ExpressionPreprocessingUtils.substituteAns('Ans*3', s),
          '3333.33333333333*3');
      s.addHistoryEntry('6 m / 7', '0.857142857143 m', ansValue: '(6/7) m');
      expect(s.history.first.result, '0.86 m');
      s.setResultDigits(5);
      expect(s.history.first.result, '0.85714 m');
      expect(s.history.first.ansValue, '(6/7) m');
    });

    test('settings and entries survive a restart and a backup', () async {
      s.setResultNotation(ResultNotation.engineering);
      s.setResultDigits(5);
      s.setDecimalPlaces(5);
      s.setDigitGrouping(DigitGrouping.space);
      s.setDecimalComma(true);
      s.setSecondResult(SecondResult.fraction);
      s.setAngleMode(CalcAngleMode.degrees);
      s.addHistoryEntry('sin(20)', '0.342020143325669');
      s.addHistoryEntry('6 m / 7', '0.857142857143 m', ansValue: '(6/7) m');
      await s.flushPersistence();
      final backup = WorkspaceBackup.normalize(s.exportToJson());

      void check() {
        final style = s.resultStyle;
        expect(style.notation, ResultNotation.engineering);
        expect(style.digits, 5);
        expect(style.decimalPlaces, 5);
        expect(style.grouping, DigitGrouping.space);
        expect(style.decimalComma, isTrue);
        expect(s.secondResultForm, SecondResult.fraction);
        expect(s.history.last.result, '342.02e-3');
        expect(s.history.last.angleMode, CalcAngleMode.degrees);
        expect(s.history.first.angleMode, isNull);
        expect(s.history.first.unformatted, '0.857142857143 m');
      }

      await s.load(force: true);
      check();
      SharedPreferences.setMockInitialValues({});
      await s.load(force: true);
      expect(s.resultStyle.notation, ResultNotation.automatic);
      s.importFromJson(backup);
      check();
      s.importFromJson(
          {'resultNotation': 'bogus', 'resultDigits': 99, 'decimalComma': 1});
      expect(s.resultStyle.notation, ResultNotation.engineering);
      expect(s.resultStyle.digits, ResultStyle.maxDigits);
      expect(s.resultStyle.decimalComma, isTrue);
    });

    test('the angle unit is kept only where it decided the result', () {
      s.setAngleMode(CalcAngleMode.degrees);
      for (final (expression, result, angle) in [
        ('sin(30)', '0.5', CalcAngleMode.degrees),
        ('sin(30°)', '0.5', null),
        ('2+3', '5', null),
        ('sin(', 'Error: parse failed', null),
      ]) {
        s.addHistoryEntry(expression, result);
        expect(s.history.first.angleMode, angle, reason: expression);
      }
      s.setAngleMode(CalcAngleMode.radians);
      expect(s.history.last.angleMode, CalcAngleMode.degrees);
    });

    test('one entry can be deleted and put back in its place', () async {
      for (final e in ['1+1', '2+2', '3+3']) {
        s.addHistoryEntry(e, 'x');
        await Future<void>.delayed(const Duration(milliseconds: 2));
      }
      List<String> all() => [for (final e in s.history) e.expression];
      final entry = s.history[1];
      final index = s.removeHistoryEntry(entry);
      expect(all(), ['3+3', '1+1']);
      expect(s.removeHistoryEntry(entry), -1);
      await s.flushPersistence();
      await s.load(force: true);
      expect(all(), ['3+3', '1+1']);
      s.addHistoryEntry('4+4', 'x');
      s.restoreHistoryEntry(index, entry);
      expect(all(), ['4+4', '3+3', '2+2', '1+1']);
      s.restoreHistoryEntry(index, entry);
      expect(all(), hasLength(4));
    });
  });

  test('worksheet lines calculate with full values whatever is shown', () async {
    SharedPreferences.setMockInitialValues({});
    final s = AppState();
    await s.load(force: true);
    s.setDecimalPlaces(2);
    final doc = NotepadDocument.fresh(name: 'Test')
      ..lines.clear()
      ..lines.addAll([
        NotepadLine.fresh(source: 'a = 2.0/3.0'),
        NotepadLine.fresh(source: 'a*3'),
        NotepadLine.fresh(source: 'Ans*1000'),
      ]);
    final dispatcher = NotepadDispatcher(
        engine: CalculatorEngine(),
        formatNumber: const ResultStyle().format,
        angleMode: () => s.angleMode);
    await NotepadEvaluator(
            dispatcher: dispatcher.evaluate,
            detailedDispatcher: dispatcher.evaluateDetailed)
        .evaluateAll(doc);
    expect(double.parse(doc.lines[0].cachedResult!), closeTo(2 / 3, 1e-11));
    expect(double.parse(doc.lines[1].cachedResult!), closeTo(2, 1e-9));
    // Rounding `a` to 0.67 first would give 2010.
    expect(double.parse(doc.lines[2].cachedResult!), closeTo(2000, 1e-6));
    final markdown = exportToMarkdown(doc, format: s.formatNumber);
    expect(markdown, contains('0.67'));
    expect(markdown, contains('2000.00'));
  });
}
