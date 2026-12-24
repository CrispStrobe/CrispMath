// A cryptarithm has fewer letters than there are digits. dart_csp 2.3.0's
// allDifferent then dropped digits that do occur in solutions, and solvable
// puzzles were reported as unsolvable. Checked against counting everything.

import 'dart:math';

import 'package:crisp_math/engine/csp_solver.dart';
import 'package:crisp_math/engine/sudoku.dart';
import 'package:dart_csp/dart_csp.dart' show FlatZinc;
import 'package:flutter_test/flutter_test.dart';

/// Whether any assignment of distinct digits solves `a + b = c`.
bool _solvable(String a, String b, String c) {
  final letters = {...'$a$b$c'.split('')}.toList();
  final digit = <String, int>{};
  final leading = {
    for (final w in [a, b, c])
      if (w.length > 1) w[0]
  };
  int value(String w) => w.split('').fold(0, (v, l) => v * 10 + digit[l]!);
  bool place(int i, int used) {
    if (i == letters.length) return value(a) + value(b) == value(c);
    for (var d = leading.contains(letters[i]) ? 1 : 0; d < 10; d++) {
      if (used & (1 << d) != 0) continue;
      digit[letters[i]] = d;
      if (place(i + 1, used | 1 << d)) return true;
    }
    return false;
  }

  return place(0, 0);
}

Future<void> _check(String a, String b, String c) async {
  final puzzle = '$a + $b = $c';
  final result = await CspSolver.solveCryptarithm(puzzle);
  expect(result.ok, _solvable(a, b, c), reason: puzzle);
  if (!result.ok) return;
  final digits = result.assignment;
  expect(digits.values.toSet(), hasLength(digits.length), reason: puzzle);
  int value(String w) => int.parse(w.split('').map((l) => digits[l]).join());
  expect(value(a) + value(b), value(c), reason: puzzle);
  for (final w in [a, b, c]) {
    if (w.length > 1) expect(digits[w[0]], isNot(0), reason: puzzle);
  }
}

void main() {
  test('classic puzzles', () async {
    await _check('BASE', 'BALL', 'GAMES');
    await _check('TWO', 'TWO', 'FOUR');
    await _check('SEND', 'MORE', 'MONEY');
    final cross = await CspSolver.solveCryptarithm('CROSS + ROADS = DANGER');
    expect(cross.assignment, {
      'C': 9, 'R': 6, 'O': 2, 'S': 3, //
      'A': 5, 'D': 1, 'N': 8, 'G': 7, 'E': 4,
    });
  });

  test('puzzles without a solution stay without one', () async {
    await _check('A', 'B', 'AB');
    await _check('AB', 'AB', 'AB');
    await _check('ABC', 'ABC', 'AB');
  });

  test('random puzzles agree with counting', () async {
    final random = Random(7);
    var solvable = 0;
    for (var i = 0; i < 120; i++) {
      final letters = 'ABCDEF'.substring(0, 4 + random.nextInt(3));
      String word(int n) => [
            for (var k = 0; k < n; k++) letters[random.nextInt(letters.length)]
          ].join();
      final (a, b) = (word(2 + random.nextInt(2)), word(2 + random.nextInt(2)));
      final c = word(max(a.length, b.length) + random.nextInt(2));
      if (_solvable(a, b, c)) solvable++;
      await _check(a, b, c);
    }
    // Both kinds must occur, or the comparison says nothing.
    expect(solvable, inInclusiveRange(20, 100));
  });

  test('killer puzzles built from a solution are solved', () async {
    const solution = [1, 2, 3, 4, 3, 4, 1, 2, 2, 1, 4, 3, 4, 3, 2, 1];
    final random = Random(3);
    for (var i = 0; i < 25; i++) {
      // Cages across rows, columns and boxes, without a repeated digit.
      final cages = <List<int>>[];
      for (final cell in [for (var c = 0; c < 16; c++) c]..shuffle(random)) {
        final open = cages
            .where((c) =>
                c.length < 3 &&
                c.every((other) => solution[other] != solution[cell]))
            .firstOrNull;
        open == null ? cages.add([cell]) : open.add(cell);
      }
      final cells = await SudokuSolver.solve(SudokuPuzzle(
        layout: SudokuLayout.small,
        cells: List.filled(16, 0),
        variant: SudokuVariant.killer,
        cages: [
          for (final cage in cages)
            KillerCage(
              cellIndexes: cage,
              targetSum: cage.fold(0, (sum, c) => sum + solution[c]),
            ),
        ],
      ));
      expect(cells, isNotNull, reason: '$cages');
      for (final cage in cages) {
        final digits = [for (final c in cage) cells![c]];
        expect(digits.toSet(), hasLength(cage.length));
        expect(digits.reduce((a, b) => a + b),
            cage.fold<int>(0, (sum, c) => sum + solution[c]));
      }
    }
  });

  test('a FlatZinc model with more values than variables', () async {
    const source = '''
var 1..9: B :: output_var;
var 0..9: A :: output_var;
var 0..9: S :: output_var;
var 0..9: E :: output_var;
var 0..9: L :: output_var;
var 1..9: G :: output_var;
var 0..9: M :: output_var;
constraint all_different_int([B, A, S, E, L, G, M]);
constraint int_lin_eq([2000, -800, 9, -9, 11, -10000, -100],
  [B, A, S, E, L, G, M], 0);
solve satisfy;
''';
    final values = {
      for (final m in RegExp(r'(\w) = (\d+);')
          .allMatches(await FlatZinc.solve(source)))
        m[1]!: int.parse(m[2]!)
    };
    expect(values.values.toSet(), hasLength(7));
    int value(String w) =>
        int.parse(w.split('').map((l) => values[l]).join());
    expect(value('BASE') + value('BALL'), value('GAMES'));
  });
}
