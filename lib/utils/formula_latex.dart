// lib/utils/formula_latex.dart
//
// Draws a typed expression as a formula. It follows the order of operations,
// so that `x^3/4` is a quarter of x³ and not x to the power ¾. What it cannot
// read gives null; what has two readings is drawn as it was typed.

/// LaTeX for [source], or null if it is no expression this can read.
/// With [textbook] it is written as in a book: `e^x` for `exp(x)`, no sign
/// between factors, and everything before a bar on top of it. That is for
/// results; what somebody typed is drawn as it was typed.
String? formulaLatex(String source, {bool textbook = false}) {
  if (source.length > 2000) return null;
  try {
    final parser = _Parser(source, textbook);
    final result = parser.list();
    return parser.done ? result : null;
  } on FormatException {
    return null;
  }
}

/// A drawn part, and what its neighbours must know about it.
class _Part {
  final String latex;

  /// Drawn without its own brackets, where the place makes them needless.
  final String bare;
  final bool tall;
  const _Part(this.latex, {String? bare, this.tall = false})
      : bare = bare ?? latex;
}

enum _Kind { number, name, sign, space, end }

class _Parser {
  _Parser(String source, this.textbook) {
    var at = 0;
    while (at < source.length) {
      final match = _token.matchAsPrefix(source, at);
      if (match == null) throw const FormatException();
      final kind = match[1] != null
          ? _Kind.space
          : match[2] != null
              ? _Kind.number
              : match[3] != null
                  ? _Kind.name
                  : _Kind.sign;
      _tokens.add((kind, match[0]!));
      at = match.end;
    }
    _tokens.add((_Kind.end, ''));
  }

  static final _token = RegExp(
      r'([\s~]+)'
      r"|(0[xX][0-9A-Fa-f]+|0[bB][01]+|0[oO][0-7]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+(?![\w.]))?)"
      r'|([\p{L}][\p{L}\p{N}_]*)'
      r'|(\*\*|==|!=|<=|>=|:=|->|[-+*/^!%°=<>≤≥≠≈,;()\[\]|·×⋅−±])',
      unicode: true);

  final bool textbook;
  final _tokens = <(_Kind, String)>[];
  int _at = 0, _depth = 0;

  bool get done => _peek.$1 == _Kind.end;

  int get _next => _tokens[_at].$1 == _Kind.space ? _at + 1 : _at;
  (_Kind, String) get _peek => _tokens[_next];
  bool _sees(String sign) => _peek.$1 == _Kind.sign && _peek.$2 == sign;
  (_Kind, String) _take() {
    final token = _peek;
    if (token.$1 == _Kind.end) throw const FormatException();
    _at = _next + 1;
    return token;
  }

  bool _skip(String sign) {
    if (!_sees(sign)) return false;
    _take();
    return true;
  }

  void _expect(String sign) {
    if (!_skip(sign)) throw const FormatException();
  }

  String list() {
    final out = StringBuffer(_relation().latex);
    while (_sees(',') || _sees(';')) {
      out.write('${_take().$2}\\,${_relation().latex}');
    }
    return '$out';
  }

  static const _relations = {
    '=': '=', '==': '==', ':=': ':=', '!=': r'\ne ', '≠': r'\ne ', //
    '<': '<', '>': '>', '<=': r'\le ', '≤': r'\le ', '>=': r'\ge ',
    '≥': r'\ge ', '≈': r'\approx ', '->': r'\to ',
  };

  _Part _relation() {
    if (++_depth > 60) throw const FormatException();
    var left = _sum();
    while (_peek.$1 == _Kind.sign && _relations.containsKey(_peek.$2)) {
      final sign = _relations[_take().$2]!;
      final right = _sum();
      left = _Part('${left.latex}$sign${right.latex}',
          tall: left.tall || right.tall);
    }
    _depth--;
    return left;
  }

  _Part _sum() {
    var left = _product();
    while (_sees('+') || _sees('-') || _sees('−') || _sees('±')) {
      final sign = switch (_take().$2) { '−' => '-', '±' => r'\pm ', final s => s };
      final right = _product();
      left = _Part('${left.latex}$sign${right.latex}',
          tall: left.tall || right.tall);
    }
    return left;
  }

  /// `a*b/c` draws the fraction of what stands next to the bar; the value is
  /// the same as with everything before it on top.
  _Part _product() {
    var before = '';
    var tall = false;
    var left = _factor();
    while (true) {
      if (_sees('*') || _sees('·') || _sees('×') || _sees('⋅')) {
        final typed = _take().$2;
        final sign = textbook
            ? _between(left.latex)
            : typed == '×'
                ? r'\times '
                : r'\cdot ';
        before = '$before${left.latex}$sign';
        tall |= left.tall;
        left = _factor();
      } else if (_sees('/')) {
        _take();
        final right = _factor();
        // `1/2 x` can mean two things. A bar would decide for one.
        final ambiguous =
            _isWord(_peek) ? _peek.$2 == 'mod' : _startsFactor;
        if (textbook && !ambiguous && before.isNotEmpty) {
          left = _Part('\\frac{$before${left.latex}}{${right.bare}}',
              tall: true);
          before = '';
          continue;
        }
        left = ambiguous
            ? _Part('${left.latex}/${right.latex}',
                tall: left.tall || right.tall)
            : _Part('\\frac{${left.bare}}{${right.bare}}', tall: true);
      } else if (_isWord(_peek)) {
        // `5 km to mi`, `7 mod 3`, `20% of 150`
        final word = _take().$2;
        before = '$before${left.latex}'
            '${word == 'mod' ? r' \bmod ' : '~$word~'}';
        tall |= left.tall;
        left = _factor();
      } else if (_startsFactor) {
        final space = _tokens[_at].$1 == _Kind.space ? '~' : '';
        final right = _power();
        // The numbers in `2 3` must not run together.
        left = _Part('${left.latex}$space${right.latex}',
            tall: left.tall || right.tall);
      } else {
        break;
      }
    }
    return before.isEmpty
        ? left
        : _Part('$before${left.latex}', tall: tall || left.tall);
  }

  /// What stands for a product in a book.
  String _between(String left) {
    final (kind, next) = _peek;
    final short = RegExp(r'(?:^|[^A-Za-z\\])[A-Za-z](?:\^\{\d+\})?$|\\pi\}?$|\d$').hasMatch(left);
    if (kind == _Kind.number || kind == _Kind.name && next.length > 1 &&
        !_symbols.containsKey(next) && _tokens[_next + 1].$2 != '(' ||
        !short && RegExp(r'\\mathrm\{|[A-Za-z]{2}$').hasMatch(left)) {
      return r'\cdot ';
    }
    final letter = kind == _Kind.name && _tokens[_next + 1].$2 != '(';
    return short && letter || next == '(' ? '' : r'\,';
  }

  static const _words = {
    'to', 'in', 'of', 'mod', 'and', 'or', 'xor', 'per', 'where', 'as' //
  };

  /// A word between two parts, unless nothing follows it (`5 in`).
  bool _isWord((_Kind, String) token) {
    if (token.$1 != _Kind.name || !_words.contains(token.$2)) return false;
    final after = _tokens
        .skip(_next + 1)
        .firstWhere((t) => t.$1 != _Kind.space, orElse: () => _tokens.last);
    return after.$1 == _Kind.name ||
        after.$1 == _Kind.number ||
        after.$2 == '(' ||
        after.$2 == '-';
  }

  bool get _startsFactor =>
      _peek.$1 == _Kind.name ||
      _peek.$1 == _Kind.number ||
      _sees('(') ||
      _sees('[');

  _Part _factor() {
    if (_sees('-') || _sees('−') || _sees('+')) {
      if (++_depth > 60) throw const FormatException();
      final sign = _take().$2 == '+' ? '+' : '-';
      final part = _factor();
      _depth--;
      return _Part('$sign${part.latex}', tall: part.tall);
    }
    return _power();
  }

  _Part _power() {
    final base = _postfix(_primary());
    if (!_sees('^') && !_sees('**')) return base;
    if (++_depth > 60) throw const FormatException();
    _take();
    final signs = StringBuffer();
    while (_sees('-') || _sees('−') || _sees('+')) {
      signs.write(_take().$2 == '+' ? '+' : '-');
    }
    final exponent = _power();
    _depth--;
    // `a^b!` is a^(b!), so nothing more can follow here. A drawn base that
    // ends in an exponent of its own needs a group.
    return _Part(
        '${base.latex}^{$signs${signs.isEmpty ? exponent.bare : exponent.latex}}',
        tall: base.tall);
  }

  _Part _postfix(_Part part) {
    while (_sees('!') || _sees('%') || _sees('°')) {
      final sign = switch (_take().$2) {
        '%' => r'\%',
        '°' => r'{}^{\circ}',
        final s => s
      };
      part = _Part('${part.latex}$sign', tall: part.tall);
    }
    return part;
  }

  String _bracketed(String inner, bool tall) =>
      tall ? '\\left($inner\\right)' : '($inner)';

  _Part _primary() {
    if (_sees('(')) {
      _take();
      final parts = <String>[];
      var tall = false;
      do {
        final part = _relation();
        tall |= part.tall;
        parts.add(part.latex);
      } while (_skip(',') || _skip(';'));
      _expect(')');
      final inner = parts.join(r',\,');
      return _Part(_bracketed(inner, tall),
          bare: parts.length == 1 ? inner : null, tall: tall);
    }
    if (_sees('[')) {
      _take();
      final parts = <String>[];
      if (!_sees(']')) {
        do {
          parts.add(_relation().latex);
        } while (_skip(',') || _skip(';'));
      }
      _expect(']');
      return _Part('[${parts.join(r',\,')}]');
    }
    final (kind, text) = _take();
    if (kind == _Kind.number) {
      return _Part(text.startsWith(RegExp('0[xXbBoO]'))
          ? '\\mathrm{$text}'
          : text.replaceAll(RegExp('[eE]'), r'\mathrm{e}'));
    }
    if (kind != _Kind.name) throw const FormatException();
    if (_tokens[_at].$2 == '(') return _call(text);
    return _Part(_name(text));
  }

  static const _symbols = {
    'pi': r'\pi', 'EulerGamma': r'\gamma', 'infinity': r'\infty', //
    'oo': r'\infty', 'inf': r'\infty',
    'alpha': r'\alpha', 'beta': r'\beta', 'gamma': r'\gamma', //
    'delta': r'\delta', 'theta': r'\theta', 'lambda': r'\lambda',
    'mu': r'\mu', 'sigma': r'\sigma', 'tau': r'\tau', 'phi': r'\varphi',
    'omega': r'\omega',
  };

  String _name(String name) {
    final symbol = _symbols[name];
    if (symbol != null) return '{$symbol}';
    final parts = name.split('_');
    if (parts.length == 1) return name;
    if (parts.length != 2 || parts.any((p) => p.isEmpty)) {
      return '\\mathrm{${name.replaceAll('_', r'\_')}}';
    }
    return '${parts[0]}_{${parts[1]}}';
  }

  static const _upright = {
    'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'sinh', 'cosh', 'tanh', //
    'ln', 'log', 'exp', 'det', 'arcsin', 'arccos', 'arctan', 'max', 'min',
  };

  _Part _call(String name) {
    _expect('(');
    final args = <_Part>[];
    if (!_sees(')')) {
      do {
        args.add(_relation());
      } while (_skip(',') || _skip(';'));
    }
    _expect(')');
    final tall = args.any((a) => a.tall);
    if (textbook && args.length == 1) {
      final written = const {
        'asin': r'\arcsin', 'acos': r'\arccos', 'atan': r'\arctan', //
        'asinh': r'\mathrm{arsinh}', 'acosh': r'\mathrm{arcosh}',
        'atanh': r'\mathrm{artanh}', 'sign': r'\mathrm{sign}',
        'gamma': r'\Gamma',
      }[name];
      if (written != null) {
        return _Part('$written${_bracketed(args[0].latex, tall)}', tall: tall);
      }
      if (name == 'exp') return _Part('e^{${args[0].bare}}');
      // `ln|x|` needs no brackets around the bars.
      if (RegExp(r'^\\left\|[^|]*\\right\|$').hasMatch(args[0].latex) &&
          _upright.contains(name)) {
        return _Part('\\$name${args[0].latex}', tall: tall);
      }
    }
    switch ((name, args.length)) {
      case ('sqrt', 1):
        return _Part('\\sqrt{${args[0].bare}}', tall: true);
      case ('cbrt', 1):
        return _Part('\\sqrt[3]{${args[0].bare}}', tall: true);
      case ('abs', 1):
        return _Part('\\left|${args[0].bare}\\right|', tall: tall);
      case ('integrate', 2):
        final range = RegExp(r'^(?:\\left)?\((.+?),\\,(.+),\\,(.+?)(?:\\right)?\)$')
            .firstMatch(args[1].latex);
        final integrand = _integrand(args[0]);
        return range == null
            ? _Part('\\int $integrand\\,d${args[1].latex}', tall: true)
            : _Part(
                '\\int_{${range[2]}}^{${range[3]}} $integrand\\,d${range[1]}',
                tall: true);
      case ('integrate', 4):
        return _Part(
            '\\int_{${args[2].bare}}^{${args[3].bare}} '
            '${_integrand(args[0])}\\,d${args[1].latex}',
            tall: true);
      case ('sum' || 'product', 4)
          when RegExp(r'^[A-Za-z]$').hasMatch(args[1].latex):
        return _Part(
            '\\${name == 'sum' ? 'sum' : 'prod'}_{${args[1].latex}=${args[2].bare}}'
            '^{${args[3].bare}} ${_integrand(args[0])}',
            tall: true);
      case ('diff', 2) when RegExp(r'^[A-Za-z]$').hasMatch(args[1].latex):
        return _Part(
            '\\frac{d}{d${args[1].latex}}\\,${_bracketed(args[0].bare, args[0].tall)}',
            tall: true);
      case ('limit' || 'lim', 3):
        return _Part(
            '\\lim_{${args[1].latex} \\to ${args[2].bare}} ${args[0].latex}',
            tall: true);
    }
    final inner = args.map((a) => a.latex).join(r',\,');
    final drawn = _upright.contains(name) ? '\\$name' : (const {'gamma': r'\Gamma', 'beta': r'\mathrm{B}'}[name] ?? _name(name));
    return _Part('$drawn${_bracketed(inner, tall)}', tall: tall);
  }

  /// A sum under the integral sign needs brackets, or `dx` belongs to its last
  /// term only.
  String _integrand(_Part part) =>
      RegExp(r'[-+]').hasMatch(part.latex.replaceAll(RegExp(r'\{[^{}]*\}'), '')) &&
              part.latex == part.bare
          ? _bracketed(part.latex, part.tall)
          : part.latex;
}
