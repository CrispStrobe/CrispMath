// lib/utils/pasted_rows.dart
//
// Text with line breaks that comes into one row of the notepad: a pasted list,
// or Enter of a keyboard on the screen. Every line becomes a row.

final _table = RegExp(
    r'^\s*([^\t=:#/]*\p{L}[^\t=:#/]*?)\s*\t+\s*([-+−]?\s?[€$£¥]?\s?\d[\d.,  ]*\s?(?:[€$£¥%]|\p{L}{1,3})?)\s*$',
    unicode: true);

/// The rows for [text], or null if it stays in one: without a line break, in a
/// row that had some [before], and in a FlatZinc model.
List<String>? rowsOf(String text, {String before = ''}) {
  final all = text.replaceAll(RegExp(r'\r\n?'), '\n');
  if (!all.contains('\n') ||
      before.contains('\n') ||
      all.trimLeft().startsWith('fzn:')) {
    return null;
  }
  // A matrix over several lines is one row.
  var rows = <String>[], depth = 0, start = 0;
  for (var i = 0; i < all.length; i++) {
    final c = all[i];
    if ('([{'.contains(c)) depth++;
    if (')]}'.contains(c) && depth > 0) depth--;
    if (c == '\n' && depth == 0) {
      rows.add(all.substring(start, i));
      start = i + 1;
    }
  }
  rows.add(all.substring(start));
  if (depth != 0) rows = all.split('\n');
  rows = [
    for (final row in rows) _row(row.replaceAll(RegExp(r'\s*\n\s*'), ' ')),
  ];
  // The line break at the end of a pasted list starts no row; that of Enter
  // does.
  if (rows.length > 2) {
    while (rows.length > 1 && rows.last.isEmpty) {
      rows.removeLast();
    }
  }
  return rows;
}

/// `Rent: 950` for two cells of a spreadsheet, and no bullet.
String _row(String text) {
  final row = text.replaceFirst(RegExp(r'^\s*•\s*'), '').trimRight();
  final cells = _table.firstMatch(row);
  return cells == null ? row : '${cells[1]!.trim()}: ${cells[2]!.trim()}';
}

final _amount = RegExp(
    r'^[-+−]?\s?[€$£¥]?\s?\d[\d.,]*\s?(?:[€$£¥%]|[A-Za-z°²³/]{1,6})?$');

/// [text] for a field of one line. A column of numbers is a sum, definitions
/// are apart by semicolons, and all else goes on after a space. Left alone, the
/// field would drop the line breaks and make 1215 of 12 and 15.
String asOneLine(String text) {
  final rows = [
    for (final row in rowsOf(text) ?? [text])
      if (row.trim().isNotEmpty) row.trim(),
  ];
  if (rows.length < 2) return rows.join();
  if (rows.every(_amount.hasMatch)) {
    return [
      for (final (i, row) in rows.indexed)
        i == 0
            ? row
            : row.startsWith(RegExp('[-−]'))
                ? '- ${row.substring(1).trim()}'
                : '+ ${row.replaceFirst('+', '').trim()}',
    ].join(' ');
  }
  final defines = rows
      .take(rows.length - 1)
      .every((row) => RegExp(r'^[^=<>]+=[^=<>]+$').hasMatch(row));
  return rows.join(defines ? '; ' : ' ');
}
