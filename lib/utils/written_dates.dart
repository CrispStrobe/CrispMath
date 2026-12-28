// lib/utils/written_dates.dart
//
// Dates as people write them: `24.12.2027`, `24/12/2027`, `12/24/2027` and
// `2027/12/24`. The calculator knows `2027-12-24`.

/// Whether `05/12/2027` is the twelfth of May, as in the United States. Set
/// with the language.
bool monthFirst = false;

// Not a part of a longer number or product.
const _before = r'(?<![\w.,^*/×÷·)\]-]|[*/×÷·^]\s)';
const _after = r'(?![\w^/]|[.,]\d|\s*[*×÷·^!])';
final _slashes = RegExp('$_before(\\d{1,2})/(\\d{1,2})/((?:1[5-9]|20|21)\\d\\d)$_after');
final _dots = RegExp('$_before(\\d{1,2})\\.\\s?(\\d{1,2})\\.\\s?((?:1[5-9]|20|21)\\d\\d|\\d\\d)$_after');
final _yearFirst = RegExp('$_before((?:1[5-9]|20|21)\\d\\d)[/.](\\d{1,2})[/.](\\d{1,2})$_after');

/// The date as `2027-12-24`, null if there is none on that day
String? _iso(int year, int month, int day) {
  final date = DateTime.utc(year, month, day);
  return date.month == month && date.day == day
      ? date.toIso8601String().substring(0, 10)
      : null;
}

String _slashed(Match m, bool monthFirst) {
  final a = int.parse(m[1]!), b = int.parse(m[2]!), year = int.parse(m[3]!);
  return (monthFirst ? _iso(year, a, b) ?? _iso(year, b, a) : _iso(year, b, a) ?? _iso(year, a, b)) ??
      m[0]!;
}

/// [source] with its dates as the calculator knows them
String readWrittenDates(String source) {
  if (!source.contains(RegExp(r'\d\s?[./]\s?\d{1,2}[./]\s?\d'))) return source;
  return source
      .replaceAllMapped(_yearFirst, (m) =>
          _iso(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!)) ?? m[0]!)
      .replaceAllMapped(_slashes, (m) => _slashed(m, monthFirst))
      .replaceAllMapped(_dots, (m) {
    var year = int.parse(m[3]!);
    // `12.05.90` is long ago and `24.12.27` soon.
    if (m[3]!.length == 2) year += year > DateTime.now().year % 100 + 20 ? 1900 : 2000;
    return _iso(year, int.parse(m[2]!), int.parse(m[1]!)) ?? m[0]!;
  });
}

/// [source] with the other reading of a date that has two, `05/12/2027`.
/// Null if there is none.
String? otherDateMeant(String source) {
  var found = false;
  final other = source.replaceAllMapped(_slashes, (m) {
    found |= m[1] != m[2] && int.parse(m[1]!) <= 12 && int.parse(m[2]!) <= 12 &&
        int.parse(m[1]!) != int.parse(m[2]!);
    return _slashed(m, !monthFirst);
  });
  return found ? other : null;
}
