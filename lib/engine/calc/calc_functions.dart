// lib/engine/calc/calc_functions.dart
//
// Function registry of the extended calculator language. Each entry documents
// itself and carries one worked example that the test suite evaluates.

import 'dart:math' as math;

import '../polynomial.dart' show Rational;
import 'calc_evaluator.dart';
import 'calc_float.dart';
import 'calc_format.dart';
import 'calc_functions_algebra.dart';
import 'calc_functions_applied.dart';
import 'calc_functions_lists.dart';
import 'calc_functions_stats.dart';
import 'calc_integers.dart';
import 'calc_number.dart';
import 'calc_parser.dart';
import 'calc_units.dart';
import 'calc_value.dart';
import 'special_functions.dart' as sf;

typedef CalcCall = CalcValue Function(CalcEnv env, List<CalcValue> args);

class CalcFunction {
  CalcFunction(this.names, this.category, this.signature, this.description,
      this.example, this.expected, this.call,
      {this.lazy,
      this.legacy = false,
      this.trig = false,
      this.maps = false,
      this.text = const {}})
      : min = _arity(signature).$1,
        max = _arity(signature).$2;

  /// Accepted spellings, the documented one first.
  final List<String> names;
  final String category;

  /// `name(a, b[, c])`; brackets mark optional arguments, `…` any number.
  final String signature;
  final String description;
  final String example;
  final String expected;
  final CalcCall? call;

  /// Receives unevaluated arguments (loops, sums over an index).
  final CalcValue Function(CalcEnv, CallNode)? lazy;

  /// The CAS route already knows this name; it does not claim the input.
  final bool legacy;

  /// Reads or returns an angle, so it depends on the angle mode.
  final bool trig;

  /// Applies to each element when the first argument is a list.
  final bool maps;

  /// Positions passed as typed text; -1 for all.
  final Set<int> text;
  final int min;
  final int? max;

  static (int, int?) _arity(String signature) {
    final inner = signature.substring(
        signature.indexOf('(') + 1, signature.lastIndexOf(')'));
    if (inner.trim().isEmpty) return (0, 0);
    var depth = 0, required = 0, all = 0;
    var start = true;
    for (final c in inner.split('')) {
      if (c == '[') {
        depth++;
        start = true;
      } else if (c == ']') {
        depth--;
      } else if (c == ',') {
        start = true;
      } else if (start && c.trim().isNotEmpty) {
        start = false;
        if (c == '…') return (required, null);
        all++;
        if (depth == 0) required++;
      }
    }
    return (required, all);
  }
}

final List<CalcFunction> calcFunctionList = [
  ..._programmer,
  ..._rounding,
  ..._numbers,
  ..._powers,
  ..._trigonometry,
  ..._complexParts,
  ..._specials,
  ...statisticsFunctions,
  ...algebraFunctions,
  ...listFunctions,
  ...appliedFunctions,
];

final Map<String, CalcFunction> calcFunctions = {
  for (final f in calcFunctionList)
    for (final n in f.names) n: f,
};

CalcFunction fn(String names, String category, String signature,
        String description, String example, String expected, CalcCall? call,
        {CalcValue Function(CalcEnv, CallNode)? lazy,
        bool legacy = false,
        bool trig = false,
        bool maps = false,
        Set<int> text = const {}}) =>
    CalcFunction(names.split('|'), category, signature, description, example,
        expected, call,
        lazy: lazy, legacy: legacy, trig: trig, maps: maps, text: text);

Quantity plain(Num n) => Quantity(n);
Quantity real(double v) => Quantity.real(v);
CalcValue? optional(List<CalcValue> a, int i) => i < a.length ? a[i] : null;
int intArg(List<CalcValue> a, int i, int otherwise) =>
    i < a.length ? asInt(a[i]) : otherwise;
bool flag(List<CalcValue> a, int i, [bool otherwise = false]) =>
    i < a.length ? asBool(a[i]) : otherwise;

/// Keep the unit, change the number.
Quantity _keep(CalcValue v, Num Function(Num) f) {
  final q = asQuantity(v);
  return Quantity(f(q.n), q.unit);
}

CalcCall _real(double Function(double) f, [double Function(double)? slope]) =>
    (env, a) => plain(asNum(a[0]).map(f, slope));

// --- Programmer ---

BigInt _int(CalcValue v) => asNum(v).toBigInt();

/// Reinterpret [v] in a fixed word: the smallest of 8, 16, 32, … bits when
/// [bits] is 0.
BigInt _word(BigInt v, int bits, bool signed) {
  if (bits == 0) bits = _width(v, signed);
  if (bits < 1 || bits > 65536) {
    throw const CalcError('the bit width must be 1 to 65536');
  }
  final span = BigInt.one << bits;
  final low = v & (span - BigInt.one);
  return signed && (low >> (bits - 1)).isOdd ? low - span : low;
}

int _width(BigInt v, bool signed) {
  final need = v.isNegative ? (-v - BigInt.one).bitLength + 1 : v.bitLength + (signed ? 1 : 0);
  var bits = 8;
  while (bits < need) {
    bits *= 2;
  }
  return bits;
}

int _bit(CalcValue v) {
  final i = asInt(v, max: 65536);
  if (i < 1) throw const CalcError('bit positions start at 1');
  return i;
}

CalcCall _fold(BigInt Function(BigInt, BigInt) f, String word) => (env, a) {
      if (a.length < 2) throw CalcError('$word needs at least two values');
      if (a.every((v) => v is BoolValue)) {
        final n = a.map((v) => (v as BoolValue).value ? BigInt.one : BigInt.zero).reduce(f);
        return BoolValue(n != BigInt.zero);
      }
      return plain(Num.big(a.map(_int).reduce(f)));
    };

/// `hex(255)` shows a number in a base; `hex("FF")` reads one.
CalcFunction _radix(String names, int radix, String word, String example,
        String expected) =>
    fn(names, 'Programmer', '${names.split('|').first}(x[, bits])',
        'Show x in $word (with bits: two\'s complement of that width). Text in quotes is read as $word instead.',
        example, expected, null, lazy: (env, node) {
      final arg = node.args.first;
      final typed = arg is TextNode
          ? arg.text
          : arg is NameNode &&
                  radix == 16 &&
                  RegExp(r'^[0-9A-Fa-f]+$').hasMatch(arg.name)
              ? arg.name
              : null;
      if (typed != null) {
        final clean = typed.replaceAll(RegExp(r'\s'), '');
        final negative = clean.startsWith('-');
        final v = parseBased(clean.replaceFirst(RegExp(r'^-?(0[xXbBoO])?'), ''), radix);
        return plain(negative ? -v : v);
      }
      final v = env.eval(arg).plain;
      final bits = node.args.length > 1 ? asInt(env.eval(node.args[1])) : null;
      if (v is ListValue) {
        return ListValue([
          for (final i in v.items)
            ShownValue(i, formatRadix(asNum(i), radix, bits: bits))
        ]);
      }
      return ShownValue(v, formatRadix(asNum(v), radix, bits: bits));
    });

CalcFunction _padded(String name, int radix, String word, String example,
        String expected) =>
    fn(name, 'Programmer', '$name(n[, bits])',
        'Show n in $word, padded with zeros to whole bytes or to the given number of bits.',
        example, expected, (env, a) {
      final n = _int(a[0]);
      var bits = intArg(a, 1, 0);
      final need = math.max(1, n.abs().bitLength);
      if (bits < need) bits = (math.max(need, bits) + 7) ~/ 8 * 8;
      final digits = (bits / (radix == 16 ? 4 : (radix == 8 ? 3 : 1))).ceil();
      return ShownValue(
          a[0],
          '${n.isNegative ? '-' : ''}${radixPrefix[radix]}'
          '${n.abs().toRadixString(radix).toUpperCase().padLeft(digits, '0')}');
    });

const _formatNames = {
  'half': FloatFormat.half,
  'single': FloatFormat.single,
  'double': FloatFormat.double_,
  'quad': FloatFormat.quad,
};

FloatFormat _customFloat(List<CalcValue> a) => FloatFormat(
    _checked(asInt(a[1]), 2, 30, 'exponent bits'),
    _checked(asInt(a[2]), 1, 1000, 'significand bits'),
    a.length > 3 ? asInt(a[3]) : null);

int _checked(int v, int lo, int hi, String what) =>
    v < lo || v > hi ? throw CalcError('$what must be $lo to $hi') : v;

FloatFormat _qalcFloat(List<CalcValue> a) {
  final exponent = intArg(a, 2, 0);
  return FloatFormat.ofBits(intArg(a, 1, 32), exponent == 0 ? null : exponent);
}

ShownValue _pattern(FloatFormat f, Num v) {
  final code = f.encode(v);
  return ShownValue(plain(Num.big(code)), formatRadix(Num.big(code), 16, bits: (f.bits + 3) ~/ 4 * 4));
}

final List<CalcFunction> _programmer = [
  fn('and', 'Programmer', 'and(a, b, …)', 'Bitwise AND of integers.',
      'and(12, 10)', '8', _fold((x, y) => x & y, 'and')),
  fn('or', 'Programmer', 'or(a, b, …)', 'Bitwise OR of integers.',
      'or(12, 10)', '14', _fold((x, y) => x | y, 'or')),
  fn('xor|bitxor', 'Programmer', 'xor(a, b, …)', 'Bitwise exclusive OR of integers.',
      'xor(12, 10)', '6', _fold((x, y) => x ^ y, 'xor')),
  fn('not|bitnot', 'Programmer', 'not(n)', 'Bitwise complement, −n − 1.', 'not(5)',
      '-6', (env, a) => a[0] is BoolValue ? BoolValue(!asBool(a[0])) : plain(Num.big(~_int(a[0])))),
  fn('lxor', 'Programmer', 'lxor(a, b)', 'Logical exclusive OR.',
      'lxor(1, 0)', 'true', (env, a) => BoolValue(asBool(a[0]) != asBool(a[1]))),
  fn('bitcmp', 'Programmer', 'bitcmp(n[, bits, signed])',
      'Complement of n in a fixed width; 0 picks the smallest of 8, 16, 32, … bits.',
      'bitcmp(5, 8)', '250',
      (env, a) => plain(Num.big(
          _word(~_int(a[0]), intArg(a, 1, 0) == 0 ? _width(_int(a[0]), flag(a, 2)) : intArg(a, 1, 0), flag(a, 2))))),
  fn('shl', 'Programmer', 'shl(n, k)', 'Shift n left by k bits.', 'shl(3, 4)',
      '48', (env, a) => plain(Num.big(CalcEnv.shiftBits(_int(a[0]), _int(a[1]))))),
  fn('shr', 'Programmer', 'shr(n, k)', 'Arithmetic right shift of n by k bits.',
      'shr(-48, 4)', '-3', (env, a) => plain(Num.big(CalcEnv.shiftBits(_int(a[0]), -_int(a[1]))))),
  fn('shift|bitshift', 'Programmer', 'shift(n, k[, arithmetic])',
      'Shift left by k bits, or right when k is negative.', 'shift(48, -4)',
      '3', (env, a) {
    final n = _int(a[0]), k = _int(a[1]);
    if (flag(a, 2, true) || !n.isNegative) return plain(Num.big(CalcEnv.shiftBits(n, k)));
    return plain(Num.big(-CalcEnv.shiftBits(-n, k)));
  }),
  fn('bitrot', 'Programmer', 'bitrot(n, k[, bits, signed])',
      'Rotate the bits of n left by k within a fixed width.',
      'bitrot(0b10000001, 1, 8)', '3', (env, a) {
    final n = _int(a[0]);
    var bits = intArg(a, 2, 0);
    if (bits == 0) bits = _width(n, flag(a, 3));
    final low = _word(n, bits, false);
    final k = (_int(a[1]) % BigInt.from(bits)).toInt();
    return plain(Num.big(_word((low << k) | (low >> (bits - k)), bits, flag(a, 3))));
  }),
  fn('mask', 'Programmer', 'mask(n, bits)', 'Lowest bits of n as an unsigned number.',
      'mask(-1, 16)', '65535', (env, a) => plain(Num.big(_word(_int(a[0]), _bit(a[1]), false)))),
  fn('unmask', 'Programmer', 'unmask(n, bits)', 'Sign-extend the lowest bits of n.',
      'unmask(0xFFFF, 16)', '-1', (env, a) => plain(Num.big(_word(_int(a[0]), _bit(a[1]), true)))),
  fn('popcount|popCount', 'Programmer', 'popcount(n)',
      'Number of one bits (negative n: in 256-bit two\'s complement).',
      'popcount(255)', '8', (env, a) {
    var n = _int(a[0]);
    if (n.isNegative) n = _word(n, 256, false);
    return Quantity.int(n.toRadixString(2).replaceAll('0', '').length);
  }),
  fn('bitget', 'Programmer', 'bitget(n, first[, last])',
      'Bit at a position (1 is the lowest), or the bits first to last as a number.',
      'bitget(0b01011100, 2, 4)', '6', (env, a) {
    final first = _bit(a[1]), last = a.length > 2 ? _bit(a[2]) : first;
    final lo = math.min(first, last), hi = math.max(first, last);
    return plain(Num.big((_int(a[0]) >> (lo - 1)) & ((BigInt.one << (hi - lo + 1)) - BigInt.one)));
  }),
  fn('bitset', 'Programmer', 'bitset(n, position[, value, bits, signed])',
      'Set (or with value 0 clear) the bit at a position.', 'bitset(8, 3)',
      '12', (env, a) {
    final bit = BigInt.one << (_bit(a[1]) - 1);
    final n = _int(a[0]);
    final out = flag(a, 2, true) ? n | bit : n & ~bit;
    return plain(Num.big(a.length > 3 ? _word(out, asInt(a[3]), flag(a, 4)) : out));
  }),
  fn('setbits', 'Programmer', 'setbits(n, first, last, value[, bits, signed])',
      'Replace the bits first to last of n with value.',
      'setbits(0xFFFF, 9, 12, 0xA)', '64255', (env, a) {
    final x = _bit(a[1]), y = _bit(a[2]);
    final lo = math.min(x, y), hi = math.max(x, y);
    final field = (BigInt.one << (hi - lo + 1)) - BigInt.one;
    final out = (_int(a[0]) & ~(field << (lo - 1))) | ((_int(a[3]) & field) << (lo - 1));
    return plain(Num.big(a.length > 4 ? _word(out, asInt(a[4]), flag(a, 5)) : out));
  }),
  _radix('bin', 2, 'binary', 'bin(10)', '0b1010'),
  _radix('oct', 8, 'octal', 'oct(64)', '0o100'),
  _radix('hex', 16, 'hexadecimal', 'hex(255)', '0xFF'),
  _padded('binpad', 2, 'binary', 'binpad(5)', '0b00000101'),
  _padded('octpad', 8, 'octal', 'octpad(8)', '0o010'),
  _padded('hexpad', 16, 'hexadecimal', 'hexpad(15)', '0x0F'),
  fn('dec', 'Programmer', 'dec(x)', 'Show x in decimal.', 'dec(0xFF)', '255',
      (env, a) => a[0]),
  fn('base', 'Programmer', 'base(x, radix)',
      'Show x in base 2 to 62. Text in quotes is read in that base.',
      'base(523, 20)', '163 (base 20)', (env, a) {
    final radix = asInt(a[1]);
    final v = a[0];
    if (v is TextValue) {
      if (radix < 2 || radix > 36) throw const CalcError('the base must be 2 to 36 for text');
      return plain(parseBased(v.text.trim(), radix));
    }
    return ShownValue(v, formatRadix(asNum(v), radix));
  }),
  fn('bcd', 'Programmer', 'bcd(n)', 'Binary-coded decimal of n; text in quotes is read as BCD.',
      'bcd(42)', '0b01000010', (env, a) {
    final v = a[0];
    if (v is TextValue) {
      final bits = v.text.replaceAll(RegExp(r'\s|^0b'), '');
      if (!RegExp(r'^[01]+$').hasMatch(bits)) throw const CalcError('BCD text consists of 0 and 1');
      final whole = bits.padLeft((bits.length + 3) ~/ 4 * 4, '0');
      final digits = [
        for (var i = 0; i < whole.length; i += 4) int.parse(whole.substring(i, i + 4), radix: 2)
      ];
      if (digits.any((d) => d > 9)) throw const CalcError('not a BCD number');
      return plain(Num.big(BigInt.parse(digits.join())));
    }
    final n = _int(v);
    if (n.isNegative) throw const CalcError('a non-negative integer is required');
    return ShownValue(v, '0b${n.toString().split('').map((d) => int.parse(d).toRadixString(2).padLeft(4, '0')).join()}');
  }),
  fn('bijective', 'Programmer', 'bijective(x)',
      'Convert between a number and spreadsheet-style column letters.',
      'bijective(731)', 'ABC', null, lazy: (env, node) {
    final arg = node.args.first;
    if (arg is TextNode) return plain(Num.big(fromBijective(arg.text)));
    if (arg is NameNode && !env.locals.containsKey(arg.name) &&
        !env.scope.variables.containsKey(arg.name)) {
      return plain(Num.big(fromBijective(arg.name)));
    }
    final v = env.eval(arg).plain;
    return ShownValue(v, toBijective(_int(v)));
  }),
  fn('roman', 'Programmer', 'roman(x)', 'Convert between a number and Roman numerals.',
      'roman(MCMLXXXIV)', '1984', null, lazy: (env, node) {
    final arg = node.args.first;
    if (arg is TextNode) return Quantity.int(fromRoman(arg.text));
    if (arg is NameNode && RegExp(r'^[IVXLCDMivxlcdm]+$').hasMatch(arg.name)) {
      return Quantity.int(fromRoman(arg.name));
    }
    final v = env.eval(arg).plain;
    return ShownValue(v, toRoman(asInt(v)));
  }),
  for (final e in _formatNames.entries) ...[
    fn('ieee754_${e.key}_encode', 'IEEE 754', 'ieee754_${e.key}_encode(x)',
        'Bit pattern of x in ${e.key} precision.',
        'ieee754_${e.key}_encode(1.5)',
        const {'half': '0x3E00', 'single': '0x3FC00000', 'double': '0x3FF8000000000000', 'quad': '0x3FFF8000000000000000000000000000'}[e.key]!,
        (env, a) => _pattern(e.value, asNum(a[0]))),
    fn('ieee754_${e.key}_decode', 'IEEE 754', 'ieee754_${e.key}_decode(n)',
        'Value of a ${e.key}-precision bit pattern.',
        'ieee754_${e.key}_decode(${const {'half': '0x3E00', 'single': '0x3FC00000', 'double': '0x3FF8000000000000', 'quad': '0x3FFF8000000000000000000000000000'}[e.key]!})',
        '1.5', (env, a) => plain(e.value.decode(_int(a[0])))),
  ],
  for (final (name, format, rounded, error) in const [
    ('half', FloatFormat.half, '0.0999755859375', '-2.44140625e-5'),
    ('float', FloatFormat.single, '0.100000001490116', '1.490116119384766e-9'),
    ('double', FloatFormat.double_, '0.1', '5.55111512312578e-18'),
    ('quad', FloatFormat.quad, '0.1', '4.81482486096809e-36'),
  ]) ...[
    fn('ieee754_round_$name', 'IEEE 754', 'ieee754_round_$name(x)',
        'Nearest ${name == 'float' ? 'single' : name}-precision value.', 'ieee754_round_$name(0.1)',
        rounded, (env, a) => plain(format.round(asNum(a[0])))),
    fn('ieee754_${name}_residual', 'IEEE 754', 'ieee754_${name}_residual(x)',
        'Rounding error (stored − exact) of x in ${name == 'float' ? 'single' : name} precision.',
        'ieee754_${name}_residual(0.1)', error,
        (env, a) => plain(format.error(asNum(a[0])))),
  ],
  fn('ieee754_encode', 'IEEE 754', 'ieee754_encode(x, exponent_bits, significand_bits[, bias])',
      'Bit pattern of x in any binary floating-point format.',
      'ieee754_encode(1, 5, 10)', '0x3C00', (env, a) => _pattern(_customFloat(a), asNum(a[0]))),
  fn('ieee754_decode', 'IEEE 754', 'ieee754_decode(n, exponent_bits, significand_bits[, bias])',
      'Value of a bit pattern in any binary floating-point format.',
      'ieee754_decode(0x3C00, 5, 10)', '1', (env, a) => plain(_customFloat(a).decode(_int(a[0])))),
  fn('floatBits', 'IEEE 754', 'floatBits(x[, bits, exponent_bits])',
      'Bit pattern of x (32 bits by default).', 'floatBits(1.5, 16)',
      '0x3E00', (env, a) => _pattern(_qalcFloat(a), asNum(a[0]))),
  fn('float', 'IEEE 754', 'float(n[, bits, exponent_bits])',
      'Value of a bit pattern (32 bits by default).', 'float(0x3E00, 16)',
      '1.5', (env, a) => plain(_qalcFloat(a).decode(_int(a[0])))),
  fn('floatValue', 'IEEE 754', 'floatValue(x[, bits, exponent_bits])',
      'The value actually stored for x.', 'floatValue(0.1, 16)',
      '0.0999755859375', (env, a) => plain(_qalcFloat(a).round(asNum(a[0])))),
  fn('floatError', 'IEEE 754', 'floatError(x[, bits, exponent_bits])',
      'Absolute error of storing x.', 'floatError(0.1, 16)', '2.44140625e-5',
      (env, a) {
    final e = _qalcFloat(a).error(asNum(a[0]));
    return plain(e.re < 0 ? -e : e);
  }),
  fn('floatParts', 'IEEE 754', 'floatParts(x[, bits, exponent_bits])',
      'Sign, exponent and significand of the stored value.',
      'floatParts(-6.5, 32)', '[1, 2, 1.625]', (env, a) {
    final f = _qalcFloat(a);
    final p = f.split(f.encode(asNum(a[0])));
    final fraction = Rational(p.fraction, BigInt.one << f.fractionBits);
    return ListValue([
      Quantity.int(p.negative ? 1 : 0),
      Quantity.int((p.exponent == 0 ? 1 : p.exponent) - f.bias),
      plain(Num.rational(p.exponent == 0 ? fraction : fraction + Rational.one)),
    ]);
  }),
  fn('qFormat', 'Programmer', 'qFormat(x, m[, n])',
      'Fixed-point Qm.n code of x (n defaults to 15 − m).', 'qFormat(0.75, 0, 15)',
      '24576', (env, a) {
    final n = intArg(a, 2, 15 - asInt(a[1]));
    return plain(Num.big(roundHalfAwayRational(exactRational(asNum(a[0]) * Num.int(2).pow(Num.int(n))))));
  }),
  fn('qValue', 'Programmer', 'qValue(code, m[, n])', 'Value of a fixed-point Qm.n code.',
      'qValue(24576, 0, 15)', '0.75',
      (env, a) => plain(Num.big(_int(a[0])) / Num.int(2).pow(Num.int(intArg(a, 2, 15 - asInt(a[1])))))),
  fn('qError', 'Programmer', 'qError(x, m[, n])', 'Error of storing x as Qm.n.',
      'qError(0.3, 0, 7)', '0.003125', (env, a) {
    final scale = Num.int(2).pow(Num.int(intArg(a, 2, 15 - asInt(a[1]))));
    final x = asNum(a[0]);
    final e = Num.big(roundHalfAwayRational(exactRational(x * scale))) / scale - Num.rational(exactRational(x));
    return plain(e.re < 0 ? -e : e);
  }),
];

// --- Rounding ---

/// Round [v] to [places] decimals; methods follow Qalculate's numbering.
Num roundNum(Num v, int places, int method) {
  if (v.isUncertain) return roundNum(Num.real(v.re), places, method);
  if (places.abs() > 400) throw const CalcError('too many decimals (limit 400)');
  final scale = Num.int(10).pow(Num.int(places));
  if (v.real.isInfinite) return v;
  // Decimal intent: 2.675 stored as a double still rounds like 2.675.
  final exact = v.q ?? parseDecimal(v.re.toStringAsPrecision(15)).q!;
  final scaled = exact * scale.q!;
  final down = floorRational(scaled);
  final rest = scaled - Rational(down, BigInt.one);
  final up = down + BigInt.one;
  final half = Rational(BigInt.one, BigInt.two);
  final side = (rest - half).sign;
  final negative = scaled.sign < 0;
  final BigInt out;
  if (rest.isZero) {
    out = down;
  } else {
    out = switch (method) {
      8 => negative ? up : down, // toward zero
      9 => negative ? down : up, // away from zero
      10 => up,
      11 => down,
      _ => side != 0
          ? (side > 0 ? up : down)
          : switch (method) {
              0 => negative ? down : up,
              1 => down.isEven ? down : up,
              2 => down.isOdd ? down : up,
              3 => negative ? up : down,
              6 => up,
              7 => down,
              _ => throw const CalcError(
                  'rounding method: 0 half away from zero, 1 half to even, 2 half to odd, '
                  '3 half toward zero, 6 half up, 7 half down, 8 toward zero, '
                  '9 away from zero, 10 up, 11 down'),
            },
    };
  }
  final result = Num.big(out) / scale;
  return v.isExact ? result : Num.real(result.re);
}

CalcCall _rounder(int method) => (env, a) =>
    _keep(a[0], (n) => roundNum(n, intArg(a, 1, 0), method));

BigInt _digitScaled(CalcValue v, int position, int base) {
  final scale = Num.int(base).pow(Num.int(-position));
  final q = exactRational(asNum(v)) * scale.q!;
  return floorRational(q.sign < 0 ? -q : q);
}

final List<CalcFunction> _rounding = [
  fn('round', 'Rounding', 'round(x[, decimals, method])',
      'Round to the nearest integer or decimal place; halves go away from zero unless a method is given.',
      'round(12.345, 2)', '12.35', (env, a) => _keep(a[0], (n) => roundNum(n, intArg(a, 1, 0), intArg(a, 2, 0))), maps: true),
  fn('roundeven', 'Rounding', 'roundeven(x[, decimals])', 'Round halves to the even neighbour.',
      'roundeven(2.5)', '2', _rounder(1), maps: true),
  fn('floor', 'Rounding', 'floor(x[, decimals])', 'Round down.', 'floor(-2.5)', '-3', _rounder(11), maps: true),
  fn('ceil|ceiling', 'Rounding', 'ceil(x[, decimals])', 'Round up.', 'ceil(2.1)', '3', _rounder(10), maps: true),
  fn('trunc', 'Rounding', 'trunc(x[, decimals])', 'Drop digits, rounding toward zero.', 'trunc(-2.567, 2)', '-2.56', _rounder(8), maps: true),
  fn('int', 'Rounding', 'int(x)', 'Integer part, toward zero.', 'int(-2.5)', '-2', _rounder(8), maps: true),
  fn('frac', 'Rounding', 'frac(x)', 'Fractional part with the sign of x.', 'frac(-2.5)', '-0.5',
      (env, a) => _keep(a[0], (n) => n - truncateNum(n)), maps: true),
  fn('clip', 'Rounding', 'clip(x[, low, high])', 'Limit x to a range.', 'clip(12, 0, 10)', '10', (env, a) {
    var v = a[0];
    if (a.length > 2 && compareValues(a[1], a[2]) > 0) throw const CalcError('the lower bound is above the upper bound');
    if (a.length > 1 && compareValues(v, a[1]) < 0) v = a[1];
    if (a.length > 2 && compareValues(v, a[2]) > 0) v = a[2];
    return v;
  }, maps: true),
  fn('digitGet|numberDigit', 'Rounding', 'digitGet(x, position[, base])',
      'Digit at a position; 0 is the units digit, −1 the first decimal.',
      'digitGet(12.345, -2)', '4', (env, a) {
    final base = _checked(intArg(a, 2, 10), 2, 1 << 30, 'the base');
    return plain(Num.big(_digitScaled(a[0], asInt(a[1], max: 10000), base) % BigInt.from(base)));
  }),
  fn('digitSet', 'Rounding', 'digitSet(x, position, digit[, base])', 'Replace the digit at a position.',
      'digitSet(12.345, 0, 7)', '17.345', (env, a) {
    final base = _checked(intArg(a, 3, 10), 2, 1 << 30, 'the base');
    final digit = _checked(asInt(a[2]), 0, base - 1, 'the digit');
    final position = asInt(a[1], max: 10000);
    final old = (_digitScaled(a[0], position, base) % BigInt.from(base)).toInt();
    final change = Num.int(digit - old) * Num.int(base).pow(Num.int(position));
    final x = asNum(a[0]);
    return plain(x.re < 0 ? x - change : x + change);
  }),
  fn('integerDigits', 'Rounding', 'integerDigits(n[, base, length])', 'The digits of an integer as a list.',
      'integerDigits(2026)', '[2, 0, 2, 6]', (env, a) {
    final base = BigInt.from(_checked(intArg(a, 1, 10), 2, 1 << 30, 'the base'));
    var n = _int(a[0]).abs();
    final out = <CalcValue>[];
    while (n > BigInt.zero || out.isEmpty) {
      out.add(plain(Num.big(n % base)));
      n ~/= base;
      env.tick();
    }
    final length = intArg(a, 2, -1);
    while (out.length < length) {
      env.tick();
      out.add(Quantity.int(0));
    }
    return ListValue((length >= 0 ? out.take(length).toList() : out).reversed.toList());
  }),
];

// --- Number theory and combinatorics ---

List<CalcValue> flattenArgs(List<CalcValue> a) => [
      for (final v in a)
        if (v.plain case final ListValue l) ...flattenArgs(l.items) else v.plain
    ];

CalcCall _gcdLike(BigInt Function(BigInt, BigInt) f) => (env, a) {
      final values = flattenArgs(a).map(asNum).toList();
      if (values.length < 2) throw const CalcError('at least two numbers are required');
      // gcd(a/b, c/d) = gcd(ad, cb)/bd, so quantities in halves work too.
      final qs = values.map(exactRational).toList();
      final common = qs.fold(BigInt.one, (d, q) => d * (q.denominator ~/ d.gcd(q.denominator)));
      final out = qs.map((q) => (q.numerator * (common ~/ q.denominator)).abs()).reduce(f);
      return plain(Num.rational(Rational(out, common)));
    };

Num _factorial(Num n) {
  if (n.isInteger) {
    if (n.re < 0) throw const CalcError('factorial of a negative integer');
    if (n.re <= 5000) return Num.big(multifactorial(n.toInt(), 1));
    throw const CalcError('argument is too large (limit 5000)');
  }
  return sf.gammaComplex(n + Num.one);
}

BigInt _sumDigits(CalcEnv env, BigInt n, BigInt base) {
  var sum = BigInt.zero;
  for (n = n.abs(); n > BigInt.zero; n ~/= base) {
    sum += n % base;
    env.tick();
  }
  return sum;
}

final List<CalcFunction> _numbers = [
  fn('gcd|GCD|gcf|GCF|hcf|HCF', 'Number theory', 'gcd(a, b, …)', 'Greatest common divisor.', 'gcd(48, 36, 30)', '6',
      _gcdLike((x, y) => x.gcd(y)), legacy: true),
  fn('lcm|LCM', 'Number theory', 'lcm(a, b, …)', 'Least common multiple.', 'lcm(4, 6, 10)', '60',
      _gcdLike((x, y) => x == BigInt.zero || y == BigInt.zero ? BigInt.zero : x ~/ x.gcd(y) * y), legacy: true),
  fn('idiv|div', 'Number theory', 'idiv(a, b)', 'Quotient rounded toward zero.', 'idiv(-17, 5)', '-3',
      (env, a) => env.binary('//', a[0], a[1])),
  fn('mod', 'Number theory', 'mod(a, b)', 'Remainder with the sign of b.', 'mod(-17, 5)', '3',
      (env, a) => env.binary('mod', a[0], a[1])),
  fn('emod', 'Number theory', 'emod(a, b)', 'Remainder with the sign of b, for wrapping angles.', 'emod(-1, 360)', '359',
      (env, a) => env.binary('mod', a[0], a[1])),
  fn('rem', 'Number theory', 'rem(a, b)', 'Remainder with the sign of a.', 'rem(-17, 5)', '-2',
      (env, a) => env.binary('rem', a[0], a[1])),
  fn('powmod|powerMod|modpow', 'Number theory', 'powmod(a, e, m)', 'aᵉ mod m; a negative exponent uses the inverse.', 'powmod(3, 233, 353)', '248', (env, a) {
    final m = _int(a[2]);
    if (m == BigInt.zero) throw const CalcError('division by zero');
    var base = _int(a[0]) % m.abs();
    var e = _int(a[1]);
    if (e.isNegative) {
      if (base.gcd(m) != BigInt.one) throw const CalcError('no inverse: the numbers share a factor');
      base = base.modInverse(m.abs());
      e = -e;
    }
    final r = base.modPow(e, m.abs());
    return plain(Num.big(m.isNegative && r != BigInt.zero ? r + m : r));
  }),
  fn('isprime', 'Number theory', 'isprime(n)', 'Whether n is prime.', 'isprime(97)', 'true',
      (env, a) => BoolValue(isPrime(_int(a[0]))), legacy: true, maps: true),
  fn('nextprime', 'Number theory', 'nextprime(n)', 'Smallest prime above n.', 'nextprime(100)', '101',
      (env, a) => plain(Num.big(nextPrime(_int(a[0])))), legacy: true),
  fn('prevprime', 'Number theory', 'prevprime(n)', 'Largest prime below n.', 'prevprime(100)', '97',
      (env, a) => plain(Num.big(previousPrime(_int(a[0])))), legacy: true),
  fn('nthprime', 'Number theory', 'nthprime(n)', 'The n-th prime.', 'nthprime(100)', '541',
      (env, a) => Quantity.int(nthPrime(asInt(a[0])))),
  fn('primePi|prime_pi|primeπ', 'Number theory', 'primePi(x)', 'How many primes are ≤ x.', 'primePi(1000)', '168',
      (env, a) => Quantity.int(primesUpTo(floorNum(asNum(a[0])).toInt()).length)),
  fn('primes', 'Number theory', 'primes(n)', 'All primes up to n.', 'primes(20)', '[2, 3, 5, 7, 11, 13, 17, 19]', (env, a) {
    final n = floorNum(asNum(a[0])).toInt();
    if (n > 100000) throw const CalcError('limit is too large to list (100000)');
    return ListValue([for (final p in primesUpTo(n)) Quantity.int(p)]);
  }),
  fn('factorint', 'Number theory', 'factorint(n)', 'Prime factorisation.', 'factorint(360)', '2^3 × 3^2 × 5',
      (env, a) => ShownValue(a[0], formatFactors(_int(a[0]))), legacy: true),
  fn('divisors', 'Number theory', 'divisors(n)', 'All positive divisors.', 'divisors(12)', '[1, 2, 3, 4, 6, 12]',
      (env, a) => ListValue([for (final d in divisorsOf(_int(a[0]))) plain(Num.big(d))]), legacy: true),
  fn('totient|φ', 'Number theory', 'totient(n)', 'Numbers up to n that share no factor with n.', 'totient(36)', '12',
      (env, a) => plain(Num.big(totient(_int(a[0])))), legacy: true),
  fn('fibonacci|fib', 'Number theory', 'fibonacci(n)', 'The n-th Fibonacci number.', 'fibonacci(50)', '12586269025',
      (env, a) => plain(Num.big(fibonacciOf(asInt(a[0])))), legacy: true, maps: true),
  fn('bernoulli', 'Number theory', 'bernoulli(n)', 'Bernoulli number Bₙ (B₁ = −1/2).', 'bernoulli(10)', '0.0757575757575758',
      (env, a) => plain(Num.rational(sf.bernoulli(_checked(asInt(a[0]), 0, 400, 'the index'))))),
  fn('digitSum', 'Number theory', 'digitSum(n[, base])', 'Sum of the digits.', 'digitSum(2026)', '10',
      (env, a) => plain(Num.big(_sumDigits(env, _int(a[0]), BigInt.from(_checked(intArg(a, 1, 10), 2, 1 << 30, 'the base')))))),
  fn('digitalRoot', 'Number theory', 'digitalRoot(n[, base])', 'Digit sum repeated until one digit is left.', 'digitalRoot(987654)', '3', (env, a) {
    final base = BigInt.from(_checked(intArg(a, 1, 10), 2, 1 << 30, 'the base'));
    var n = _int(a[0]).abs();
    while (n >= base) {
      n = _sumDigits(env, n, base);
    }
    return plain(Num.big(n));
  }),
  fn('multiples', 'Number theory', 'multiples(n, low, high)', 'Multiples of n in a range.', 'multiples(9, 50, 100)', '[54, 63, 72, 81, 90, 99]', (env, a) {
    final n = asNum(a[0]), hi = asNum(a[2]);
    if (n.isZero) throw const CalcError('zero has no multiples to list');
    final step = n.re < 0 ? -n : n;
    var x = -floorNum(-(asNum(a[1]) / step)) * step;
    final out = <CalcValue>[];
    while (x.compareTo(hi) <= 0) {
      env.tick(20);
      out.add(plain(x));
      x = x + step;
    }
    return ListValue(out);
  }),
  fn('numerator', 'Number theory', 'numerator(x)', 'Numerator of the reduced fraction.', 'numerator(0.375)', '3',
      (env, a) => plain(Num.big(_fraction(a[0]).numerator))),
  fn('denominator', 'Number theory', 'denominator(x)', 'Denominator of the reduced fraction.', 'denominator(0.375)', '8',
      (env, a) => plain(Num.big(_fraction(a[0]).denominator))),
  fn('even', 'Number theory', 'even(n)', 'Whether n is even.', 'even(10)', 'true',
      (env, a) => BoolValue(asNum(a[0]).isInteger && _int(a[0]).isEven), maps: true),
  fn('odd', 'Number theory', 'odd(n)', 'Whether n is odd.', 'odd(10)', 'false',
      (env, a) => BoolValue(asNum(a[0]).isInteger && _int(a[0]).isOdd), maps: true),
  fn('factorial', 'Combinatorics', 'factorial(n)', 'n! (Γ(n + 1) for other numbers).', 'factorial(20)', '2432902008176640000',
      (env, a) => plain(_factorial(asNum(a[0]))), legacy: true, maps: true),
  fn('factorial2', 'Combinatorics', 'factorial2(n)', 'Double factorial n·(n−2)·(n−4)…', 'factorial2(9)', '945',
      (env, a) => plain(Num.big(multifactorial(asInt(a[0]), 2)))),
  fn('multifactorial', 'Combinatorics', 'multifactorial(n, step)', 'n·(n−step)·(n−2·step)…', 'multifactorial(18, 4)', '30240',
      (env, a) => plain(Num.big(multifactorial(asInt(a[0]), _checked(asInt(a[1]), 1, 1 << 30, 'the step'))))),
  fn('hyperfactorial', 'Combinatorics', 'hyperfactorial(n)', '1¹·2²·3³…nⁿ', 'hyperfactorial(3)', '108', (env, a) {
    var out = BigInt.one;
    for (var k = 2; k <= _checked(asInt(a[0]), 0, 60, 'the argument'); k++) {
      out *= BigInt.from(k).pow(k);
    }
    return plain(Num.big(out));
  }),
  fn('superfactorial', 'Combinatorics', 'superfactorial(n)', '1!·2!·3!…n!', 'superfactorial(5)', '34560', (env, a) {
    var out = BigInt.one, f = BigInt.one;
    for (var k = 2; k <= _checked(asInt(a[0]), 0, 60, 'the argument'); k++) {
      f *= BigInt.from(k);
      out *= f;
    }
    return plain(Num.big(out));
  }),
  fn('binomial|nCr|ncr|comb', 'Combinatorics', 'nCr(n, k)', 'Ways to choose k of n.', 'nCr(52, 5)', '2598960', (env, a) {
    final n = asNum(a[0]), k = asInt(a[1]);
    if (n.isInteger) return plain(Num.big(chooseBig(n.toBigInt(), k)));
    var out = Num.one;
    for (var i = 0; i < _checked(k, 0, 10000, 'k'); i++) {
      out = out * (n - Num.int(i)) / Num.int(i + 1);
    }
    return plain(out);
  }),
  fn('nPr|npr|perm|variations', 'Combinatorics', 'nPr(n, k)', 'Ordered selections of k from n.', 'nPr(10, 3)', '720',
      (env, a) => plain(Num.big(fallingFactorial(_int(a[0]), _checked(asInt(a[1]), 0, 5000, 'k'))))),
  fn('derangements', 'Combinatorics', 'derangements(n)', 'Arrangements that leave no element in place.', 'derangements(5)', '44', (env, a) {
    var x = BigInt.one, y = BigInt.zero; // D(0), D(1)
    final n = _checked(asInt(a[0]), 0, 2000, 'the argument');
    for (var k = 2; k <= n; k++) {
      (x, y) = (y, BigInt.from(k - 1) * (x + y));
    }
    return plain(Num.big(n == 0 ? BigInt.one : y));
  }),
];

Rational _fraction(CalcValue v) {
  final n = asNum(v);
  return n.q ?? approximateFraction(n.real) ?? (throw const CalcError('no simple fraction found'));
}

// --- Exponents and logarithms ---

Num expNum(Num z) => z.isReal ? z.map(math.exp, math.exp) : sf.complexExp(z);

Num lnNum(Num z) {
  if (z.isZero) throw const CalcError('logarithm of zero');
  if (!z.isReal || z.re < 0) return sf.complexLog(z);
  if (z.q != null && !z.re.isFinite || z.q != null && z.re == 0) {
    // Far outside the double range: use the bit length.
    final q = z.q!;
    double big(BigInt b) {
      final shift = math.max(0, b.bitLength - 60);
      return math.log((b >> shift).toDouble()) + shift * math.ln2;
    }
    return Num.real(big(q.numerator) - big(q.denominator));
  }
  return z.map(math.log, (x) => 1 / x);
}

/// log_base(z), exact when z is a whole power of an integer base.
Num logNum(Num z, Num base) {
  if (z.isExact && base.isExact && base.isInteger && base.re > 1 && z.re > 0) {
    final e = (lnNum(z).re / math.log(base.re)).roundToDouble();
    if (e.abs() < 5000 && base.pow(Num.int(e.toInt())).q == z.q) return Num.int(e.toInt());
  }
  if (base.isReal && (base.re == 1 || base.re <= 0)) {
    throw const CalcError('the base of a logarithm must be positive and not 1');
  }
  return lnNum(z) / lnNum(base);
}

Num rootNum(Num x, int n) {
  if (n == 0) throw const CalcError('the zeroth root is undefined');
  final e = Num.rational(Rational(BigInt.one, BigInt.from(n)));
  // An odd root of a negative number is real here, unlike x^(1/n).
  if (x.isReal && x.re < 0 && n.isOdd) return -(-x).pow(e);
  return x.pow(e);
}

final Num _half = Num.rational(Rational(BigInt.one, BigInt.two));

CalcValue _rootOf(CalcValue v, int n) {
  final q = asQuantity(v);
  if (q.unit.isEmpty) return plain(rootNum(q.n, n));
  final unit = powQuantity(Quantity(Num.one, q.unit), plain(Num.rational(Rational(BigInt.one, BigInt.from(n)))));
  return Quantity(rootNum(q.n, n) * unit.n, unit.unit);
}

final List<CalcFunction> _powers = [
  fn('sqrt', 'Powers and logarithms', 'sqrt(x)', 'Square root; units are halved too.', 'sqrt(16 m^2)', '4 m',
      (env, a) => powQuantity(asQuantity(a[0]), plain(_half)), legacy: true, maps: true),
  fn('cbrt', 'Powers and logarithms', 'cbrt(x)', 'Real cube root.', 'cbrt(-27)', '-3', (env, a) => _rootOf(a[0], 3), maps: true),
  fn('root', 'Powers and logarithms', 'root(x, n)', 'n-th root (real for odd n).', 'root(32, 5)', '2', (env, a) => _rootOf(a[0], asInt(a[1]))),
  fn('allroots', 'Powers and logarithms', 'allroots(x, n)', 'All complex n-th roots.', 'allroots(4, 2)', '[2, -2]', (env, a) {
    final n = _checked(asInt(a[1]), 1, 1000, 'n');
    final z = asNum(a[0]);
    final r = math.pow(z.magnitude, 1 / n).toDouble(), t = math.atan2(z.im, z.re);
    double snap(double v) => (v - v.roundToDouble()).abs() < 1e-14 * math.max(1, r) ? v.roundToDouble() : v;
    return ListValue([
      for (var k = 0; k < n; k++)
        plain(Num.complex(snap(r * math.cos((t + 2 * math.pi * k) / n)), snap(r * math.sin((t + 2 * math.pi * k) / n))))
    ]);
  }),
  fn('sq', 'Powers and logarithms', 'sq(x)', 'Square.', 'sq(1.5 m)', '2.25 m²', (env, a) => powQuantity(asQuantity(a[0]), Quantity.int(2)), maps: true),
  fn('sqrtpi', 'Powers and logarithms', 'sqrtpi(x)', '√(πx)', 'sqrtpi(1)', '1.77245385090552', _real((x) => math.sqrt(math.pi * x))),
  fn('exp', 'Powers and logarithms', 'exp(x)', 'eˣ', 'exp(1)', '2.71828182845905', (env, a) => plain(expNum(asNum(a[0]))), legacy: true, maps: true),
  fn('exp2', 'Powers and logarithms', 'exp2(x)', '2ˣ', 'exp2(10)', '1024', (env, a) => plain(Num.int(2).pow(asNum(a[0]))), maps: true),
  fn('exp10', 'Powers and logarithms', 'exp10(x)', '10ˣ', 'exp10(3)', '1000', (env, a) => plain(Num.int(10).pow(asNum(a[0]))), maps: true),
  fn('ln', 'Powers and logarithms', 'ln(x)', 'Natural logarithm.', 'ln(10)', '2.30258509299405', (env, a) => plain(lnNum(asNum(a[0]))), legacy: true, maps: true),
  fn('log', 'Powers and logarithms', 'log(x[, base])', 'Logarithm to base 10, or to the given base.', 'log(8, 2)', '3', null,
      lazy: (env, node) {
    final x = env.eval(node.args[0]).plain;
    final base = node.args.length > 1 ? asNum(env.eval(node.args[1])) : Num.int(10);
    if (x is ListValue) return ListValue([for (final i in x.items) plain(logNum(asNum(i), base))]);
    return plain(logNum(asNum(x), base));
  }, legacy: true),
  fn('log10|lg|log_10', 'Powers and logarithms', 'log10(x)', 'Logarithm to base 10.', 'log10(1000)', '3', (env, a) => plain(logNum(asNum(a[0]), Num.int(10))), maps: true),
  fn('log2|lb|log_2', 'Powers and logarithms', 'log2(x)', 'Logarithm to base 2.', 'log2(1024)', '10', (env, a) => plain(logNum(asNum(a[0]), Num.int(2))), maps: true),
  fn('lambertw|productlog', 'Powers and logarithms', 'lambertw(x[, branch])', 'Solution w of w·eʷ = x (real branches 0 and −1).', 'lambertw(1)', '0.567143290409784',
      (env, a) => plain(Num.real(sf.lambertW(asReal(a[0]), intArg(a, 1, 0)))), legacy: true),
  fn('powertower', 'Powers and logarithms', 'powertower(x, n)', 'x^x^…^x with n levels.', 'powertower(2, 4)', '65536', (env, a) {
    final x = asNum(a[0]);
    var out = x;
    for (var i = 1; i < _checked(asInt(a[1]), 1, 1000, 'n'); i++) {
      out = x.pow(out);
    }
    return plain(out);
  }),
];

// --- Trigonometry ---

/// The angle as an exact fraction of a turn, when it is one.
Rational? _turns(CalcEnv env, Quantity q) {
  Rational over(int n) => Rational(BigInt.one, BigInt.from(n));
  if (q.unit.isEmpty) {
    if (!q.n.isReal || q.n.isUncertain) return null;
    switch (env.angleMode) {
      case CalcAngleMode.degrees:
        return q.n.q == null ? null : q.n.q! * over(360);
      case CalcAngleMode.gradians:
        return q.n.q == null ? null : q.n.q! * over(400);
      case CalcAngleMode.radians:
        // Multiples of π/12 arrive as rounded doubles.
        final steps = q.n.re / (math.pi / 12);
        final near = steps.roundToDouble();
        if (near.abs() < 1e6 && (steps - near).abs() <= 1e-14 * math.max(1, near.abs())) {
          return Rational(BigInt.from(near), BigInt.from(24));
        }
        return null;
    }
  }
  if (q.n.q == null) return null;
  final scale = switch (q.unit.single?.symbol) {
    '°' => over(360),
    'grad' => over(400),
    'turn' => Rational.one,
    'arcmin' => over(21600),
    'arcsec' => over(1296000),
    _ => null,
  };
  return scale == null ? null : q.n.q! * scale;
}

/// sin(2πt), exact at the angles whose sine is rational and otherwise
/// evaluated after exact reduction to the first octant range.
Num _sinTurns(Rational t) {
  final r = t - Rational(floorRational(t), BigInt.one);
  final twelfths = r * Rational(BigInt.from(12), BigInt.one);
  if (twelfths.isInteger) {
    switch (twelfths.numerator.toInt()) {
      case 0 || 6:
        return Num.zero;
      case 1 || 5:
        return _half;
      case 3:
        return Num.one;
      case 7 || 11:
        return -_half;
      case 9:
        return Num.int(-1);
    }
  }
  var x = rationalToDouble(r);
  if (x > 0.5) x -= 1;
  if (x > 0.25) x = 0.5 - x;
  if (x < -0.25) x = -0.5 - x;
  return Num.real(math.sin(2 * math.pi * x));
}

final Rational _quarter = Rational(BigInt.one, BigInt.from(4));

Num _sine(CalcEnv env, CalcValue v) {
  final q = asQuantity(v);
  final t = _turns(env, q);
  if (t != null) return _sinTurns(t);
  final x = env.angleInRadians(q);
  return x.isReal ? x.map(math.sin, math.cos) : sf.complexSin(x);
}

Num _cosine(CalcEnv env, CalcValue v) {
  final q = asQuantity(v);
  final t = _turns(env, q);
  if (t != null) return _sinTurns(t + _quarter);
  final x = env.angleInRadians(q);
  return x.isReal ? x.map(math.cos, (y) => -math.sin(y)) : sf.complexCos(x);
}

Num _tangent(CalcEnv env, CalcValue v) {
  final q = asQuantity(v);
  final t = _turns(env, q);
  if (t != null) {
    final eighths = (t - Rational(floorRational(t), BigInt.one)) * Rational(BigInt.from(8), BigInt.one);
    if (eighths.isInteger) {
      switch (eighths.numerator.toInt() % 4) {
        case 0:
          return Num.zero;
        case 1:
          return Num.one;
        case 2:
          throw const CalcError('the tangent is undefined there');
        case 3:
          return Num.int(-1);
      }
    }
    return _sinTurns(t) / _sinTurns(t + _quarter);
  }
  final x = env.angleInRadians(q);
  if (x.isReal) return x.map(math.tan, (y) => 1 + math.tan(y) * math.tan(y));
  return sf.complexSin(x) / sf.complexCos(x);
}

/// Radians, or a labelled angle in degree and gradian mode.
CalcValue _angle(CalcEnv env, Num radians) {
  if (!radians.isReal || env.angleMode == CalcAngleMode.radians) return plain(radians);
  final degrees = env.angleMode == CalcAngleMode.degrees;
  final half = degrees ? 180.0 : 200.0;
  var n = radians * Num.real(half / math.pi);
  // asin(0.5) is 30°, not 30.000000000000004°.
  final near = n.re.roundToDouble();
  if (!n.isUncertain && (n.re - near).abs() < 1e-12 * half) n = Num.int(near.toInt());
  return Quantity(n, UnitExpr.of(CalcUnits.byName(degrees ? '°' : 'grad')!));
}

Num _reciprocal(Num v, String name) => v.isZero ? throw CalcError('the $name is undefined there') : Num.one / v;

Num _asin(Num x) => x.isReal && x.re.abs() <= 1
    ? x.map(math.asin, (y) => 1 / math.sqrt(1 - y * y))
    : sf.complexAsin(x);
Num _acos(Num x) => x.isReal && x.re.abs() <= 1
    ? x.map(math.acos, (y) => -1 / math.sqrt(1 - y * y))
    : sf.complexAcos(x);
Num _atan(Num x) => x.isReal ? x.map(math.atan, (y) => 1 / (1 + y * y)) : sf.complexAtan(x);
Num _asinh(Num x) => x.isReal
    ? x.map((y) => y.abs() < 1e-4
        ? y - y * y * y / 6
        : y.sign * math.log(y.abs() + math.sqrt(y * y + 1)))
    : sf.complexAsinh(x);
Num _acosh(Num x) => x.isReal && x.re >= 1 ? x.map((y) => math.log(y + math.sqrt(y * y - 1))) : sf.complexAcosh(x);
Num _atanh(Num x) {
  if (x.isReal && x.re.abs() == 1) throw const CalcError('argument is outside the domain');
  if (!x.isReal || x.re.abs() > 1) return sf.complexAtanh(x);
  return x.map((y) => y.abs() < 1e-4 ? y + y * y * y / 3 : 0.5 * math.log((1 + y) / (1 - y)));
}

Num _sinh(Num x) => x.isReal ? x.map(sf.sinh, sf.cosh) : (sf.complexExp(x) - sf.complexExp(-x)) / Num.int(2);
Num _cosh(Num x) => x.isReal ? x.map(sf.cosh, sf.sinh) : (sf.complexExp(x) + sf.complexExp(-x)) / Num.int(2);
Num _tanh(Num x) => x.isReal ? x.map(sf.tanh) : _sinh(x) / _cosh(x);

CalcFunction _trig(String names, String description, String example, String expected,
        Num Function(CalcEnv, CalcValue) f, {bool legacy = true}) =>
    fn(names, 'Trigonometry', '${names.split('|').first}(angle)', description, example, expected,
        (env, a) => plain(f(env, a[0])), legacy: legacy, trig: true, maps: true);

CalcFunction _arc(String names, String description, String example, String expected, Num Function(Num) f, {bool legacy = true}) =>
    fn(names, 'Trigonometry', '${names.split('|').first}(x)', description, example, expected,
        (env, a) => _angle(env, f(asNum(a[0]))), legacy: legacy, trig: true, maps: true);

CalcFunction _hyper(String names, String description, String example, String expected, Num Function(Num) f, {bool legacy = true}) =>
    fn(names, 'Hyperbolic', '${names.split('|').first}(x)', description, example, expected,
        (env, a) => plain(f(asNum(a[0]))), legacy: legacy, maps: true);

Num _inverted(Num x) => x.isZero ? throw const CalcError('argument is outside the domain') : Num.one / x;

CalcFunction _toAngle(String names, String unit, String word, String example, String expected) =>
    fn(names, 'Trigonometry', '${names.split('|').first}(angle)',
        'The angle in $word; a plain number is read in the current angle mode.', example, expected, (env, a) {
      final q = asQuantity(a[0]);
      final target = UnitExpr.of(CalcUnits.byName(unit)!);
      if (!q.unit.isEmpty) return convertTo(q, target);
      final t = _turns(env, q);
      if (t != null && unit != 'rad') {
        final per = {'°': 360, 'grad': 400, 'turn': 1}[unit]!;
        return Quantity(Num.rational(t * Rational(BigInt.from(per), BigInt.one)), target);
      }
      return Quantity(env.angleInRadians(q) / target.scale, target);
    }, trig: true, maps: true);

final List<CalcFunction> _trigonometry = [
  _trig('sin', 'Sine.', 'sin(30°)', '0.5', _sine),
  _trig('cos', 'Cosine.', 'cos(60°)', '0.5', _cosine),
  _trig('tan', 'Tangent.', 'tan(45°)', '1', _tangent),
  _trig('cot', 'Cotangent.', 'cot(45°)', '1', (e, v) {
    final s = _sine(e, v);
    return _cosine(e, v) * _reciprocal(s, 'cotangent');
  }),
  _trig('sec', 'Secant.', 'sec(60°)', '2', (e, v) => _reciprocal(_cosine(e, v), 'secant')),
  _trig('csc|cosec', 'Cosecant.', 'csc(30°)', '2', (e, v) => _reciprocal(_sine(e, v), 'cosecant')),
  _arc('asin|arcsin', 'Inverse sine.', 'asin(1) to °', '90°', _asin),
  _arc('acos|arccos', 'Inverse cosine.', 'acos(-1) to °', '180°', _acos),
  _arc('atan|arctan', 'Inverse tangent.', 'atan(1) to °', '45°', _atan),
  _arc('acot|arccot', 'Inverse cotangent.', 'acot(1) to °', '45°', (x) => x.isZero ? Num.real(math.pi / 2) : _atan(Num.one / x), legacy: false),
  _arc('asec|arcsec', 'Inverse secant.', 'asec(2) to °', '60°', (x) => _acos(_inverted(x)), legacy: false),
  _arc('acsc|arccsc', 'Inverse cosecant.', 'acsc(2) to °', '30°', (x) => _asin(_inverted(x)), legacy: false),
  fn('atan2|arctan2', 'Trigonometry', 'atan2(y, x)', 'Angle of the point (x, y).', 'atan2(1, -1) to °', '135°', (env, a) {
    final y = asQuantity(a[0]), x = asQuantity(a[1]);
    if (x.dim != y.dim) throw const CalcError('both coordinates need the same unit');
    return _angle(env, Num.real(math.atan2(y.base.real, x.base.real)));
  }, trig: true),
  _hyper('sinh', 'Hyperbolic sine.', 'sinh(1)', '1.1752011936438', _sinh),
  _hyper('cosh', 'Hyperbolic cosine.', 'cosh(1)', '1.54308063481524', _cosh),
  _hyper('tanh', 'Hyperbolic tangent.', 'tanh(1)', '0.761594155955765', _tanh),
  _hyper('coth', 'Hyperbolic cotangent.', 'coth(1)', '1.31303528549933', (x) => _reciprocal(_tanh(x), 'hyperbolic cotangent'), legacy: false),
  _hyper('sech', 'Hyperbolic secant.', 'sech(1)', '0.648054273663885', (x) => Num.one / _cosh(x), legacy: false),
  _hyper('csch', 'Hyperbolic cosecant.', 'csch(1)', '0.850918128239322', (x) => _reciprocal(_sinh(x), 'hyperbolic cosecant'), legacy: false),
  _hyper('asinh|arsinh|arcsinh', 'Inverse hyperbolic sine.', 'asinh(1)', '0.881373587019543', _asinh),
  _hyper('acosh|arcosh|arccosh', 'Inverse hyperbolic cosine.', 'acosh(2)', '1.31695789692482', _acosh),
  _hyper('atanh|artanh|arctanh', 'Inverse hyperbolic tangent.', 'atanh(0.5)', '0.549306144334055', _atanh),
  _hyper('acoth|arcoth', 'Inverse hyperbolic cotangent.', 'acoth(2)', '0.549306144334055', (x) => _atanh(_inverted(x)), legacy: false),
  _hyper('asech|arsech', 'Inverse hyperbolic secant.', 'asech(0.5)', '1.31695789692482', (x) => _acosh(_inverted(x)), legacy: false),
  _hyper('acsch|arcsch', 'Inverse hyperbolic cosecant.', 'acsch(1)', '0.881373587019543', (x) => _asinh(_inverted(x)), legacy: false),
  fn('sinc', 'Trigonometry', 'sinc(x)', 'sin(x)/x with x in radians.', 'sinc(pi/2)', '0.636619772367581',
      _real((x) => x == 0 ? 1 : math.sin(x) / x), maps: true),
  _toAngle('radians', 'rad', 'radians', 'radians(180°)', '3.14159265359 rad'),
  _toAngle('degrees', '°', 'degrees', 'degrees(pi/4)', '45°'),
  _toAngle('gradians', 'grad', 'gradians', 'gradians(90°)', '100 grad'),
  _toAngle('turns', 'turn', 'turns', 'turns(180°)', '0.5 turn'),
  fn('radtodef', 'Trigonometry', 'radtodef(x)', 'Radians to the current angle unit.', 'radtodef(1)', '1',
      (env, a) => _angle(env, asNum(a[0])), trig: true),
  fn('deftorad', 'Trigonometry', 'deftorad(x)', 'Current angle unit to radians.', 'deftorad(1)', '1',
      (env, a) => plain(env.angleInRadians(asQuantity(a[0]))), trig: true),
];

// --- Complex numbers and parts of a value ---

ShownValue _complexForm(CalcEnv env, CalcValue v, String form) =>
    ShownValue(v, formatPolar(asNum(v), form, env.angleMode));

String formatPolar(Num z, String form, CalcAngleMode mode) {
  final r = formatDouble(z.magnitude, 12);
  final radians = math.atan2(z.im, z.re);
  if (form.startsWith('exp')) return '$r × e^(${formatDouble(radians, 12)}i)';
  final angle = switch (mode) {
    CalcAngleMode.radians => formatDouble(radians, 12),
    CalcAngleMode.degrees => '${formatDouble(radians * 180 / math.pi, 12)}°',
    CalcAngleMode.gradians => '${formatDouble(radians * 200 / math.pi, 12)} grad',
  };
  return switch (form) {
    'polar' => '$r × (cos($angle) + i × sin($angle))',
    'cis' => '$r cis($angle)',
    _ => '$r∠$angle',
  };
}

final List<CalcFunction> _complexParts = [
  fn('abs', 'Numbers', 'abs(x)', 'Absolute value or modulus; the length of a list of numbers is norm().', 'abs(-5 km)', '5 km',
      (env, a) => _keep(a[0], (n) => n.isReal ? (n.re < 0 ? -n : n) : Num.real(n.magnitude)), legacy: true, maps: true),
  fn('sgn|sign', 'Numbers', 'sgn(x[, at_zero])', 'Sign: −1, 0 or 1 (z/|z| for complex z).', 'sgn(-5)', '-1', (env, a) {
    final n = asQuantity(a[0]).n;
    if (n.isZero) return a.length > 1 ? a[1] : Quantity.int(0);
    if (n.isReal) return Quantity.int(n.re < 0 ? -1 : 1);
    return plain(n / Num.real(n.magnitude));
  }, maps: true),
  fn('neg', 'Numbers', 'neg(x)', 'The value with the opposite sign.', 'neg(5)', '-5', (env, a) => _keep(a[0], (n) => -n), maps: true),
  fn('re|real', 'Complex numbers', 're(z)', 'Real part.', 're(3 + 4i)', '3', (env, a) => _keep(a[0], (n) => n.isReal ? n : Num.real(n.re)), maps: true),
  fn('im|imag', 'Complex numbers', 'im(z)', 'Imaginary part.', 'im(3 + 4i)', '4', (env, a) => _keep(a[0], (n) => Num.real(n.im)), maps: true),
  fn('arg|phase', 'Complex numbers', 'arg(z)', 'Phase angle.', 'arg(1 + i) to °', '45°', (env, a) {
    final z = asNum(a[0]);
    return _angle(env, Num.real(math.atan2(z.im, z.re)));
  }, trig: true, maps: true),
  fn('conj', 'Complex numbers', 'conj(z)', 'Complex conjugate.', 'conj(3 + 4i)', '3 - 4i',
      (env, a) => _keep(a[0], (n) => n.isReal ? n : Num.complex(n.re, -n.im)), maps: true),
  fn('cis', 'Complex numbers', 'cis(x)', 'cos x + i·sin x.', 'cis(180°)', '-1', (env, a) {
    final c = _cosine(env, a[0]), s = _sine(env, a[0]);
    return plain(c + s * Num.complex(0, 1));
  }, trig: true),
  fn('rectform', 'Complex numbers', 'rectform(z)', 'Show as a + bi.', 'rectform(2∠90°)', '2i', (env, a) => a[0]),
  fn('trigform', 'Complex numbers', 'trigform(z)', 'Show as r(cos φ + i sin φ).', 'trigform(2i)', '2 × (cos(1.57079632679) + i × sin(1.57079632679))',
      (env, a) => _complexForm(env, a[0], 'polar')),
  fn('expform', 'Complex numbers', 'expform(z)', 'Show as r·e^(iφ).', 'expform(2i)', '2 × e^(1.57079632679i)', (env, a) => _complexForm(env, a[0], 'exp')),
  fn('cisform', 'Complex numbers', 'cisform(z)', 'Show as r cis φ.', 'cisform(2i)', '2 cis(1.57079632679)', (env, a) => _complexForm(env, a[0], 'cis')),
  fn('phasorform', 'Complex numbers', 'phasorform(z)', 'Show as r∠φ.', 'phasorform(2i)', '2∠1.57079632679', (env, a) => _complexForm(env, a[0], 'angle')),
];

// --- Special functions ---

final List<CalcFunction> _specials = [
  fn('gamma|Γ', 'Special functions', 'gamma(x)', 'Gamma function.', 'gamma(4.5)', '11.6317283965674', (env, a) {
    final x = asNum(a[0]);
    if (x.isInteger && x.re > 0) return plain(_factorial(x - Num.one));
    return plain(x.isReal ? x.map(sf.gammaFn, (y) => sf.gammaFn(y) * sf.digamma(y)) : sf.gammaComplex(x));
  }, legacy: true, maps: true),
  fn('lngamma|lgamma', 'Special functions', 'lngamma(x)', 'Logarithm of |Γ(x)|.', 'lngamma(100)', '359.134205369575', _real(sf.lgamma), maps: true),
  fn('digamma|psi', 'Special functions', 'digamma(x)', 'Derivative of ln Γ(x).', 'digamma(1)', '-0.577215664901533', _real(sf.digamma), maps: true),
  fn('beta', 'Special functions', 'beta(a, b)', 'Beta function Γ(a)Γ(b)/Γ(a+b).', 'beta(2, 3)', '0.0833333333333333', (env, a) {
    final x = asReal(a[0]), y = asReal(a[1]);
    if (x > 0 && y > 0) return real(sf.betaFn(x, y));
    return real(sf.gammaFn(x) * sf.gammaFn(y) / sf.gammaFn(x + y));
  }, legacy: true),
  fn('erf', 'Special functions', 'erf(x)', 'Error function.', 'erf(1)', '0.842700792949715', _real(sf.erf), legacy: true, maps: true),
  fn('erfc', 'Special functions', 'erfc(x)', 'Complementary error function, accurate far into the tail.', 'erfc(5)', '1.53745979442803e-12', _real(sf.erfc), maps: true),
  fn('erfi', 'Special functions', 'erfi(x)', 'Imaginary error function.', 'erfi(1)', '1.65042575879754', _real(sf.erfi), maps: true),
  fn('erfinv', 'Special functions', 'erfinv(y)', 'Inverse error function.', 'erfinv(0.5)', '0.47693627620447', _real(sf.erfinv), maps: true),
  fn('zeta', 'Special functions', 'zeta(s[, a])', 'Riemann zeta, or Hurwitz zeta with a.', 'zeta(3)', '1.20205690315959',
      (env, a) => real(a.length > 1 ? sf.hurwitzZeta(asReal(a[0]), asReal(a[1])) : sf.zetaFn(asReal(a[0]))), legacy: true),
  fn('besselj', 'Special functions', 'besselj(n, x)', 'Bessel function of the first kind.', 'besselj(0, 1)', '0.765197686557967',
      (env, a) => real(sf.besselJ(asReal(a[0]), asReal(a[1]))), legacy: true),
  fn('bessely', 'Special functions', 'bessely(n, x)', 'Bessel function of the second kind.', 'bessely(0, 1)', '0.088256964215677',
      (env, a) => real(sf.besselY(asReal(a[0]), asReal(a[1]))), legacy: true),
  fn('airy', 'Special functions', 'airy(x)', 'Airy function Ai(x).', 'airy(0)', '0.355028053887817', _real(sf.airyAi), maps: true),
  fn('polylog|Li', 'Special functions', 'polylog(s, z)', 'Polylogarithm.', 'polylog(2, 1)', '1.64493406684823',
      (env, a) => plain(sf.polylog(asReal(a[0]), asNum(a[1])))),
  fn('Ei|expint', 'Special functions', 'Ei(x)', 'Exponential integral.', 'Ei(1)', '1.89511781635594', _real(sf.expIntegralEi), maps: true),
  fn('li|logint', 'Special functions', 'li(x)', 'Logarithmic integral.', 'li(1000)', '177.609657990152',
      _real((x) => x < 0 ? double.nan : (x == 0 ? 0 : sf.expIntegralEi(math.log(x)))), maps: true),
  fn('Si|sinint', 'Special functions', 'Si(x)', 'Sine integral.', 'Si(1)', '0.946083070367183', _real(sf.sinIntegral), maps: true),
  fn('Ci|cosint', 'Special functions', 'cosint(x)', 'Cosine integral.', 'cosint(1)', '0.337403922900968', _real(sf.cosIntegral), maps: true),
  fn('Shi|sinhint', 'Special functions', 'Shi(x)', 'Hyperbolic sine integral.', 'Shi(1)', '1.05725087537573', _real(sf.sinhIntegral), maps: true),
  fn('Chi|coshint', 'Special functions', 'Chi(x)', 'Hyperbolic cosine integral.', 'Chi(1)', '0.837866940980208', _real(sf.coshIntegral), maps: true),
  fn('fresnels', 'Special functions', 'fresnels(x)', 'Fresnel integral ∫sin(πt²/2).', 'fresnels(1)', '0.438259147390355', _real((x) => sf.fresnel(x).$2), maps: true),
  fn('fresnelc', 'Special functions', 'fresnelc(x)', 'Fresnel integral ∫cos(πt²/2).', 'fresnelc(1)', '0.779893400376823', _real((x) => sf.fresnel(x).$1), maps: true),
  fn('gammainc', 'Special functions', 'gammainc(a, x)', 'Lower incomplete gamma function.', 'gammainc(2, 1)', '0.264241117657115',
      (env, a) => real(sf.gammaP(asReal(a[0]), asReal(a[1])) * sf.gammaFn(asReal(a[0])))),
  fn('igamma', 'Special functions', 'igamma(a, x)', 'Upper incomplete gamma function.', 'igamma(2, 1)', '0.735758882342885',
      (env, a) => real(sf.upperGamma(asReal(a[0]), asReal(a[1])))),
  fn('betainc', 'Special functions', 'betainc(x, a, b)', 'Regularized incomplete beta function.', 'betainc(0.5, 2, 3)', '0.6875',
      (env, a) => real(sf.betaI(asReal(a[0]), asReal(a[1]), asReal(a[2])))),
  fn('betaincinv', 'Special functions', 'betaincinv(p, a, b)', 'Inverse of betainc.', 'betaincinv(0.6875, 2, 3)', '0.5',
      (env, a) => real(sf.quantile((x) => sf.betaI(x, asReal(a[1]), asReal(a[2])), asReal(a[0]), lo: 0, hi: 1))),
  fn('logit', 'Special functions', 'logit(p)', 'ln(p/(1 − p))', 'logit(0.75)', '1.09861228866811', _real((x) => math.log(x / (1 - x))), maps: true),
  fn('sigmoid', 'Special functions', 'sigmoid(x)', '1/(1 + e⁻ˣ)', 'sigmoid(0)', '0.5', _real((x) => 1 / (1 + math.exp(-x))), maps: true),
  fn('probit', 'Special functions', 'probit(p)', 'Standard normal quantile.', 'probit(0.975)', '1.95996398454005', _real(sf.normalQuantile), maps: true),
  fn('kronecker|kroneckerDelta', 'Special functions', 'kronecker(i[, j])', '1 when i = j, else 0.', 'kronecker(2, 2)', '1',
      (env, a) => Quantity.int(equalValues(a[0], a.length > 1 ? a[1] : Quantity.int(0)) ? 1 : 0)),
  fn('heaviside|θ', 'Special functions', 'heaviside(x)', 'Unit step; 1/2 at zero.', 'heaviside(3)', '1',
      (env, a) => plain(asQuantity(a[0]).n.isZero ? _half : (asQuantity(a[0]).n.real > 0 ? Num.one : Num.zero)), maps: true),
  fn('ramp', 'Special functions', 'ramp(x)', 'x for positive x, else 0.', 'ramp(-2)', '0', (env, a) => _keep(a[0], (n) => n.real > 0 ? n : Num.zero), maps: true),
  fn('rectangular', 'Special functions', 'rectangular(x)', '1 inside |x| < 1/2, 1/2 at the edge, else 0.', 'rectangular(0.2)', '1', (env, a) {
    final c = asReal(a[0]).abs().compareTo(0.5);
    return plain(c == 0 ? _half : (c < 0 ? Num.one : Num.zero));
  }, maps: true),
  fn('triangular', 'Special functions', 'triangular(x)', '1 − |x| inside |x| < 1, else 0.', 'triangular(0.25)', '0.75', (env, a) {
    final x = asNum(a[0]);
    final y = Num.one - (x.real < 0 ? -x : x);
    return plain(y.re > 0 ? y : Num.zero);
  }, maps: true),
];
