// The Variables tab lists what is stored; a tap inserts it.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/widgets/store_result_dialogs.dart';
import 'package:crisp_math/widgets/variable_viewer.dart';

void main() {
  final app = AppState();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await app.load(force: true);
    app.clearAllVariables();
    app.clearAllFunctions();
    app.clearHistory();
    for (final name in [...app.userFunctions.keys]) {
      app.removeUserFunction(name);
    }
  });

  Future<void> show(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizationsDelegate()],
      supportedLocales: const [Locale('en')],
      home: Scaffold(body: SizedBox(width: 360, height: 560, child: child)),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('variables and functions are listed and inserted',
      (tester) async {
    const long = '123456789012345678901234567890*sin(x)^2+cos(x)^2';
    app.setVariable('a', long);
    app.setUserFunction(
        UserFunction(name: 'dist', params: ['a', 'b'], body: 'a-b'));
    app.updateFunction(0, 'x^2');
    final inserted = <String>[];
    await show(
        tester,
        VariableViewer(
          appState: app,
          onVariableTap: inserted.add,
          onFunctionTap: (name) => inserted.add('call $name'),
          onStoreResult: () {},
        ));
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('a = $long'), findsOneWidget);

    await tester.tap(find.text('a = $long'));
    await tester.tap(find.text('dist(a, b) = a-b'));
    await tester.tap(find.text('Y1 = x^2'));
    expect(inserted, ['a', 'call dist', 'x^2']);

    await tester.tap(find.byTooltip('Show menu Y1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Differentiate'));
    await tester.pumpAndSettle();
    expect(inserted.last, 'diff(x^2, x)');

    await tester.tap(find.byTooltip('Delete variable a'));
    await tester.pumpAndSettle();
    expect(app.userVariables, isEmpty);
    expect(find.text('Type a = 5 to store a value.'), findsOneWidget);
  });

  testWidgets('storing waits for a result', (tester) async {
    var stored = 0;
    await show(
        tester,
        VariableViewer(
            appState: app,
            onVariableTap: (_) {},
            onStoreResult: () => stored++));
    await tester.tap(find.text('Store result as variable'));
    expect(stored, 0);
    app.addHistoryEntry('1+1', '2');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Store result as variable'));
    expect(stored, 1);
  });

  group('storing', () {
    late Future<String?> answer;
    Future<void> ask(
        WidgetTester tester, Future<String?> Function(BuildContext) f) async {
      await show(
          tester,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => answer = f(context),
                  child: const Text('go'))));
      await tester.tap(find.text('go'));
      await tester.pumpAndSettle();
    }

    testWidgets('a variable says what it replaces', (tester) async {
      app.setVariable('a', '1');
      await ask(
          tester,
          (c) => StoreResultDialogs.promptStoreAsVariable(
              context: c, value: '42'));
      final field = find.byType(TextField);
      expect(tester.widget<TextField>(field).controller!.text, 'b');
      for (final wrong in ['2a', 'a b', '']) {
        await tester.enterText(field, wrong);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.textContaining('beginning with a letter'), findsOneWidget);
      }
      await tester.enterText(field, 'sin');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(app.userVariables, {'a': '1'});
      await tester.enterText(field, 'a');
      await tester.pumpAndSettle();
      expect(find.text('Replaces a = 1'), findsOneWidget);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(await answer, 'a');
      expect(app.userVariables, {'a': '42'});
    });

    testWidgets('a function keeps all its variables', (tester) async {
      await ask(
          tester,
          (c) => StoreResultDialogs.promptStoreAsFunction(
              context: c, expression: 'x^2+k'));
      final field = find.byType(TextField);
      expect(tester.widget<TextField>(field).controller!.text,
          'f(x, k) = x^2+k');
      await tester.enterText(field, 'area(x, k) = x^2+k');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(await answer, 'area');
      expect(app.userFunctions['area']!.params, ['x', 'k']);
    });
  });
}
