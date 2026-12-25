// lib/utils/postfix_notation.dart
//
// `3 4 + 5 *` as on an HP calculator, rewritten as `(3 + 4) * 5`. Such a line
// ends with its operator, so it can mean nothing else and needs no setting.

const _binary = {
  '+': '+', '-': '-', '*': '*', '/': '/', '^': '^', '−': '-', '×': '*', //
  '÷': '/', '·': '*', '⋅': '*', r'\cdot': '*', r'\times': '*', '**': '^',
};
const _unary = {
  'sin', 'cos', 'tan', 'asin', 'acos', 'atan', 'sinh', 'cosh', 'tanh', //
  'sqrt', 'cbrt', 'ln', 'log', 'log2', 'log10', 'exp', 'abs', '√', '!',
};
final _token = RegExp(
    r'^(?:[-−]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?|π|[A-Za-z]\w*)$');

/// Null unless every word of [source] fits into one calculation. [names] are
/// words besides pi and e that have a value.
String? readPostfix(String source, {Set<String> names = const {}}) {
  final words = source.trim().split(RegExp(r'\s+'));
  final last = words.last;
  if (words.length < 2 ||
      words.length > 200 ||
      !(_binary.containsKey(last) || _unary.contains(last)) ||
      // `5 !` and `2 sqrt` fit here, `sin sqrt` does not.
      !_token.hasMatch(words.first)) {
    return null;
  }
  // The text and how tightly it holds together: 1 for sums, 4 for a number.
  final stack = <(String, int)>[];
  for (final word in words) {
    if (_binary[word] case final sign?) {
      if (stack.length < 2) return null;
      final (right, r) = stack.removeLast();
      final (left, l) = stack.removeLast();
      final own = switch (sign) { '+' || '-' => 1, '^' => 3, _ => 2 };
      final a = l < own || own == 3 && l < 4 ? '($left)' : left;
      // The right side of `-`, `/` and `^` keeps its brackets.
      final b = r < own || r == own && sign != '+' || right.startsWith('-')
          ? '($right)'
          : right;
      stack.add((sign == '^' ? '$a^$b' : '$a $sign $b', own));
    } else if (_unary.contains(word)) {
      if (stack.isEmpty) return null;
      final (x, tight) = stack.removeLast();
      stack.add(word == '!'
          ? (tight < 4 ? '($x)!' : '$x!', 3)
          : ('${word == '√' ? 'sqrt' : word}($x)', 4));
    } else if (_token.hasMatch(word) &&
        (RegExp(r'\d|π').hasMatch(word) ||
            const {'pi', 'e', 'x', 'Ans', 'ans'}.contains(word) ||
            names.contains(word))) {
      stack.add((word, word.startsWith(RegExp('[-−]')) ? 1 : 4));
    } else {
      return null;
    }
  }
  return stack.length == 1 ? stack.single.$1 : null;
}
