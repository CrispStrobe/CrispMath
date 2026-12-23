// Every function of the extended calculator language must produce the result
// its catalogue entry promises.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/calc_functions.dart';
import 'package:flutter_test/flutter_test.dart';

/// Same text, or the same number to 12 digits (math libraries differ in the
/// last places between platforms).
void expectResult(String got, String expected) {
  final a = double.tryParse(got), b = double.tryParse(expected);
  if (a != null && b != null && b != 0) {
    expect(a, closeTo(b, b.abs() * 1e-12));
  } else {
    expect(got, expected);
  }
}

void main() {
  final scope = CalcScope(now: DateTime.utc(2026, 6, 1, 12));

  for (final f in calcFunctionList) {
    test('${f.names.first}: ${f.example}', () {
      final got = ExtendedCalculator.tryEvaluate(f.example, scope: scope);
      if (f.legacy) {
        // The CAS answers these first; the language still has to agree.
        final own = ExtendedCalculator.evaluate(f.example, scope: scope);
        expectResult(own.text, f.expected);
        return;
      }
      expect(got, isNotNull, reason: 'declined');
      expectResult(got!.text, f.expected);
    });
  }

  test('names are unique and documented', () {
    final seen = <String>{};
    for (final f in calcFunctionList) {
      for (final n in f.names) {
        expect(seen.add(n), isTrue, reason: '$n is defined twice');
      }
      expect(f.description, isNotEmpty);
      expect(f.signature, contains('('));
    }
  });
}
