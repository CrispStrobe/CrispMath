// lib/utils/brackets.dart
//
// Brackets that are missing at the end of an expression.

const Map<String, String> closingBrackets = {'(': ')', '[': ']'};

/// The brackets [text] leaves open, innermost first, as the closing ones to
/// add. Null if a closing bracket fits none that is open: `[0, 1)`.
String? missingBrackets(String text) {
  final open = <String>[];
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (closingBrackets.containsKey(c)) {
      open.add(closingBrackets[c]!);
    } else if (c == ')' || c == ']') {
      if (open.isEmpty || open.removeLast() != c) return null;
    }
  }
  return open.reversed.join();
}

/// `(2+3` as `(2+3)`. Anything else that is wrong with the brackets stays.
String closeBrackets(String text) {
  final missing = missingBrackets(text);
  if (missing == null || missing.isEmpty) return text;
  // An open brace or quotation mark ends somewhere else than at the end.
  if ('{'.allMatches(text).length != '}'.allMatches(text).length ||
      text.contains('"')) {
    return text;
  }
  return '${text.trimRight()}$missing';
}

final _plainOpen = RegExp(
    r'(?:^|[-+*/^(=\s·×÷−]|\b(?:sqrt|cbrt|abs|exp|ln|log|a?(?:sin|cos|tan)h?))\($');

/// Like [closeBrackets], for a line that has no Enter and may still be typed:
/// `12 * (3 + 4` and `sqrt(16`, but not `max(3`, which may go on.
String closePlainBrackets(String text) {
  final missing = missingBrackets(text);
  if (missing == null || missing.isEmpty || missing.contains(']')) return text;
  if (!RegExp(r'[\w)\]%°²³€$£]\s*$').hasMatch(text)) return text;
  final open = <int>[];
  for (var i = 0; i < text.length; i++) {
    if (text[i] == '(' || text[i] == '[') open.add(i);
    if (text[i] == ')' || text[i] == ']') open.removeLast();
  }
  if (!open.every((at) => _plainOpen.hasMatch(text.substring(0, at + 1)))) return text;
  return closeBrackets(text);
}
