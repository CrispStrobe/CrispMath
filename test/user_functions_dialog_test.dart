import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/utils/user_function_definition.dart';
import 'package:crisp_math/widgets/user_functions_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('a definition is read as it is written', () {
    final f = readUserFunction(' F ( x ) = x^2 + 1 ').function!;
    expect((f.name, f.params.join(), f.body), ('f', 'x', 'x^2+1'));
    expect(readUserFunction('dist(a, b)=sqrt(a^2+b^2)').function!.params,
        ['a', 'b']);
    for (final (text, problem) in [
      ('x^2 + 1', DefinitionProblem.form),
      ('f(x) =', DefinitionProblem.form),
      ('f(x, x) = x', DefinitionProblem.form),
      ('f(2) = 3', DefinitionProblem.form),
      ('f(x) == 3', DefinitionProblem.form),
      ('sin(x) = x', DefinitionProblem.reserved),
    ]) {
      final read = readUserFunction(text);
      expect(read.function, isNull, reason: text);
      expect(read.problem, problem, reason: text);
    }
  });

  testWidgets('functions are typed, changed, renamed and deleted',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final functions = AppState().userFunctions..clear();
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: [AppLocalizationsDelegate()],
      supportedLocales: [Locale('en')],
      home: Scaffold(body: UserFunctionsDialog()),
    ));
    final input = find.byType(TextField);
    Future<void> enter(String text) async {
      await tester.enterText(input, text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await enter('f(x) = x^2 + 1');
    await enter('g(x) = f(x) + 1');
    expect(functions.keys, unorderedEquals(['f', 'g']));
    expect(tester.widget<TextField>(input).controller!.text, isEmpty);

    await enter('sin(x) = 2');
    expect(find.textContaining('sin already has a meaning'), findsOneWidget);
    await enter('f(x');
    expect(find.textContaining('Write it like'), findsOneWidget);
    expect(functions, hasLength(2));

    await tester.tap(find.text('f(x) = x^2+1'));
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(input).controller!.text, 'f(x) = x^2+1');
    await enter('h(t) = t^3');
    expect(functions.keys, unorderedEquals(['g', 'h']));

    await tester.tap(find.byTooltip('Delete h'));
    await tester.pumpAndSettle();
    expect(functions.keys, ['g']);
    functions.clear();
  });
}
