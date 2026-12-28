// Names with a number before them, lists, inequalities and equations: what a
// notepad page and the calculator make of them.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calculator_engine.dart';
import 'package:crisp_math/engine/inequality_solver.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:crisp_math/utils/spoken_math.dart';
import 'package:crisp_math/utils/result_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<List<String>> page(List<String> lines) async {
  final engine = CalculatorEngine();
  final dispatcher = NotepadDispatcher(
      yieldLocalWork: false,
      formatNumber: const ResultStyle(digits: ResultStyle.maxDigits).format,
      evaluateExpression: (e) async => engine.evaluate(e));
  final doc = NotepadDocument.fresh(name: 'n');
  doc.lines
    ..clear()
    ..addAll([for (final s in lines) NotepadLine.fresh(source: s)]);
  await NotepadEvaluator(dispatcher: dispatcher.evaluate).evaluateAll(doc);
  return [
    for (final l in doc.lines)
      l.cachedResult == null
          ? l.cachedError ?? ''
          : const ResultStyle().format(l.cachedResult!)
  ];
}

/// The last line of a page.
Future<String> last(List<String> lines) async => (await page(lines)).last;

void main() {
  test('a number before a name is a factor', () async {
    expect(await last(['a = 5', '2a']), '10');
    expect(await last(['a = 2', '3a^2']), '12');
    expect(await last(['a = 2', '3a*2a']), '24');
    expect(await last(['width = 4', '2width + 1']), '9');
    expect(await last(['f(x) = x^2', '2f(3)']), '18');
    expect(await last(['x1 = 4', '2x1']), '8');
    expect(await last(['x1 = 4', 'x2 = 5', '2x1 + 3x2']), '23');
    expect(await last(['x1 = 4', '3x4 + 2x1']), '20');
    expect(await last(['3x4']), '12');
    expect(await last(['3x4 cm']), '12 cm');
    expect(await last(['3x4x5']), '60');
    expect(await last(['1920x1080']), '2073600');
    expect(await last(['0x5']), '5');
    // Numbers and units stay what they are.
    expect(await last(['e3 = 7', '2e3']), '2000');
    expect(await last(['m = 4', '5m to cm']), '500 cm');
    expect(await last(['m = 4', '5 m to cm']), '500 cm');
    expect(await last(['m = 4', '5 m + 3 cm']), '5.03 m');
    expect(await last(['3 g']), '3 g');
    expect(await last(['g = 2', '3 g']), '6');
    expect(await last(['g = 2', '3g']), '6');
  });

  test('a line is calculated again when the name before it changes', () async {
    final engine = CalculatorEngine();
    final evaluator = NotepadEvaluator(
        dispatcher: NotepadDispatcher(
                yieldLocalWork: false,
                formatNumber: (v) => v,
                evaluateExpression: (e) async => engine.evaluate(e))
            .evaluate);
    final doc = NotepadDocument.fresh(name: 'n');
    doc.lines
      ..clear()
      ..addAll([
        NotepadLine.fresh(source: 'g = 2'),
        NotepadLine.fresh(source: '3 g'),
      ]);
    await evaluator.evaluateAll(doc);
    expect(doc.lines[1].cachedResult, '6');
    doc.lines[0].source = 'g = 5';
    await evaluator.evaluateAll(doc);
    expect(doc.lines[1].cachedResult, '15');
  });

  test('a constant before a name is a factor too', () async {
    expect(await last(['r = 3', 'A = pi r^2']), '28.2743338823');
    expect(await last(['r = 3', '2 pi r']), '18.8495559215');
    expect(await last(['pi (3)']), '9.42477796077');
    expect(factorBefore('2 pi r', 5), '*');
    expect(factorBefore('sin r', 4), '');
    expect(factorBefore('copi r', 5), '');
  });

  test('a page counts with more digits than it shows', () async {
    expect(await last(['s = sqrt(2)', 's^2']), '2');
    expect(await last(['alpha = 30°', 'sin(alpha)']), '0.5');
  });

  test('an answer in words keeps its letters', () async {
    expect(await last(['A = 7', 'area = 3', 'triangle 3 4 5']),
        'A = 36.8699°, B = 53.1301°, C = 90°, area = 6');
  });

  test('a list can be kept', () async {
    const data = 'data = [3, 5, 8, 1]';
    expect(await last([data]), '[3, 5, 8, 1]');
    expect(await last([data, 'mean(data)']), '4.25');
    expect(await last([data, 'mean of data']), '4.25');
    expect(await last([data, 'max data']), '8');
    expect(await last([data, 'data * 2']), '[6, 10, 16, 2]');
    expect(await last([data, 'data[2]']), '5');
    // A matrix is something else, and so is a note.
    expect(await last(['[1, 2; 3, 4]']), contains('Matrix'));
    expect(await last(['length of rope']), '');
  });

  test('a page solves equations and inequalities', () async {
    expect(await last(['x^2 = 4']), 'x = {-2, 2}');
    expect(await last(['2x + 3 = 11']), 'x = 4');
    expect(await last(['width * 2 = 8']), 'width = 4');
    // The x of the page is not the one in question; another letter is.
    expect(await last(['x = 7', '2x + 1 = 11']), 'x = 5');
    expect(await last(['x = 7', 'x + y = 9']), 'y = 2');
    expect(await last(['a = 1', '2x + a = 11']), 'x = 5');
    expect(await last(['3 + 4 = 7']), 'true');
    expect(await last(['3 + 4 = 8']), 'false');
    expect(await last(['2x - 1 <= 5']), 'x ≤ 3');
    expect(await last(['x > 2 and x < 5']), '2 < x < 5');
    expect(await last(['a = 5', 'a > 3']), 'true');
    expect(await last(['a = 5', '2a < 3']), 'false');
  });

  test('inequalities that hold together', () {
    final engine = CalculatorEngine();
    const answers = {
      'x > 2 and x < 5': '2 < x < 5',
      'x > 2, x < 5': '2 < x < 5',
      'x < 1 or x > 4': 'x < 1 ∨ x > 4',
      '2 < x + 1 < 7': '1 < x < 6',
      '-3 <= 2*x - 1 < 5': '-1 ≤ x < 3',
      '7 > x >= 2': '2 ≤ x < 7',
      'x^2 > 4 and x < 10': 'x < -2 ∨ 2 < x < 10',
      'x > 5 and x < 2': 'x ∈ ∅',
      'x > 1 or x < 2': 'x ∈ ℝ',
      'x >= 2 and x <= 2': 'x = 2',
      'x^2 >= 4 and x != 3': 'x ≤ -2 ∨ 2 ≤ x < 3 ∨ x > 3',
      '1/x > 1 and x < 1/2': '0 < x < 1/2',
      'sqrt(x) < 3 and x >= 1': '1 ≤ x < 9',
      // `and` binds before `or`.
      'x < 0 or x > 1 and x < 3': 'x < 0 ∨ 1 < x < 3',
    };
    answers.forEach((q, a) {
      expect(InequalitySolver.isJoined(q), isTrue, reason: q);
      expect(InequalitySolver.solve(engine, q, 'x'), a, reason: q);
    });
    // One alone, a mixed chain and halves of a call are not joined.
    for (final q in const ['x > 2', '1 < x > 3', 'max(x, 2) > 1', 'x > 2 and 3', '1 << 2']) {
      expect(InequalitySolver.isJoined(q), isFalse, reason: q);
    }
    expect(InequalitySolver.isOpen('2x > 6'), isTrue);
    expect(InequalitySolver.isOpen('3 > 2'), isFalse);
    expect(InequalitySolver.isOpen('x > 6', known: (n) => n == 'x'), isFalse);
  });

  testWidgets('the calculator does the same', (tester) async {
    SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
    final app = AppState();
    await app.load(force: true);
    app.clearHistory();
    await tester.pumpWidget(const CrispMathApp());
    await tester.pumpAndSettle();
    Future<String> ask(String line) async {
      final before = app.history.length;
      await tester.enterText(find.byType(TextField).first, line);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      for (var i = 0; i < 60 && app.history.length == before; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      return app.history.length == before ? '' : app.history.first.result;
    }

    await ask('m = 4');
    expect(await ask('2m'), '8');
    expect(await ask('2 m'), '8');
    expect(await ask('5m to cm'), '500 cm');
    expect(await ask('A = pi m^2'), startsWith('Stored A = 50.26548'));
    await ask('s = sqrt(2)');
    expect(await ask('s^2'), '2');
    expect(await ask('data = [3, 5, 8, 1]'), 'Stored data = [3, 5, 8, 1]');
    expect(await ask('mean of data'), '4.25');
    expect(await ask('-3 <= 2x - 1 < 5'), '-1 ≤ x < 3');
    await ask('v = 5; w = 6');
    expect(await ask('v w'), '30');
    await ask('let w = 7');
    expect(await ask('v as % of w'), '71.4285714286%');
    expect(await ask('triangle 1 2 5'), 'Error: there is no such triangle');
    // Percentages and days stay what they are under a name.
    await ask('VAT = 19%');
    await ask('net = 1200 €');
    expect(await ask('net + VAT'), '1428 EUR');
    expect(await ask('net * VAT'), '228 EUR');
    await app.load(force: true);
    expect(await ask('net + VAT'), '1428 EUR');
    await ask('VAT = 5 €');
    expect(await ask('net + VAT'), '1205 EUR');
    await ask('start = 1 March 2027');
    await ask('end = 15 June 2027');
    expect(await ask('end - start'), '106 d');
    await ask('weight = 72 kg');
    expect(await ask('weight * 2'), '144 kg');
    expect(await ask('weight of 72 kg'), '706.0788 N');
    await ask('sales = 92');
    await ask('budget = 80');
    expect(await ask('sales / budget - 1 in %'), '15%');
    expect(await ask('Mon: 3.5 h'), '3.5 h');
    expect(await ask('0.75 as fraction'), '3/4');
    expect(await ask('3/8 in decimal'), '0.375');
    app.clearHistory();
    for (final n in [
      'm', 'A', 's', 'data', 'v', 'w', 'VAT', 'net', 'start', 'end', //
      'weight', 'sales', 'budget'
    ]) {
      app.removeVariable(n);
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }, variant: const TargetPlatformVariant({TargetPlatform.linux}));
}
