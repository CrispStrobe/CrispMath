// lib/widgets/sudoku_grid.dart
//
// Tappable Sudoku grid widget. Renders an N×N grid with bold
// borders around the layout's boxes (e.g. 3×3 sub-grids for 9×9,
// 2×2 for 4×4). Each cell shows its digit value (or empty) and
// can be tapped to fire a callback so the parent can drive
// digit entry.
//
// Three visual states per cell:
//   * **clue**: original puzzle value, slightly emphasized.
//   * **filled**: value placed by the user or the solver, normal weight.
//   * **highlight**: just-changed by the solver (visualizer mode),
//     briefly tinted via the [highlightIndex] prop.
//
// Pure layout — no solver or AppState coupling. Parent passes
// down the cells list and gets back tap events.

import 'package:flutter/material.dart';

import '../engine/sudoku.dart';

class SudokuGrid extends StatelessWidget {
  final SudokuLayout layout;
  final List<int> cells;
  final Set<int> clueIndexes;
  final int? selectedIndex;
  final int? highlightIndex;
  final ValueChanged<int>? onTapCell;

  /// Round 87: drag-and-drop digit entry. Fires `(cellIndex,
  /// digit)` when the user drops a [Draggable<int>] on a cell.
  /// Digit 0 means "clear the cell"; 1..side fills it. Null = no
  /// drop handler (e.g. during visualizer playback).
  final void Function(int cellIndex, int? digit)? onDropDigit;

  /// Round 88: cells participating in a constraint violation —
  /// rendered with a soft red wash. Computed by the screen via
  /// [SudokuSolver.computeConflicts] after every edit. Empty when
  /// no conflicts or when the visualizer is replaying a trace.
  final Set<int>? conflictIndexes;

  /// V3: optional per-cell candidate sets. When non-null, each
  /// empty cell renders a sub-grid of candidate digits (pencil
  /// marks) in light/dim color. List length must equal `side²`;
  /// clue cells' entries are ignored.
  final List<Set<int>>? candidates;

  /// Killer-Sudoku-only: cages to render as inset borders + per-
  /// cage sum labels in the top-left corner of each anchor cell.
  /// Null for regular / Sudoku-X puzzles. Cell→cage mapping is
  /// computed internally.
  final List<KillerCage>? cages;

  /// Cells of the unit the current solver step reasons about (for
  /// example the box where a hidden single was found), tinted softly.
  final Set<int>? unitIndexes;

  /// Cells the current solver step reasons from (a naked pair, the
  /// places of a locked digit, a cage), outlined in the secondary color.
  final Set<int>? focusIndexes;

  /// Candidates the current solver step removed, drawn crossed out in
  /// the error color next to the remaining pencil marks.
  final List<Set<int>>? struckCandidates;

  const SudokuGrid({
    super.key,
    required this.layout,
    required this.cells,
    required this.clueIndexes,
    this.selectedIndex,
    this.highlightIndex,
    this.onTapCell,
    this.onDropDigit,
    this.candidates,
    this.cages,
    this.conflictIndexes,
    this.unitIndexes,
    this.focusIndexes,
    this.struckCandidates,
  });

  /// Maps each cell index to its cage index, or -1 if uncaged.
  /// Returns null when `cages` itself is null.
  List<int>? _cellToCage() {
    if (cages == null) return null;
    final out = List<int>.filled(layout.side * layout.side, -1);
    for (var i = 0; i < cages!.length; i++) {
      for (final idx in cages![i].cellIndexes) {
        out[idx] = i;
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cellToCage = _cellToCage();
    // In the middle of its place, which may force another shape.
    return Center(
        child: AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest.shortestSide;
          final cellSize = size / layout.side;
          // The lines are drawn once over all cells: borders of the cells
          // would meet at the crossings with different widths.
          final grid = CustomPaint(
            foregroundPainter: _LinePainter(layout, scheme.onSurface),
            child: Column(
              children: [
                for (var r = 0; r < layout.side; r++)
                  Expanded(
                    child: Row(
                      children: [
                        for (var c = 0; c < layout.side; c++)
                          Expanded(
                            child: _Cell(
                              row: r,
                              col: c,
                              layout: layout,
                              value: cells[r * layout.side + c],
                              isClue: clueIndexes.contains(r * layout.side + c),
                              isSelected: selectedIndex == r * layout.side + c,
                              isHighlighted:
                                  highlightIndex == r * layout.side + c,
                              // Round 88: red wash for cells caught
                              // by computeConflicts.
                              isConflict: conflictIndexes
                                      ?.contains(r * layout.side + c) ??
                                  false,
                              inUnit: unitIndexes
                                      ?.contains(r * layout.side + c) ??
                                  false,
                              inFocus: focusIndexes
                                      ?.contains(r * layout.side + c) ??
                                  false,
                              cellSize: cellSize,
                              candidates: candidates?[r * layout.side + c],
                              struck: struckCandidates?[r * layout.side + c],
                              onTap: onTapCell == null
                                  ? null
                                  : () => onTapCell!(r * layout.side + c),
                              // Round 87: drag-and-drop digit entry.
                              // 0 = clear; 1..side = fill. Non-clue
                              // cells only.
                              onAcceptDigit: onDropDigit == null
                                  ? null
                                  : (digit) => onDropDigit!(
                                        r * layout.side + c,
                                        digit == 0 ? null : digit,
                                      ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          );
          // For Killer puzzles, overlay the cage boundary lines +
          // anchor-cell sum labels via a CustomPaint sized to
          // match the grid. IgnorePointer so the cells underneath
          // still receive taps.
          if (cellToCage == null) return grid;
          return Stack(
            children: [
              grid,
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _CagePainter(
                      layout: layout,
                      cages: cages!,
                      cellToCage: cellToCage,
                      color: scheme.primary,
                      textColor: scheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ));
  }
}

/// The lines between the cells and, stronger, the boxes, and the frame.
class _LinePainter extends CustomPainter {
  final SudokuLayout layout;
  final Color color;
  const _LinePainter(this.layout, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final n = layout.side;
    final thin = Paint()
      ..color = color.withValues(alpha: 0.3)
      ..strokeWidth = 1;
    final strong = Paint()
      ..color = color
      ..strokeWidth = 2;
    for (final (paint, boxes) in [(thin, false), (strong, true)]) {
      for (var i = 1; i < n; i++) {
        final x = size.width * i / n, y = size.height * i / n;
        if ((i % layout.boxCols == 0) == boxes) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
        }
        if ((i % layout.boxRows == 0) == boxes) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
        }
      }
    }
    canvas.drawRect((Offset.zero & size).deflate(1),
        strong..style = PaintingStyle.stroke);
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.layout != layout || old.color != color;
}

class _Cell extends StatelessWidget {
  final int row;
  final int col;
  final SudokuLayout layout;
  final int value;
  final bool isClue;
  final bool isSelected;
  final bool isHighlighted;
  final bool isConflict;
  final bool inUnit;
  final bool inFocus;
  final double cellSize;
  final Set<int>? candidates;
  final Set<int>? struck;
  final VoidCallback? onTap;
  final ValueChanged<int>? onAcceptDigit;

  const _Cell({
    required this.row,
    required this.col,
    required this.layout,
    required this.value,
    required this.isClue,
    required this.isSelected,
    required this.isHighlighted,
    required this.isConflict,
    this.inUnit = false,
    this.inFocus = false,
    required this.cellSize,
    required this.candidates,
    this.struck,
    required this.onTap,
    required this.onAcceptDigit,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Round 87: when a drag is hovering this cell, tint the bg
    // green to signal a valid drop. Clue cells (read-only) get
    // a red tint instead.
    return DragTarget<int>(
      onWillAcceptWithDetails: (details) {
        if (isClue || onAcceptDigit == null) return false;
        return details.data >= 0 && details.data <= layout.side;
      },
      onAcceptWithDetails: (details) {
        if (onAcceptDigit != null) onAcceptDigit!(details.data);
      },
      builder: (context, candidateData, rejectedData) {
        Color? bg;
        if (candidateData.isNotEmpty) {
          bg = isClue
              ? scheme.error.withValues(alpha: 0.25)
              : scheme.tertiary.withValues(alpha: 0.30);
        } else if (isConflict) {
          // Round 88: red wash trumps highlight + selection so the
          // user sees the conflict immediately. Stacks under the
          // green drag-target tint though (drag drop is the user's
          // active intent and they can fix the conflict next).
          bg = scheme.error.withValues(alpha: 0.22);
        } else if (isHighlighted) {
          bg = scheme.primary.withValues(alpha: 0.30);
        } else if (isSelected) {
          bg = scheme.primary.withValues(alpha: 0.15);
        } else if (inFocus) {
          bg = scheme.secondary.withValues(alpha: 0.22);
        } else if (inUnit) {
          bg = scheme.tertiary.withValues(alpha: 0.12);
        }
        return Material(
          color: bg ?? scheme.surface,
          child: InkWell(
            onTap: onTap,
            child: Container(
              alignment: Alignment.center,
              child: value != 0
                  ? Text(
                      '$value',
                      style: TextStyle(
                        fontSize: cellSize * 0.55,
                        fontWeight: isClue ? FontWeight.w700 : FontWeight.w400,
                        color: isClue ? scheme.onSurface : scheme.primary,
                      ),
                    )
                  : ((candidates?.isNotEmpty ?? false) ||
                          (struck?.isNotEmpty ?? false)
                      ? _PencilMarks(
                          layout: layout,
                          candidates: candidates ?? const {},
                          struck: struck ?? const {},
                          cellSize: cellSize,
                        )
                      : const SizedBox.shrink()),
            ),
          ),
        );
      },
    );
  }
}

class _PencilMarks extends StatelessWidget {
  final SudokuLayout layout;
  final Set<int> candidates;
  final Set<int> struck;
  final double cellSize;

  const _PencilMarks({
    required this.layout,
    required this.candidates,
    this.struck = const {},
    required this.cellSize,
  });

  @override
  Widget build(BuildContext context) {
    // Sub-grid mirrors the box layout: a 9-cell uses 3×3 sub-grid,
    // a 6-cell uses 2×3, a 4-cell uses 2×2, a 16-cell uses 4×4.
    // Each candidate digit sits in its conventional position
    // (digit d at row (d-1) ~/ subCols, col (d-1) % subCols) so
    // the user's eye learns where each digit belongs.
    final n = layout.side;
    final subRows = layout.boxRows;
    final subCols = layout.boxCols;
    final scheme = Theme.of(context).colorScheme;
    final dim = scheme.onSurface.withValues(alpha: 0.45);

    return Padding(
      padding: const EdgeInsets.all(2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          for (var sr = 0; sr < subRows; sr++)
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  for (var sc = 0; sc < subCols; sc++) ...[
                    () {
                      final digit = sr * subCols + sc + 1;
                      if (digit > n) return const SizedBox();
                      final present = candidates.contains(digit);
                      final removed = struck.contains(digit);
                      return Expanded(
                        child: Center(
                          child: Text(
                            present || removed ? '$digit' : '',
                            style: TextStyle(
                              fontSize: cellSize * 0.18,
                              color: removed ? scheme.error : dim,
                              decoration:
                                  removed ? TextDecoration.lineThrough : null,
                              decorationColor: scheme.error,
                            ),
                          ),
                        ),
                      );
                    }(),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _CagePainter extends CustomPainter {
  final SudokuLayout layout;
  final List<KillerCage> cages;
  final List<int> cellToCage;
  final Color color;
  final Color textColor;

  _CagePainter({
    required this.layout,
    required this.cages,
    required this.cellToCage,
    required this.color,
    required this.textColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final n = layout.side;
    final cellSize = size.width / n;
    // Inset the cage line slightly inside each cell so it doesn't
    // collide with the cell-boundary lines underneath.
    final inset = cellSize * 0.08;
    final paint = Paint()
      ..color = color.withValues(alpha: 0.7)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;

    int cageOf(int r, int c) {
      if (r < 0 || r >= n || c < 0 || c >= n) return -1;
      return cellToCage[r * n + c];
    }

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final mine = cageOf(r, c);
        if (mine < 0) continue;
        final left = c * cellSize;
        final top = r * cellSize;
        final right = (c + 1) * cellSize;
        final bottom = (r + 1) * cellSize;
        // Draw an inset line on each edge whose neighbour is a
        // different cage (or off-grid).
        if (cageOf(r - 1, c) != mine) {
          canvas.drawLine(
            Offset(left + inset, top + inset),
            Offset(right - inset, top + inset),
            paint,
          );
        }
        if (cageOf(r + 1, c) != mine) {
          canvas.drawLine(
            Offset(left + inset, bottom - inset),
            Offset(right - inset, bottom - inset),
            paint,
          );
        }
        if (cageOf(r, c - 1) != mine) {
          canvas.drawLine(
            Offset(left + inset, top + inset),
            Offset(left + inset, bottom - inset),
            paint,
          );
        }
        if (cageOf(r, c + 1) != mine) {
          canvas.drawLine(
            Offset(right - inset, top + inset),
            Offset(right - inset, bottom - inset),
            paint,
          );
        }
      }
    }

    // Per-cage sum label: tiny text in the top-left of the
    // cage's anchor cell (lowest-row, then lowest-col).
    for (var i = 0; i < cages.length; i++) {
      final cage = cages[i];
      var anchor = cage.cellIndexes.first;
      for (final idx in cage.cellIndexes) {
        if (idx < anchor) anchor = idx;
      }
      final r = anchor ~/ n;
      final c = anchor % n;
      final tp = TextPainter(
        text: TextSpan(
          text: '${cage.targetSum}',
          style: TextStyle(
            color: textColor,
            fontSize: cellSize * 0.20,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(c * cellSize + inset + 1, r * cellSize + inset + 1),
      );
    }
  }

  @override
  bool shouldRepaint(_CagePainter old) =>
      old.cages != cages ||
      old.cellToCage != cellToCage ||
      old.layout != layout ||
      old.color != color;
}
