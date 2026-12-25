// The keys that ask for the parts of a formula. Their fields must be real text
// fields: a phone has no other way to fill them in.

import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/utils/expression_editing.dart';
import 'package:crisp_math/widgets/function_picker_dialogs.dart';

void main() {
  final app = AppState();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await app.load(force: true);
  });

  late Future<String?> answer;
  Future<void> open(
      WidgetTester tester, Future<String?> Function(BuildContext) f) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizationsDelegate()],
      supportedLocales: const [Locale('en')],
      home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                  onPressed: () => answer = f(context),
                  child: const Text('go')))),
    ));
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  Finder blank(int i) => find.byKey(ValueKey('blank-$i'));
  bool enabled(WidgetTester tester) =>
      tester.widget<FilledButton>(find.byType(FilledButton)).enabled;

  /// What the calculator's text editor gets.
  Future<String> inserted() async {
    final latex = (await answer)!;
    return plainInsertion(latex, latex.length).text;
  }

  testWidgets('an integral without bounds', (tester) async {
    await open(tester, FunctionPickerDialogs.showIntegralDialog);
    expect(enabled(tester), isFalse);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.enterText(blank(0), 'x^10+1');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(await inserted(), 'integrate(x^10+1, x)');
  });

  testWidgets('an integral needs both bounds or none', (tester) async {
    await open(tester, FunctionPickerDialogs.showIntegralDialog);
    await tester.enterText(blank(0), 'e^(-x)');
    await tester.enterText(blank(2), '0');
    await tester.pumpAndSettle();
    expect(enabled(tester), isFalse);
    await tester.tap(blank(3));
    await tester.pumpAndSettle();
    await tester.tap(find.text('∞'));
    await tester.pumpAndSettle();
    expect(enabled(tester), isTrue);
    await tester.tap(find.text('Insert'));
    await tester.pumpAndSettle();
    expect(await inserted(), 'integrate(e^(-x), (x, 0, oo))');
  });

  testWidgets('a limit is drawn while it is typed', (tester) async {
    await open(tester, FunctionPickerDialogs.showLimitDialog);
    await tester.enterText(blank(0), 'sin(x)/x');
    await tester.pumpAndSettle();
    expect(find.byType(Math), findsOneWidget);
    expect(tester.widget<Math>(find.byType(Math)).parseError, isNull);
    await tester.tap(find.text('Insert'));
    await tester.pumpAndSettle();
    expect(await inserted(), 'limit(sin(x)/x, x, 0)');
  });

  testWidgets('a root', (tester) async {
    await open(tester, FunctionPickerDialogs.showNthRootDialog);
    await tester.enterText(blank(0), 'x+1');
    await tester.pump();
    await tester.tap(find.text('Insert'));
    await tester.pumpAndSettle();
    expect(await inserted(), '(x+1)^(1/3)');
  });

  testWidgets('a substitution offers the stored values', (tester) async {
    app.setVariable('k', '7');
    addTearDown(() => app.removeVariable('k'));
    await open(
        tester, (c) => FunctionPickerDialogs.showSubstituteDialog(c, app));
    await tester.enterText(blank(0), 'k^2');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(find.text('Insert'), findsOneWidget, reason: 'no value yet');
    await tester.tap(find.text('k = 7'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Insert'));
    await tester.pumpAndSettle();
    expect(await inserted(), 'subst(k^2, k, 7)');
  });

  test('the formula editor gets braces around long exponents', () {
    expect(FunctionPickerDialogs.withBraces(r'\int x^10+x^2 \, dx'),
        r'\int x^{10}+x^2 \, dx');
    expect(FunctionPickerDialogs.withBraces('x^sin(x)'), 'x^sin(x)');
  });

  testWidgets('functions of the user can be picked', (tester) async {
    app.setUserFunction(UserFunction(name: 'g', params: ['t'], body: 't+1'));
    addTearDown(() => app.removeUserFunction('g'));
    await open(
        tester, (c) => FunctionPickerDialogs.showFunctionPicker(c, app));
    await tester.tap(find.text('g(t) = t+1'));
    await tester.pumpAndSettle();
    expect(await answer, 'g(|)');
  });
}
