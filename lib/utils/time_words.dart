// lib/utils/time_words.dart
//
// `361 Tage` for `361 days`, `1.5 days` for `1.5 d`: spans of time in a result
// in the words of the language. For the eye only; stored results stay.

const _plain = {
  'd': 0, 'day': 0, 'days': 0, 'wk': 1, 'week': 1, 'weeks': 1, //
  'month': 2, 'months': 2, 'yr': 3, 'year': 3, 'years': 3,
};

/// Day, week, month and year, one and several, and what stands for `per`.
const _words = {
  'en': (['day', 'week', 'month', 'year'], ['days', 'weeks', 'months', 'years'], 'per'),
  'de': (['Tag', 'Woche', 'Monat', 'Jahr'], ['Tage', 'Wochen', 'Monate', 'Jahre'], 'pro'),
  'fr': (['jour', 'semaine', 'mois', 'an'], ['jours', 'semaines', 'mois', 'ans'], 'par'),
  'es': (['día', 'semana', 'mes', 'año'], ['días', 'semanas', 'meses', 'años'], 'al'),
};

final _names = _plain.keys.join('|');
final _span = RegExp('^(-?\\d+(?:\\.\\d+)?(?:[eE][-+]?\\d+)?) ($_names)\$');
final _rate = RegExp('^([^/]*\\d[^/]*?)( per |/)($_names)\$');

/// [text], an amount of time or an amount for each day, week, month or year,
/// in [language]. Anything else is returned as it is.
String timeInWords(String text, String language) {
  final words = _words[language] ?? _words['en']!;
  final span = _span.firstMatch(text);
  if (span != null) {
    final n = double.parse(span[1]!).abs();
    final one = n == 1 || language == 'fr' && n < 2;
    return '${span[1]} ${(one ? words.$1 : words.$2)[_plain[span[2]]!]}';
  }
  final rate = _rate.firstMatch(text);
  if (rate == null) return text;
  final each = words.$1[_plain[rate[3]]!];
  return rate[2] == '/'
      ? '${rate[1]}/$each'
      : '${rate[1]} ${each == 'semana' ? 'a la' : words.$3} $each';
}
