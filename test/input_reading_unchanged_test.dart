// What is a formula already must not be read as anything else.

import 'dart:math';

import 'package:crisp_math/utils/input_notation.dart';
import 'package:crisp_math/utils/logarithms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rng = Random(29);
  T pick<T>(List<T> of) => of[rng.nextInt(of.length)];

  String number() => switch (rng.nextInt(6)) {
        0 => '${rng.nextInt(1000)}.${rng.nextInt(100)}',
        1 => '${rng.nextInt(9) + 1}e${rng.nextInt(9)}',
        2 => '${rng.nextInt(2000000)}',
        _ => '${rng.nextInt(100)}',
      };
  const names = [
    'x', 'y', 't', 'a', 'b', 'n', 'pi', 'e', 'rate', 'x1', 'x2', 'x_1', //
    'v0', 'myVar', 'total_cost', 'k2', 'foo_2b', 'Ans', 'line3', 'theta',
  ];
  const calls = [
    'sin', 'cos', 'tan', 'asin', 'sinh', 'sqrt', 'ln', 'exp', 'abs', //
    'floor', 'factorial', 'f', 'g2',
  ];
  const two = ['gcd', 'max', 'min', 'mod', 'diff', 'log', 'h'];
  const operators = ['+', '-', '*', '/', '^', ' + ', ' - ', ' * ', ' / '];

  String formula(int depth) => switch (rng.nextInt(depth <= 0 ? 2 : 8)) {
        0 => number(),
        1 => pick(names),
        2 => '(${formula(depth - 1)})',
        3 => '${pick(calls)}(${formula(depth - 1)})',
        4 => '${pick(two)}(${formula(depth - 1)}, ${formula(depth - 1)})',
        _ => '${formula(depth - 1)}${pick(operators)}${formula(depth - 1)}',
      };

  test('random formulas are left as they are', () {
    final changed = <String>[];
    for (var i = 0; i < 20000; i++) {
      final source = formula(4);
      final read = readNotation(source);
      if (read != source) changed.add('$source  →  $read');
    }
    expect(changed.take(20).join('\n'), isEmpty,
        reason: '${changed.length} changed');
  });

  test('reading twice is reading once', () {
    for (final source in [
      'sin x', '3 x 4', '20% off 80', 'log_2 8', 'half of 30', 'x² + 1', //
      '180 cm in Fuß', 'derivative of x^3', '1 1/2 + 3/4', '5 plus 3',
    ]) {
      final once = readLogarithms(readNotation(source));
      expect(readLogarithms(readNotation(once)), once, reason: source);
    }
  });
}
