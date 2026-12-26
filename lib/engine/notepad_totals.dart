// lib/engine/notepad_totals.dart
//
// Notes as people write them: `Rent: 900 €`, `Lunch 12.50 €`, `total`,
// `10% of total`, `price + tax`, `prev * 2`. Lines are read here with the
// whole note in view, since a name that the note defines keeps its meaning.

part of 'notepad_evaluator.dart';

const _totalWords = {
  'total': 'total', 'sum': 'total', 'grand total': 'total', //
  'summe': 'total', 'gesamt': 'total', 'gesamtsumme': 'total',
  'insgesamt': 'total', 'somme': 'total', 'suma': 'total',
  'subtotal': 'subtotal', 'zwischensumme': 'subtotal',
  'sous-total': 'subtotal',
  'average': 'average', 'avg': 'average', 'mean': 'average',
  'durchschnitt': 'average', 'mittelwert': 'average', 'moyenne': 'average',
  'promedio': 'average',
  'count': 'count', 'anzahl': 'count', 'cantidad': 'count',
};

/// Reserved names that a note may still define, `total = a + b`.
const _definableNames = {'total', 'subtotal', 'average', 'count', 'sum'};

const _letters = 'A-Za-zÀ-ÖØ-öø-ÿ';

/// `Rent: 900`, `Food (May): 300`, not `5:30`, `x:3 = 4:6` or `x := 3`.
final _labelRegex = RegExp(
    '^([$_letters][$_letters\\d_ .\'’&()/-]{0,39}):(?!=)(\\s*)(.*)\$');

({String label, String body})? _labelOf(String line) {
  final m = _labelRegex.firstMatch(line);
  if (m == null) return null;
  final label = m[1]!.trim(), body = m[3]!.trim();
  if (m[2]!.isEmpty &&
      (RegExp(r'\d$').hasMatch(label) || body.contains(':') && body.contains('='))) {
    return null;
  }
  return (label: label, body: body);
}

/// The total word at the start of a line or in a formula, where nothing after
/// it makes it a function or a question, `sum(1, 2)`, `average of 3 and 4`.
final _totalInFormula = RegExp(
    '(?<![$_letters\\d_{:.])(${(_totalWords.keys.where((w) => !w.contains(RegExp(r'[ -]'))).toList()..sort((a, b) => b.length - a.length)).join('|')})'
    r'(?=\s*(?:$|[-+*/^),%×÷·−])|\s+(?:in|to|as|nach|en|à)\s)',
    caseSensitive: false);
final _nameAndAmount =
    RegExp('^([$_letters]{3,})\\s+(?=[-−\$€£¥]?\\d)[^=]*\$');
final _anyName = RegExp('(?<![$_letters\\d_{:.])[$_letters]{3,}(?![$_letters\\d_(:])');

/// `1. Milk`, `- [x] Bread`
final _listMark = RegExp('^(?:\\d+[.)]\\s+(?=[$_letters]{3})|[-*]?\\s*\\[[ xX]?\\]\\s*(?=\\S))');
final _previousWord = RegExp(r'(?<![\w{:.])(?:ans|prev|previous)(?![\w(])');
final _spacedLine = RegExp(r'(?<![\w])line\s+(\d+)(?!\w)', caseSensitive: false);
final _percentOnly = RegExp(r'^\d+(?:\.\d+)?\s*%$');
final _addedName = RegExp(r'([-+−])(\s*)([A-Za-z_]\w*)(?=\s*(?:$|[-+−)]))');

typedef _Note = ({
  Map<int, ParsedNotepadLine> lines,
  // Names that are read as the percentage they stand for, by line
  Map<int, Set<String>> rates,
  // Totals that a formula asks for and no line above shows, by line
  Map<int, Set<String>> totals,
});

/// Every line of [doc] as it is meant in this note.
_Note _readNote(NotepadDocument doc, Set<String> external) {
  final rates = <int, Set<String>>{}, totals = <int, Set<String>>{};
  final firstCode = firstCodeLineIndexOf(doc);
  final lines = <int, ParsedNotepadLine>{
    for (var i = 0; i < doc.lines.length; i++)
      i: classifyNotepadLine(pageSource(doc, doc.lines[i].source),
          lineIndex: i, firstCodeLineIndex: firstCode)
  };
  final defined = {...external};
  final percents = <String, String>{};
  for (final line in lines.values) {
    if (line.kind != NotepadLineKind.assignment) continue;
    defined.add(line.name!);
    if (!line.isFunction && _percentOnly.hasMatch(line.body!)) {
      percents[line.name!] = line.body!;
    } else {
      percents.remove(line.name);
    }
  }
  // `Loan 250000 €` is `Loan` to other lines that use the word.
  final labelled = <String, List<int>>{};
  for (final MapEntry(:key, :value) in lines.entries) {
    if (value.kind != NotepadLineKind.expression) continue;
    final word = _nameAndAmount.firstMatch(value.body!)?[1];
    if (word == null ||
        defined.contains(word) ||
        kReservedNotepadNames.contains(word) ||
        kKnownFunctions.containsKey(word) ||
        hasMeaning(word)) {
      continue;
    }
    (labelled[word] ??= []).add(key);
  }
  // The nearest line above that shows a total, an average, …
  final shown = <String, int>{};
  for (var i = 0; i < doc.lines.length; i++) {
    var line = lines[i]!;
    if (line.kind == NotepadLineKind.aggregate) {
      final word = line.imports.isEmpty ? line.name! : line.imports.single;
      if (defined.contains(word)) {
        lines[i] = ParsedNotepadLine.expression(word);
      } else {
        shown[line.name!] = i;
      }
      continue;
    }
    if (line.kind != NotepadLineKind.assignment &&
            line.kind != NotepadLineKind.expression ||
        line.isFunction) {
      continue;
    }
    final before = line.body!;
    final references = before.contains('@{') ? _HiddenReferences(before) : null;
    var body = (references?.text ?? before)
        .replaceFirst(_listMark, '')
        // `* 2` goes on from the line above, `* milk` is a list.
        .replaceFirst(RegExp(r'^(?=[*/×÷]\s*[\d.(])'), 'Ans ')
        .replaceFirst(RegExp('^(?:[*•·]|[-–](?=\\s+[$_letters]{3}))\\s*(?=[$_letters])'), '')
        .replaceAllMapped(_spacedLine, (m) => 'line${m[1]}')
        .replaceAllMapped(
            _previousWord, (m) => defined.contains(m[0]) ? m[0]! : 'Ans')
        .replaceAllMapped(_totalInFormula, (m) {
      if (defined.contains(m[0])) return m[0]!;
      final kind = _totalWords[m[0]!.toLowerCase()]!;
      final at = shown[kind];
      if (at != null) return 'line${at + 1}';
      (totals[i] ??= {}).add(kind);
      return kind;
    });
    if (labelled.isNotEmpty) {
      final own = _nameAndAmount.firstMatch(body)?[1];
      body = body.replaceAllMapped(_anyName, (m) {
        final at = labelled[m[0]];
        if (at == null || m[0] == own) return m[0]!;
        return 'line${at.lastWhere((row) => row < i, orElse: () => at.first) + 1}';
      });
    }
    if (percents.isNotEmpty) {
      // `price + tax` with `tax = 8%` is 8% more, as `price + 8%` is.
      body = body.replaceAllMapped(_addedName, (m) {
        final percent = percents[m[3]];
        final left = body.substring(0, m.start);
        if (percent == null ||
            left.trim().isEmpty ||
            // `tax + fee`: both are rates.
            RegExp(r'^[\s(]*\d+(?:\.\d+)?\s*%').hasMatch(left) ||
            percents.containsKey(
                RegExp(r'^[\s(]*([A-Za-z_]\w*)').firstMatch(left)?[1])) {
          return m[0]!;
        }
        (rates[i] ??= {}).add(m[3]!);
        return '${m[1]}${m[2]}$percent';
      });
    }
    if (references != null) body = references.restore(body);
    if (body == before) continue;
    lines[i] = line.kind == NotepadLineKind.assignment
        ? ParsedNotepadLine.assignment(line.name!, body)
        : ParsedNotepadLine.expression(body);
  }
  return (lines: lines, rates: rates, totals: totals);
}

bool _isAnswer(ParsedNotepadLine line) =>
    line.kind != NotepadLineKind.aggregate && _isAnswerKind(line.kind);

/// Where the group of lines above [index] starts, after the last line with a
/// total. In `total`, `average` both are of the same lines.
int _groupStart(Map<int, ParsedNotepadLine> lines, int index) {
  var any = false;
  for (var i = index - 1; i >= 0; i--) {
    final line = lines[i]!;
    if (_isAnswer(line)) any = true;
    if (line.kind == NotepadLineKind.aggregate && any) return i + 1;
  }
  return 0;
}

/// Whether [line] of a note adds nothing to a total: a rate such as `8%`, and
/// what starts from the total itself, `total in USD`, `total / 2`.
bool _isNoItem(ParsedNotepadLine line, Map<int, ParsedNotepadLine> lines) {
  final body = line.body?.trim() ?? '';
  if (_percentOnly.hasMatch(body.replaceFirst(RegExp('^[$_letters ]+(?=\\d)'), ''))) {
    return true;
  }
  final first = RegExp(r'^\(*([A-Za-z]\w*)').firstMatch(body)?[1];
  if (first == null) return false;
  if (_definableNames.contains(first)) return true;
  final row = int.tryParse(first.startsWith('line') ? first.substring(4) : '');
  return row != null && lines[row - 1]?.kind == NotepadLineKind.aggregate;
}

/// `Refund -20`
final _labelledDebit = RegExp('^\\s*[$_letters]{3,}\\s+[-−]\\d');

final _quantity = RegExp(r'^(-?\d+(?:\.\d+)?(?:e[+-]?\d+)?)\s+([^\d\s=].*)$');

extension on NotepadEvaluator {
  /// The [kind] of total of the lines above [lineIndex]: plain numbers, or
  /// what has a unit. Money counts before all else, `Hotel 3 nights` next to
  /// `Dinner 80 €` is no price.
  Future<String> _totalAbove(NotepadDocument doc, int lineIndex, String kind,
      Map<int, ParsedNotepadLine> lines) async {
    final start = kind == 'total' ? 0 : _groupStart(lines, lineIndex);
    final plain = <double>[], items = <double>[];
    final quantities = <(double, String, String)>[];
    for (var i = start; i < lineIndex; i++) {
      final parsed = lines[i];
      final value = doc.lines[i].cachedResult?.trim();
      if (value == null ||
          parsed == null ||
          parsed.kind == NotepadLineKind.aggregate ||
          _isNoItem(parsed, lines)) {
        continue;
      }
      final number = double.tryParse(value);
      if (number != null) {
        if (!number.isFinite) continue;
        plain.add(number);
        if (parsed.kind == NotepadLineKind.expression ||
            _labelOf(_stripComment(doc.lines[i].source).trim()) != null) {
          items.add(number);
        }
      } else if (_quantity.firstMatch(value) case final m?) {
        quantities.add((double.parse(m[1]!), m[2]!, value));
      }
    }
    bool isMoney((double, String, String) q) =>
        CurrencyEvaluator.knownCodes.contains(q.$2);
    final money = quantities.where(isMoney).toList();
    var counted = money.isEmpty ? quantities : money;
    if (money.isNotEmpty) {
      // `Food 30` in a list of prices, but not `persons = 4`
      counted = [
        ...money,
        for (final v in items)
          (v, money.first.$2, '${NotepadEvaluator._formatAggregate(v)} ${money.first.$2}')
      ];
    } else if (plain.isNotEmpty) {
      counted = [];
    }
    final n = counted.isEmpty ? plain.length : counted.length;
    if (kind == 'count') return '$n';
    if (n == 0) {
      return kind == 'average' ? 'Error: no numeric values to average' : '0';
    }
    final by = kind == 'average' ? n : 1;
    if (counted.isEmpty) {
      return NotepadEvaluator._formatAggregate(
          plain.fold<double>(0, (a, b) => a + b) / by);
    }
    final unit = counted.first.$2;
    if (counted.every((q) => q.$2 == unit) && !unit.contains(RegExp(r'\d'))) {
      final sum = counted.fold<double>(0, (a, q) => a + q.$1) / by;
      return '${NotepadEvaluator._formatAggregate(sum)} $unit';
    }
    final sum = counted.map((q) => '(${q.$3})').join(' + ');
    return dispatcher(by == 1 ? sum : '($sum) / $by');
  }

  /// [source] without the words that name it, `Hotel 3 nights * 120 $`, or
  /// null if it has none.
  String? _withoutLabel(String source, String typed, bool Function(String) isKnown) {
    // `3x beer 4 €`
    final each = RegExp('^(\\d+)\\s*[x×*]\\s*(?:[$_letters]{2,}\\s+)+(?:à\\s+|a\\s+|@\\s*)?'
            r'([$€£¥]?\s?\d.*)$')
        .firstMatch(source);
    if (each != null) return '${each[1]} * ${each[2]}';
    final m = RegExp('^((?:[$_letters][$_letters\\d_\'’&.-]*:?\\s+)+)'
            r'(?=\(?[-−$€£¥]?\s?\d)(.+)$')
        .firstMatch(source);
    var rest = source;
    if (m != null) {
      final words = m[1]!.trim().split(RegExp(r'\s+'));
      if (words.any((w) => _questionWord.hasMatch(w) || isKnown(w))) return null;
      // `Steuer von 119` asks for more than 119.
      if (const {'of', 'from', 'von', 'vom', 'aus', 'de', 'du', 'on', 'auf'}.contains(words.last.toLowerCase())) {
        return null;
      }
      rest = m[2]!;
      // `Shirt 20% off 80 €` has brackets by now; `sqt (9)` came with them.
      if (rest.startsWith('(') && typed.contains('(')) return null;
    }
    // `3 nights * 120 $`
    rest = rest.replaceAllMapped(
        RegExp('(\\d)\\s+([$_letters]{3,})(?=\\s*(?:[-+*/×]|\$))'),
        (w) => hasMeaning(w[2]!) || isKnown(w[2]!) ? w[0]! : w[1]!);
    return rest == source ? null : rest;
  }

  static final _questionWord = RegExp(
      r'^(?:what|how|when|where|who|why|until|till|since|between|convert|solve|'
      r'was|wie|wann|wo|bis|seit|zwischen|combien|quand|cuánto|cuando)$',
      caseSensitive: false);
}
