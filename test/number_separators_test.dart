// Numbers with thousands separators and decimal commas: read in the one way
// they can be read, or refused, but never read as something else.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:crisp_math/utils/number_separators.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('one number has no median: a list without spaces', () {
    for (final s in ['median of 3,1,2', 'average of 10,20,300', 'Mittelwert von 1,2']) {
      expect(readNumbers(s), (text: s, problem: null));
    }
    expect(readNumbers('half of 1,234,567').text, 'half of 1234567');
  });

  test('clear numbers are rewritten with a decimal point', () {
    const cases = {
      '1.234,5*2': '1234.5*2',
      '1,234.5*2': '1234.5*2',
      '1.234,567': '1234.567',
      '1.234.567': '1234567',
      '1,234,567': '1234567',
      '1.234.567,89 + 1': '1234567.89 + 1',
      '1 234 567': '1234567',
      '1 234,5': '1234.5',
      '1\u202F234': '1234',
      '1\u00A0234.5': '1234.5',
      '(1.234,5+1)*2': '(1234.5+1)*2',
      '2*(7,5+(1,5))': '2*(7.5+(1.5))',
      r'\frac{1.234,5}{2}': r'\frac{1234.5}{2}',
      r'2\cdot 1.234,5': r'2\cdot 1234.5',
      r'2\cdot (1,5+1)': r'2\cdot (1.5+1)',
      '1.234,5 km': '1234.5 km',
      'x+1.234,5': 'x+1234.5',
      'max(1.234,5; 2,5)': 'max(1234.5; 2.5)',
      'max(1,500; 2)': 'max(1.500; 2)',
    };
    cases.forEach((typed, read) {
      expect(readNumbers(typed), (text: read, problem: null), reason: typed);
    });
  });

  test('what separates arguments and items stays', () {
    for (final text in [
      'max(1,234.5)', 'max(1.234,5)', 'gcd(12,18)', 'solve(x+1,x)',
      'f(1,500)', '[1,234,567]', '[1.5,2]', '[100 200 300]', '{1,234}',
      'solve((x+y=3,x-y=1),(x,y))', '(1,x)', 'integrate(x^2,x,0,1)',
      '7,5*2', '0,125', '1.5', '3 4', '3..5', '2026-01-31', '12:30', 'x1,5',
      '10000,5', '0,500*2', '1.234*2', '1234 567', '100 m', //
    ]) {
      expect(readNumbers(text), (text: text, problem: null), reason: text);
    }
  });

  test('numbers with two readings or none are refused', () {
    const cases = {
      '1,234*2': '1,234 is ambiguous: write 1234 or 1.234',
      '1,234*(2+3)': '1,234 is ambiguous: write 1234 or 1.234',
      '(1,500+1)*2': '1,500 is ambiguous: write 1500 or 1.500',
      '1 234': '1 234 is ambiguous: write 1234 or 1*234',
      '1.2.3': '1.2.3 is not a number: check its separators',
      '1,2,3': '1,2,3 is not a number: check its separators',
      '1.23,4': '1.23,4 is not a number: check its separators',
      '1.234,5,6': '1.234,5,6 is not a number: check its separators',
      // 24.12.2026 is a day
      '24.13.2026': '24.13.2026 is not a number: check its separators',
      '12.34.567': '12.34.567 is not a number: check its separators',
      '0.123.456': '0.123.456 is not a number: check its separators',
      'max(1.2.3, 4)': '1.2.3 is not a number: check its separators',
    };
    cases.forEach((typed, problem) {
      expect(readNumbers(typed).problem, problem, reason: typed);
    });
  });

  test('the extended language reads them alike', () {
    String? run(String s) => ExtendedCalculator.tryEvaluate(s)?.text;
    expect(run('1.234,5 km to m'), '1234500 m');
    expect(run('1,234.5 km to m'), '1234500 m');
    expect(run('1,234 km to m'), contains('ambiguous'));
  });

  test('the notepad reads them alike', () async {
    final seen = <String>[];
    final dispatcher = NotepadDispatcher(formatNumber: (v) => v, evaluateExpression: (s) async {
      seen.add(s);
      return 'x';
    });
    await dispatcher.evaluate('1.234,5*2');
    expect(seen, ['1234.5*2']);
    expect(await dispatcher.evaluate('1.2.3*2'),
        'Error: 1.2.3 is not a number: check its separators');
    expect(await dispatcher.evaluate('1 234'), startsWith('Error: 1 234 is'));
    expect(seen, hasLength(1), reason: 'nothing unread reaches the engine');
  });

  testWidgets('the calculator says how it read a number or why not',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
    final bar =
        tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
    Future<(String, String)> submit(String text) async {
      bar.controller.clear();
      bar.controller.insert(text);
      bar.onEvaluate();
      await tester.pumpAndSettle();
      final entry = AppState().history.first;
      return (entry.expression, entry.result);
    }

    expect(await submit('1.234,5 km to m'), ('1234.5 km to m', '1234500 m'));
    expect(await submit('1.2.3*2'),
        ('1.2.3*2', 'Error: 1.2.3 is not a number: check its separators'));
    expect(find.text('1.2.3 is not a number. Check its points and commas.'),
        findsOneWidget);
    expect((await submit('1,234*2')).$2, contains('ambiguous'));

    bar.controller.insert('1.2.3');
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.byKey(const ValueKey('input-problem')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
