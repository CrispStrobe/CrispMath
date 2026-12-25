// lib/utils/number_list.dart
//
// Lists of numbers as people type and paste them: with commas, semicolons,
// spaces, tabs or line breaks between them, in brackets, and with a decimal
// comma. What cannot be read as a number is reported, never dropped silently.

import 'number_separators.dart';

/// The numbers of a list, and the pieces of it that are not numbers.
typedef NumberList = ({List<double> values, List<String> skipped});

final RegExp _brackets = RegExp(r'[\[\]{}()]');
final RegExp _digitComma = RegExp(r'^[+-]?\d*,\d+(?:[eE][+-]?\d+)?$');

/// Reads [text] as a list of numbers.
///
/// A comma separates the numbers, unless semicolons do (`1,5; 2,5`), or unless
/// [decimalComma] is set and the numbers are kept apart by spaces or lines
/// (`1,5 2,5`).
NumberList parseNumberList(String text, {bool decimalComma = false}) {
  final plain = text.replaceAll(_brackets, ' ').replaceAll('−', '-').trim();
  if (plain.isEmpty) return (values: const [], skipped: const []);
  final semicolons = plain.contains(';');
  final pieces = _split(plain, semicolons ? r'[\s;]+' : r'\s+');
  final commaInNumber = (semicolons || (decimalComma && pieces.length > 1)) &&
      pieces.any((p) => p.contains(',')) &&
      pieces.every((p) => !p.contains(',') || _digitComma.hasMatch(p));
  final values = <double>[];
  final skipped = <String>[];
  for (final piece in commaInNumber ? pieces : _split(plain, r'[\s,;]+')) {
    final value =
        double.tryParse(commaInNumber ? piece.replaceAll(',', '.') : piece);
    if (value == null) {
      skipped.add(piece);
    } else {
      values.add(value);
    }
  }
  return (values: values, skipped: skipped);
}

List<String> _split(String text, String separator) => [
      for (final piece in text.split(RegExp(separator)))
        if (piece.isNotEmpty) piece
    ];

/// Reads [text] as one number: `0.05`, `0,05` or `1,234.5`. Null when it is
/// not a number, or when it can be read in two ways.
double? parseNumber(String text) {
  final trimmed = text.trim().replaceAll('−', '-');
  final direct = double.tryParse(trimmed);
  if (direct != null) return direct;
  final read = readNumbers(trimmed);
  if (read.problem != null) return null;
  return double.tryParse(read.text.replaceAll(',', '.'));
}

/// Reads two spreadsheet columns, which are pasted with a tab between them.
/// A line of headings is left out. Null when [text] is anything else.
({String x, String y})? splitColumns(String text) {
  if (!text.contains('\t')) return null;
  final rows = [
    for (final line in text.split(RegExp(r'\r?\n')))
      if (line.trim().isNotEmpty) line.split('\t')
  ];
  if (rows.isEmpty || rows.any((r) => r.length != 2)) return null;
  bool numeric(List<String> r) => r.every((c) => parseNumber(c) != null);
  if (!numeric(rows.first)) rows.removeAt(0);
  if (rows.length < 2 || !rows.every(numeric)) return null;
  String column(int i) => rows.map((r) => _plain(r[i])).join(', ');
  return (x: column(0), y: column(1));
}

String _plain(String cell) {
  final text = cell.trim();
  if (double.tryParse(text) != null) return text;
  final value = parseNumber(text)!;
  return value == value.roundToDouble() && value.abs() < 1e15
      ? value.toStringAsFixed(0)
      : '$value';
}
