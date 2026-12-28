// lib/engine/calc/calc_completion.dart
//
// What could come next at the cursor, and what a result could be turned into.
// One source for the calculator, the notepad and the buttons under a result.

import '../../utils/written_names.dart';
import '../function_reference.dart';
import 'calc_constants.dart';
import 'calc_evaluator.dart';
import 'calc_functions.dart';
import 'calc_library.dart';
import 'calc_units.dart';
import 'calc_value.dart';

enum CompletionKind { variable, function, constant, unit, format }

class Completion {
  const Completion(this.label, this.insert, this.kind, [this.detail = '']);

  /// A signature or a spelling.
  final String label;

  /// What accepting it types; `|` marks where the cursor goes.
  final String insert;
  final CompletionKind kind;

  /// English description, a key of `libraryTexts`.
  final String detail;
}

class CompletionList {
  const CompletionList(this.start, this.items, {this.finished = false});

  /// Where the text that accepting replaces begins; it ends at the cursor.
  final int start;
  final List<Completion> items;

  /// Whether what is typed is complete, as in `1 atm in bar`, and the items
  /// only happen to begin the same, as `barye`.
  final bool finished;
}

const int _limit = 8;

final RegExp _word = RegExp(r'[\p{L}_°][\p{L}\p{N}_°]*$', unicode: true);
final RegExp _numberTail = RegExp(r'[\p{L}\p{N}_°.]*$', unicode: true);
final RegExp _conversion = RegExp(
    r'^(.*\S)(?:\s*(?:->|→|\\to(?![a-zA-Z])|\\rightarrow(?![a-zA-Z]))\s*|'
    r'\s(?:\s*)(to|as|in|en)\s+)([^,;=]*)$',
    unicode: true);

/// Suggestions for the text before [cursor], or null.
CompletionList? completeCalc(String text, int cursor,
    {Set<String> names = const {},
    CalcScope scope = const CalcScope(),
    String Function(String source)? prepare}) {
  if (cursor < 0 || cursor > text.length) return null;
  final before = text.substring(0, cursor);
  // Headings, comments and quoted text are prose.
  if (before.trimLeft().startsWith('#') ||
      before.contains(' #') ||
      '"'.allMatches(before).length.isOdd) {
    return null;
  }
  final target = _completeTarget(before, scope, prepare);
  if (target != null) return target.items.isEmpty ? null : target;

  // `monthly re`: a name of several words
  final own = {
    for (final name in {...names, ...scope.variables.keys}) asWritten(name)
  };
  final further = <Completion>[];
  var from = 0;
  for (final name in own.where((n) => n.contains(' '))) {
    final words = name.split(' ');
    for (var n = words.length; n > 1; n--) {
      final part = words.take(n).join(' ').toLowerCase();
      final at = before.toLowerCase().lastIndexOf('${words.take(n - 1).join(' ')} '.toLowerCase());
      if (at < 0 || at > 0 && RegExp(r'[\p{L}\p{N}_]', unicode: true).hasMatch(before[at - 1])) {
        continue;
      }
      final typed = before.substring(at).toLowerCase();
      if (!part.startsWith(typed)) continue;
      if (typed == name.toLowerCase()) return null;
      from = at;
      further.add(Completion(name, name, CompletionKind.variable));
      break;
    }
  }
  if (further.isNotEmpty) return CompletionList(from, further.take(_limit).toList());

  // In `0xFF` and `1e5` the letters belong to the number.
  final tail = _numberTail.firstMatch(before)![0]!;
  if (RegExp(r'^0[xXbBoO]').hasMatch(tail)) return null;
  final match = _word.firstMatch(before);
  if (match == null) return null;
  final typed = match[0]!;
  final start = match.start;
  if (typed.length < 2 || start > 0 && before[start - 1] == r'\') return null;
  // `5 km`: a number directly before asks for a unit first.
  final afterNumber =
      RegExp(r'[\d)]\s*$').hasMatch(before.substring(0, start));
  // `2 days` is finished; a list would only cover the next notepad line.
  if (afterNumber && CalcUnits.byName(typed) != null) return null;

  // So is `pi`, unless there is a `pitch`.
  if (_symbols.contains(typed) &&
      !own.followedBy(scope.functions.keys).any((n) => n != typed && n.startsWith(typed))) {
    return null;
  }

  final found = <(int, int, Completion)>[];
  final seen = <String>{};
  var order = 0;
  void offer(int group, String name, Completion c) {
    // A complete name needs no help, but a function shows its arguments.
    if (name == typed && c.kind != CompletionKind.function) return;
    if (!seen.add(c.insert)) return;
    final closeness = name == typed
        ? 0
        : name.startsWith(typed)
            ? 1
            : 2;
    found.add((group * 3 + closeness, order++, c));
  }

  final lower = typed.toLowerCase();
  bool begins(String name) => name.toLowerCase().startsWith(lower);
  for (final name in own) {
    if (begins(name)) {
      offer(0, name, Completion(name, name, CompletionKind.variable));
    }
  }
  scope.functions.forEach((name, f) {
    if (begins(name)) {
      offer(0, name, Completion('$name(${f.params.join(', ')})', '$name(|)',
          CompletionKind.variable));
    }
  });
  for (final f in _functions) {
    final name = f.names.where(begins).firstOrNull;
    if (name == null) continue;
    // Shorter names first, as they are the more general functions.
    offer(name == f.names.first ? 2 : 3, name,
        Completion(_renamed(f.signature, name), functionInsert(name, f.signature),
            CompletionKind.function, f.detail));
  }
  for (final name in _symbols) {
    if (begins(name)) {
      offer(3, name, Completion(name, name, CompletionKind.constant));
    }
  }
  for (final (spellings, name, _, _, _, _) in physicalConstants) {
    final spelling = spellings.split('|').where(begins).firstOrNull;
    if (spelling != null) {
      offer(4, spelling,
          Completion(spelling, spelling, CompletionKind.constant, name));
    }
  }
  _units(typed).forEach((spelling, unit) => offer(afterNumber ? 1 : 5, spelling,
      Completion(spelling, spelling, CompletionKind.unit, _nameOf(unit))));

  if (found.isEmpty) return null;
  found.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return CompletionList(
      start, [for (final (_, _, c) in found.take(_limit)) c]);
}

/// The call around [cursor]: its signature split at the current argument.
({String before, String argument, String after})? callAt(
    String text, int cursor) {
  if (cursor < 0 || cursor > text.length) return null;
  var depth = 0, index = 0;
  for (var i = cursor - 1; i >= 0; i--) {
    switch (text[i]) {
      case ')' || ']' || '}':
        depth++;
      case '[' || '{':
        // Commas so far belonged to a list that is one argument.
        depth == 0 ? index = 0 : depth--;
      case ',' when depth == 0:
        index++;
      case '(' when depth > 0:
        depth--;
      case '(':
        final name = _word.firstMatch(text.substring(0, i));
        if (name == null ||
            name.start > 0 && text[name.start - 1] == r'\') {
          return null;
        }
        final f = _functionsByName[name[0]!];
        if (f == null) return null;
        return _splitSignature(_renamed(f.signature, name[0]!), index);
    }
  }
  return null;
}

/// The name help is wanted for with the cursor at [cursor]: the word it touches
/// if that has an entry, else the function whose arguments are around it.
String? helpTopicAt(String text, int cursor) {
  if (cursor < 0 || cursor > text.length) return null;
  final before = _word.firstMatch(text.substring(0, cursor))?[0] ?? '';
  final after = RegExp(r'^[\p{L}\p{N}_°]*', unicode: true)
      .firstMatch(text.substring(cursor))![0]!;
  final word = '$before$after';
  if (word.isNotEmpty && !RegExp(r'^\d').hasMatch(word)) {
    if (_functionsByName.containsKey(word) ||
        _symbols.contains(word) ||
        CalcUnits.byName(word) != null ||
        text.substring(cursor + after.length).trimLeft().startsWith('(')) {
      return word;
    }
  }
  var depth = 0;
  for (var i = cursor - 1; i >= 0; i--) {
    if (')]}'.contains(text[i])) depth++;
    if ('([{'.contains(text[i]) && --depth < 0) {
      final name = _word.firstMatch(text.substring(0, i));
      if (name != null) return name[0];
      depth = 0;
    }
  }
  return null;
}

({String before, String argument, String after})? _splitSignature(
    String signature, int index) {
  final open = signature.indexOf('(') + 1;
  final end = signature.lastIndexOf(')');
  if (open == 0 || end <= open) return null;
  final spans = [
    for (final m in RegExp(r'[^,\[\]]+').allMatches(signature.substring(open, end)))
      if (m[0]!.trim().isNotEmpty)
        (
          open + m.start + (m[0]!.length - m[0]!.trimLeft().length),
          open + m.start + m[0]!.trimRight().length
        ),
  ];
  // A single argument needs no guide.
  if (spans.length < 2) return null;
  final (from, to) = spans[index < spans.length ? index : spans.length - 1];
  if (index >= spans.length && !signature.contains('…')) return null;
  return (
    before: signature.substring(0, from),
    argument: signature.substring(from, to),
    after: signature.substring(to)
  );
}

String _renamed(String signature, String name) {
  final open = signature.indexOf('(');
  return open < 0 ? name : '$name${signature.substring(open)}';
}

typedef _Function = ({List<String> names, String signature, String detail});

final List<_Function> _functions = () {
  final known = <String>{};
  final out = <_Function>[];
  for (final f in calcFunctionList) {
    out.add((names: f.names, signature: f.signature, detail: f.description));
    known.addAll(f.names);
  }
  // Functions of the computer algebra system, from the function reference.
  for (final ref in FunctionReferences.all) {
    if (!ref.runnable) continue;
    for (final form in ref.signature.split('   or   ')) {
      final name = RegExp(r'^[A-Za-z]\w*(?=\()').firstMatch(form)?[0];
      if (name == null || !form.endsWith(')') || !known.add(name)) continue;
      out.add((names: [name], signature: form, detail: ''));
    }
  }
  for (final name in const [
    'solve', 'expand', 'simplify', 'factor', 'apart', 'diff', 'integrate', 'limit', //
    'extrema', 'inflection', 'domain', 'tangent',
    'valuerange', 'asymptotes', 'period', 'symmetry', 'solvewithin',
    'areabetween', 'arclength', 'implicitdiff', 'gradient',
    'subst', 'factorial', 'fibonacci', 'log10', 'average', 'subtotal', //
  ]) {
    if (known.add(name)) {
      out.add((names: [name], signature: '$name(…)', detail: ''));
    }
  }
  return out
    ..sort((a, b) => a.names.first.length - b.names.first.length);
}();

/// All functions, with their other names.
Iterable<String> get functionNames => _functions.expand((f) => f.names);

final Map<String, _Function> _functionsByName = {
  for (final f in _functions)
    for (final name in f.names) name: f,
};

const List<String> _symbols = [
  'pi', 'Pi', 'EulerGamma', 'Ans', 'true', 'false', 'oo', //
  'today', 'tomorrow', 'yesterday', 'now',
];

const List<String> _prefixNames = [
  'kilo', 'mega', 'giga', 'tera', 'peta', 'hecto', 'deca', 'deci', 'centi', //
  'milli', 'micro', 'nano', 'pico', 'femto', 'kibi', 'mebi', 'gibi', 'tebi',
];

/// Empty for `kcal`, which is no "kilothermochemical calorie".
String _nameOf(CalcUnit? unit) =>
    unit == null || (unit.baseUnit?.name.contains(' ') ?? false)
        ? ''
        : unit.name;

/// Unit spellings that begin with [typed], one per unit.
Map<String, CalcUnit> _units(String typed, [Dim? dim]) {
  final lower = typed.toLowerCase();
  final out = <String, CalcUnit>{};
  final short = CalcUnits.byName(typed);
  if (short != null && (dim == null || short.dim == dim)) out[typed] = short;
  for (final (unit, spellings) in CalcUnits.all) {
    if (dim != null && unit.dim != dim) continue;
    final spelling = spellings.where((s) => s.startsWith(typed)).firstOrNull ??
        spellings.where((s) => s.toLowerCase().startsWith(lower)).firstOrNull;
    if (spelling != null) out[spelling] = unit;
  }
  for (final prefix in _prefixNames) {
    if (!lower.startsWith(prefix)) continue;
    final rest = lower.substring(prefix.length);
    for (final (unit, spellings) in CalcUnits.all) {
      if (unit.prefixes == PrefixMode.none) continue;
      if (dim != null && unit.dim != dim) continue;
      for (final s in spellings) {
        if (s.length < 3 || !s.startsWith(rest)) continue;
        final prefixed = CalcUnits.byName('$prefix$s');
        if (prefixed == null) continue;
        out['$prefix$s'] = prefixed;
        break;
      }
    }
  }
  return out;
}

// --- Conversion targets ---

/// Units worth offering for a quantity, the usual ones first.
const List<String> _commonUnits = [
  'm', 'km', 'cm', 'mm', 'mi', 'ft', 'in', 'yd', 'nmi', 'μm', 'nm', 'au', 'ly', //
  'kg', 'g', 'lb', 'oz', 't', 'mg', 'st', //
  's', 'min', 'h', 'd', 'week', 'year', 'ms', 'μs', 'ns', //
  '°C', '°F', 'K', //
  'm^2', 'km^2', 'ft^2', 'ha', 'acre', 'cm^2', 'mm^2', 'sq_mi', //
  'L', 'mL', 'gal', 'm^3', 'cup', 'fl_oz', 'pt', 'cL', //
  'km/h', 'm/s', 'mph', 'kn', 'ft/s', //
  'm/s^2', 'gee', 'ft/s^2', //
  'N', 'kN', 'lbf', 'kgf', 'mN', //
  'bar', 'Pa', 'kPa', 'hPa', 'psi', 'atm', 'mmHg', 'MPa', //
  'J', 'kJ', 'kWh', 'kcal', 'Wh', 'cal', 'BTU', 'MJ', 'eV', 'keV', 'MeV', //
  'W', 'kW', 'hp', 'MW', 'mW', //
  'Hz', 'kHz', 'MHz', 'GHz', 'rpm', //
  'deg', 'rad', 'gon', 'turn', 'arcmin', 'arcsec', //
  'MB', 'GB', 'MiB', 'GiB', 'kB', 'KiB', 'TB', 'TiB', 'B', 'bit', //
  'Mbps', 'MB/s', 'Gbps', 'kbps', //
  'EUR', 'USD', 'GBP', 'CHF', 'JPY', //
  'mpg', 'km/L', 'L/km', //
  'A', 'mA', 'kA', 'V', 'mV', 'kV', 'Ω', 'kΩ', 'MΩ', 'mΩ', //
  'μF', 'nF', 'pF', 'F', 'mH', 'μH', 'H', 'C', 'mC', 'Ah', //
  'T', 'mT', 'gauss', 'kg/m^3', 'g/cm^3', 'kg/L', 'lb/ft^3', //
  'N*m', 'ft*lbf', 'L/min', 'm^3/h', 'gpm',
];

final Map<Dim, List<(String, UnitExpr)>> _commonByDim = () {
  final out = <Dim, List<(String, UnitExpr)>>{};
  for (final text in _commonUnits) {
    final unit = _unitOf(text);
    if (unit != null) (out[unit.dim] ??= []).add((text, unit));
  }
  return out;
}();

UnitExpr? _unitOf(String text) {
  if (!text.contains(RegExp(r'[/*^]'))) {
    final unit = CalcUnits.byName(text);
    return unit == null ? null : UnitExpr.of(unit);
  }
  final value = ExtendedCalculator.valueOf('1 $text', force: true);
  return value is Quantity ? value.unit : null;
}

const List<(String, String)> _integerFormats = [
  ('hex', 'hexadecimal'), ('bin', 'binary'), ('oct', 'octal'), //
  ('factors', 'prime factors'), ('roman', 'Roman numeral'), //
  ('sci', 'scientific'), ('eng', 'engineering'),
];
const List<(String, String)> _realFormats = [
  ('fraction', 'fraction'), ('percent', 'percent'), ('sci', 'scientific'), //
  ('eng', 'engineering'), ('time', 'hours and minutes'), //
  ('sexagesimal', 'degrees and minutes'), ('hex', 'hexadecimal'), //
  ('bin', 'binary'),
];
const List<(String, String)> _complexFormats = [
  ('polar', 'polar form'), ('exponential', 'exponential form'), //
  ('phasor', ''), ('cis', ''),
];
const List<(String, String)> _quantityFormats = [
  ('base', 'SI base units'), ('mixed', 'split over several units'), //
  ('?', 'best prefix'), ('fraction', 'fraction'), ('sci', 'scientific'),
];
const List<(String, String)> _dateFormats = [
  ('unix', 'Unix timestamp'), //
  ('utc', ''), ('hebrew', ''), ('islamic', ''), ('julian', ''), //
  ('coptic', ''), ('ethiopian', ''), ('indian', ''), ('persian', ''), //
  ('chinese', ''), ('egyptian', ''), ('milankovic', ''),
];

CompletionList? _completeTarget(
    String before, CalcScope scope, String Function(String)? prepare) {
  final m = _conversion.firstMatch(before);
  if (m == null) return null;
  final plus = m[3]!.lastIndexOf('+') + 1;
  final typed = m[3]!.substring(plus).trimLeft();
  final start = before.length - typed.length;
  final source = m[1]!.replaceFirst(RegExp(r'^\s*[A-Za-z]\w*\s*=(?!=)'), '');
  var value = _valueOf(source, scope, prepare);
  if (value is ListValue && value.items.isNotEmpty) {
    value = value.items.first.plain;
  }
  // `x in` may be a name in prose, and `5 in` an inch.
  final quantity = value is Quantity && !value.isPlain;
  if (m[2] != null && value == null || (m[2] == 'in' || m[2] == 'en') && !quantity) return null;
  if (value == null && typed.isEmpty) return null;

  final items = <Completion>[];
  final seen = <String>{};
  final lower = typed.toLowerCase();
  var finished = false;
  void offer(String text, CompletionKind kind, String detail,
      {bool matched = false}) {
    finished = finished || typed.isNotEmpty && text == typed;
    if (text != typed &&
        (matched ||
            text.startsWith(typed) ||
            text.toLowerCase().startsWith(lower)) &&
        seen.add(text)) {
      items.add(Completion(text, text, kind, detail));
    }
  }

  void formats(List<(String, String)> list) {
    if (plus > 0) return;
    for (final (text, detail) in list) {
      offer(text, CompletionKind.format, detail);
    }
  }

  switch (value) {
    case Quantity(isPlain: true, :final n):
      formats(!n.isReal
          ? _complexFormats
          : n.isInteger
              ? _integerFormats
              : _realFormats);
    case Quantity(:final dim, :final unit):
      final current = unit.toString();
      for (final (text, u)
          in _commonByDim[dim] ?? const <(String, UnitExpr)>[]) {
        if (u.toString() != current || typed.isNotEmpty) {
          offer(text, CompletionKind.unit, _nameOf(u.single));
        }
      }
      if (typed.isNotEmpty) {
        _units(typed, dim).forEach((spelling, u) =>
            offer(spelling, CompletionKind.unit, _nameOf(u), matched: true));
      }
      formats(_quantityFormats);
    case DateValue():
      formats(_dateFormats);
    case null:
      formats(_integerFormats);
      if (typed.length > 1) {
        _units(typed).forEach((spelling, u) =>
            offer(spelling, CompletionKind.unit, _nameOf(u), matched: true));
      }
    default:
      return null;
  }
  // The most common units of a quantity may exceed the usual limit; the list
  // scrolls.
  return CompletionList(
      start, items.take(typed.isEmpty ? 14 : _limit).toList(),
      finished: finished);
}

CalcValue? _valueOf(
    String source, CalcScope scope, String Function(String)? prepare) {
  final limited = _limited(scope);
  final String text;
  try {
    text = prepare == null ? source : prepare(source);
  } catch (_) {
    return null; // `Ans` without a result
  }
  final value = ExtendedCalculator.valueOf(text, scope: limited);
  if (value != null) return value.plain;
  final plain = ExtendedCalculator.valueOf(text, scope: limited, force: true);
  return plain is Quantity && plain.isPlain ||
          plain is DateValue ||
          plain is ListValue
      ? plain
      : null;
}

CalcScope _limited(CalcScope scope) => CalcScope(
    variables: scope.variables,
    functions: scope.functions,
    angleMode: scope.angleMode,
    maxSteps: 20000);

// --- Buttons under a result ---

class ResultFormat {
  const ResultFormat(this.target, this.label, this.outcome,
      {this.isFunction = false});

  /// What follows `to`, or a function of the whole result
  final String target;
  final bool isFunction;

  String of(String value) => isFunction ? '$target($value)' : '$value to $target';

  /// A unit, or an English name that is a key of `libraryTexts`.
  final String label;
  final CalcOutcome outcome;
}

/// `12.1666666667 EUR` as `≈ 12.17 EUR`, short enough for a button
String briefResult(String text) => text.replaceFirstMapped(
        RegExp(r'^(-?\d+\.\d{3,})(?=$| )( (?:EUR|USD|GBP|[€$£]))?'), (m) {
      final n = double.parse(m[1]!);
      final short = m[2] != null || n.abs() >= 1000
          ? n.toStringAsFixed(2)
          : n.toStringAsPrecision(5);
      return double.parse(short) == n ? m[0]! : '≈ ${double.parse(short)}${m[2] ?? ''}';
    });

/// What is asked of `[2, 4, 4, 5]`
List<ResultFormat> _ofList(String value, ListValue v, String present) {
  // Two numbers are rather a point or two solutions.
  if (v.items.length < 3 || v.items.any((i) => i is! Quantity)) return const [];
  final out = <ResultFormat>[];
  for (final (name, label) in const [
    ('sum', 'sum'), ('mean', 'average'), ('median', 'median'), //
    ('stdev', 'standard deviation'), ('sort', 'sort'),
  ]) {
    final result = ExtendedCalculator.tryEvaluate('$name($value)');
    if (result == null || result.isError || result.text == present) continue;
    out.add(ResultFormat(name, label, result, isFunction: true));
  }
  return out;
}

/// Other forms of a result, most useful first. [shown] is what the result
/// looks like now and [value] evaluates back to it.
List<ResultFormat> resultFormats(String value, {String? shown}) {
  final v = _valueOf(value, const CalcScope(), null);
  final present = (shown ?? value).trim();
  if (v is ListValue) return _ofList(value, v, present);
  if (v is! Quantity) return const [];
  final out = <ResultFormat>[];
  void offer(String target, String label) {
    if (out.length == 4) return;
    final result = ExtendedCalculator.tryEvaluate('$value to $target');
    if (result == null ||
        result.isError ||
        result.text == present ||
        out.any((f) => f.outcome.text == result.text)) {
      return;
    }
    out.add(ResultFormat(target, label, result));
  }

  if (!v.isPlain) {
    final common = _commonByDim[v.dim] ?? const [];
    if (CalcUnits.byName('s')!.dim == v.dim && v.base.real.abs() > 60 ||
        CalcUnits.byName('ft')!.dim == v.dim &&
            v.base.real.abs() > 0.3 &&
            v.base.real.abs() < 3) {
      final parts = v.dim == CalcUnits.byName('ft')!.dim ? 'ft + in' : 'mixed';
      offer(parts, parts);
    }
    for (final (text, unit) in common) {
      if (unit.toString() == v.unit.toString()) continue;
      final size = unit.fromBase(v.base).real.abs();
      if (size >= 0.1 && size < 10000 || size == 0) offer(text, text);
    }
    if (common.isEmpty) offer('base', 'SI base units');
    return out;
  }

  final n = v.n;
  if (n.re.isInfinite || n.im.isInfinite) return out;
  if (!n.isReal) {
    offer('polar', 'polar form');
    offer('exponential', 'exponential form');
    return out;
  }
  // `sqrt(2)`, `1/3` and `0xFF` have a plain decimal form.
  if (!RegExp(r'^-?[\d.]+(?:[eE][+-]?\d+)?$').hasMatch(present)) {
    offer('decimal', 'decimal');
  }
  final size = n.real.abs();
  if (n.isInteger) {
    if (size >= 10 && size < 18446744073709551616.0) {
      offer('hex', 'hexadecimal');
      offer('bin', 'binary');
    }
    if (size >= 4 && size < 1e15) offer('factors', 'prime factors');
  } else {
    // Only a fraction that says more than the digits do.
    final fraction = ExtendedCalculator.tryEvaluate('$value to fraction');
    if (n.isExact &&
        fraction != null &&
        (RegExp(r'/(\d+)').firstMatch(fraction.text)?[1]?.length ?? 9) <= 4) {
      offer('fraction', 'fraction');
    }
    if (size < 1) offer('percent', 'percent');
  }
  if (size >= 1e6 || size > 0 && size < 1e-3) offer('sci', 'scientific');
  return out;
}
