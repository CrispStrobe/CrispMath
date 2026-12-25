// lib/utils/logarithms.dart
//
// `log(x)` is the logarithm to base 10 for the person who types it, as on
// other calculators and in this app's reference. The algebra library and the
// engine around it mean the natural logarithm by that name. So text from a
// person passes through [readLogarithms] on its way to the engine, and results
// write the natural logarithm as `ln`.

// Not within a name such as `mylog` or `a2log`, but `2log(x)` is a product.
const _start = r'(?<![A-Za-z_\\])(?<![A-Za-z_]\d+)';
final _log = RegExp('${_start}log\\s*\\(');

/// `log(x)` as `log10(x)`. `log(x, b)` keeps its base, and doing this twice
/// changes nothing.
String readLogarithms(String source) {
  if (!source.contains('log')) return source;
  final out = StringBuffer();
  var from = 0;
  for (final m in _log.allMatches(source)) {
    if (_hasBase(source, m.end)) continue;
    out
      ..write(source.substring(from, m.start))
      ..write('log10(');
    from = m.end;
  }
  return from == 0 ? source : '$out${source.substring(from)}';
}

/// Whether the call whose arguments begin at [start] has more than one.
bool _hasBase(String source, int start) {
  var depth = 1;
  for (var i = start; i < source.length; i++) {
    final c = source[i];
    if ('([{'.contains(c)) depth++;
    if (')]}'.contains(c) && --depth == 0) return false;
    if (depth == 1 && (c == ',' || c == ';')) return true;
  }
  return false;
}

/// `log10(u)`, `log2(u)` and `log(u, b)` as quotients of `ln`, for the parts
/// of the app that know only that one.
String naturalLogarithms(String source) {
  final m = RegExp('$_start(log10|log2|lg|log)\\s*\\(').allMatches(source);
  for (final call in m) {
    final base = _hasBase(source, call.end);
    if (call[1] == 'log' && !base) continue;
    var depth = 1, comma = -1, i = call.end;
    for (; i < source.length; i++) {
      final c = source[i];
      if ('([{'.contains(c)) depth++;
      if (')]}'.contains(c) && --depth == 0) break;
      if (depth == 1 && (c == ',' || c == ';')) comma = i;
    }
    if (i >= source.length || base && call[1] != 'log') return source;
    final u = source.substring(call.end, base ? comma : i).trim();
    final b = base
        ? source.substring(comma + 1, i).trim()
        : call[1] == 'log2'
            ? '2'
            : '10';
    return naturalLogarithms('${source.substring(0, call.start)}'
        '(ln($u)/ln($b))${source.substring(i + 1)}');
  }
  return source;
}
