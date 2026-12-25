import 'package:crisp_math/utils/world_time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // The clock of whoever asks shows UTC here.
  final winter = DateTime.utc(2026, 12, 25, 13, 42);
  final summer = DateTime.utc(2026, 7, 1, 9, 5);

  void check(DateTime now, Map<String, String?> cases) =>
      cases.forEach((question, formula) =>
          expect(readWorldTime(question, now), formula, reason: question));

  test('now, elsewhere', () {
    check(winter, {
      'time in tokyo': '22:42',
      'what time is it in New York': '8:42',
      'Uhrzeit in Tokio': '22:42',
      'wie spät ist es in Sydney': '"0:42 (2026-12-26)"',
      'quelle heure est-il à Paris': '14:42',
      'qué hora es en Nueva York': '8:42',
      'London time': '13:42',
      'now in Mumbai': '19:12',
      'time in UTC-5': '8:42',
      'time in atlantis': null,
      'half time': null,
      'time': null,
    });
    check(summer, {
      'time in London': '10:05',
      'time in berlin': '11:05',
      'time in new york': '5:05',
      'time in phoenix': '2:05',
      'time in sydney': '19:05',
      'time in auckland': '21:05',
    });
  });

  test('a time there, seen from here', () {
    check(winter, {
      '3pm london in berlin': '16:00',
      '15:00 new york to tokyo': '"5:00 (2026-12-26)"',
      '9:30 am PST in CET': '18:30',
      '12am UTC in london': '0:00',
      '12 pm UTC in delhi': '17:30',
      '20:15 Uhr Berlin in Los Angeles': '11:15',
      '1:00 tokyo in berlin': '"17:00 (2026-12-24)"',
      '18:00 in tokyo': '"3:00 (2026-12-26)"',
      '3 london in berlin': null,
      '25:00 london in berlin': null,
      '13pm london in berlin': null,
      '5.30 m in cm': null,
    });
  });

  test('the days on which clocks change', () {
    // New York goes ahead on 8 March 2026, Berlin on 29 March.
    check(DateTime.utc(2026, 3, 8, 6, 59), {'time in new york': '1:59'});
    check(DateTime.utc(2026, 3, 8, 7), {'time in new york': '3:00'});
    check(DateTime.utc(2026, 11, 1, 5, 59), {'time in new york': '1:59'});
    check(DateTime.utc(2026, 11, 1, 6), {'time in new york': '1:00'});
    check(DateTime.utc(2026, 3, 29, 0, 59), {'time in berlin': '1:59'});
    check(DateTime.utc(2026, 3, 29, 1), {'time in berlin': '3:00'});
    check(DateTime.utc(2026, 10, 25, 1), {'time in berlin': '2:00'});
    check(DateTime.utc(2026, 4, 4, 15, 59), {'time in sydney': '"2:59 (2026-04-05)"'});
    check(DateTime.utc(2026, 4, 4, 16), {'time in sydney': '"2:00 (2026-04-05)"'});
    check(DateTime.utc(2026, 10, 3, 16), {'time in sydney': '"3:00 (2026-10-04)"'});
    check(DateTime.utc(2026, 9, 26, 14), {'time in auckland': '"3:00 (2026-09-27)"'});
  });

  test('differences', () {
    check(winter, {
      'time difference between new york and paris': '6 h',
      'Zeitunterschied Berlin und Tokio': '8 h',
      'time difference london to delhi': '5 h 30 min',
      'time difference between a and b': null,
    });
    // Two weeks in March are an hour closer.
    check(DateTime.utc(2026, 3, 15), {
      'time difference between new york and paris': '5 h',
    });
  });
}
