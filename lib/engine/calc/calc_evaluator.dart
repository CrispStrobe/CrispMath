// lib/engine/calc/calc_evaluator.dart
//
// The extended calculator language: number bases and bit operations, unit
// algebra, named constants, uncertainty, dates, inline statistics, finance
// and `to …` output conversions. Pure Dart, so it behaves the same on the
// web build.
//
// It is a guest in front of the CAS. [ExtendedCalculator.tryEvaluate] returns
// null unless the input uses something only this language offers *and* every
// name in it has a value; `x + 1`, `sin(pi/4)` or `erfc(x)` keep their
// symbolic route. See docs/speedcrunch-qalculate-parity.md.

import 'dart:math' as math;

import '../../utils/line_note.dart';
import '../result_evidence.dart';
import 'calc_constants.dart';
import 'calc_convert.dart';
import 'calc_format.dart';
import 'calc_functions.dart';
import 'calc_number.dart';
import 'calc_parser.dart';
import 'calc_units.dart';
import 'calc_value.dart';
import 'closed_sum.dart';

enum CalcAngleMode { radians, degrees, gradians }

class CalcUserFunction {
  const CalcUserFunction(this.params, this.body);
  final List<String> params;
  final String body;
}

/// Names and settings supplied by the host.
class CalcScope {
  const CalcScope(
      {this.variables = const {},
      this.functions = const {},
      this.angleMode = CalcAngleMode.radians,
      this.now,
      this.random,
      this.maxSteps = 400000});
  final Map<String, String> variables;
  final Map<String, CalcUserFunction> functions;
  final CalcAngleMode angleMode;
  final DateTime? now;
  final math.Random? random;

  /// Bound on evaluation work; loops run on the UI thread.
  final int maxSteps;
}

class CalcOutcome {
  const CalcOutcome(this.text, {this.raw, this.isExact = false});

  /// What to show. Starts with `Error: ` when the input was understood but
  /// has no answer.
  final String text;

  /// Text that evaluates back to the value, when [text] is a notation.
  final String? raw;
  final bool isExact;
  bool get isError => text.startsWith('Error');

  ResultEvidence? get evidence => isError
      ? null
      : ResultEvidence(
          isExact ? ResultAccuracy.exact : ResultAccuracy.approximate,
          ComputationMethod.calculatorLanguage);
}

final _storedDay = RegExp(r'^\d{4}-(?:0[1-9]|1[0-2])-(?:0[1-9]|[12]\d|3[01])$');

class ExtendedCalculator {
  /// The result, or null when the input belongs to another evaluator.
  static CalcOutcome? tryEvaluate(String input,
          {CalcScope scope = const CalcScope()}) =>
      _run(input, scope, false);

  /// Evaluates with this language even if another one could read the input.
  static CalcOutcome evaluate(String input,
          {CalcScope scope = const CalcScope()}) =>
      _run(input, scope, true) ??
      const CalcOutcome('Error: the expression has names without a value');

  /// `[3, 5, 8, 1]` or a calculation with such lists as a list of values; null
  /// for a matrix and anything else.
  static String? listOf(String input, [CalcScope scope = const CalcScope()]) {
    final text = plainText(input);
    if (!RegExp(r'\[[^\[\];]*,[^\[\];]*\]').hasMatch(text) ||
        RegExp(r'[;]|\[\s*\[').hasMatch(text)) {
      return null;
    }
    final value = valueOf(text, scope: scope, force: true);
    return value is ListValue && value.items.every((i) => i.plain is Quantity)
        ? formatValue(value)
        : null;
  }

  /// The value behind [input] for tools that offer something to do with it;
  /// null when there is none. [force] also reads what the CAS would take.
  static CalcValue? valueOf(String input,
      {CalcScope scope = const CalcScope(), bool force = false}) {
    CalcValue? value;
    final outcome = _run(input, scope, force, (v) => value = v);
    return outcome == null || outcome.isError ? null : value;
  }

  static CalcOutcome? _run(String input, CalcScope scope, bool force,
      [void Function(CalcValue)? onValue]) {
    var claimed = force;
    try {
      final source = plainText(input);
      if (source.isEmpty) return null;
      final env = CalcEnv(scope);
      final parser = CalcParser(source,
          isVariable: scope.variables.containsKey,
          isFunction: (n) =>
              calcFunctions.containsKey(n) || scope.functions.containsKey(n));
      final program = parser.parse();
      final signals = _signals(program, scope);
      if (!signals.claims && !force) return null;
      claimed = signals.certain || force;
      env.unitsInPlay = signals.units;
      if (parser.numberProblem case final String problem) {
        throw CalcError(problem);
      }
      program.bindings
          .forEach((name, node) => env.locals[name] = env.eval(node));
      final value = env.eval(program.expression);
      if (value is Quantity && value.bare && program.target == null) {
        return null;
      }
      final shown = program.target == null
          ? value
          : convertValue(env, value, program.target!, program.expression);
      final plain = shown is ShownValue ? shown.plain : null;
      onValue?.call(shown);
      // `8:30 + 1:45` is a time as well, `1 h 20 min + 50 min` not 2.1666 h.
      if (program.target == null && value is Quantity) {
        final clock = program.features.contains(CalcFeature.clock);
        if (clock || parser.timeUnits.length > 1) {
          final time = formatDuration(value, clock: clock);
          if (time != null) {
            return CalcOutcome(time,
                raw: formatValue(value), isExact: _exact(value));
          }
        }
      }
      // 1.5^30 has 31 digits, which nobody asked for.
      if (shown is Quantity && shown.isPlain && !shown.n.isInteger) {
        final full = formatValue(shown);
        final short = formatNum(shown.n.isExact ? Num.real(shown.n.re) : shown.n);
        if (shown.n.isExact && full.length > short.length + 3) {
          return CalcOutcome(short, raw: full, isExact: true);
        }
      }
      return CalcOutcome(formatValue(shown),
          raw: plain == null ? null : formatValue(plain),
          isExact: _exact(shown.plain));
    } on CalcDecline {
      return null;
    } on CalcError catch (e) {
      return claimed || e is NoClosedForm
          ? CalcOutcome('Error: ${e.message}')
          : null;
    } on StackOverflowError {
      return claimed ? const CalcOutcome('Error: expression is too deep') : null;
    }
  }

  static bool _exact(CalcValue v) => switch (v) {
        Quantity(:final n) => n.isExact,
        ListValue(:final items) => items.every((i) => _exact(i.plain)),
        BoolValue() || DateValue() || TextValue() => true,
        ShownValue() => false,
      };

  /// Undo the math field's LaTeX without touching the operators this
  /// language needs (`~`, `|`, `±`).
  static String plainText(String input) {
    var s = input.trim();
    // `… # note` is a comment, as in Qalculate; `?` stays free for CSP input.
    s = splitNote(s).$1.trimRight();
    if (!s.contains(r'\') && !s.contains('{')) return s;
    s = s
        .replaceAll(r'\left', '')
        .replaceAll(r'\right', '')
        .replaceAll(RegExp(r'\\(?:cdot|times|ast)(?![a-zA-Z])\s*'), '*')
        .replaceAll(RegExp(r'\\div(?![a-zA-Z])\s*'), '/')
        .replaceAll(RegExp(r'\\pm(?![a-zA-Z])\s*'), '±')
        .replaceAll(RegExp(r'\\parallel(?![a-zA-Z])\s*'), '∥')
        .replaceAll(RegExp(r'\\(?:to|rightarrow)(?![a-zA-Z])\s*'), ' -> ')
        .replaceAll(RegExp(r'\\oplus(?![a-zA-Z])\s*'), '⊻')
        .replaceAll(RegExp(r'\\pi(?![a-zA-Z])'), 'π')
        .replaceAll(RegExp(r'\\Omega(?![a-zA-Z])'), 'Ω')
        .replaceAll(RegExp(r'\\mu(?![a-zA-Z])'), 'μ')
        .replaceAll(RegExp(r'\\infty(?![a-zA-Z])'), '∞')
        .replaceAll(RegExp(r'\^\{?\\circ\}?'), '°')
        .replaceAll(RegExp(r'\\degree(?![a-zA-Z])'), '°')
        .replaceAll(RegExp(r'\\(?=[%&#$_])'), '')
        .replaceAll(RegExp(r'\\[,;:! ]|\\quad|\\q?quad'), ' ')
        .replaceAllMapped(
            RegExp(r'\\(?:operatorname|mathrm|text)\{([^{}]*)\}'),
            (m) => m[1]!)
        .replaceAllMapped(
            RegExp(r'\\(sin|cos|tan|cot|sec|csc|sinh|cosh|tanh|ln|log|exp|'
                r'arcsin|arccos|arctan|max|min|gcd|det)(?![a-zA-Z])\s*'),
            (m) => m[1]!);
    final group = RegExp(r'\\frac\{([^{}]*)\}\{([^{}]*)\}');
    final root = RegExp(r'\\sqrt(?:\[([^\[\]{}]*)\])?\{([^{}]*)\}');
    final power = RegExp(r'\^\{([^{}]*)\}');
    final index = RegExp(r'_\{([^{}]*)\}');
    for (var i = 0; i < 64; i++) {
      final before = s;
      s = s
          .replaceAllMapped(group, (m) => '((${m[1]})/(${m[2]}))')
          .replaceAllMapped(root,
              (m) => m[1] == null ? 'sqrt(${m[2]})' : 'root(${m[2]},${m[1]})')
          .replaceAllMapped(power, (m) => '^(${m[1]})')
          .replaceAllMapped(index, (m) => '_${m[1]}');
      if (s == before) break;
    }
    if (s.contains(RegExp(r'\\[a-zA-Z]|[{}]'))) {
      throw const CalcDecline('LaTeX');
    }
    return s.trim();
  }

  static CalcProgram _parseBody(CalcUserFunction f, CalcScope scope) =>
      CalcParser(plainText(f.body),
              isVariable: (n) =>
                  f.params.contains(n) || scope.variables.containsKey(n),
              isFunction: (n) =>
                  calcFunctions.containsKey(n) ||
                  scope.functions.containsKey(n))
          .parse();

  /// Whether the input belongs to this language, whether that is beyond
  /// doubt, and whether single-letter units may be read as units.
  static ({bool claims, bool certain, bool units}) _signals(
      CalcProgram program, CalcScope scope) {
    final f = {...program.features};
    final entered = <String>{};
    var functions = false, names = false, numbers = false, trig = false;
    var unitNames = false, quantities = false, imaginary = false;
    void walk(CalcNode n, Set<String> bound) {
      switch (n) {
        case NumberNode():
          numbers = true;
        case NameNode(:final name, :final asUnit):
          if (asUnit) return;
          final value = scope.variables[name];
          if (bound.contains(name)) return;
          if (value != null) {
            if (_storedDay.hasMatch(value)) {
              quantities = true;
              return;
            }
            // A stored `5 km` makes the whole line a quantity.
            if (RegExp(r'^(?=-?[\d.(\[]).*[\d)] ?[A-Za-zµμΩ°]').hasMatch(value) &&
                double.tryParse(value) == null &&
                !value.endsWith('i') &&
                !value.contains('*')) {
              quantities = true;
            }
            return;
          }
          if (isExtendedConstant(name)) {
            names = true;
          } else if (name == 'i' || name == 'I') {
            imaginary = true;
          } else if (name.length > 1 &&
              !mathConstants.containsKey(name) &&
              CalcUnits.byName(name) != null) {
            unitNames = true;
          }
        case CallNode(:final name, :final args):
          final user = scope.functions[name];
          final def = calcFunctions[name];
          if (user != null) {
            if (entered.add(name)) {
              final body = _parseBody(user, scope);
              f.addAll(body.features);
              walk(body.expression, user.params.toSet());
            }
          } else if (def == null) {
            throw CalcDecline('function $name');
          } else {
            // The CAS keeps `max(sqrt(2), 1)` exact; lists are new.
            if (!def.legacy &&
                !(const {'min', 'max'}.contains(name) &&
                    !args.any((a) => a is ListNode))) {
              functions = true;
            }
            if (def.trig) trig = true;
          }
          for (final a in args) {
            walk(a, bound);
          }
        case UnaryNode(:final operand):
          walk(operand, bound);
        case BinaryNode(:final left, :final right):
          walk(left, bound);
          walk(right, bound);
        case ListNode(:final items):
          for (final i in items) {
            walk(i, bound);
          }
        case TextNode() || DateNode():
          break;
      }
    }

    walk(program.expression, program.bindings.keys.toSet());
    for (final b in program.bindings.values) {
      walk(b, const {});
    }
    final certain = f.contains(CalcFeature.extendedSyntax) ||
        f.contains(CalcFeature.quantity) ||
        f.contains(CalcFeature.date) &&
            (functions ||
                switch (program.expression) {
                  // A date with a time is not one of the calendar's.
                  DateNode(:final text) => text.length > 10,
                  _ => true,
                }) ||
        functions ||
        names ||
        quantities ||
        unitNames && numbers ||
        trig && scope.angleMode != CalcAngleMode.radians;
    return (
      // Names without a value leave the last two to the CAS.
      claims: certain ||
          f.contains(CalcFeature.ambiguousQuantity) ||
          f.contains(CalcFeature.percentage) ||
          imaginary,
      certain: certain,
      units: f.contains(CalcFeature.quantity) ||
          f.contains(CalcFeature.ambiguousQuantity) ||
          f.contains(CalcFeature.extendedSyntax) && program.target != null ||
          quantities ||
          names ||
          unitNames && numbers,
    );
  }
}

/// Constants that only this language knows; `pi`, `e` and `i` belong to the
/// CAS as well.
bool isExtendedConstant(String name) =>
    _constants.containsKey(name) &&
    !const {'pi', 'π', 'e', 'E', 'EulerGamma'}.contains(name);

final Map<String, Quantity> _constants = _buildConstants();

/// Physical constants by spelling: display name, value, uncertainty.
final Map<String, (String, Quantity, double)> physicalConstantTable = {
  for (final (spellings, name, value, sigma, unit, _) in physicalConstants)
    for (final s in spellings.split('|'))
      s: (name, Quantity(parseDecimal(value), unitFromText(unit)), sigma),
};

Map<String, Quantity> _buildConstants() => {
      for (final entry in mathConstants.entries)
        entry.key: Quantity.real(entry.value),
      for (final entry in numberWords.entries)
        entry.key: Quantity(Num.int(10).pow(Num.int(entry.value))),
      for (final entry in physicalConstantTable.entries)
        entry.key: entry.value.$2,
    };

/// `m^3 kg^-1 s^-2` or `N/A^2`.
UnitExpr unitFromText(String text) {
  var sign = 1;
  final out = <(CalcUnit, int)>[];
  for (final m in RegExp(r'(/)|([^\s/^]+)(?:\^(-?\d+))?').allMatches(text)) {
    if (m[1] != null) {
      sign = -1;
      continue;
    }
    out.add((
      CalcUnits.byName(m[2]!)!,
      sign * int.parse(m[3] ?? '1') * Dim.one60
    ));
  }
  return UnitExpr(out);
}

class CalcEnv {
  CalcEnv(this.scope);

  final CalcScope scope;
  final Map<String, CalcValue> locals = {};
  bool unitsInPlay = false;
  int _depth = 0;
  int _steps = 0;

  late final DateTime now = () {
    final t = scope.now ?? DateTime.now();
    return DateTime.utc(t.year, t.month, t.day, t.hour, t.minute, t.second);
  }();
  late final math.Random random = scope.random ?? math.Random();
  CalcAngleMode get angleMode => scope.angleMode;

  /// Loops run on the UI thread; stop them before they are noticeable.
  void tick([int n = 1]) {
    if ((_steps += n) > scope.maxSteps) {
      throw const CalcError('calculation is too long');
    }
  }

  CalcValue eval(CalcNode node) {
    tick();
    switch (node) {
      case NumberNode(:final value):
        return Quantity(value);
      case TextNode(:final text):
        return TextValue(text);
      case DateNode(:final text):
        return parseDate(text)!;
      case NameNode(:final name, :final asUnit):
        return asUnit ? fromUnit(CalcUnits.byName(name)!) : resolve(name);
      case ListNode(:final items):
        final out = <CalcValue>[];
        for (final item in items) {
          final v = eval(item).plain;
          if (item is CallNode && item.name == 'colon' && v is ListValue) {
            out.addAll(v.items);
          } else {
            out.add(v);
          }
        }
        return ListValue(out);
      case UnaryNode(:final op, :final operand):
        return _unary(op, eval(operand).plain);
      case BinaryNode(:final op, :final left, :final right):
        return _binaryNode(op, left, right);
      case final CallNode call:
        return _call(call);
    }
  }

  /// Evaluate [node] with [names] bound, then restore.
  CalcValue evalWith(CalcNode node, Map<String, CalcValue> names) {
    final saved = {for (final k in names.keys) k: locals[k]};
    locals.addAll(names);
    try {
      return eval(node).plain;
    } finally {
      saved.forEach((k, v) {
        if (v == null) {
          locals.remove(k);
        } else {
          locals[k] = v;
        }
      });
    }
  }

  CalcValue resolve(String name) {
    final local = locals[name];
    if (local != null) return local;
    final stored = scope.variables[name];
    // A stored day is no subtraction.
    if (stored != null && _storedDay.hasMatch(stored)) {
      final day = DateTime.parse(stored);
      return DateValue(DateTime.utc(day.year, day.month, day.day));
    }
    if (stored != null) return evalText(stored);
    switch (name) {
      case 'i' || 'I':
        return Quantity(Num.complex(0, 1));
      case '∞' || 'inf' || 'infinity' || 'oo':
        return Quantity.real(double.infinity);
      case 'true' || 'True':
        return const BoolValue(true);
      case 'false' || 'False':
        return const BoolValue(false);
      case 'now':
        return DateValue(now, hasTime: true);
      case 'today':
        return DateValue(DateTime.utc(now.year, now.month, now.day));
      case 'tomorrow':
        return DateValue(DateTime.utc(now.year, now.month, now.day + 1));
      case 'yesterday':
        return DateValue(DateTime.utc(now.year, now.month, now.day - 1));
    }
    final constant = _constants[name] ??
        (name == 'G' && unitsInPlay ? _constants['G_newton'] : null);
    if (constant != null) return constant;
    final unit = CalcUnits.byName(name);
    if (unit != null && (name.length > 1 || unitsInPlay)) return fromUnit(unit);
    throw CalcDecline('name $name');
  }

  /// A stored variable may itself be an expression or a quantity.
  CalcValue evalText(String text) {
    if (++_depth > 16) throw const CalcError('variables refer to each other');
    try {
      final program = CalcParser(ExtendedCalculator.plainText(text),
              isVariable: (n) =>
                  locals.containsKey(n) || scope.variables.containsKey(n),
              isFunction: (n) =>
                  calcFunctions.containsKey(n) ||
                  scope.functions.containsKey(n))
          .parse();
      if (program.target != null) throw const CalcDecline('nested conversion');
      final saved = unitsInPlay;
      unitsInPlay = program.features.contains(CalcFeature.quantity) ||
          program.features.contains(CalcFeature.ambiguousQuantity);
      try {
        return eval(program.expression).plain;
      } finally {
        unitsInPlay = saved;
      }
    } finally {
      _depth--;
    }
  }

  CalcValue _call(CallNode node) {
    // The user's own definition hides a built-in one.
    final user = scope.functions[node.name];
    final count = node.args.length;
    if (user != null) {
      if (count != user.params.length) {
        throw CalcError('${node.name} takes ${user.params.length} argument(s)');
      }
      if (++_depth > 16) throw const CalcError('functions call each other');
      try {
        final args = [for (final a in node.args) eval(a).plain];
        final body = ExtendedCalculator._parseBody(user, scope);
        return evalWith(body.expression, Map.fromIterables(user.params, args));
      } finally {
        _depth--;
      }
    }
    final def = calcFunctions[node.name];
    if (def == null) throw CalcDecline('function ${node.name}');
    if (count < def.min || def.max != null && count > def.max!) {
      throw CalcError('usage: ${def.signature}');
    }
    if (def.lazy != null) return def.lazy!(this, node);
    final args = <CalcValue>[
      for (var i = 0; i < count; i++)
        def.text.contains(i) || def.text.contains(-1)
            ? TextValue(switch (node.args[i]) {
                TextNode(:final text) => text,
                _ => node.source.length > i ? node.source[i] : '',
              })
            : eval(node.args[i]).plain,
    ];
    return apply(def, args);
  }

  CalcValue apply(CalcFunction def, List<CalcValue> args) {
    if (def.maps && args.isNotEmpty && args.first is ListValue) {
      return ListValue([
        for (final item in (args.first as ListValue).items)
          apply(def, [item.plain, ...args.skip(1)]).plain
      ]);
    }
    return def.call!(this, args);
  }

  CalcValue _unary(String op, CalcValue v) {
    if (v is ListValue) {
      return ListValue([for (final i in v.items) _unary(op, i.plain)]);
    }
    switch (op) {
      case 'not':
        return BoolValue(!asBool(v));
      case '~':
        return Quantity.int(-1) - Quantity(Num.big(asNum(v).toBigInt()));
      case '!':
        return callByName('factorial', [v]);
      case '-':
        final q = asQuantity(v);
        return Quantity(-q.n, q.unit);
      case '%':
        final q = asQuantity(v);
        return Quantity(q.n / Num.int(100), q.unit);
    }
    throw CalcDecline('operator $op');
  }

  CalcValue callByName(String name, List<CalcValue> args) =>
      apply(calcFunctions[name]!, args);

  CalcValue _binaryNode(String op, CalcNode left, CalcNode right) {
    final a = eval(left).plain;
    // `80 + 15%` adds 15 % of 80, as on a desk calculator.
    if ((op == '+' || op == '-' || op == '±') &&
        right is UnaryNode &&
        right.op == '%' &&
        !(left is UnaryNode && left.op == '%')) {
      final part = binary('*', a, eval(right).plain);
      return binary(op, a, part);
    }
    if (op == 'and' || op == 'or' || op == 'nand' || op == 'nor') {
      final x = asBool(a), y = asBool(eval(right).plain);
      return BoolValue(switch (op) {
        'and' => x && y,
        'or' => x || y,
        'nand' => !(x && y),
        _ => !(x || y),
      });
    }
    return binary(op, a, eval(right).plain);
  }

  CalcValue binary(String op, CalcValue a, CalcValue b) {
    tick();
    if (a is ListValue || b is ListValue) return _listBinary(op, a, b);
    if (a is DateValue || b is DateValue) return _dateBinary(op, a, b);
    switch (op) {
      case '==':
        return BoolValue(equalValues(a, b));
      case '!=':
        return BoolValue(!equalValues(a, b));
      case '<':
        return BoolValue(compareValues(a, b) < 0);
      case '>':
        return BoolValue(compareValues(a, b) > 0);
      case '<=':
        return BoolValue(compareValues(a, b) <= 0);
      case '>=':
        return BoolValue(compareValues(a, b) >= 0);
      case 'xor' when a is BoolValue && b is BoolValue:
        return BoolValue(a.value != b.value);
      case '&' when a is BoolValue && b is BoolValue:
        return BoolValue(a.value && b.value);
      case '|' || '||' when a is BoolValue || b is BoolValue:
        return BoolValue(asBool(a) || asBool(b));
    }
    final x = asQuantity(a), y = asQuantity(b);
    switch (op) {
      case '+':
        return addQuantities(x, y);
      case '-':
        return addQuantities(x, y, subtract: true);
      case '*' || '.*':
        return multiplyQuantities(x, y);
      case '/' || './':
        return multiplyQuantities(x, y, divide: true);
      case '^' || '.^':
        return powQuantity(x, y);
      case 'unit':
        if (y.isAbsolute) {
          if (!x.isPlain) {
            return multiplyQuantities(x, y);
          }
          return Quantity(x.n, y.unit);
        }
        final product = multiplyQuantities(x, y);
        return Quantity(product.n, product.unit);
      case 'mixed':
        return addQuantities(x, y);
      case '±':
        final error = x.isPlain && !y.isPlain ? y : convertTo(y, x.unit);
        return Quantity(
            Num.measured(x.n, error.n.real.abs()), error.unit);
      case '∥' || '||':
        final product = multiplyQuantities(x, y);
        return multiplyQuantities(product, addQuantities(x, y), divide: true);
      case '∠':
        final angle = angleInRadians(y);
        return Quantity(x.n *
            Num.complex(math.cos(angle.real), math.sin(angle.real)));
      case '//':
        return Quantity(truncateNum(_ratio(x, y)));
      case 'rem':
        return addQuantities(
            x,
            multiplyQuantities(y, Quantity(truncateNum(_ratio(x, y)))),
            subtract: true);
      case 'mod':
        return addQuantities(
            x, multiplyQuantities(y, Quantity(floorNum(_ratio(x, y)))),
            subtract: true);
      case '&' || '|' || 'xor' || '<<' || '>>':
        final p = asNum(x).toBigInt(), q = asNum(y).toBigInt();
        return Quantity(Num.big(switch (op) {
          '&' => p & q,
          '|' => p | q,
          'xor' => p ^ q,
          '<<' => shiftBits(p, q),
          _ => shiftBits(p, -q),
        }));
    }
    throw CalcDecline('operator $op');
  }

  static Num _ratio(Quantity x, Quantity y) {
    if (x.dim != y.dim) {
      throw const CalcError('division with remainder needs matching units');
    }
    return x.unit.toString() == y.unit.toString() ? x.n / y.n : x.base / y.base;
  }

  static BigInt shiftBits(BigInt v, BigInt by) {
    if (by.abs() > BigInt.from(100000)) {
      throw const CalcError('shift is too large (limit 100000)');
    }
    final n = by.toInt();
    return n >= 0 ? v << n : v >> -n;
  }

  /// An angle in radians; plain numbers follow the angle mode.
  Num angleInRadians(Quantity q) {
    if (!q.unit.isEmpty) {
      if (!q.dim.isNone) throw CalcError('an angle is required, not ${q.unit}');
      return q.base;
    }
    return switch (angleMode) {
      CalcAngleMode.radians => q.n,
      CalcAngleMode.degrees => q.n * Num.real(math.pi / 180),
      CalcAngleMode.gradians => q.n * Num.real(math.pi / 200),
    };
  }

  CalcValue _listBinary(String op, CalcValue a, CalcValue b) {
    if (op == '==' || op == '!=') {
      return BoolValue(equalValues(a, b) == (op == '=='));
    }
    if (a is ListValue && b is ListValue) {
      if (op == '*' && (a.isMatrix || b.isMatrix)) return matrixProduct(a, b);
      if (op == 'dot') return callByName('dot', [a, b]);
      if (op == 'cross') return callByName('cross', [a, b]);
      if (op == '/' && b.isMatrix) {
        return matrixProduct(a, callByName('inv', [b]) as ListValue);
      }
      if (a.items.length != b.items.length) {
        throw CalcError('lists have different lengths '
            '(${a.items.length} and ${b.items.length})');
      }
      return ListValue([
        for (var i = 0; i < a.items.length; i++)
          binary(op, a.items[i].plain, b.items[i].plain)
      ]);
    }
    if (a is ListValue) {
      if (op == '^' && a.isMatrix) {
        var n = asInt(b, max: 1000);
        var base = n < 0 ? callByName('inv', [a]) as ListValue : a;
        n = n.abs();
        var out = callByName('identity', [a]) as ListValue;
        for (; n > 0; n >>= 1) {
          if (n.isOdd) out = matrixProduct(out, base);
          if (n > 1) base = matrixProduct(base, base);
        }
        return out;
      }
      return ListValue([for (final i in a.items) binary(op, i.plain, b)]);
    }
    return ListValue(
        [for (final i in (b as ListValue).items) binary(op, a, i.plain)]);
  }

  ListValue matrixProduct(ListValue a, ListValue b) {
    // A plain list acts as a column on the right and a row on the left.
    final left = a.isMatrix ? a : ListValue([a]);
    final right = b.isMatrix
        ? b
        : ListValue([for (final i in b.items) ListValue([i])]);
    final inner = (left.items.first as ListValue).items.length;
    if (inner != right.items.length) {
      throw CalcError('matrix sizes do not match '
          '(${left.items.length}×$inner and ${right.items.length}×'
          '${(right.items.first as ListValue).items.length})');
    }
    final columns = (right.items.first as ListValue).items.length;
    final rows = <CalcValue>[];
    for (final row in left.items) {
      final out = <CalcValue>[];
      for (var c = 0; c < columns; c++) {
        CalcValue? sum;
        for (var k = 0; k < inner; k++) {
          final term = binary('*', (row as ListValue).items[k].plain,
              (right.items[k] as ListValue).items[c].plain);
          sum = sum == null ? term : binary('+', sum, term);
        }
        out.add(sum!);
      }
      rows.add(ListValue(out));
    }
    if (!b.isMatrix) {
      return ListValue([for (final r in rows) (r as ListValue).items.single]);
    }
    return a.isMatrix ? ListValue(rows) : rows.single as ListValue;
  }

  CalcValue _dateBinary(String op, CalcValue a, CalcValue b) {
    if (a is DateValue && b is DateValue) {
      if (op == '-') {
        final seconds = a.time.difference(b.time).inSeconds;
        return Quantity(Num.int(seconds) / Num.int(86400),
            UnitExpr.of(CalcUnits.byName('d')!));
      }
      if (const {'==', '!=', '<', '>', '<=', '>='}.contains(op)) {
        final c = a.time.compareTo(b.time);
        return BoolValue(switch (op) {
          '==' => c == 0,
          '!=' => c != 0,
          '<' => c < 0,
          '>' => c > 0,
          '<=' => c <= 0,
          _ => c >= 0,
        });
      }
    }
    if (a is DateValue && b is Quantity && (op == '+' || op == '-')) {
      return addToDate(a, b, op == '-' ? -1 : 1);
    }
    if (b is DateValue && a is Quantity && op == '+') return addToDate(b, a, 1);
    throw CalcError('"$op" does not work on dates');
  }
}

/// Whole months and years move along the calendar; anything else is a span
/// of time. A plain number counts as days.
DateValue addToDate(DateValue d, Quantity q, int sign) {
  final unit = q.unit.single;
  final months = switch (unit?.name) {
    'mean month' => 1,
    'quarter year' => 3,
    'Julian year' => 12,
    'decade' => 120,
    'century' => 1200,
    'millennium' => 12000,
    _ => null,
  };
  if (months != null && q.n.isInteger) {
    return addMonths(d, sign * months * q.n.toInt(max: 200000));
  }
  Num seconds;
  if (q.unit.isEmpty) {
    seconds = q.n * Num.int(86400);
  } else if (q.dim == Dim.base(2)) {
    seconds = q.base;
  } else {
    throw CalcError('cannot add ${q.unit} to a date');
  }
  final whole = seconds.real.roundToDouble();
  if (whole.abs() > 6e12) throw const CalcError('date is out of range');
  final time = d.time.add(Duration(seconds: sign * whole.toInt()));
  return DateValue(time,
      hasTime: d.hasTime || whole.toInt() % 86400 != 0);
}

/// Keeps the day of the month, or the last day when the month is shorter.
DateValue addMonths(DateValue d, int months) {
  final t = d.time;
  final index = t.year * 12 + t.month - 1 + months;
  final year = (index / 12).floor(), month = index - year * 12 + 1;
  if (year < 1 || year > 9999) throw const CalcError('date is out of range');
  final last = DateTime.utc(year, month + 1, 0).day;
  return DateValue(
      DateTime.utc(year, month, math.min(t.day, last), t.hour, t.minute,
          t.second),
      hasTime: d.hasTime);
}

DateValue? parseDate(String text) {
  final m = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})'
          r'(?:[T ](\d{1,2}):(\d{2})(?::(\d{2}))?)?$')
      .firstMatch(text.trim());
  if (m == null) return null;
  int at(int i) => int.parse(m[i] ?? '0');
  final t = DateTime.utc(at(1), at(2), at(3), at(4), at(5), at(6));
  if (t.month != at(2) || t.day != at(3) || t.hour != at(4) || at(5) > 59) {
    throw CalcError('"$text" is not a valid date');
  }
  return DateValue(t, hasTime: m[4] != null);
}

Num floorNum(Num v) =>
    v.q != null ? Num.big(floorRational(v.q!)) : Num.real(v.real.floorToDouble());
Num truncateNum(Num v) => v.q != null
    ? Num.big(v.q!.numerator ~/ v.q!.denominator)
    : Num.real(v.real.truncateToDouble());

extension on Quantity {
  Quantity operator -(Quantity o) => addQuantities(this, o, subtract: true);
}
