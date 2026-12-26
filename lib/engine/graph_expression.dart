// lib/engine/graph_expression.dart
//
// What somebody wants to see when they type into the graph. `y = 2x + 1` and
// `f(x) = 2x + 1` are functions, `x = 3` is a line, `x^2 + y^2 = 25` a circle,
// `y > x` an area, `(3, 4)` a point, `r = 2cos(t)` and `(cos(t), sin(t))` are
// curves. A range in braces, `x^2 {0 < x < 3}`, limits any of them.

import '../utils/input_notation.dart';
import '../utils/spoken_math.dart';
import 'symbolic_calculus.dart';
import 'symbolic_expr.dart' show kKnownConstants, kKnownFunctions;

enum GraphKind { function, equation, area, polar, parametric, points }

enum GraphProblem { unknownWords, noVariable, unreadable }

class GraphExpression {
  const GraphExpression._(this.kind, this.parts,
      {this.conditions = const [], this.strict = false, this.problem, this.words = const []});

  final GraphKind kind;

  /// The function of x; the left side minus the right one of an equation;
  /// r of a polar curve; x and y of a parametric one or of each point.
  final List<String> parts;

  /// Every one is a formula that is positive, or zero, where there is
  /// something to see. An area is nothing but these.
  final List<GraphCondition> conditions;

  /// Whether the edge of an area does not belong to it.
  final bool strict;
  final GraphProblem? problem;
  final List<String> words;

  bool get isFunction => kind == GraphKind.function;

  /// The names that are no parameters.
  Set<String> get variables => switch (kind) {
        GraphKind.function => const {'x'},
        GraphKind.equation || GraphKind.area => const {'x', 'y'},
        GraphKind.polar => const {'t', 'theta'},
        GraphKind.parametric => const {'t', 'theta'},
        GraphKind.points => const {},
      };

  /// Letters without a value: they get a slider.
  List<String> get parameters {
    final names = <String>{
      for (final text in parts) ..._letters(text),
      // `x^2 {y < 4}` is about the value of the function.
      for (final c in conditions) ..._letters(c.formula).where((n) => n != 'y'),
    };
    return names.toList()..sort();
  }

  Iterable<String> _letters(String text) => [
        for (final m in _name.allMatches(text))
          if (!_isCall(text, m) && !variables.contains(m[0]) && !_known(m[0]!))
            m[0]!
      ];

  /// With numbers for the [parameters]; 1 where [values] has none.
  GraphExpression withValues(Map<String, double> values) {
    final names = parameters;
    if (names.isEmpty) return this;
    String put(String text, {bool limit = true}) => text.replaceAllMapped(
        _name,
        (m) => names.contains(m[0]) &&
                !_isCall(text, m) &&
                !(limit && m[0] == 'y')
            ? '(${values[m[0]] ?? 1.0})'
            : m[0]!);
    return GraphExpression._(kind, [for (final p in parts) put(p, limit: false)],
        conditions: [for (final c in conditions) c.map(put)],
        strict: strict,
        problem: problem,
        words: words);
  }

  /// A function with its limits, as [read] understands it.
  String get text => conditions.isEmpty
      ? parts.single
      : '${parts.single} {${[
          for (final c in conditions) c.text
        ].join(', ')}}';

  static final _cache = <String, GraphExpression>{};

  static GraphExpression read(String typed) {
    final hit = _cache.remove(typed);
    final out = hit ?? _read(typed);
    _cache[typed] = out;
    if (_cache.length > 64) _cache.remove(_cache.keys.first);
    return out;
  }

  static GraphExpression _wrong(GraphProblem problem,
          [List<String> words = const []]) =>
      GraphExpression._(GraphKind.function, const [''],
          problem: problem, words: words);

  /// Where something is missing: `*x`, `x*/2`, `sin()`, `(1,)`, `x..2`.
  static final _gap = RegExp(r'(?:^|[({,+\-*/^<>≤≥=])\s*[*/^,)<>≤≥]'
      r'|,\s*$|\.\.|(?<!\d)\.(?!\d)');

  static final _either = RegExp(
      r'(?<=[<>≤≥][^<>≤≥]*?)\s+(?:or|oder|ou|o|\|\||∨)\s+(?=[^<>≤≥]*[<>≤≥])');
  static final _both = RegExp(
      r'(?<=[<>≤≥][^<>≤≥]*?)\s+(?:and|und|et|&&?|∧)\s+(?=[^<>≤≥]*[<>≤≥])');
  static final _or = RegExp(r'\s(or|oder|ou)\s');
  static final _span = RegExp(
      r'^\s*(?:plot\s+|graph\s+)?(.*\S)\s*,?\s+(?:from|von|de|desde|between|zwischen|entre)\s+(?:([a-z]|theta|θ)\s*=\s*)?'
      r'(\S.*?)\s+(?:to|bis|à|a|hasta|and|und|et|y)\s+(\S.*?)\s*$',
      caseSensitive: false);

  /// `-2`, `2pi`, `sqrt(2)`, not `a`
  static bool _isPlace(String s) =>
      RegExp(r'^(?:[-+*/^().\d\s√π∞]|pi|inf|sqrt|e)+$').hasMatch(s);

  /// `sin x from 0 to pi` with its range in braces, `y < 4 and y > x` with a
  /// comma.
  static String _plainWords(String typed) {
    if (_span.firstMatch(typed) case final m?
        when _isPlace(m[3]!) &&
            _isPlace(m[4]!) &&
            (double.tryParse(m[3]!) ?? double.negativeInfinity) <
                (double.tryParse(m[4]!) ?? double.infinity)) {
      final body = m[1]!;
      final variable = m[2] ??
          (RegExp(r'(?<![A-Za-z])x(?![A-Za-z])').hasMatch(body) ||
                  RegExp(r'\dx(?![A-Za-z])').hasMatch(body)
              ? 'x'
              : RegExp('theta|θ').hasMatch(body)
                  ? 'theta'
                  : RegExp(r'(?<![A-Za-z])t(?![A-Za-z])').hasMatch(body)
                      ? 't'
                      : 'x');
      return '$body {${m[3]} <= $variable <= ${m[4]}}';
    }
    // Beside an `or` it stays: `and` binds tighter, a comma is for all.
    return _either.hasMatch(typed)
        ? typed.replaceAll(_either, ' or ').replaceAll(_both, ' and ')
        : typed.replaceAll(_both, ', ');
  }

  static GraphExpression _read(String input) {
    final typed = _plainWords(input);
    // `x^2 for x > 0`: the word belongs to the range.
    final ranged = _range(typed).$2.isNotEmpty;
    // Not `2 or x`, a product
    if (_or.firstMatch(typed.replaceAll(_either, ', ')) case final m?) {
      return _wrong(GraphProblem.unknownWords, [m[1]!]);
    }
    // They would become sliders.
    final between = RegExp(r'(?<=[\s)\d])(?:from|to|von|bis|desde|hasta)(?=[\s(\d-])')
        .allMatches(typed);
    if (between.isNotEmpty) {
      return _wrong(GraphProblem.unknownWords,
          {for (final m in between) m[0]!}.toList());
    }
    final strange = unknownWords(
        readNotation(typed.replaceAll(_either, ', ').replaceAll(_both, ', ')),
        (w) =>
            _known(w) ||
            ranged && _rangeWord.hasMatch(' $w ') ||
            kKnownFunctions.containsKey(w) ||
            kKnownConstants.contains(w));
    if (strange.isNotEmpty) return _wrong(GraphProblem.unknownWords, strange);

    var text = _symbols(typed.trim().replaceAll('**', '^'));
    final conditions = <GraphCondition>[];
    if (_depth(text) != 0 || '{'.allMatches(text).length != '}'.allMatches(text).length) {
      return _wrong(GraphProblem.unreadable);
    }
    if (_gap.hasMatch(text)) return _wrong(GraphProblem.unreadable);
    final (body, limits) = _range(text);
    for (final limit in limits) {
      final read = _conditions(limit);
      if (read == null) return _wrong(GraphProblem.unreadable);
      conditions.addAll(read);
    }
    text = body;

    if (_points(text) case final List<(String, String)> pairs) {
      final parts = [
        for (final (x, y) in pairs) ...[formula(x), formula(y)]
      ];
      final moves = parts.any((p) => _uses(p, 't') || _uses(p, 'theta'));
      if (parts.any((p) => _uses(p, 'x') || _uses(p, 'y')) ||
          moves && pairs.length > 1) {
        return _wrong(GraphProblem.unreadable);
      }
      if (moves && conditions.any((c) => c.any.isNotEmpty)) {
        return _wrong(GraphProblem.unknownWords, ['or']);
      }
      return GraphExpression._(
          moves ? GraphKind.parametric : GraphKind.points, parts,
          conditions: conditions);
    }

    final area = _conditions(text);
    if (area != null) {
      if (!area.any((c) => _uses(c.formula, 'x') || _uses(c.formula, 'y'))) {
        return _wrong(GraphProblem.noVariable);
      }
      return GraphExpression._(GraphKind.area, const [],
          conditions: [...area, ...conditions],
          strict: area.any((c) => c.strict));
    }

    final sides = _split(text, RegExp('==?'));
    if (sides.length > 2 || sides.any((s) => s.trim().isEmpty)) {
      return _wrong(GraphProblem.unreadable);
    }
    if (sides.length == 1) {
      final body = formula(text);
      final read = _function(body, 'x', conditions);
      // `hello` is no function; `a` is one, a line to be moved.
      final odd = [for (final p in read.parameters) if (p.length > 2) p];
      return odd.isNotEmpty && !_uses(read.parts.single, 'x')
          ? _wrong(GraphProblem.unknownWords, odd)
          : read;
    }

    final left = sides[0].trim(), right = formula(sides[1]);
    final named = RegExp(r"^(?:[A-Za-z]\w*'*)\s*\(\s*(x|t|u|s|z|n)\s*\)$")
        .firstMatch(left);
    if (named != null && !_known(left.split('(').first.trim())) {
      return _function(right, named[1]!, conditions);
    }
    if (RegExp(r'^(?:y|Y\d*)$').hasMatch(left) && !_uses(right, 'y')) {
      return _function(right, 'x', conditions);
    }
    if ((left == 'r' || left == 'theta') && conditions.any((c) => c.any.isNotEmpty)) {
      return _wrong(GraphProblem.unknownWords, ['or']);
    }
    if (left == 'r' && !_uses(right, 'x') && !_uses(right, 'y')) {
      return GraphExpression._(GraphKind.polar, [right], conditions: conditions);
    }
    if (left == 'theta' && !_uses(right, 'x') && !_uses(right, 'y')) {
      return GraphExpression._(
          GraphKind.parametric, ['t*cos($right)', 't*sin($right)'],
          conditions: conditions);
    }
    final whole = '(${formula(left)}) - ($right)';
    if (!_uses(whole, 'x') && !_uses(whole, 'y')) {
      return _wrong(GraphProblem.noVariable);
    }
    return GraphExpression._(GraphKind.equation, [whole],
        conditions: conditions);
  }

  static GraphExpression _function(
      String body, String variable, List<GraphCondition> conditions) {
    // `t^2` alone means its own variable, not a constant with a slider.
    if (variable == 'x' && !_uses(body, 'x') && !_uses(body, 'y') && _uses(body, 't')) {
      variable = 't';
    }
    if (variable != 'x' && !_uses(body, 'x')) {
      body = body.replaceAll(_only(variable), 'x');
      conditions = [
        for (final c in conditions)
          c.map((text) => text.replaceAll(_only(variable), 'x'))
      ];
    }
    return GraphExpression._(GraphKind.function, [body],
        conditions: conditions);
  }

  /// `x^2 {0 < x < 3}`, `x^2 for x > 0` and `x^2, x > 0` as `x^2` and its
  /// limits.
  static (String, List<String>) _range(String text) {
    final braces = RegExp(r'^(.*\S)\s*\{([^{}]*)\}\s*$').firstMatch(text);
    if (braces != null) return (braces[1]!, _split(braces[2]!, RegExp(',')));
    final word = _split(text, _rangeWord);
    if (word.length == 2) return (word[0], _split(word[1], RegExp(',')));
    final parts = _split(text, RegExp(','));
    final limits = parts.skip(1).takeWhile((p) => RegExp('[<>]').hasMatch(p));
    return parts.length > 1 && limits.length == parts.length - 1
        ? (parts.first, limits.toList())
        : (text, const []);
  }

  static final _rangeWord = RegExp(
      r'\s(?:for|if|when|für|wenn|pour|si|para)\s',
      caseSensitive: false);

  /// How the slot keeps [typed]: a function as its body, since its name is
  /// `Y1`, everything else as an equation with room around its sign.
  static String stored(String input) {
    final typed = _plainWords(input);
    final read = GraphExpression.read(typed);
    if (read.problem != null) return typed;
    if (!read.isFunction) {
      return typed
          .trim()
          .replaceAllMapped(RegExp(r'\s*(<=|>=|==|[<>=≤≥])\s*'), (m) => ' ${m[1]} ')
          .replaceAll(RegExp(r'\s+'), ' ');
    }
    final body = read.parts.single;
    String dense(String s) => s.replaceAll(RegExp(r'\s+'), '');
    // Nothing but the formula: as it was typed.
    if (dense(body) == dense(typed)) return typed.trim();
    if (read.conditions.isEmpty) return body;
    final (_, limits) = _range(_symbols(typed));
    final whole = '$body {${limits.map((l) => l.trim().replaceAllMapped(RegExp(r'\s*(<=|>=|<|>)\s*'), (m) => ' ${m[1]} ')).join(', ')}}';
    // `t^2 for t < 1` is a function of x by now, and so is its range.
    return '${read.parameters}' == '${GraphExpression.read(whole).parameters}' ? whole : read.text;
  }

  /// The function of x in a slot, without its range; null if there is none.
  static String? bodyOf(String text) {
    if (text.trim().isEmpty) return null;
    final read = GraphExpression.read(text);
    return read.problem == null && read.isFunction ? read.parts.single : null;
  }

  // --- reading ------------------------------------------------------------

  static final _name = RegExp(r'(?<![A-Za-z_\d.])[A-Za-z_]\w*|(?<=\d)[A-Za-z_]\w*');
  static bool _isCall(String text, Match m) =>
      m.end < text.length && text[m.end] == '(';
  static bool _known(String name) =>
      const {'pi', 'e', 'E', 'inf', 'theta', 'tau', 'phi'}.contains(name) ||
      RegExp(r'^Y\d+$').hasMatch(name) ||
      _functions.contains(name);
  static RegExp _only(String name) =>
      RegExp('(?<![A-Za-z_])$name(?![A-Za-z_\\d(])');
  static bool _uses(String text, String name) => _only(name).hasMatch(text);

  static int _depth(String s) =>
      '(['.split('').fold(0, (n, c) => n + c.allMatches(s).length) -
      ')]'.split('').fold(0, (n, c) => n + c.allMatches(s).length);

  /// [text] at every [sign] outside of brackets.
  static List<String> _split(String text, RegExp sign) {
    final out = <String>[];
    var from = 0;
    for (final m in sign.allMatches(text)) {
      if (_depth(text.substring(0, m.start)) != 0) continue;
      out.add(text.substring(from, m.start));
      from = m.end;
    }
    return out..add(text.substring(from));
  }

  /// `(1, 2), (3, 4)`
  static List<(String, String)>? _points(String text) {
    final named = RegExp(r'^\s*[A-Z]\s*=?\s*(?=\()').firstMatch(text);
    final items = _split(text.substring(named?.end ?? 0), RegExp('[,;]'));
    final out = <(String, String)>[];
    for (final item in items) {
      final s = item.trim();
      if (!s.startsWith('(') || !s.endsWith(')')) return null;
      final inner = s.substring(1, s.length - 1);
      final pair = _split(inner, RegExp('[;|]'));
      final both = pair.length == 2 ? pair : _split(inner, RegExp(','));
      if (both.length != 2 || both.any((p) => p.trim().isEmpty)) return null;
      out.add((both[0], both[1]));
    }
    return out;
  }

  /// `0 < x < 3` as x − 0 and 3 − x; null for what is no comparison.
  static List<GraphCondition>? _conditions(String text) {
    if (_either.hasMatch(text)) {
      final any = <List<GraphCondition>>[];
      for (final part in text.split(_either)) {
        final all = [for (final one in part.split(_both)) _conditions(one)];
        if (all.contains(null)) return null;
        any.add([for (final one in all) ...one!]);
      }
      return [GraphCondition.anyOf(any)];
    }
    final sign = RegExp('<=|>=|<|>');
    final sides = _split(text, sign);
    if (sides.length < 2 || sides.any((s) => s.trim().isEmpty)) return null;
    final signs = [
      for (final m in sign.allMatches(text))
        if (_depth(text.substring(0, m.start)) == 0) m[0]!
    ];
    return [
      for (var i = 0; i < signs.length; i++)
        () {
          final a = formula(sides[i]), b = formula(sides[i + 1]);
          final (low, high) = signs[i].startsWith('<') ? (a, b) : (b, a);
          return GraphCondition('($high) - ($low)', signs[i].length == 1,
              low: low, high: high);
        }()
    ];
  }

  static String _symbols(String s) {
    const plain = {
      '≤': '<=', '≥': '>=', 'θ': 'theta', 'ϑ': 'theta', 'π': 'pi', '·': '*', //
      '×': '*', '⋅': '*', '−': '-', '–': '-', '÷': '/', '’': "'", '′': "'",
    };
    plain.forEach((from, to) => s = s.replaceAll(from, to));
    s = s.replaceAll(RegExp(r'=<'), '<=').replaceAll(RegExp(r'=>'), '>=');
    const raised = '⁰¹²³⁴⁵⁶⁷⁸⁹';
    return s.replaceAllMapped(RegExp('⁻?[$raised]+'), (m) {
      final digits = [
        for (final c in m[0]!.split(''))
          c == '⁻' ? '-' : '${raised.indexOf(c)}'
      ].join();
      return digits.startsWith('-') ? '^($digits)' : '^$digits';
    });
  }

  static const _functions = {
    'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'asin', 'acos', 'atan', //
    'arcsin', 'arccos', 'arctan', 'sinh', 'cosh', 'tanh', 'asinh', 'acosh',
    'atanh', 'exp', 'ln', 'log', 'log2', 'log10', 'lg', 'sqrt', 'cbrt', 'abs',
    'sign', 'floor', 'ceil', 'ceiling', 'round', 'min', 'max', 'mod', 'gamma',
    'factorial', 'erf', 'erfc', 'atan2', 'gcd', 'lcm', 'diff', 'trunc',
  };
  static final _spelled = (_functions.toList()
        ..sort((a, b) => b.length.compareTo(a.length)))
      .join('|');

  /// School notation, `2 sin x`, `sin²(x)`, `√x`, `ax² + bx`, as a formula.
  static String formula(String typed) {
    var s = _symbols(readNotation(typed).trim());
    // `2,5x`
    s = s.replaceAllMapped(RegExp(r'(?<=\d),(?=\d)'),
        (m) => _depth(s.substring(0, m.start)) == 0 ? '.' : ',');
    s = s
        .replaceAllMapped(RegExp(r'√\s*\('), (_) => 'sqrt(')
        .replaceAllMapped(
            RegExp(r'√\s*(\d+(?:\.\d+)?|[A-Za-z]\w*)'), (m) => 'sqrt(${m[1]})')
        .replaceAllMapped(
            RegExp(r'\|([^|]+)\|'), (m) => 'abs(${m[1]})');
    // `sinx`, `sin x`, `sin 2x`, `sin²x`, `sin^2(x)`, `sin^-1(x)`
    final call = RegExp('(?<![A-Za-z_])($_spelled)'
        r'(?:\s*\^\s*(\d+|\(?-1\)?))?\s*(\(|(?:\d+(?:\.\d+)?\s*\*?\s*)?(?:pi\b\s*\*?\s*)?(?:x|y|t|theta)(?![A-Za-z_])(?:\^\d+)?|\d+(?:\.\d+)?(?![\w.]))');
    final out = StringBuffer();
    var from = 0;
    for (var m = call.firstMatch(s); m != null;) {
      final power = m[2];
      out.write(s.substring(from, m.start));
      var name = m[1]!, argument = m[3]!, end = m.end;
      if (argument == '(') {
        var depth = 1;
        while (end < s.length && depth > 0) {
          if (s[end] == '(') depth++;
          if (s[end] == ')') depth--;
          end++;
        }
        argument = depth == 0 ? s.substring(m.end, end - 1) : s.substring(m.end);
        argument = argument == s ? argument : formula(argument);
      }
      final inverse = power != null && power.contains('-');
      if (inverse) name = 'a$name';
      out.write(power == null || inverse
          ? '$name($argument)'
          : '$name($argument)^$power');
      from = end;
      m = call.allMatches(s, end).firstOrNull;
    }
    out.write(s.substring(from));
    s = '$out'
        .replaceAllMapped(RegExp(r'\barc(sin|cos|tan)\('), (m) => 'a${m[1]}(')
        .replaceAllMapped(RegExp(r'\blg\('), (_) => 'log10(');
    // `ax^2 + bx + c`, `xy`: letters side by side, with x or y among them
    s = s.replaceAllMapped(_name, (m) {
      final name = m[0]!;
      final called = _isCall(s, m);
      if (_known(name) || name.contains('_') || RegExp(r'\d').hasMatch(name)) {
        return name;
      }
      if (called && name.length > 1 && !RegExp(r'^[a-dkmnp-uxy]{2,3}$').hasMatch(name)) {
        return name;
      }
      final letters = name.length <= 4 &&
              RegExp(r'[xyt]').hasMatch(name) &&
              RegExp(r'^[a-ekmnp-uxy]+$').hasMatch(name)
          ? name.split('').join('*')
          : name;
      // `x(x - 1)`, `a(x + 1)`, but `f(x)`
      return called && !RegExp(r'^[fgh]$').hasMatch(name) ? '$letters*' : letters;
    });
    if (s.contains('diff(')) {
      s = _derivatives(s);
    }
    return s.trim();
  }

  /// `diff(x^2, x)` as `2x`.
  static String _derivatives(String s) {
    final m = RegExp(r'^diff\((.*),\s*([a-z])\)$').firstMatch(s);
    if (m == null || _depth(m[1]!) != 0) return s;
    final tree = SymbolicCalculus.read(m[1]!);
    final slope = tree == null ? null : SymbolicCalculus.derivative(tree, m[2]!);
    return slope == null ? s : SymbolicCalculus.show(slope);
  }
}

/// [formula] is not negative where it holds: `high - low`.
class GraphCondition {
  const GraphCondition(this.formula, this.strict, {this.low = '', this.high = ''})
      : any = const [];

  /// `x < 1 or x > 2 and y < 4`: one of these, with all that it consists of.
  GraphCondition.anyOf(this.any)
      : formula = [for (final all in any) for (final c in all) c.formula].join(', '),
        strict = any.any((all) => all.any((c) => c.strict)),
        low = '',
        high = '';

  /// Empty for a single comparison.
  final List<List<GraphCondition>> any;

  /// Positive, or zero, where it holds. Of several alternatives this is every
  /// formula and only good for its names; [compile] calculates.
  final String formula;
  final String low, high;
  final bool strict;

  String get text => any.isEmpty
      ? '$low ${strict ? '<' : '<='} $high'
      : any.map((all) => all.map((c) => c.text).join(' and ')).join(' or ');

  GraphCondition map(String Function(String) change) => any.isEmpty
      ? GraphCondition(change(formula), strict, low: change(low), high: change(high))
      : GraphCondition.anyOf([
          for (final all in any) [for (final c in all) c.map(change)]
        ]);

  /// The function that is positive, or zero, where this holds. An alternative
  /// without a value, `y < sqrt(x)` left of zero, does not hide the others.
  double? Function(Map<String, double>) compile(
      double? Function(Map<String, double>) Function(String) compile) {
    if (any.isEmpty) return compile(formula);
    final read = [
      for (final all in any) [for (final c in all) c.compile(compile)]
    ];
    return (at) {
      double? most;
      for (final all in read) {
        var least = double.infinity;
        for (final f in all) {
          final v = f(at);
          least = v == null || v.isNaN ? double.nan : v < least ? v : least;
          if (least.isNaN) break;
        }
        if (!least.isNaN && (most == null || least > most)) most = least;
      }
      return most;
    };
  }
}
