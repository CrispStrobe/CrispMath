// The identity of a referenced line is random text. Nothing in it may be read
// as a formula: `5x3` is no product there and `log2` no logarithm.

import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/engine/notepad_references.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every identity survives', () {
    final ids = [
      for (var i = 0; i < 3000; i++) generateNotepadId(),
      'h5x3_10x20', '1h30m_total', 'log2_8', 'sinx_cos2x', 'a-total', //
      '3km_5eur', 'line_3', 'prev', 'half-of-3', '20_off_80', 'pi_e_i',
    ];
    for (final id in ids) {
      final token = resultReferenceToken(id);
      for (final source in [token, '10+$token', '$token*2 + $token', 'y = $token/2']) {
        final body = classifyNotepadLine(source,
                lineIndex: 1, firstCodeLineIndex: 0)
            .body!;
        expect({for (final r in resultReferencesIn(body)) r.lineId}, {id},
            reason: source);
      }
    }
  });

  test('words around a reference are read, and the reference counts', () async {
    final engine = CalculatorEngine();
    final evaluator = NotepadEvaluator(
        dispatcher: NotepadDispatcher(
            yieldLocalWork: false,
            formatNumber: (v) => v,
            evaluateExpression: (e) async => engine.evaluate(e)).evaluate);
    for (final id in ['h5x3_10x20', 'a-total', '1h30m_log2']) {
      final token = resultReferenceToken(id);
      final doc = NotepadDocument.fresh(name: 'n')
        ..lines.clear()
        ..lines.addAll([
          NotepadLine(id: id, source: 'Rent: 80 €'),
          for (final s in ['half of $token', '10% of $token', '$token * 3', 'total'])
            NotepadLine.fresh(source: s),
        ]);
      await evaluator.evaluateAll(doc);
      expect([for (final l in doc.lines) l.cachedResult ?? l.cachedError],
          ['80 EUR', '40 EUR', '8 EUR', '240 EUR', '368 EUR'], reason: id);
    }
  });
}
