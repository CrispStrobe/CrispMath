// lib/engine/calc/calc_parser.dart
//
// Lexer and recursive-descent parser for the extended calculator language.
// The parser also records which constructs it saw, so the evaluator can hand
// ordinary algebra (`2x + 3`, `sin(pi/4)`) back to the CAS untouched.

import '../../utils/number_separators.dart';
import '../polynomial.dart' show Rational;
import 'calc_number.dart';
import 'calc_units.dart';

sealed class CalcNode {
  const CalcNode();
}

class NumberNode extends CalcNode {
  const NumberNode(this.value);
  final Num value;
}

class TextNode extends CalcNode {
  const TextNode(this.text);
  final String text;
}

class DateNode extends CalcNode {
  const DateNode(this.text);
  final String text;
}

class NameNode extends CalcNode {
  const NameNode(this.name, {this.asUnit = false});
  final String name;

  /// Written where only a unit makes sense (`5 m`), even if a variable of the
  /// same name exists.
  final bool asUnit;
}

class CallNode extends CalcNode {
  const CallNode(this.name, this.args, this.source);
  final String name;
  final List<CalcNode> args;

  /// Each argument as typed, for functions that take text (`roman(MMXXVI)`).
  final List<String> source;
}

class UnaryNode extends CalcNode {
  const UnaryNode(this.op, this.operand);
  final String op;
  final CalcNode operand;
}

class BinaryNode extends CalcNode {
  const BinaryNode(this.op, this.left, this.right);
  final String op;
  final CalcNode left, right;
}

class ListNode extends CalcNode {
  const ListNode(this.items);
  final List<CalcNode> items;
}

class CalcProgram {
  CalcProgram(this.expression, this.target, this.bindings, this.features);
  final CalcNode expression;

  /// Text after `to` / `->`, or null.
  final String? target;

  /// `where x = 1 and y = 2`.
  final Map<String, CalcNode> bindings;
  final Set<CalcFeature> features;
}

enum CalcFeature {
  /// Syntax no other route accepts: `0xFF`, `<<`, `±`, `to`, `12:30`.
  extendedSyntax,

  /// A quantity such as `5 km`, unmistakably a unit.
  quantity,

  /// Units, but only single letters: `3 t` may be algebra.
  ambiguousQuantity,
  date,

  /// `19%`, `80 + 19%`.
  percentage,

  /// `8:30`
  clock,
}

const _timeUnits = {
  'h': 'h', 'hr': 'h', 'hrs': 'h', 'hour': 'h', 'hours': 'h', //
  'min': 'min', 'mins': 'min', 'minute': 'min', 'minutes': 'min',
  's': 's', 'sec': 's', 'secs': 's', 'second': 's', 'seconds': 's',
};

enum _T { number, name, text, date, op, end }

class _Token {
  const _Token(this.type, this.text, this.start, this.end,
      {this.value, this.spaced = false});
  final _T type;
  final String text;
  final int start, end;
  final Num? value;

  /// Whitespace precedes this token.
  final bool spaced;
}

const Map<String, String> _superscripts = {
  '⁰': '0', '¹': '1', '²': '2', '³': '3', '⁴': '4', '⁵': '5', '⁶': '6', //
  '⁷': '7', '⁸': '8', '⁹': '9', '⁻': '-',
};

const Map<String, String> _operatorAliases = {
  '×': '*', '·': '*', '⋅': '*', '∙': '*', '÷': '/', '−': '-', '–': '-', //
  '**': '^', '≤': '<=', '≥': '>=', '≠': '!=', '→': '->', '+/-': '±', //
  '¬': '~', '⊻': 'xor', '^^': 'xor', '∧': '&', '∨': '|', r'\': '//', //
  '&&': 'and', '%%': 'mod',
};

const Set<String> _wordOperators = {
  'mod', 'rem', 'div', 'and', 'or', 'xor', 'nand', 'nor', 'not', 'per', //
  'plus', 'minus', 'times', 'of', 'cross', 'dot',
};

/// Functions that may take one operand without parentheses.
const Set<String> _prefixFunctions = {
  'sin', 'cos', 'tan', 'cot', 'sec', 'csc', 'asin', 'acos', 'atan', //
  'arcsin', 'arccos', 'arctan', 'sinh', 'cosh', 'tanh', 'ln', 'log', //
  'lg', 'sqrt', 'cbrt', 'exp', 'abs',
};

/// Units the original inline-unit evaluator already claims after a space.
const Set<String> _establishedLetters = {
  'm', 's', 'g', 'K', 'A', 'N', 'J', 'W', 'V', 'C', 'F', 'H', 'T', 'L', //
  'h', 't', 'd', 'Ω', '°', 'c',
};

class CalcParser {
  CalcParser(String source,
      {required bool Function(String) isVariable,
      required bool Function(String) isFunction})
      : this._(readNumbers(source.trim()), isVariable, isFunction);

  CalcParser._(NumberReading numbers, this.isVariable, this.isFunction)
      : source = _decimalCommas(numbers.text),
        numberProblem = numbers.problem {
    if (source.length > 4096) throw const CalcDecline('too long');
    _tokenize();
  }

  final String source;

  /// A number whose separators cannot be read with certainty.
  final String? numberProblem;
  final bool Function(String) isVariable;
  final bool Function(String) isFunction;
  final Set<CalcFeature> features = {};
  final List<_Token> _tokens = [];
  int _i = 0;
  int _depth = 0;
  int _absDepth = 0;
  int _callDepth = 0;

  static final _number = RegExp(
      r'(?:\d[\d_]*(?:\.\d[\d_]*|\.(?![.*/^\d]))?|\.\d[\d_]*)(?:[eE][+-]?\d+)?');
  static final _based = RegExp(
      r'0([xX])([0-9a-fA-F]+(?:\.[0-9a-fA-F]+)?)|0([bB])([01]+(?:\.[01]+)?)|0([oO])([0-7]+(?:\.[0-7]+)?)');
  static final _date = RegExp(
      r'\d{4}-\d{2}-\d{2}(?:[T ]\d{2}:\d{2}(?::\d{2})?)?(?![\d.])');
  static final _time = RegExp(r'(\d+):([0-5]?\d)(?::([0-5]?\d(?:\.\d+)?))?(?![\d:])');
  static final _dms = RegExp(
      '(\\d+(?:\\.\\d+)?)\\s*°\\s*(\\d+(?:\\.\\d+)?)\\s*[\'′](?:\\s*(\\d+(?:\\.\\d+)?)\\s*["″])?');
  static const _letters = r'A-Za-z_\u00C5\u00E0-\u00F6\u00F8-\u00FF\u00B5\u0370-\u03FF\u20A0-\u20BF\u2107\u210F\u2113\u2126\u221E';
  static final _name = RegExp('°[CFR](?![$_letters])|[℃℉°′″‰‱]|[$_letters][$_letters\\d∞]*');
  static final _operator = RegExp(
      r'\+/-|\.\.\.|<<|>>|<=|>=|==|!=|&&|\|\||//|\*\*|\^\^|%%|->|\.\*|\./|\.\^|[-+*/^!%()\[\],;|&~<>=±∥×·⋅∙÷−–≤≥≠→¬⊻∧∨√∛∠\\]');

  /// A comma between digits is a decimal separator at top level, and inside
  /// parentheses whose arguments are separated by `;`.
  static String decimalCommas(String s) => _decimalCommas(s);

  static String _decimalCommas(String s) {
    if (!s.contains(',')) return s;
    final out = s.split('');
    final stack = <({int open, String kind, List<int> commas, bool semicolon})>[
      (open: -1, kind: '(', commas: [], semicolon: true)
    ];
    void close() {
      final frame = stack.removeLast();
      if (frame.semicolon && frame.kind == '(') {
        for (final c in frame.commas) {
          out[c] = '.';
        }
      }
    }

    bool digit(int i) => i >= 0 && i < s.length && '0123456789'.contains(s[i]);
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == '(' || c == '[') {
        stack.add((open: i, kind: c, commas: [], semicolon: false));
      } else if ((c == ')' || c == ']') && stack.length > 1) {
        close();
      } else if (c == ',' && digit(i - 1) && digit(i + 1)) {
        stack.last.commas.add(i);
      } else if (c == ';') {
        final f = stack.removeLast();
        stack.add(
            (open: f.open, kind: f.kind, commas: f.commas, semicolon: true));
      }
    }
    while (stack.isNotEmpty) {
      close();
    }
    return out.join();
  }

  void _tokenize() {
    var p = 0;
    var spaced = false;
    void add(_T type, String text, int end, {Num? value}) {
      _tokens.add(_Token(type, text, p, end, value: value, spaced: spaced));
      p = end;
      spaced = false;
    }

    while (p < source.length) {
      final c = source[p];
      if (c.trim().isEmpty) {
        spaced = true;
        p++;
        continue;
      }
      if (c == '"') {
        final end = source.indexOf('"', p + 1);
        if (end < 0) throw const CalcDecline('unterminated text');
        add(_T.text, source.substring(p + 1, end), end + 1);
        continue;
      }
      final afterName = _tokens.isNotEmpty &&
          _tokens.last.type == _T.name &&
          _tokens.last.end == p;
      if (!afterName) {
        final date = _date.matchAsPrefix(source, p);
        if (date != null) {
          features.add(CalcFeature.date);
          add(_T.date, date[0]!, date.end);
          continue;
        }
        final dms = _dms.matchAsPrefix(source, p);
        if (dms != null) {
          features.add(CalcFeature.extendedSyntax);
          final sixty = Num.int(60);
          final value = parseDecimal(dms[1]!) +
              parseDecimal(dms[2]!) / sixty +
              parseDecimal(dms[3] ?? '0') / (sixty * sixty);
          final end = dms.end;
          add(_T.number, dms[0]!, end, value: value);
          add(_T.name, '°', end);
          continue;
        }
        final time = _time.matchAsPrefix(source, p);
        if (time != null) {
          features
            ..add(CalcFeature.extendedSyntax)
            ..add(CalcFeature.clock);
          final sixty = Num.int(60);
          final value = parseDecimal(time[1]!) +
              parseDecimal(time[2]!) / sixty +
              parseDecimal(time[3] ?? '0') / (sixty * sixty);
          final end = time.end;
          add(_T.number, time[0]!, end, value: value);
          add(_T.name, 'h', end);
          continue;
        }
        final based = _based.matchAsPrefix(source, p);
        if (based != null &&
            (based.end == source.length ||
                !RegExp('[$_letters\\d]').hasMatch(source[based.end]))) {
          features.add(CalcFeature.extendedSyntax);
          final radix = based[1] != null ? 16 : (based[3] != null ? 2 : 8);
          add(_T.number, based[0]!, based.end,
              value: parseBased(based[2] ?? based[4] ?? based[6]!, radix));
          continue;
        }
        final number = _number.matchAsPrefix(source, p);
        if (number != null) {
          var text = number[0]!;
          if (text.endsWith('.')) text = text.substring(0, text.length - 1);
          add(_T.number, text, number.end, value: parseDecimal(text));
          continue;
        }
      }
      // `$5` reads as `5 USD`.
      if (currencySymbols.containsKey(c)) {
        features.add(CalcFeature.extendedSyntax);
        final after = _number.matchAsPrefix(source, p + 1);
        if (after != null) {
          add(_T.number, after[0]!, after.end, value: parseDecimal(after[0]!));
          add(_T.name, currencySymbols[c]!, after.end);
        } else {
          add(_T.name, currencySymbols[c]!, p + 1);
        }
        continue;
      }
      final name = _name.matchAsPrefix(source, p);
      if (name != null) {
        var text = name[0]!, end = name.end;
        // Two-word units: `sq ft`, `cu in`, `fl oz`.
        if (text == 'sq' || text == 'cu' || text == 'fl') {
          final second = RegExp(r' +([a-z]+)').matchAsPrefix(source, end);
          if (second != null &&
              CalcUnits.byName('$text ${second[1]}') != null) {
            text = '$text ${second[1]}';
            end = second.end;
          } else if (second != null &&
              CalcUnits.byName('${text}_${second[1]}') != null) {
            text = '${text}_${second[1]}';
            end = second.end;
          }
        }
        add(_T.name, text, end);
        continue;
      }
      if (_superscripts.containsKey(c)) {
        var end = p;
        final digits = StringBuffer();
        while (end < source.length && _superscripts.containsKey(source[end])) {
          digits.write(_superscripts[source[end++]]);
        }
        features.add(CalcFeature.extendedSyntax);
        final value = BigInt.tryParse(digits.toString());
        if (value == null) throw const CalcDecline('superscript');
        _tokens.add(_Token(_T.op, '^', p, p));
        add(_T.number, digits.toString(), end, value: Num.big(value));
        continue;
      }
      final op = _operator.matchAsPrefix(source, p);
      if (op == null) {
        // Conversion targets such as `to ?` and `to ‰` are read as text.
        if (_tokens.any((t) => t.text == 'to' || t.text == '->')) {
          add(_T.op, c, p + 1);
          continue;
        }
        throw CalcDecline('character "$c"');
      }
      final canonical = _operatorAliases[op[0]!] ?? op[0]!;
      if (const {
        '<<', '>>', '&', '|', '~', '±', '∥', '//', '->', 'xor', '∠', '.*', //
        './', '.^', '...',
      }.contains(canonical)) {
        features.add(CalcFeature.extendedSyntax);
      }
      add(_T.op, canonical, op.end);
    }
    _tokens.add(_Token(_T.end, '', source.length, source.length));
  }

  _Token get _t => _tokens[_i];
  _Token _peek([int n = 1]) =>
      _tokens[_i + n < _tokens.length ? _i + n : _tokens.length - 1];

  bool _isOp(String op) =>
      (_t.type == _T.op && _t.text == op) ||
      (_t.type == _T.name &&
          _t.text == op &&
          _wordOperators.contains(op) &&
          _peek().text != '(');

  /// Infix words may be followed by a parenthesis: `7 mod (2+1)`.
  bool _isInfix(String op) =>
      (_t.type == _T.op || _t.type == _T.name) && _t.text == op;

  bool _takeInfix(List<String> ops, void Function(String) onMatch) {
    for (final op in ops) {
      if (_isInfix(op)) {
        _i++;
        onMatch(op);
        return true;
      }
    }
    return false;
  }

  CalcProgram parse() {
    if (_t.type == _T.end) throw const CalcDecline('empty');
    // `x = 1, y = 2, …` and `where` both bind names for this line only.
    final expression = _expression();
    final bindings = <String, CalcNode>{};
    if (_t.type == _T.name && _t.text == 'where') {
      features.add(CalcFeature.extendedSyntax);
      _i++;
      while (true) {
        if (_t.type != _T.name) throw const CalcError('expected a name after "where"');
        final name = _t.text;
        _i++;
        if (!(_isOp('=') || _isOp('=='))) {
          throw CalcError('expected "$name = value" after "where"');
        }
        _i++;
        bindings[name] = _comparison();
        if (_isInfix('and') || _isOp(',') || _isOp(';')) {
          _i++;
          continue;
        }
        break;
      }
    }
    String? target;
    if (_isConversion()) {
      features.add(CalcFeature.extendedSyntax);
      final start = _t.end;
      target = source.substring(start).trim();
      if (target.isEmpty) throw const CalcDecline('empty target');
      return CalcProgram(expression, target, bindings, features);
    }
    if (_t.type != _T.end) throw CalcDecline('trailing "${_t.text}"');
    return CalcProgram(expression, target, bindings, features);
  }

  bool _isConversion() =>
      (_t.type == _T.op && _t.text == '->') ||
      (_t.type == _T.name &&
          (_t.text == 'to' || _t.text == 'in' || _t.text == 'as') &&
          _peek().type != _T.end);

  CalcNode _guard(CalcNode Function() body) {
    if (++_depth > 64) throw const CalcError('expression is nested too deeply');
    try {
      return body();
    } finally {
      _depth--;
    }
  }

  CalcNode _leftAssoc(CalcNode Function() next, List<String> ops) {
    var left = next();
    while (_takeInfix(ops, (op) {
      left = BinaryNode(op, left, next());
    })) {}
    return left;
  }

  CalcNode _expression() => _guard(_or);
  CalcNode _or() => _leftAssoc(_and, const ['or', 'nor']);
  CalcNode _and() => _leftAssoc(_logicalNot, const ['and', 'nand']);

  CalcNode _logicalNot() {
    if (_isOp('not')) {
      _i++;
      return UnaryNode('not', _logicalNot());
    }
    return _bitOr();
  }

  CalcNode _bitOr() {
    var left = _bitXor();
    while (_t.type == _T.op && _t.text == '|' && _absDepth == 0) {
      _i++;
      left = BinaryNode('|', left, _bitXor());
    }
    return left;
  }

  CalcNode _bitXor() {
    var left = _bitAnd();
    while (_isInfix('xor')) {
      features.add(CalcFeature.extendedSyntax);
      _i++;
      left = BinaryNode('xor', left, _bitAnd());
    }
    return left;
  }

  CalcNode _bitAnd() => _leftAssoc(_comparison, const ['&']);
  CalcNode _comparison() {
    final left = _leftAssoc(_shift, const ['<=', '>=', '==', '!=', '<', '>']);
    // `newtonsolve(x^2 = 2, 1)`; elsewhere a single `=` is an equation for
    // the CAS or an assignment.
    if (_callDepth > 0 && _isOp('=')) {
      _i++;
      return BinaryNode('==', left, _shift());
    }
    return left;
  }

  CalcNode _shift() => _leftAssoc(_sum, const ['<<', '>>']);

  CalcNode _sum() => _guard(() {
        var left = _uncertain();
        while (_takeInfix(const ['+', '-', 'plus', 'minus'], (op) {
          final right = _uncertain();
          left = BinaryNode(
              op == 'plus' ? '+' : (op == 'minus' ? '-' : op), left, right);
        })) {}
        return left;
      });

  /// `20.5 ± 0.3 cm`, `100 ± 5%`: binds looser than the unit so the unit
  /// written after the uncertainty covers both numbers.
  CalcNode _uncertain() => _leftAssoc(_parallel, const ['±']);
  CalcNode _parallel() => _leftAssoc(_product, const ['∥', '||']);

  CalcNode _product() {
    var left = _unary();
    while (true) {
      final before = _i;
      if (_takeInfix(
          const ['*', '/', '//', '.*', './', 'mod', 'rem', 'div', 'per', //
            'times', 'of', '∠', 'cross', 'dot'], (op) {
        if (const {'mod', 'rem', 'div'}.contains(op)) {
          features.add(CalcFeature.extendedSyntax);
        }
        final dividend = left;
        final divisorStart = _i;
        final unit = op == '/' ? _perUnit(left) : null;
        if (unit != null) {
          left = BinaryNode('/', left, unit);
          return;
        }
        var right = _unary();
        final fraction = dividend is NumberNode &&
            _tokens[divisorStart - 2].type == _T.number &&
            // not `1/(10 cm)`, which is a reciprocal length
            _tokens[divisorStart].type == _T.number;
        // `2 * 3/4 cup`, `half of 3/4 cup`: as `3/4 cup` stands alone
        if (op == '/' &&
            dividend is BinaryNode &&
            dividend.op == '*' &&
            dividend.right is NumberNode &&
            divisorStart > 2 &&
            const {'*', 'times', 'of'}.contains(_tokens[divisorStart - 3].text) &&
            _tokens[divisorStart - 2].type == _T.number &&
            _tokens[divisorStart].type == _T.number &&
            !_tokens[divisorStart - 1].spaced &&
            !_tokens[divisorStart].spaced &&
            _tokens[divisorStart + 1].spaced &&
            _isBareQuantity(right)) {
          final q = right as BinaryNode, top = dividend.right as NumberNode;
          left = BinaryNode('*', dividend.left,
              _replaceMagnitude(q, NumberNode(top.value / _magnitudeOf(q).value)));
          return;
        }
        if (op == '/' && !fraction && _isBareQuantity(right)) {
          right = _rate(right);
        }
        if ((op == '/' || op == 'per') &&
            fraction &&
            _isBareQuantity(right)) {
          // `1/2 in` is half an inch, not a reciprocal inch.
          final q = right as BinaryNode;
          left = _replaceMagnitude(
              q, NumberNode(dividend.value / _magnitudeOf(q).value));
          return;
        }
        left = BinaryNode(
            const {'times': '*', 'of': '*', 'per': '/', 'div': '//'}[op] ?? op,
            left,
            right);
      })) {
        continue;
      }
      _i = before;
      if (_t.type == _T.op && _t.text == '%' && _startsOperand(1)) {
        _i++;
        left = BinaryNode('rem', left, _unary());
        continue;
      }
      if (_startsOperand(0) && !_isConversion() && !_isWordStop()) {
        // Implicit product. Two adjacent numbers are never multiplied.
        if (_t.type == _T.number) {
          if (_tokens[_i - 1].text != ')') {
            throw const CalcDecline('adjacent numbers');
          }
        }
        left = BinaryNode('*', left, _unary());
        continue;
      }
      return left;
    }
  }

  /// The s of `9.81 m/s^2` and the h of `50 km/h` right after a unit: seconds
  /// and hours, even where there is an s or an h.
  CalcNode? _perUnit(CalcNode quantity) {
    if (!(_endsWithUnit(quantity) || _unitEnd == _i - 1) ||
        _t.type != _T.name ||
        _t.spaced ||
        _tokens[_i - 1].spaced ||
        !const {'s', 'h', 'min', 's2', 's3'}.contains(_t.text) ||
        !isVariable(_t.text)) {
      return null;
    }
    final unit = _unitAt(_t.text)!;
    _noteUnit(_t);
    _i++;
    CalcNode name = NameNode(unit.$1, asUnit: true);
    if (unit.$2 != 1) name = BinaryNode('^', name, NumberNode(Num.int(unit.$2)));
    if (_isOp('^')) {
      _i++;
      name = BinaryNode('^', name, _signedPower());
    }
    return name;
  }

  /// `10 GB / 5 MB/s`: the unit written in one piece after a divisor is one
  /// unit, as in `100 km / 50 km/h`.
  CalcNode _rate(CalcNode quantity) {
    if (!_isOp('/') || _t.spaced) return quantity;
    final below = _peek();
    if (below.type != _T.name || below.spaced || isVariable(below.text)) {
      return quantity;
    }
    final unit = _unitAt(below.text);
    if (unit == null) return quantity;
    _i++;
    _noteUnit(_t);
    _i++;
    CalcNode name = NameNode(unit.$1, asUnit: true);
    if (unit.$2 != 1) {
      name = BinaryNode('^', name, NumberNode(Num.int(unit.$2)));
    }
    if (_isOp('^')) {
      _i++;
      name = BinaryNode('^', name, _signedPower());
    }
    return BinaryNode('/', quantity, name);
  }

  bool _isWordStop() =>
      _t.type == _T.name &&
      (_t.text == 'where' || _wordOperators.contains(_t.text) &&
          _t.text != 'not' && _peek().text != '(');

  bool _startsOperand(int offset) {
    final t = _peek(offset);
    switch (t.type) {
      case _T.number:
      case _T.date:
      case _T.text:
        return true;
      case _T.name:
        return !const {'where', 'to', 'mod', 'rem', 'div', 'and', 'or', //
          'xor', 'nand', 'nor', 'of', 'per', 'plus', 'minus', 'times', //
          'as', 'in'}.contains(t.text);
      case _T.op:
        return t.text == '(' || t.text == '[' || t.text == '√' || t.text == '∛';
      case _T.end:
        return false;
    }
  }

  static bool _isBareQuantity(CalcNode n) =>
      n is BinaryNode &&
      n.op == 'unit' &&
      (n.left is NumberNode || _isBareQuantity(n.left));
  static NumberNode _magnitudeOf(BinaryNode n) => n.left is NumberNode
      ? n.left as NumberNode
      : _magnitudeOf(n.left as BinaryNode);
  static BinaryNode _replaceMagnitude(BinaryNode n, NumberNode value) =>
      BinaryNode(
          'unit',
          n.left is NumberNode
              ? value
              : _replaceMagnitude(n.left as BinaryNode, value),
          n.right);
  static bool _endsWithUnit(CalcNode n) =>
      n is BinaryNode &&
      (n.op == 'unit' || n.op == 'mixed' && _endsWithUnit(n.right));

  CalcNode _unary() => _guard(() {
        if (_t.type == _T.op) {
          switch (_t.text) {
            case '-':
              _i++;
              return UnaryNode('-', _unary());
            case '+':
              _i++;
              return _unary();
            case '~':
              _i++;
              return UnaryNode('~', _unary());
            case '√':
              features.add(CalcFeature.extendedSyntax);
              _i++;
              return CallNode('sqrt', [_unary()], const ['']);
            case '∛':
              features.add(CalcFeature.extendedSyntax);
              _i++;
              return CallNode('cbrt', [_unary()], const ['']);
          }
        }
        return _quantity();
      });

  /// A value with the units written directly after it binds tighter than any
  /// operator: `100 km / 2 h` divides two quantities.
  CalcNode _quantity() {
    final afterNumber = _t.type == _T.number;
    var left = _power();
    while (_t.type == _T.name) {
      final spelled = _unitAt(_t.text);
      if (spelled == null || _isInKeyword()) break;
      if (_wordOperators.contains(_t.text) && _startsOperand(1)) break;
      if (_peek().text == '(' && !_peek().spaced && isFunction(_t.text)) break;
      if (!_t.spaced && isVariable(_t.text)) break;
      // `1/2 m v^2` with an m and a v
      if (isVariable(_t.text) &&
          _peek().type == _T.name &&
          _peek().text != _t.text &&
          isVariable(_peek().text)) {
        break;
      }
      if (!afterNumber && (isVariable(_t.text) || !_isUnitContext(left))) break;
      _noteUnit(_t);
      _i++;
      CalcNode unit = NameNode(spelled.$1, asUnit: true);
      if (spelled.$2 != 1) {
        unit = BinaryNode('^', unit, NumberNode(Num.int(spelled.$2)));
      }
      if (_t.type == _T.op && _t.text == '^') {
        _i++;
        unit = BinaryNode('^', unit, _signedPower());
      }
      left = BinaryNode('unit', left, unit);
    }
    // `5 ft 3 in`, `1 h 30 min`.
    if (_t.type == _T.number &&
        _endsWithUnit(left) &&
        _peek().type == _T.name &&
        _unitAt(_peek().text) != null) {
      left = BinaryNode('mixed', left, _quantity());
    }
    return left;
  }

  bool _isUnitContext(CalcNode left) =>
      left is BinaryNode && left.op == 'unit' ||
      left is NumberNode ||
      _i > 0 && _tokens[_i - 1].text == ')';

  /// `in` converts unless it directly follows a number, where it is inches
  /// (and `as` attoseconds).
  bool _isInKeyword() =>
      (_t.text == 'in' || _t.text == 'as') &&
      _i > 0 &&
      _tokens[_i - 1].type != _T.number;

  /// Unit spelling and trailing exponent: `m2` is m².
  static (String, int)? _unitAt(String name) {
    if (CalcUnits.byName(name) != null) return (name, 1);
    final m = RegExp(r'^(.*[^\d_])([234])$').firstMatch(name);
    if (m != null && CalcUnits.byName(m[1]!) != null) {
      return (m[1]!, int.parse(m[2]!));
    }
    return null;
  }

  /// The units of time in the source: `h`, `min`.
  final Set<String> timeUnits = {};

  /// The token after the last unit
  int _unitEnd = -1;

  void _noteUnit(_Token t) {
    _unitEnd = _i + 1;
    if (_timeUnits[t.text] case final String unit) timeUnits.add(unit);
    if (t.text.length > 1 ||
        !RegExp('[A-Za-z]').hasMatch(t.text) ||
        t.spaced && _establishedLetters.contains(t.text)) {
      features.add(t.text.length > 1 || !RegExp('[A-Za-z]').hasMatch(t.text)
          ? CalcFeature.quantity
          : CalcFeature.ambiguousQuantity);
    }
  }

  CalcNode _power() {
    var base = _postfix();
    if (_t.type == _T.op && (_t.text == '^' || _t.text == '.^')) {
      final op = _t.text;
      _i++;
      base = BinaryNode(op, base, _signedPower());
    }
    return base;
  }

  CalcNode _signedPower() => _guard(() {
        if (_isOp('-')) {
          _i++;
          return UnaryNode('-', _signedPower());
        }
        if (_isOp('+')) _i++;
        return _power();
      });

  CalcNode _postfix() {
    var value = _primary();
    while (_t.type == _T.op) {
      if (_t.text == '!') {
        var marks = 0;
        while (_t.type == _T.op && _t.text == '!') {
          marks++;
          _i++;
        }
        // The CAS route reads `5!` and `n!` only.
        if (marks > 1 ||
            value is NumberNode && !value.value.isInteger ||
            value is! NumberNode && value is! NameNode) {
          features.add(CalcFeature.extendedSyntax);
        }
        value = marks == 1
            ? UnaryNode('!', value)
            : CallNode('multifactorial',
                [value, NumberNode(Num.int(marks))], const []);
      } else if (_t.text == '%' && !_percentIsRemainder()) {
        _i++;
        features.add(CalcFeature.percentage);
        value = UnaryNode('%', value);
      } else if (_t.text == '[' && !_t.spaced && value is! NumberNode) {
        _i++;
        final index = <CalcNode>[_expression()];
        while (_isOp(',')) {
          _i++;
          index.add(_expression());
        }
        _expect(']');
        value = CallNode('element', [value, ...index], const []);
        features.add(CalcFeature.extendedSyntax);
      } else {
        break;
      }
    }
    return value;
  }

  /// `17 % 5` is a remainder; `10%`, `10% of x` and `10% + 1` are percentages.
  bool _percentIsRemainder() => _startsOperand(1);

  void _expect(String op) {
    if (!_isOp(op)) throw CalcDecline('expected "$op"');
    _i++;
  }

  CalcNode _primary() {
    final t = _t;
    switch (t.type) {
      case _T.number:
        _i++;
        return NumberNode(t.value!);
      case _T.text:
        _i++;
        return TextNode(t.text);
      case _T.date:
        _i++;
        return DateNode(t.text);
      case _T.name:
        _i++;
        if (_t.type == _T.op &&
            _t.text == '(' &&
            (!_t.spaced || isFunction(t.text)) &&
            (isFunction(t.text) ||
                !isVariable(t.text) && CalcUnits.byName(t.text) == null)) {
          return _call(t.text);
        }
        if (isFunction(t.text) &&
            _t.type == _T.op &&
            _t.text == '^' &&
            _peek().type == _T.number &&
            _peek(2).text == '(') {
          // `sin^2(x)` is the square of the sine.
          final power = _peek().value!;
          _i += 2;
          return BinaryNode('^', _call(t.text), NumberNode(power));
        }
        // `sin 30°`, `sqrt 2`: a space before a single operand.
        if (_prefixFunctions.contains(t.text) &&
            !isVariable(t.text) &&
            _t.spaced &&
            _startsOperand(0) &&
            !_isConversion()) {
          features.add(CalcFeature.extendedSyntax);
          final start = _t.start;
          final operand = _unary();
          return CallNode(t.text, [operand],
              [source.substring(start, _tokens[_i - 1].end)]);
        }
        if (const {'where', 'to', 'of', 'per'}.contains(t.text)) {
          throw CalcDecline('misplaced "${t.text}"');
        }
        if (!isVariable(t.text)) {
          final unit = _unitAt(t.text);
          if (unit != null && unit.$2 != 1) {
            return BinaryNode('^', NameNode(unit.$1, asUnit: true),
                NumberNode(Num.int(unit.$2)));
          }
        }
        return NameNode(t.text);
      case _T.op:
        if (t.text == '(') {
          _i++;
          final abs = _absDepth;
          _absDepth = 0;
          final inner = _expression();
          _absDepth = abs;
          _expect(')');
          return inner;
        }
        if (t.text == '[') return _list();
        if (t.text == '|') {
          _i++;
          _absDepth++;
          final inner = _expression();
          _absDepth--;
          _expect('|');
          // Bars around a list are its length; abs() works element by element.
          return CallNode(
              inner is ListNode ? 'norm' : 'abs', [inner], const ['']);
        }
        throw CalcDecline('unexpected "${t.text}"');
      case _T.end:
        throw const CalcDecline('incomplete');
    }
  }

  CalcNode _call(String name) {
    _expect('(');
    final args = <CalcNode>[];
    final text = <String>[];
    final abs = _absDepth;
    _absDepth = 0;
    _callDepth++;
    if (!_isOp(')')) {
      while (true) {
        final start = _t.start;
        args.add(_expression());
        text.add(source.substring(start, _tokens[_i - 1].end));
        if (_isOp(',') || _isOp(';')) {
          _i++;
          continue;
        }
        break;
      }
    }
    _absDepth = abs;
    _callDepth--;
    _expect(')');
    return CallNode(name, args, text);
  }

  /// `[1, 2, 3]`, `[1, 2; 3, 4]`, `[[1, 2], [3, 4]]`, `[1...5]`.
  CalcNode _list() {
    _expect('[');
    final rows = <List<CalcNode>>[[]];
    while (!_isOp(']')) {
      final item = _expression();
      if (_isOp('...')) {
        _i++;
        rows.last.add(CallNode('colon', [item, _expression()], const []));
      } else {
        rows.last.add(item);
      }
      if (_isOp(',')) {
        _i++;
      } else if (_isOp(';')) {
        _i++;
        rows.add([]);
      } else if (!_isOp(']')) {
        throw const CalcDecline('list');
      }
    }
    _expect(']');
    if (rows.length == 1) return ListNode(rows.single);
    return ListNode([for (final r in rows) ListNode(r)]);
  }
}

/// Digits in [radix], with an optional fractional part.
Num parseBased(String digits, int radix) {
  final parts = digits.split('.');
  final fraction = parts.length > 1 ? parts[1] : '';
  final value = BigInt.tryParse('${parts[0]}$fraction', radix: radix);
  if (value == null) throw CalcError('"$digits" is not a base-$radix number');
  return Num.rational(
      Rational(value, BigInt.from(radix).pow(fraction.length)));
}
