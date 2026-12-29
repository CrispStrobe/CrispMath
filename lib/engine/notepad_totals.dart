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

final _totalUnits = {
  'total (?:hours|time)|gesamtzeit': RegExp(r'^(?:h|min|s|d|days?|hours?|minutes?)(?:\s|$)'),
  'total (?:distance|length)|gesamt(?:strecke|länge)': RegExp(r'^(?:[kcmd]?m|mi|miles?|ft|in|yd)$'),
  'total weight|gesamtgewicht': RegExp(r'^(?:[km]?g|t|lbs?|oz)$'),
  'total area|gesamtfläche': RegExp(r'^(?:[kcmd]?m|ft|in|yd)(?:²|\^2)$'),
  'total volume': RegExp(r'^(?:[kcmd]?m|ft|in)(?:³|\^3)$|^[mcd]?[lL]$'),
};

/// `total cost`, `total hours`: the total by what it is about
final _totalOf = RegExp(
    r'^(?:total (?:costs?|price|area|hours|time|weight|distance|length|expenses|amount|income|volume|points|sum)|'
    r'gesamt(?:kosten|preis|fläche|zeit|gewicht|strecke|länge|betrag)|(?:coût|prix|montant|costo?|precio|importe) total)$');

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
    r'(?:(?<=total) (?:costs?|price|area|hours|time|weight|distance|length|expenses|amount|income|volume|points))?'
    r'(?=\s*(?:$|[-+*/^),%×÷·−])|\s+(?:in|to|as|nach|en|à)\s)',
    caseSensitive: false);
final _nameAndAmount =
    RegExp('^([$_letters]{3,})\\s+(?=[-−\$€£¥]?\\d)[^=]*\$');
final _anyName = RegExp('(?<![$_letters\\d_{:.])[$_letters]{3,}(?![$_letters\\d_(:])');

/// `1. Milk`, `- [x] Bread`
final _listMark = RegExp('^(?:\\d+[.)]\\s+(?=[$_letters]{3})|[-*]?\\s*\\[[ xX]?\\]\\s*(?=\\S))');
final _previousWord = RegExp(r'(?<![\w{:.])(?:ans|prev|previous)(?![\w(])');
final _spacedLine = RegExp(r'(?<![\w])line\s+(\d+)(?!\w)', caseSensitive: false);
final _percentOnly = RegExp(r'^\d+(?:\.\d+)?\s*%(?: (?:per|a|pro|im|par|por) (?:year|month|jahr|monat|an|mois|año|mes)| p\.? ?a\.?| annually)?$');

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
      percents[line.name!] = line.body!.substring(0, line.body!.indexOf('%') + 1);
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
      final kind = _totalWords[m[1]!.toLowerCase()]!;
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
      body = withPercentages(body, percents, (name) => (rates[i] ??= {}).add(name));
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
    if (_isAnswer(line) && !_isNoItem(line, lines)) any = true;
    if (line.kind == NotepadLineKind.aggregate && any) return i + 1;
  }
  return 0;
}

/// Where the section of [index] starts: a title ends the list before it, as
/// long as something is listed below it.
int _sectionStart(Map<int, ParsedNotepadLine> lines, int index) {
  var any = false;
  for (var i = index - 1; i >= 0; i--) {
    final line = lines[i]!;
    if (line.kind == NotepadLineKind.heading && any) return i + 1;
    if (_isAnswer(line) && !_isNoItem(line, lines)) any = true;
  }
  return 0;
}

final _grandTotal = RegExp(r'^\W*(?:grand total|gesamtsumme|insgesamt|total général|total general)', caseSensitive: false);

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
    final section = _grandTotal.hasMatch(doc.lines[lineIndex].source)
        ? 0
        : _sectionStart(lines, lineIndex);
    final start = kind == 'total'
        ? section
        : math.max(section, _groupStart(lines, lineIndex));
    final plain = <double>[], items = <double>[];
    final quantities = <(double, String, String)>[], clocks = <(double, String, String)>[];
    final named = <(double, String, String)>[];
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
      } else if (RegExp(r'^(\d+):([0-5]\d)$').firstMatch(value) case final m?) {
        // `2:45` in a list of hours
        final hours = int.parse(m[1]!) + int.parse(m[2]!) / 60;
        clocks.add((hours, 'h', '$hours h'));
      } else if (_quantity.firstMatch(value) case final m?) {
        // `rate = 85 €/h` is a price, not a part of the sum.
        if (parsed.kind == NotepadLineKind.assignment && m[2]!.contains('/')) continue;
        quantities.add((double.parse(m[1]!), m[2]!, value));
        if (parsed.kind == NotepadLineKind.assignment &&
            _labelOf(_stripComment(doc.lines[i].source).trim()) == null) {
          named.add(quantities.last);
        }
      }
    }
    if (clocks.isNotEmpty && quantities.any((q) => RegExp(r'^(?:h|min|s)(?:\s|$)').hasMatch(q.$2))) {
      quantities.addAll(clocks);
    }
    // `total hours * pay` counts the hours, whatever else has a price.
    final about = _totalUnits.entries
        .where((e) => RegExp('(?<![$_letters])(?:${e.key})(?![$_letters])', caseSensitive: false)
            .hasMatch(doc.lines[lineIndex].source))
        .firstOrNull;
    if (about != null) {
      final asked = quantities.where((q) => about.value.hasMatch(q.$2)).toList();
      if (asked.isNotEmpty) {
        quantities
          ..clear()
          ..addAll(asked);
        items.clear();
        plain.clear();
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
    Future<String> all(List<(double, String, String)> parts, int by) {
      final sum = parts.map((q) => '(${q.$3})').join(' + ');
      return dispatcher(by == 1 ? sum : '($sum) / $by');
    }

    final whole = await all(counted, by);
    // `height = 1.78 m` is a value to use, the hours below it are the list.
    final listed = counted.where((q) => !named.contains(q)).toList();
    return whole.startsWith('Error') && listed.isNotEmpty && listed.length < counted.length
        ? await all(listed, kind == 'average' ? listed.length : 1)
        : whole;
  }

  /// [source] without the words that name it, `Hotel 3 nights * 120 $`, or
  /// null if it has none.
  String? _withoutLabel(String source, String typed, bool Function(String) isKnown) {
    if (withoutTermLabels(source, (w) => isKnown(w) || hasMeaning(w)) case final sum?) return sum;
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
        (w) => hasMeaning(w[2]!) || isUnitWord(w[2]!) || isKnown(w[2]!) ? w[0]! : w[1]!);
    rest = withoutRemarks(rest, (w) => hasMeaning(w) || isKnown(w));
    return rest == source ? null : rest;
  }

  static final _questionWord = RegExp(
      r'^(?:what|how|when|where|who|why|until|till|since|between|convert|solve|'
      r'was|wie|wann|wo|bis|seit|zwischen|combien|quand|cuánto|cuando)$',
      caseSensitive: false);
}
