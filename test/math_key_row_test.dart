import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/widgets/math_key_row.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/widgets/user_functions_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TextEditingValue at(String text) => TextEditingValue(
      text: text.replaceAll('|', ''),
      selection: TextSelection(
          baseOffset: text.indexOf('|'),
          extentOffset: text.lastIndexOf('|') -
              (text.indexOf('|') == text.lastIndexOf('|') ? 0 : 1)));
  String shown(TextEditingValue value) =>
      value.text.replaceRange(value.selection.start, value.selection.end, '|');

  test('a key goes to the cursor', () {
    for (final (before, key, after) in [
      ('3|', '*', '3*|'),
      ('3|4', '/', '3/|4'),
      ('|', '(', '(|)'),
      ('(2+3|)', ')', '(2+3)|'),
      ('|2+3|', '(', '(2+3)|'),
      ('2*|', 'sqrt(|)', '2*sqrt(|)'),
      ('2|', 'pi', '2 pi|'),
      ('5 km|', ' to ', '5 km to |'),
      ('5 km |', ' to ', '5 km to |'),
      ('Rent|', ': ', 'Rent: |'),
    ]) {
      expect(shown(MathKeyRow.apply(at(before), key)), after,
          reason: '$before $key');
    }
    // Without a cursor, at the end.
    expect(MathKeyRow.apply(const TextEditingValue(text: '7'), '%').text, '7%');
    expect(MathKeyRow.apply(at('|2+3|'), '(').text, '(2+3)');
  });

  Future<void> openNotepad(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(
        {'crisp.onboardingDismissed': true});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await AppState().load(force: true);
    await tester.pumpWidget(const CrispMathApp());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Notepad').last);
    await tester.pumpAndSettle();
  }

  testWidgets('a phone has the signs above its keyboard', (tester) async {
    await openNotepad(tester);
    expect(find.byType(MathKeyRow), findsNothing);
    final field = find.byType(TextField).first;
    await tester.enterText(field, '6');
    await tester.pumpAndSettle();
    expect(find.byType(MathKeyRow), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('math-key:×')));
    await tester.pump();
    final editor = tester.widget<TextField>(field);
    expect(editor.controller!.text, '6*');
    expect(editor.focusNode!.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);
    tester.testTextInput.enterText('6*7');
    final line = AppState()
        .notepadDocuments[AppState().currentNotepadDocId]!
        .lines
        .first;
    // The calculation runs beside the page.
    for (var i = 0; i < 100 && line.cachedResult == null; i++) {
      await tester.pump(const Duration(milliseconds: 350));
      await tester.runAsync(() => Future<void>.delayed(
          const Duration(milliseconds: 50)));
    }
    await tester.pumpAndSettle();
    expect((line.source, line.cachedResult), ('6*7', '42'));

    editor.focusNode!.unfocus();
    await tester.pumpAndSettle();
    expect(find.byType(MathKeyRow), findsNothing);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a computer has them on its keyboard', (tester) async {
    await openNotepad(tester);
    await tester.enterText(find.byType(TextField).first, '6');
    await tester.pumpAndSettle();
    expect(find.byType(MathKeyRow), findsNothing);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('a dialog on a phone stands above the signs and the keyboard',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    addTearDown(tester.view.reset);
    await AppState().load(force: true);
    addTearDown(() => AppState().removeUserFunction('f'));
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Builder(
          builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const UserFunctionsDialog()),
              child: const Text('open'))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final row = tester.getRect(find.byType(MathKeyRow));
    expect(row.bottom, 844 - 300);
    expect(tester.getRect(find.text('Close')).bottom, lessThan(row.top));
    await tester.enterText(find.byType(TextField), 'f(x) = x');
    await tester.tap(find.byKey(const ValueKey('math-key:^')));
    tester.testTextInput.enterText('f(x) = x^2');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(AppState().userFunctions['f']?.body, 'x^2');
    // A tap beside the dialog closes it, as before.
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(find.byType(UserFunctionsDialog), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));
}
