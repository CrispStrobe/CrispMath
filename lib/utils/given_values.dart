// lib/utils/given_values.dart
//
// A formula and the values for it: `F = m a, m = 5 kg, a = 2 m/s^2`,
// `V = I R, V = 12 V, R = 4 Ω`. The unknown is isolated, wherever it stands,
// and what remains is a calculation with units.

import '../engine/calc/calc_evaluator.dart';

const _name = r'[A-Za-zΑ-Ωα-ω]\w*';
final _given = RegExp('^\\s*($_name)\\s*=\\s*(-?\\(?[\\d.].*)\$', unicode: true);
final _between = RegExp(
    r'\s*(?:;|,(?!\d)|\s(?:with|where|when|if|for|given|and|mit|wenn|für|und|avec|où|et|con|si|y)(?=\s+[A-Za-zΑ-Ωα-ω]\w*\s*=))\s*',
    unicode: true, caseSensitive: false);
const _constants = {
  'c': 'speed_of_light', 'g': '(9.80665 m/s^2)', //
  'G': '(6.6743e-11 m^3/(kg*s^2))',
};
const _functions = {'sqrt', 'sin', 'cos', 'tan', 'ln', 'exp', 'log'};

/// The calculation that [source] asks for, or null if it is something else.
/// Without a unit it is left to the solver of equations, which stays exact.
String? readGivenValues(String source) {
  if (source.length > 200 || !source.contains('=') || source.contains(RegExp(r'[<>≤≥\\\[]'))) {
    return null;
  }
  final parts = source.split(_between).where((p) => p.trim().isNotEmpty).toList();
  if (parts.length < 2) return null;
  final values = <String, String>{};
  String? formula, wanted;
  var units = false;
  for (final part in parts) {
    final asked = RegExp('^(?:find\\s+)?($_name)\\s*(?:=\\s*)?\\?\$|^(?:find|solve\\s+for)\\s+($_name)\$',
            unicode: true, caseSensitive: false)
        .firstMatch(part.trim());
    if (asked != null) {
      wanted = asked[1] ?? asked[2];
      continue;
    }
    final m = _given.firstMatch(part);
    final value = m == null ? null : ExtendedCalculator.evaluate(m[2]!);
    if (m != null && !value!.isError && !values.containsKey(m[1])) {
      values[m[1]!] = m[2]!.trim();
      units |= RegExp(r'[A-Za-zµΩ°€$£]').hasMatch(m[2]!);
    } else if (formula == null) {
      formula = part;
    } else {
      return null;
    }
  }
  if (formula == null || values.isEmpty || !units) return null;
  formula = formula.replaceFirst(
      RegExp('^\\s*(?:solve|calculate|find)\\s+(?!for)', caseSensitive: false), '');
  final sides = formula.split('=');
  if (sides.length > 2) return null;
  try {
    final names = {...values.keys, if (wanted != null) wanted};
    final trees = [for (final side in sides) _Reader(side, names).read()];
    final open = {
      for (final t in trees) ...t.names
    }.difference(values.keys.toSet())
      ..remove('pi');
    final String? unknown;
    if (sides.length == 1) {
      unknown = null;
    } else if (wanted != null) {
      unknown = wanted;
    } else if (trees[0].name != null && open.contains(trees[0].name)) {
      unknown = trees[0].name;
    } else {
      final others = open.where((n) => open.length == 1 || !_constants.containsKey(n));
      if (others.length != 1) return null;
      unknown = others.first;
    }
    open.remove(unknown);
    if (open.any((n) => !_constants.containsKey(n))) return null;
    // `F = m a for m = 2 kg, a = 3 m/s^2` defines F, by putting them in.
    if (open.isEmpty && trees[0].name == unknown && source.contains(' for ')) return null;
    final all = {..._constants, for (final e in values.entries) e.key: '(${e.value})', 'pi': 'pi'};
    if (unknown == null) return trees.single.write(all);
    final at = trees.indexWhere((t) => t.names.contains(unknown));
    if (at < 0 || trees[1 - at].names.contains(unknown)) return null;
    final result = _isolate(trees[at], unknown, trees[1 - at])?.write(all);
    return result == null || ExtendedCalculator.evaluate(result).isError ? null : result;
  } on FormatException {
    return null;
  }
}

class _Node {
  _Node(this.op, [this.parts = const [], this.text = '']);

  /// `+ - * / ^`, `neg`, `call`, `name` or `number`
  final String op, text;
  final List<_Node> parts;

  String? get name => op == 'name' ? text : null;
  Set<String> get names =>
      op == 'name' ? {text} : {for (final p in parts) ...p.names};
  int count(String name) => op == 'name'
      ? (text == name ? 1 : 0)
      : parts.fold(0, (n, p) => n + p.count(name));

  String write(Map<String, String> values) => switch (op) {
        'number' => text,
        'name' => values[text] ?? text,
        'neg' => '(-${parts[0].write(values)})',
        'call' => '$text(${parts[0].write(values)})',
        _ => '(${parts[0].write(values)} $op ${parts[1].write(values)})',
      };
}

/// What [unknown], which [tree] has once, is when [tree] equals [other].
_Node? _isolate(_Node tree, String unknown, _Node other) {
  if (tree.count(unknown) != 1) return null;
  while (tree.name != unknown) {
    final left = tree.parts.first.names.contains(unknown);
    final inside = left ? tree.parts.first : tree.parts[1];
    _Node? rest() => left ? tree.parts[1] : tree.parts.first;
    other = switch (tree.op) {
      'neg' => _Node('neg', [other]),
      '+' => _Node('-', [other, rest()!]),
      '-' => left ? _Node('+', [other, rest()!]) : _Node('-', [rest()!, other]),
      '*' => _Node('/', [other, rest()!]),
      '/' => left ? _Node('*', [other, rest()!]) : _Node('/', [rest()!, other]),
      '^' when left && rest()!.text == '2' => _Node('call', [other], 'sqrt'),
      '^' when left && rest()!.text == '3' => _Node('call', [other], 'cbrt'),
      '^' when left => _Node('^', [other, _Node('/', [_Node('number', const [], '1'), rest()!])]),
      '^' => _Node('/', [_Node('call', [other], 'ln'), _Node('call', [rest()!], 'ln')]),
      'call' => switch (tree.text) {
          'sqrt' => _Node('^', [other, _Node('number', const [], '2')]),
          'sin' || 'cos' || 'tan' => _Node('call', [other], 'a${tree.text}'),
          'ln' => _Node('call', [other], 'exp'),
          'exp' => _Node('call', [other], 'ln'),
          'log' => _Node('^', [_Node('number', const [], '10'), other]),
          _ => throw const FormatException(),
        },
      _ => throw const FormatException(),
    };
    tree = inside;
  }
  return other;
}

/// Reads one side of a formula. `m a`, `mc^2` and `2(a + b)` are products.
class _Reader {
  _Reader(String source, this.known) {
    for (final m in RegExp(
            r'\s*(?:(\d+(?:\.\d+)?(?:[eE][-+]?\d+)?)|([A-Za-zΑ-Ωα-ω]\w*)|([-+*/^()·×÷−π]|√)|(\S))',
            unicode: true)
        .allMatches(source)) {
      if (m[4] != null) throw const FormatException();
      if (m[1] != null) {
        _add(m[1]!, _Node('number', const [], m[1]!));
      } else if (m[2] case final name?) {
        for (final n in _split(name)) {
          _add(n, _functions.contains(n) ? null : _Node('name', const [], n));
        }
      } else {
        final sign = const {'·': '*', '×': '*', '÷': '/', '−': '-', '√': 'sqrt'}[m[3]] ?? m[3]!;
        sign == 'π' ? _add('pi', _Node('name', const [], 'pi')) : _add(sign, null);
      }
    }
  }

  final Set<String> known;
  final _tokens = <(String, _Node?)>[];
  var _at = 0;

  void _add(String text, _Node? node) {
    // Something that has a value directly after something that has one
    if (_tokens.isNotEmpty &&
        (_tokens.last.$2 != null || _tokens.last.$1 == ')') &&
        (node != null || text == '(' || _functions.contains(text))) {
      _tokens.add(('*', null));
    }
    _tokens.add((text, node));
  }

  List<String> _split(String name) {
    if (known.contains(name) || name == 'pi' || _functions.contains(name)) return [name];
    final letters = name.split('');
    return name.length < 5 &&
            letters.every((l) => known.contains(l) || _constants.containsKey(l))
        ? letters
        // `IR` with only one of them given
        : name.length == 2 && letters.any(known.contains) && !name.contains(RegExp(r'\d'))
            ? letters
            : [name];
  }

  String? get _next => _at < _tokens.length ? _tokens[_at].$1 : null;

  _Node read() {
    final out = _sum();
    if (_next != null) throw const FormatException();
    return out;
  }

  _Node _sum() {
    var out = _product();
    while (_next == '+' || _next == '-') {
      out = _Node(_tokens[_at++].$1, [out, _product()]);
    }
    return out;
  }

  _Node _product() {
    var out = _signed();
    while (_next == '*' || _next == '/') {
      out = _Node(_tokens[_at++].$1, [out, _signed()]);
    }
    return out;
  }

  _Node _signed() {
    if (_next != '-') return _power();
    _at++;
    return _Node('neg', [_signed()]);
  }

  _Node _power() {
    final base = _atom();
    if (_next != '^') return base;
    _at++;
    return _Node('^', [base, _signed()]);
  }

  _Node _atom() {
    if (_at >= _tokens.length) throw const FormatException();
    final (text, node) = _tokens[_at++];
    if (node != null) return node;
    if (_functions.contains(text)) return _Node('call', [_atom()], text);
    if (text != '(') throw const FormatException();
    final inner = _sum();
    if (_next != ')') throw const FormatException();
    _at++;
    return inner;
  }
}
