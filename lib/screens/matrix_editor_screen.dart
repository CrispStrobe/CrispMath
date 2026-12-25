// lib/screens/matrix_editor_screen.dart
//
// A matrix to fill in cell by cell. It goes into the calculator as it is, or
// inside a function such as `det`.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/math_key_row.dart';
import '../localization/app_localizations.dart';

/// The cells of `[1, 2; 3, 4]`, or null if [text] is no such matrix.
List<List<String>>? parseMatrixText(String text) {
  final body = text.trim();
  if (body.length < 3 || !body.startsWith('[') || !body.endsWith(']')) {
    return null;
  }
  final rows = <List<String>>[[]];
  var depth = 0, from = 1;
  for (var i = 1; i < body.length; i++) {
    final c = body[i];
    if (depth == 0 && (c == ',' || c == ';' || i == body.length - 1)) {
      rows.last.add(body.substring(from, i).trim());
      from = i + 1;
      if (c == ';') rows.add([]);
    } else if (c == '(') {
      depth++;
    } else if (c == ')') {
      depth--;
    } else if (c == '[' || c == ']') {
      return null;
    }
  }
  final width = rows.first.length;
  if (depth != 0 ||
      rows.length > MatrixEditorScreen.maxSize ||
      width > MatrixEditorScreen.maxSize ||
      rows.any((r) => r.length != width || r.any((c) => c.isEmpty))) {
    return null;
  }
  return rows;
}

/// The cells of a table that was copied, one row per line: `1 2` over `3 4`.
List<List<String>>? parseMatrixTable(String text) {
  final whole = parseMatrixText(text);
  if (whole != null) return whole;
  final lines = text.trim().split(RegExp(r'\r?\n|;'));
  final gap = text.contains('\t')
      ? RegExp(r'\t')
      // `1,5 2` has decimal commas, `1,2` two cells.
      : RegExp(r',?\s').hasMatch(text.trim().replaceAll(RegExp(r'\n'), ''))
          ? RegExp(r',?\s+')
          : RegExp(',');
  final rows = [for (final l in lines) l.trim().split(gap)];
  final width = rows.first.length;
  if (rows.length * width < 2 ||
      rows.length > MatrixEditorScreen.maxSize ||
      width > MatrixEditorScreen.maxSize ||
      rows.any((r) => r.length != width)) {
    return null;
  }
  return [
    for (final r in rows) [for (final c in r) c.trim()]
  ];
}

class MatrixEditorScreen extends StatefulWidget {
  static const maxSize = 8;

  /// The cells to begin with.
  final List<List<String>>? initial;
  const MatrixEditorScreen({super.key, this.initial});

  @override
  State<MatrixEditorScreen> createState() => _MatrixEditorScreenState();
}

class _MatrixEditorScreenState extends State<MatrixEditorScreen> {
  static const _max = MatrixEditorScreen.maxSize;
  late int _rows = widget.initial?.length ?? 2;
  late int _cols = widget.initial?.first.length ?? 2;

  // All cells there can be, so that a smaller matrix made larger again still
  // has its numbers.
  final _texts = List.generate(
      _max, (_) => List.generate(_max, (_) => TextEditingController()));
  late final _focus = List.generate(
      _max,
      (r) => List.generate(
          _max, (c) => FocusNode(onKeyEvent: (_, event) => _key(event, r, c))));

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) _fill(widget.initial!, 0, 0);
  }

  @override
  void dispose() {
    for (final row in _texts) {
      for (final c in row) {
        c.dispose();
      }
    }
    for (final row in _focus) {
      for (final f in row) {
        f.dispose();
      }
    }
    super.dispose();
  }

  void _fill(List<List<String>> cells, int row, int col) {
    for (var r = 0; r < cells.length && row + r < _max; r++) {
      for (var c = 0; c < cells[r].length && col + c < _max; c++) {
        _texts[row + r][col + c].text = cells[r][c];
      }
    }
    _rows = (row + cells.length).clamp(_rows, _max);
    _cols = (col + cells.first.length).clamp(_cols, _max);
  }

  void _go(int row, int col) {
    _focus[row][col].requestFocus();
    final text = _texts[row][col];
    text.selection =
        TextSelection(baseOffset: 0, extentOffset: text.text.length);
  }

  /// Return: the next cell, and after the last one the matrix is done.
  void _next(int row, int col) {
    if (col + 1 < _cols) {
      _go(row, col + 1);
    } else if (row + 1 < _rows) {
      _go(row + 1, 0);
    } else {
      _insert();
    }
  }

  KeyEventResult _key(KeyEvent event, int row, int col) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final text = _texts[row][col];
    final at = text.selection;
    final atStart = !at.isValid || at.end == 0;
    final atEnd = !at.isValid || at.start == text.text.length;
    final key = event.logicalKey;
    final (int, int)? to = switch (key) {
      LogicalKeyboardKey.arrowUp => (row - 1, col),
      LogicalKeyboardKey.arrowDown => (row + 1, col),
      LogicalKeyboardKey.arrowLeft when atStart => (row, col - 1),
      LogicalKeyboardKey.arrowRight when atEnd => (row, col + 1),
      _ => null,
    };
    if (to == null || HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    if (to.$1 >= 0 && to.$1 < _rows && to.$2 >= 0 && to.$2 < _cols) {
      _go(to.$1, to.$2);
    }
    return KeyEventResult.handled;
  }

  /// A table pasted into a cell fills the cells from there on.
  void _changed(String text, int row, int col) {
    if (!RegExp(r'[\n\t;]').hasMatch(text)) return;
    final cells = parseMatrixTable(text);
    setState(() {
      if (cells == null) {
        _texts[row][col].text = text.replaceAll(RegExp(r'[\n\t;]+'), ' ');
      } else {
        _fill(cells, row, col);
      }
    });
  }

  String get _matrix {
    String cell(String text) {
      final value = text.trim();
      if (value.isEmpty) return '0';
      // A comma between cells is no decimal comma.
      return value.contains('(')
          ? value
          : value.replaceAll(RegExp(r'(?<=\d),(?=\d)'), '.');
    }

    return '[${[
      for (var r = 0; r < _rows; r++)
        [for (var c = 0; c < _cols; c++) cell(_texts[r][c].text)].join(', ')
    ].join('; ')}]';
  }

  void _insert([String? function]) => Navigator.of(context)
      .pop(function == null ? _matrix : '$function($_matrix)');

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final square = _rows == _cols;
    return Scaffold(
      appBar: AppBar(title: Text(t.matrixEdTitle)),
      body: MathKeys(child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 32,
                      runSpacing: 4,
                      children: [
                        _size(t.matrixEdRows, _rows, t.matrixEdFewerRows,
                            t.matrixEdMoreRows, (n) => _rows = n),
                        _size(t.matrixEdColumns, _cols, t.matrixEdFewerColumns,
                            t.matrixEdMoreColumns, (n) => _cols = n),
                      ],
                    ),
                    const SizedBox(height: 24),
                    _grid(constraints.maxWidth.clamp(0, 720) - 32, scheme),
                    const SizedBox(height: 32),
                    FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size(220, 48)),
                      onPressed: _insert,
                      child: Text(t.matrixEdInsert),
                    ),
                    const SizedBox(height: 24),
                    Text(t.matrixEdInsertAs,
                        style: TextStyle(color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final (function, name, needsSquare) in [
                          ('det', t.matrixEdDeterminant, true),
                          ('inv', t.matrixEdInverse, true),
                          ('transpose', t.matrixEdTranspose, false),
                          ('rref', t.matrixEdRowReduced, false),
                          ('eigenvalues', t.matrixEdEigenvalues, true),
                          ('eigenvectors', t.matrixEdEigenvectors, true),
                        ])
                          ActionChip(
                            label: Text(name),
                            tooltip: needsSquare && !square
                                ? t.matrixEdNeedsSquare
                                : '$function(…)',
                            onPressed: needsSquare && !square
                                ? null
                                : () => _insert(function),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      )),
    );
  }

  Widget _size(String label, int value, String fewer, String more,
          void Function(int) set) =>
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 4),
          IconButton(
            tooltip: fewer,
            icon: const Icon(Icons.remove, size: 20),
            onPressed: value > 1 ? () => setState(() => set(value - 1)) : null,
          ),
          SizedBox(
            width: 24,
            child: Text('$value',
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          IconButton(
            tooltip: more,
            icon: const Icon(Icons.add, size: 20),
            onPressed:
                value < _max ? () => setState(() => set(value + 1)) : null,
          ),
        ],
      );

  Widget _grid(double room, ColorScheme scheme) {
    const gap = 8.0, bracket = 14.0;
    final width =
        ((room - 2 * bracket - gap * (_cols - 1)) / _cols).clamp(56.0, 96.0);
    final side = BorderSide(color: scheme.onSurfaceVariant, width: 2);
    Widget edge({required bool left}) => Container(
          width: 8,
          decoration: BoxDecoration(
              border: Border(
                  top: side,
                  bottom: side,
                  left: left ? side : BorderSide.none,
                  right: left ? BorderSide.none : side)),
        );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            edge(left: true),
            const SizedBox(width: bracket - 8),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: FocusTraversalGroup(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var r = 0; r < _rows; r++) ...[
                      if (r > 0) const SizedBox(height: gap),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var c = 0; c < _cols; c++) ...[
                            if (c > 0) const SizedBox(width: gap),
                            _cell(r, c, width, scheme),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: bracket - 8),
            edge(left: false),
          ],
        ),
      ),
    );
  }

  Widget _cell(int row, int col, double width, ColorScheme scheme) => SizedBox(
        width: width,
        height: 48,
        child: Semantics(
          label: AppLocalizations.of(context).matrixEdCell(row + 1, col + 1),
          child: TextField(
            key: ValueKey('cell-$row-$col'),
            controller: _texts[row][col],
            focusNode: _focus[row][col],
            autofocus: row == 0 && col == 0,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: const TextInputType.numberWithOptions(
                decimal: true, signed: true),
            // Otherwise the line breaks of a pasted table are lost.
            maxLines: null,
            expands: true,
            textAlign: TextAlign.center,
            textAlignVertical: TextAlignVertical.center,
            textInputAction: row == _rows - 1 && col == _cols - 1
                ? TextInputAction.done
                : TextInputAction.next,
            inputFormatters: [_ReturnKey(() => _next(row, col))],
            onChanged: (text) => _changed(text, row, col),
            onEditingComplete: () => _next(row, col),
            style: const TextStyle(fontSize: 18),
            decoration: InputDecoration(
              hintText: '0',
              hintStyle: TextStyle(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.6)),
              filled: true,
              fillColor: scheme.surfaceContainer,
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: scheme.primary, width: 2)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            ),
          ),
        ),
      );
}

/// Return in a field of several lines types a line break. Here it goes on.
class _ReturnKey extends TextInputFormatter {
  _ReturnKey(this.pressed);
  final VoidCallback pressed;

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue before, TextEditingValue after) {
    final at = before.selection;
    if (at.isValid &&
        after.text ==
            before.text.replaceRange(at.start, at.end, '\n')) {
      WidgetsBinding.instance.addPostFrameCallback((_) => pressed());
      return before;
    }
    return after;
  }
}
