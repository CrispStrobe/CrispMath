// lib/utils/number_separators.dart
//
// Numbers as people paste them: `1.234,5`, `1,234.5`, `1 234 567`. A number
// that can be read in one way only is rewritten with a decimal point. One that
// can be read in two ways, or in none, is reported, because the engines would
// otherwise read `1.234.5` as the product 1.234 · 0.5.

/// [text] with every clear number rewritten, or a [problem] naming the first
/// number that is not clear.
typedef NumberReading = ({String text, String? problem});

const String _gaps = '\u00A0\u202F\u2009';
final RegExp _candidate = RegExp('\\d{1,3}(?:[ $_gaps]\\d{3}(?!\\d))+(?:[.,]\\d+)*'
    r'|\d+(?:[.,]\d+)+');
final RegExp _gap = RegExp('[ $_gaps]');
final RegExp _worthALook = RegExp('\\d(?:,\\d|[ $_gaps]\\d{3}|\\.\\d+[.,]\\d)');
final RegExp _commandBefore = RegExp(r'\\[A-Za-z]+$');
final RegExp _sizeBefore =
    RegExp(r'\\(?:left|big|Big|bigg|Bigg|bigl|Bigl|biggl|Biggl)\s*$');
final RegExp _operatorBefore = RegExp(r'\\(?:cdot|times|div|pm|mp|bmod)\s*$');
final RegExp _nameBefore = RegExp(r'[\p{L}\d_}]$', unicode: true);
final RegExp _letterBefore = RegExp(r'[\p{L}_]\s*$', unicode: true);

class _Frame {
  _Frame(this.parent, this.kind, this.open);
  final _Frame? parent;

  /// `(` groups, `f` holds the arguments of a function, `[` lists items.
  final String kind;
  final int open;
  bool semicolon = false, looseComma = false;

  /// Whether a comma between two digits belongs to the number.
  bool get decimalComma {
    if (parent == null) return true;
    if (semicolon && kind != '[') return true;
    return kind == '(' && !looseComma && parent!.decimalComma;
  }
}

bool _digit(String s, int i) =>
    i >= 0 && i < s.length && s.codeUnitAt(i) >= 48 && s.codeUnitAt(i) <= 57;

String _kind(String s, int i) {
  if (s[i] == '[') return '[';
  var before = s.substring(0, i);
  if (s[i] == '{') {
    // `\frac{…}{…}`, `x^{…}`; a brace on its own opens a set.
    return RegExp(r'(?:\\[A-Za-z]+|[}\]^_])\s*$').hasMatch(before) ? '(' : '[';
  }
  before = before.replaceFirst(_sizeBefore, '');
  if (_operatorBefore.hasMatch(before)) return '(';
  return _letterBefore.hasMatch(before) ? 'f' : '(';
}

final _sequence = RegExp(
    r'^\s*(?:(?:what\s+(?:is|comes)\s+)?(?:the\s+)?next\s.*\d,\s*-?\d'
    r'|.*\bterms?\s+(?:of|in)\s.*\d,\s*-?\d'
    // `(1,2,3) dot (4,5,6)`, `length of (3,4)`
    r'|.*(?:\)\s*(?:dot|cross|x)|\b(?:length|magnitude|norm|vector|betrag|länge|einheitsvektor|norme|longueur|módulo)(?:\s+(?:of|von|de))?)\s*\((?:-?[\d.]+,\s*)+-?[\d.]+\)\s*$'
    // `distance (1,2) (4,6)`, `linear regression (1,2) (2,4) (3,5)`
    r'|[^\d(]{4,}\(\s*-?[\d.]+(?:,\s*-?[\d.]+){1,2}\s*\)(?:[^\d(*/+^-]*\(\s*-?[\d.]+(?:,\s*-?[\d.]+){1,2}\s*\))+\s*$'
    // `resistors 100 220 parallel`
    r'|(?:resistors?|widerstände|résistances|resistencias)\s.*(?:parallel|series|reihe)\s*$'
    r'|(?:roi|return on investment|rendite)\s+[\d.]+\s+[\d.]+\s*$'
    r'|(?:-?[\d.]+,\s*){2,}(?:-?[\d.]*\d,?\s*)?(?:\.{2,3}|…)\s*$)',
    caseSensitive: false);

/// Whether numbers are written `1.234,5` here. Set with the look of results.
bool commaIsDecimal = false;

/// `1.500 €` is fifteen hundred where a comma is the decimal separator. Prices
/// of a litre have three decimals.
final RegExp _pointedMoney = RegExp(
    r'(?<![\d.,])\d{1,3}(?:\.\d{3})+(?=\s?€(?!\s?(?:/|pro|par|por|je)\s?(?:l|L|kWh|Liter|litre|litro)\b))'
    r'|(?<=€\s?)\d{1,3}(?:\.\d{3})+(?![\d.,])');

/// Reads the numbers of [source]. Commas that separate arguments or list
/// items are left alone.
NumberReading readNumbers(String source) {
  if (commaIsDecimal && source.contains('€')) {
    source = source.replaceAllMapped(_pointedMoney, (m) => m[0]!.replaceAll('.', ''));
  }
  if (!_worthALook.hasMatch(source)) return (text: source, problem: null);
  // `next number in 2,4,8,16`, `1,3,5,7,...`: a sequence, whose commas are
  // between its numbers.
  if (_sequence.hasMatch(source)) return (text: source, problem: null);
  final root = _Frame(null, '(', -1);
  final at = List<_Frame>.filled(source.length, root);
  var frame = root;
  for (var i = 0; i < source.length; i++) {
    final c = source[i];
    if ('([{'.contains(c)) frame = _Frame(frame, _kind(source, i), i);
    at[i] = frame;
    if (')]}'.contains(c)) frame = frame.parent ?? root;
    if (c == ';') frame.semicolon = true;
    if (c == ',' && !(_digit(source, i - 1) && _digit(source, i + 1))) {
      frame.looseComma = true;
    }
  }

  String? problem;
  final text = source.replaceAllMapped(_candidate, (m) {
    final number = m[0]!;
    final before = source.substring(0, m.start);
    // `x1,5`, `0x1,5` and `3..5` are not numbers with separators.
    if (before.endsWith('.') ||
        _digit(source, m.start - 1) ||
        (_nameBefore.hasMatch(before) &&
            !before.endsWith('}') &&
            !_commandBefore.hasMatch(before))) {
      return number;
    }
    // `24.12.2027` is a day.
    if (RegExp(r'^(?:0?[1-9]|[12]\d|3[01])\.(?:0?[1-9]|1[0-2])\.\d{4}$')
        .hasMatch(number)) {
      return number;
    }
    // `$200,000`
    if (RegExp(r'[$£]\s?$').hasMatch(before) &&
        RegExp(r'^\d{1,3}(?:,\d{3})+$').hasMatch(number)) {
      return number.replaceAll(',', '');
    }
    final frame = at[m.start];
    if (frame.kind == '[' && !frame.decimalComma && number.contains(_gap)) {
      return number;
    }
    if (frame.decimalComma) {
      final read = _read(number,
          top: frame.parent == null, comma: frame.semicolon);
      problem ??= read.problem;
      return read.text;
    }
    // The commas separate arguments; only what is between them is a number.
    return number.split(',').map((part) {
      final read = _read(part, top: true);
      problem ??= read.problem;
      return read.text;
    }).join(',');
  });
  return problem == null
      ? (text: text, problem: null)
      : (text: source, problem: problem);
}

/// [comma]: the text uses the comma as its decimal separator, as shown by
/// arguments that are kept apart by `;`.
NumberReading _read(String number, {required bool top, bool comma = false}) {
  final separators = RegExp('[.,$_gaps ]').allMatches(number).toList();
  if (separators.isEmpty) return (text: number, problem: null);
  final kinds = [
    for (final s in separators) _gap.hasMatch(s[0]!) ? ' ' : s[0]!
  ];
  final parts = number.split(RegExp('[.,$_gaps ]'));

  /// Whether the first [n] parts are thousands: `1`, `234`, `567`.
  bool thousands(int n) =>
      RegExp(r'^[1-9]\d{0,2}$').hasMatch(parts.first) &&
      parts.take(n).skip(1).every((p) => p.length == 3);
  NumberReading ambiguous() => (
        text: number,
        problem: '$number is ambiguous: write ${parts.join()} '
            'or ${parts.join(kinds.first == ' ' ? '*' : '.')}'
      );

  if (kinds.length == 1) {
    if (kinds.first == '.') return (text: number, problem: null);
    if (thousands(2) && !(comma && kinds.first == ',')) {
      // Only typesetting puts a narrow or unbreakable space into a number.
      if (_gaps.contains(separators.first[0]!)) {
        return (text: parts.join(), problem: null);
      }
      return ambiguous();
    }
    if (kinds.first == ' ') return (text: number, problem: null);
    // At the top level the engines read a decimal comma themselves, and the
    // history then shows what was typed.
    return (text: top ? number : parts.join('.'), problem: null);
  }
  final last = kinds.last;
  if (kinds.every((k) => k == last)) {
    if (thousands(parts.length)) return (text: parts.join(), problem: null);
  } else if (kinds.take(kinds.length - 1).every((k) => k == kinds.first) &&
      last != ' ' &&
      thousands(parts.length - 1)) {
    return (
      text: '${parts.take(parts.length - 1).join()}.${parts.last}',
      problem: null
    );
  }
  return (
    text: number,
    problem: '$number is not a number: check its separators'
  );
}
