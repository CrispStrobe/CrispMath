// `24.12.2027` and `24/12/2027` were calculated as numbers.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/utils/everyday_questions.dart';
import 'package:crisp_math/utils/written_dates.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => monthFirst = false);
  tearDown(() => monthFirst = false);

  test('dates with points and slashes', () {
    const cases = {
      '24.12.2027': '2027-12-24',
      '24. 12. 2027': '2027-12-24',
      '1.2.2026': '2026-02-01',
      '12.05.90': '1990-05-12',
      '24.12.27': '2027-12-24',
      '24/12/2027': '2027-12-24',
      '12/24/2027': '2027-12-24',
      '05/12/2027': '2027-12-05',
      '2027/12/24': '2027-12-24',
      '24.12.2027 - 1.2.2026': '2027-12-24 - 2026-02-01',
    };
    cases.forEach((typed, date) =>
        expect(readWrittenDates(typed), date, reason: typed));
    monthFirst = true;
    expect(readWrittenDates('05/12/2027'), '2027-05-12');
    expect(readWrittenDates('24/12/2027'), '2027-12-24');
    expect(readWrittenDates('5.12.2027'), '2027-12-05');
  });

  test('numbers stay numbers', () {
    for (final typed in [
      '1/2/3', '100/12/2027', '31/2/2026', '5*1/2/2000', '1/2/2000*4', //
      '1/2/2000^2', '1.5.2', '192.168.1.10', '1.234.567', '3.5/2/1999.5',
      '24.12', '24/12', 'x/12/2027', '24.12.2027.1', '32.13.2027',
    ]) {
      expect(readWrittenDates(typed), typed, reason: typed);
    }
  });

  test('a date with two readings has another one', () {
    expect(otherDateMeant('age 05/12/1990'), 'age 1990-05-12');
    monthFirst = true;
    expect(otherDateMeant('age 05/12/1990'), 'age 1990-12-05');
    for (final typed in ['24/12/2027', '5/5/2027', '05.12.1990', '1/2/3']) {
      expect(otherDateMeant(typed), isNull, reason: typed);
    }
  });

  test('questions with such dates', () {
    final day = DateTime(2026, 12, 28);
    expect(readQuestion('24.12.2027', today: day), '2027-12-24 + 0 days');
    expect(readQuestion('days until 24/12/2027', today: day),
        readQuestion('days until 2027-12-24', today: day));
    expect(readQuestion('âge 12/05/1990', today: day),
        '(today - 1990-05-12) to years');
    expect(readQuestion('quel jour était le 01/01/2000', today: day),
        contains('2000-01-01'));
  });

  test('the month is first for the United States only', () async {
    SharedPreferences.setMockInitialValues({});
    final before = AppState.deviceLocales;
    addTearDown(() async {
      AppState.deviceLocales = before;
      await AppState().load(force: true);
    });
    for (final (locale, first) in const [
      (Locale('en', 'US'), true), (Locale('en', 'GB'), false), //
      (Locale('de', 'DE'), false),
    ]) {
      AppState.deviceLocales = () => [locale];
      await AppState().load(force: true);
      expect(monthFirst, first, reason: '$locale');
    }
    AppState.deviceLocales = () => const [Locale('en', 'US')];
    AppState().setLocale(const Locale('en'));
    expect(monthFirst, isTrue);
    AppState().setLocale(const Locale('fr'));
    expect(monthFirst, isFalse);
  });
}
