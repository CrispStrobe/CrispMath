import '../engine/exact_constant.dart';

/// Both worksheet and calculator forms, with nested commas kept in arguments.
/// Returns [expression, variable] or [expression, variable, lower, upper].
List<String>? parseIntegralArguments(String source) {
  final call = source.trim();
  if (!call.startsWith('integrate(') || !call.endsWith(')')) return null;
  var args = _split(call.substring(10, call.length - 1));
  if (args == null) return null;
  if (args.length == 2 && args[1].startsWith('(') && args[1].endsWith(')')) {
    final bounds = _split(args[1].substring(1, args[1].length - 1));
    if (bounds == null || bounds.length != 3) return null;
    args = [args[0], ...bounds];
  }
  if (args.length != 2 && args.length != 4) return null;
  if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(args[1])) return null;
  return args;
}

/// A limit binds its variable in the expression, with an unbound approach point.
/// Nested argument commas are retained; malformed declarations decline.
List<String>? parseLimitArguments(String source) {
  final call = source.trim();
  if (!call.startsWith('limit(') || !call.endsWith(')')) return null;
  final args = _split(call.substring(6, call.length - 1));
  if (args == null || args.length != 3 ||
      !RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(args[1])) {
    return null;
  }
  return args;
}

/// Explicit solve variable owns its equation scope; coefficients stay free.
/// Returns the zero-form equation and a single validated declaration.
/// One-argument variable inference belongs to the caller, not this binder.
List<String>? parseSolveArguments(String source) {
  final call = source.trim();
  if (!call.startsWith('solve(') || !call.endsWith(')')) return null;
  final args = _split(call.substring(6, call.length - 1));
  if (args == null || args.length != 2 ||
      !RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(args[1])) {
    return null;
  }
  if (args[0].contains('=')) {
    final sides = args[0].split('=');
    if (sides.length != 2 || sides.any((side) => side.trim().isEmpty)) {
      return null;
    }
    return ['(${sides[0].trim()})-(${sides[1].trim()})', args[1]];
  }
  return args;
}

/// Differentiation retains its formal variable in symbolic output, but the
/// explicit declaration must never be replaced by a worksheet scalar.
List<String>? parseDifferentiationArguments(String source) {
  final call = source.trim();
  final prefix = call.startsWith('diff(')
      ? 'diff('
      : call.startsWith('d/dx(')
          ? 'd/dx('
          : null;
  if (prefix == null || !call.endsWith(')')) return null;
  final args = _split(call.substring(prefix.length, call.length - 1));
  if (args == null || args.length < 2 || args.length > 3 ||
      !RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(args[1]) ||
      // `diff(f, x, 2)` is the second derivative.
      args.length == 3 && !RegExp(r'^(?:[1-9]|1\d|20)$').hasMatch(args[2])) {
    return null;
  }
  return args;
}

/// Explicit Taylor calls bind their output variable only in the expression and
/// declaration. Center and order remain ordinary, reactive worksheet values.
/// The four arguments deliberately mirror the engine's explicit operation.
List<String>? parseSeriesArguments(String source) {
  final call = source.trim();
  final prefix = call.startsWith('series(')
      ? 'series('
      : call.startsWith('taylor(')
          ? 'taylor('
          : null;
  if (prefix == null || !call.endsWith(')')) return null;
  final args = _split(call.substring(prefix.length, call.length - 1));
  if (args == null || args.length != 4 ||
      !RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(args[1])) {
    return null;
  }
  return args;
}

/// An order must be a bounded exact integer, including parenthesized scope
/// replacements; invalid values must never silently fall back to six terms.
int? parseSeriesOrder(String source) {
  final exact = ExactConstantEvaluator.evaluate(source);
  final order = exact == null ? null : int.tryParse(exact);
  return order != null && order >= 1 && order <= 64 ? order : null;
}

List<String>? _split(String body) {
  final stack = <String>[];
  final args = <String>[];
  var start = 0;
  const pairs = {')': '(', ']': '[', '}': '{'};
  for (var i = 0; i < body.length; i++) {
    final ch = body[i];
    if ('([{'.contains(ch)) {
      stack.add(ch);
    } else if (pairs.containsKey(ch)) {
      if (stack.isEmpty || stack.removeLast() != pairs[ch]) return null;
    } else if (ch == ',' && stack.isEmpty) {
      args.add(body.substring(start, i).trim());
      start = i + 1;
    }
  }
  if (stack.isNotEmpty) return null;
  args.add(body.substring(start).trim());
  return args.any((a) => a.isEmpty) ? null : args;
}
