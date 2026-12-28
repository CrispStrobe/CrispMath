// lib/utils/small_questions.dart
//
// Short requests for another way to write something: `3 pm in 24h`,
// `9000 s in h:mm`, `day 100 of 2027`, `5 workdays from today`,
// `#ff8800 to rgb`.

final _patterns = <String, RegExp>{};
RegExp _re(String pattern) =>
    _patterns[pattern] ??= RegExp(pattern, caseSensitive: false);

const _into = r'(?:in|to|as|nach|als|en|a|à)';
const _date = r'(\d{4}-\d\d-\d\d|today|heute|aujourd.hui|hoy)';
const _workdays = r'(?:work(?:ing|)\s?days?|business\s?days?|arbeitstagen?|werktagen?|jours\s+ouvrés|días\s+(?:laborables|hábiles))';

/// What [s] asks for in the language of the calculator, or null
String? readSmallQuestion(String s, DateTime now) {
  // `12:30 PM`, `3 pm in 24h`
  final half = _re('^(\\d{1,2})(?::(\\d\\d))?\\s*([ap])\\.?m\\.?(?:\\s+$_into\\s+(?:24\\s?-?h(?:ours?|rs?)?|military)(?:\\s+(?:time|format))?)?\$')
      .firstMatch(s);
  if (half != null && (half[2] != null || s.contains('24') || s.contains('mil'))) {
    final hour = int.parse(half[1]!), minute = half[2] ?? '00';
    if (hour >= 1 && hour <= 12 && int.parse(minute) < 60) {
      return '${hour % 12 + (half[3]!.toLowerCase() == 'p' ? 12 : 0)}:$minute';
    }
  }
  // `15:45 in 12h`
  final day = _re('^(\\d{1,2}):(\\d\\d)\\s+$_into\\s+(?:12\\s?-?h(?:ours?|rs?)?|am\\s?/?\\s?pm)(?:\\s+(?:time|format))?\$').firstMatch(s);
  if (day != null && int.parse(day[1]!) < 24 && int.parse(day[2]!) < 60) {
    final hour = int.parse(day[1]!);
    return '"${(hour + 11) % 12 + 1}:${day[2]} ${hour < 12 ? 'am' : 'pm'}"';
  }
  // `9000 s in h:mm`
  final clock = _re('^(\\d+(?:\\.\\d+)?)\\s*(s|sec|seconds?|min|minutes?|h|hours?)\\s+$_into\\s+(h+:mm(?::ss)?|hms)\$').firstMatch(s);
  if (clock != null) {
    final per = switch (clock[2]!.toLowerCase()[0]) { 's' => 1, 'm' => 60, _ => 3600 };
    final seconds = (double.parse(clock[1]!) * per).round();
    String two(int n) => '$n'.padLeft(2, '0');
    final fine = clock[3]!.toLowerCase() != 'h:mm' && clock[3]!.toLowerCase() != 'hh:mm';
    final minutes = fine ? seconds ~/ 60 : (seconds / 60).round();
    return '"${minutes ~/ 60}:${two(minutes % 60)}${fine ? ':${two(seconds % 60)}' : ''}"';
  }
  // `day 100 of 2027`
  final nth = _re(r'^(?:day|tag)\s+(\d{1,3})\s+(?:of|in|von|im\s+jahr)\s+(\d{4})$').firstMatch(s);
  if (nth != null) {
    final date = DateTime.utc(int.parse(nth[2]!), 1, int.parse(nth[1]!));
    if (nth[1] != '0' && date.year == int.parse(nth[2]!)) return _written(date);
  }
  // `quarter of 2026-12-28`
  final quarter = _re('^(?:quarter|quartal|trimestre)\\s+(?:of\\s+|von\\s+|de\\s+|du\\s+)?$_date\$').firstMatch(s);
  if (quarter != null) return '${(_dateOf(quarter[1]!, now).month + 2) ~/ 3}';
  // `5 workdays from today`, `10 working days before 2026-12-28`
  final days = _re('^(?:in\\s+)?(\\d{1,4})\\s+$_workdays(?:\\s+(from|after|before|ago|ab|nach|vor|après|avant|después\\s+de|antes\\s+de)\\s*(?:$_date|now)?)?\$').firstMatch(s);
  if (days != null && (days[2] != null || _re(r'^in\s').hasMatch(s))) {
    final back = _re('^(?:before|ago|vor|avant|antes)').hasMatch(days[2] ?? '');
    var date = _dateOf(days[3] ?? 'today', now);
    for (var left = int.parse(days[1]!); left > 0;) {
      date = DateTime.utc(date.year, date.month, date.day + (back ? -1 : 1));
      if (date.weekday < 6) left--;
    }
    return _written(date);
  }
  // `2^0.5 rounded to 3`
  final rounded = _re(r'^(\S*\d.*?),?\s+(?:rounded|round|gerundet|arrondi|redondeado)\s+(?:(?:to|auf|à|a)\s+)?(\d{1,2})$').firstMatch(s);
  if (rounded != null) return '${rounded[1]} to ${rounded[2]} decimals';
  // `mixed 17/5`
  final mixed = _re(r'^mixed(?:\s+number)?\s+(-?\d+/\d+)$').firstMatch(s);
  if (mixed != null) return '${mixed[1]} to mixed';
  // `4 sur 2` is spoken for 4/2.
  final over = _re(r'^(\d+(?:\.\d+)?)\s+sur\s+(\d+(?:\.\d+)?)$').firstMatch(s);
  if (over != null) return '${over[1]} / ${over[2]}';
  return _colour(s);
}

DateTime _dateOf(String text, DateTime now) =>
    DateTime.tryParse('${text}T00:00:00Z') ??
    DateTime.utc(now.year, now.month, now.day);

/// A bare `2027-04-10` could be two subtractions.
String _written(DateTime date) =>
    '${date.toIso8601String().substring(0, 10)} + 0 days';

/// `#ff8800 to rgb`, `rgb(255, 136, 0) to hex`, `#ff8800 to hsl`
String? _colour(String s) {
  final hex = _re('^(?:colou?r\\s+|farbe\\s+)?#([0-9a-f]{6}|[0-9a-f]{3})(?:\\s+$_into\\s+(rgb|hsl))?\$').firstMatch(s);
  if (hex != null) {
    var digits = hex[1]!;
    if (digits.length == 3) digits = digits.split('').map((d) => '$d$d').join();
    final rgb = [
      for (var i = 0; i < 6; i += 2) int.parse(digits.substring(i, i + 2), radix: 16),
    ];
    return hex[2]?.toLowerCase() == 'hsl'
        ? '"${_hsl(rgb)}"'
        : '"rgb(${rgb.join(', ')})"';
  }
  final rgb = _re('^rgb\\s*\\(?\\s*(\\d{1,3})\\s*[,;\\s]\\s*(\\d{1,3})\\s*[,;\\s]\\s*(\\d{1,3})\\s*\\)?(?:\\s+$_into\\s+(hex|hsl))?\$').firstMatch(s);
  if (rgb != null) {
    final parts = [for (var i = 1; i < 4; i++) int.parse(rgb[i]!)];
    if (parts.any((p) => p > 255)) return null;
    return rgb[4]?.toLowerCase() == 'hsl'
        ? '"${_hsl(parts)}"'
        : '"#${parts.map((p) => p.toRadixString(16).padLeft(2, '0')).join()}"';
  }
  return null;
}

String _hsl(List<int> rgb) {
  final [r, g, b] = [for (final c in rgb) c / 255];
  final high = [r, g, b].reduce((a, b) => a > b ? a : b);
  final low = [r, g, b].reduce((a, b) => a < b ? a : b);
  final light = (high + low) / 2, span = high - low;
  if (span == 0) return 'hsl(0, 0%, ${(light * 100).round()}%)';
  final strong = span / (1 - (2 * light - 1).abs());
  final turn = high == r
      ? (g - b) / span % 6
      : high == g
          ? (b - r) / span + 2
          : (r - g) / span + 4;
  return 'hsl(${(turn * 60).round() % 360}, ${(strong * 100).round()}%, ${(light * 100).round()}%)';
}
