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
// Also of `f2(3,7)`, a name with a number
final RegExp _letterBefore = RegExp(r'[\p{L}_][\p{L}\d_]*\s*$', unicode: true);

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
    // `median of 3,1,2`: one number would have none
    r'|(?:(?:what\s+is|was\s+ist)\s+)?(?:the\s+|der\s+|die\s+|das\s+|la\s+|le\s+|el\s+)?(?:mean|average|avg|median|mode|max(?:imum)?|min(?:imum)?|sum|total|product|range|variance|std\s?dev|standard\s+deviation|mittelwert|durchschnitt|summe|moyenne|médiane|somme|media|promedio|mediana|suma)\s+(?:of|von|de)\s+(?:-?[\d.]+,)+-?[\d.]+\s*$'
    // `resistors 100 220 parallel`
    r'|(?:resistors?|widerstände|résistances|resistencias)\s.*(?:parallel|series|reihe)\s*$'
    r'|(?:roi|return on investment|rendite)\s+[\d.]+\s+[\d.]+\s*$'
    r'|(?:-?[\d.]+,\s*){2,}(?:-?[\d.]*\d,?\s*)?(?:\.{2,3}|…)\s*$)',
    caseSensitive: false);

/// Whether numbers are written `1.234,5` here. Set with the look of results.
bool commaIsDecimal = false;

/// Whether `30 grad` are degrees, as in German. Elsewhere it is the four
/// hundredth part of a turn, which is written `gon` in results.
bool gradIsDegree = false;

/// `1.500 €` is fifteen hundred where a comma is the decimal separator. Prices
/// of a litre have three decimals.
final RegExp _pointedMoney = RegExp(
    r'(?<![\d.,])\d{1,3}(?:\.\d{3})+(?=\s?€(?!\s?(?:/|pro|par|por|je)\s?(?:l|L|kWh|Liter|litre|litro)\b))'
    r'|(?<=€\s?)\d{1,3}(?:\.\d{3})+(?![\d.,])');

/// One number goes in, so that a comma in it can only be a decimal one.
const _oneArgument = {
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'asin', 'acos', 'atan', 'acot', //
  'arcsin', 'arccos', 'arctan', 'sinh', 'cosh', 'tanh', 'asinh', 'acosh',
  'atanh', 'exp', 'ln', 'log', 'lg', 'ld', 'log2', 'log10', 'sqrt', 'cbrt',
  'abs', 'sign', 'floor', 'ceil', 'ceiling', 'round', 'trunc', 'frac', 'int',
  'gamma', 'erf', 'erfc', 'deg', 'rad', 'degrees', 'radians', 'wurzel',
};

/// Whole numbers go in, so that a comma stands between two of them.
const _wholeArguments = {
  'gcd', 'ggt', 'lcm', 'kgv', 'ncr', 'npr', 'binomial', 'comb', 'perm', //
  'modpow', 'modinv', 'jacobi', 'randint',
};

final _aboutList = RegExp(
    r'^(?:statistics?|stats|summary|summari[sz]e|statistik|statistiques?|estadísticas?)(?:\s+(?:of|for|von|zu|de))?\s+[\[(]?(.*?)[\])]?$',
    caseSensitive: false);
final _listItem = RegExp(r'^([€$£]?)[-−]?(?:\d+(?:\.\d+)?|\.\d+)((?: ?[€$£%]| [A-Za-zµ°]{1,3})?)$');
final _thousands = RegExp(r'(?<!\d)[1-9]\d{0,2}(?:,\d{3})+(?!\d)');

/// `2, 4, 4, 5`, `2,5; 4; 5` and `12 €, 15 €, 9 €` as a list. Three numbers at
/// least, as `3, 4` can be a point, and not the thousands of `1,234,567`.
String? readBareList(String source) {
  var s = source.trim();
  final about = _aboutList.firstMatch(s);
  s = (about?[1] ?? s).replaceFirst(RegExp(r'[,;]$'), '');
  if (s.length < 5 || !RegExp(r'^[-−.\d€$£]').hasMatch(s) || _thousands.stringMatch(s) == s) {
    return null;
  }
  final semicolons = s.contains(';');
  final parts = s.split(RegExp(semicolons
      ? r'\s*;\s*'
      : s.contains(RegExp(r',\s'))
          ? r'\s*,\s+'
          : s.contains(',')
              ? ','
              : about == null
                  ? r'$^'
                  : r'\s+'));
  if (parts.length < 3) return null;
  final items = [
    for (final part in parts)
      commaIsDecimal || semicolons && !_thousands.hasMatch(part)
          ? part.replaceFirst(',', '.')
          : part.replaceAllMapped(_thousands, (m) => m[0]!.replaceAll(',', '')),
  ];
  final kinds = <String>{};
  for (final item in items) {
    final m = _listItem.firstMatch(item);
    if (m == null) return null;
    kinds.add('${m[1]}|${m[2]!.trim()}');
  }
  return kinds.length > 1 ? null : '[${items.join(', ')}]';
}

/// [source] with `.` in its numbers and `, ` between arguments, where people
/// write `max(2,5; 3)`, `sin(0,5)` and `1.234,5`. As it is anywhere else, and
/// where `gcd(12,18)` or `max(1,2)` has two arguments.
String readLocalNumbers(String source) {
  if (!commaIsDecimal || !source.contains(RegExp('[,;]')) || source.contains('"')) {
    return source;
  }
  // A formula with `;` in it is one with several arguments, `a = 5; b = 6` two.
  if (_sequence.hasMatch(source)) return source;
  final out = source.split('');
  final open = <int>[-1];
  final loose = <int, bool>{}, tight = <int, List<int>>{}, semicolons = <int, List<int>>{};
  for (var i = 0; i < source.length; i++) {
    final c = source[i];
    if ('([{'.contains(c)) open.add(i);
    if (')]}'.contains(c) && open.length > 1) open.removeLast();
    if (c == ';') (semicolons[open.last] ??= []).add(i);
    if (c != ',') continue;
    if (_digit(source, i - 1) && _digit(source, i + 1)) {
      (tight[open.last] ??= []).add(i);
    } else {
      loose[open.last] = true;
    }
  }
  for (final at in {...tight.keys, ...semicolons.keys}) {
    if (at < 0 || source[at] != '(') continue;
    final name = RegExp(r'[\p{L}_]\w*$', unicode: true)
        .firstMatch(source.substring(0, at).trimRight())?[0]
        ?.toLowerCase();
    final separated = loose[at] == true || semicolons[at] != null;
    for (final i in semicolons[at] ?? const <int>[]) {
      out[i] = source.startsWith(' ', i + 1) ? ',' : ', ';
    }
    if (_wholeArguments.contains(name) ||
        !separated && name != null && !_oneArgument.contains(name)) {
      continue;
    }
    for (final i in tight[at] ?? const <int>[]) {
      final before = RegExp(r'[\d.,]*$').firstMatch(source.substring(0, i))![0]!;
      final after = RegExp(r'^\d[\d.,]*').firstMatch(source.substring(i + 1))![0]!;
      // `1,2,3` is a list, and so is `1.5,2`.
      if (after.contains(RegExp(r'[.,]\d')) || before.contains(',')) continue;
      final thousands = RegExp(r'^\d{1,3}(?:\.\d{3})+$').hasMatch(before);
      if (before.contains('.') && !thousands) continue;
      out[i] = '.';
      if (thousands) {
        for (var j = i - before.length; j < i; j++) {
          if (out[j] == '.') out[j] = '';
        }
      }
    }
  }
  return out.join();
}

/// The opposite of [readLocalNumbers]: `max(2.5, 3)` as `max(2,5; 3)`, for an
/// expression that is shown.
String showLocalNumbers(String text) {
  if (!commaIsDecimal || text.contains('"')) return text;
  final out = StringBuffer();
  var depth = 0;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if ('([{'.contains(c)) depth++;
    if (')]}'.contains(c)) depth--;
    final between = _digit(text, i - 1) && _digit(text, i + 1);
    if (c == '.' && between && !_isDay(text, i)) {
      out.write(',');
    } else if (c == ',' && !(depth <= 0 && between)) {
      out.write(';');
    } else {
      out.write(c);
    }
  }
  return out.toString();
}

final _pointInNumber = RegExp(r'(?<=\d)\.(?=\d)');

/// Values on a page, `(0,5; 1,5)` for `(0.5, 1.5)`. Words around them and
/// whole numbers keep their commas.
String showLocalValues(String text) =>
    !commaIsDecimal || !_pointInNumber.hasMatch(text)
        ? text
        : text
            .replaceAll(RegExp(r'(?<=\d),(?=\s)'), ';')
            .replaceAll(_pointInNumber, ',');

/// The same for a formula in LaTeX, `0{,}5`.
String showLocalLatex(String latex) => commaIsDecimal
    ? latex.replaceAll(_pointInNumber, '{,}')
    : latex;

/// Whether the point at [i] belongs to `24.12.2027` or `10.0.0.1`.
bool _isDay(String s, int i) {
  final before = RegExp(r'[\d.]*$').firstMatch(s.substring(0, i))![0]!;
  final after = RegExp(r'^[\d.]*').firstMatch(s.substring(i + 1))![0]!;
  // Also `24.12.`
  return before.contains('.') || after.contains('.');
}

final _length = RegExp(r'(?<![\w)|])\|\s*\(((?:\s*[-+]?[\w.]+\s*[,;])+\s*[-+]?[\w.]+\s*)\)\s*\|');

/// `norm([3, 4])` for `|(3,4)|`, the length of a vector. With a decimal comma
/// `(3,4)` is one number and `(3; 4)` or `(3, 4)` two.
String readLengths(String source) => !source.contains('|')
    ? source
    : source.replaceAllMapped(
        _length,
        (m) => commaIsDecimal && RegExp(r'\d,\d').hasMatch(m[1]!)
            ? m[0]!
            : 'norm([${m[1]!.split(RegExp('[,;]')).map((n) => n.trim()).join(', ')}])');

/// Reads the numbers of [source]. Commas that separate arguments or list
/// items are left alone.
NumberReading readNumbers(String source) {
  if (commaIsDecimal && source.contains('€')) {
    source = source.replaceAllMapped(_pointedMoney, (m) => m[0]!.replaceAll('.', ''));
  }
  source = readLengths(source);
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
          top: frame.parent == null, comma: frame.semicolon || commaIsDecimal);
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
