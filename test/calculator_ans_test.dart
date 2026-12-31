import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/screens/calculator_screen.dart';
import 'package:crisp_math/widgets/calculator_input_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
  });

  Future<void> submit(WidgetTester tester, String expression) async {
    final bar =
        tester.widget<CalculatorInputBar>(find.byType(CalculatorInputBar));
    bar.controller.setEditingValue(TextEditingValue(
      text: expression,
      selection: TextSelection.collapsed(offset: expression.length),
    ));
    bar.onEvaluate();
    await tester.pumpAndSettle();
  }

  testWidgets('missing Ans reaches history for arithmetic and assignment',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
    for (final expression in [
      'Ans/2',
      'Ans*2',
      'a=Ans/2',
      'sqrt(Ans)',
      'gcd(Ans,6)',
      'solve(Ans+x)'
    ]) {
      await submit(tester, expression);
      expect(AppState().history.first.result, 'Error: No Ans in memory',
          reason: expression);
      expect(find.text('No Ans in memory.'), findsWidgets);
    }
  });

  testWidgets('Ans inside a user function reports missing memory',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
    AppState()
        .setUserFunction(UserFunction(name: 'f', params: ['x'], body: 'Ans+x'));
    await submit(tester, 'f(1)');
    expect(AppState().history.first.result, 'Error: No Ans in memory');
  });

  testWidgets('arithmetic uses the last successful Ans after an error',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
    AppState().addHistoryEntry('4', '4');
    AppState().addHistoryEntry('1/0', 'Error: division by zero');
    await submit(tester, 'Ans/2');
    expect(AppState().history.first.result, '2');
    AppState().addHistoryEntry('1/0', 'Error: division by zero');
    await submit(tester, 'Ans*2');
    expect(AppState().history.first.result, '4');
  });

  testWidgets('ans2 to ans5 are the results before the last one',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
    for (final value in ['7', '11', '-3', '20']) {
      AppState().addHistoryEntry(value, value);
    }
    AppState().addHistoryEntry('1/0', 'Error: division by zero');
    await submit(tester, 'ans + 2*Ans2 + 10*ans4');
    expect(AppState().history.first.result, '84');
    await submit(tester, 'ans1^2 - Ans3^2');
    expect(AppState().history.first.result, '7047');
    AppState().clearHistory();
    AppState().addHistoryEntry('4', '4');
    await submit(tester, 'ans2 + 1');
    expect(AppState().history.first.result, 'Error: No Ans in memory');
  });

  testWidgets('answer names cannot be stored as variables', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
    for (final name in ['Ans', 'ans1', 'aNS2', 'ANS5']) {
      await submit(tester, '$name = 50');
      expect(AppState().history.first.result,
          startsWith('Error: reserved answer name '));
      expect(AppState().userVariables, isEmpty);
    }
    await submit(tester, 'answer = 50');
    expect(AppState().userVariables['answer'], '50');
  });

  testWidgets('a note stays with the calculation and out of it',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: CalculatorScreen()));
    await tester.pumpAndSettle();
    const results = {
      '2+3 # apples (1,234': '5',
      'x = 4 # width': 'Stored x = 4',
      '(2+3*2 # open': '8',
      '1/3+1/6 # part': '1/2',
      '2*z+z # symbols': '3z',
      '5 km + 300 m # way home': '5.3 km',
    };
    for (final MapEntry(key: input, value: result) in results.entries) {
      await submit(tester, input);
      expect(AppState().history.first.result, result, reason: input);
      expect(AppState().history.first.expression, endsWith(input.split('#').last),
          reason: input);
    }
    await submit(tester, '6*7');
    expect(AppState().history.first.expression, '6*7');
  });
}
