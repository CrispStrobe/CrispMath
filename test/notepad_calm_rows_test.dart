// What the notepad shows without assistive technology: buttons only on the
// line being pointed at or edited, short results beside the input.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/main.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<NotepadDocument> open(WidgetTester tester, Size size,
    List<NotepadLine> lines) async {
  SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
  await tester.binding.setSurfaceSize(size);
  await AppState().load(force: true);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.binding.setSurfaceSize(null);
  });
  await tester.pumpWidget(const CrispMathApp());
  await tester.pump(const Duration(seconds: 1));
  await tester.tap(find.text('Notepad').first);
  await tester.pumpAndSettle();
  final doc = NotepadDocument.fresh(name: 'Rows');
  doc.lines
    ..clear()
    ..addAll(lines);
  AppState().setNotepadDocument(doc);
  AppState().setCurrentNotepadDoc(doc.id);
  await tester.pumpAndSettle();
  return doc;
}

NotepadLine line(String source, String result) =>
    NotepadLine(id: source, source: source)..cachedResult = result;

/// Buttons a sighted user sees and can use.
int visible(WidgetTester tester, IconData icon) => find
    .descendant(
        of: find.byType(ReorderableListView), matching: find.byIcon(icon))
    .evaluate()
    .where((e) => tester
        .widgetList<AnimatedOpacity>(find.ancestor(
            of: find.byElementPredicate((x) => x == e),
            matching: find.byType(AnimatedOpacity)))
        .every((o) => o.opacity == 1))
    .length;

void main() {
  final desktop = TargetPlatformVariant.only(TargetPlatform.linux);
  final phone = TargetPlatformVariant.only(TargetPlatform.android);
  List<NotepadLine> rows() => [
        line('a = 3', '3'),
        line('f(x) = x^2', 'x^2'),
        line('a*2', '6'),
      ];

  testWidgets('pointing at a line shows its buttons, and only its',
      (tester) async {
    await open(tester, const Size(1280, 800), rows());
    expect(visible(tester, Icons.close), 0);
    expect(visible(tester, Icons.drag_indicator), 0);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    Finder field(String source) => find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == source);
    await mouse.moveTo(tester.getCenter(field('a = 3')));
    await tester.pumpAndSettle();
    expect(visible(tester, Icons.close), 1);
    // A constant has no graph worth opening.
    expect(visible(tester, Icons.show_chart), 0);

    await mouse.moveTo(tester.getCenter(field('f(x) = x^2')));
    await tester.pumpAndSettle();
    expect(visible(tester, Icons.close), 1);
    expect(visible(tester, Icons.show_chart), 1);
  }, semanticsEnabled: false, variant: desktop);

  testWidgets('assistive technology has the buttons of every line',
      (tester) async {
    await open(tester, const Size(1280, 800), rows());
    expect(visible(tester, Icons.close), 3);
    expect(visible(tester, Icons.drag_indicator), 3);
  }, variant: desktop);

  testWidgets('a line not calculated yet offers its graph', (tester) async {
    await open(tester, const Size(1280, 800), [
      line('a = 2', '2'),
      NotepadLine(id: 'function', source: 'f = a*sin(x)'),
      NotepadLine(id: 'constant', source: 'b = a*sin(3)'),
      NotepadLine(id: 'length', source: '3 km + 200 m'),
    ]);
    expect(visible(tester, Icons.show_chart), 1);
  }, variant: desktop);

  for (final size in const [Size(1200, 800), Size(390, 844)]) {
    testWidgets('a misspelled name is put right with one tap ($size)',
        (tester) async {
      final doc = await open(tester, size, [
        NotepadLine(id: 'typo', source: 'sqt(9)')
          ..cachedError = 'evaluation:Error: unknown function sqt',
        NotepadLine(id: 'other', source: 'qqqq(9)')
          ..cachedError = 'evaluation:Error: unknown function qqqq',
      ]);
      final offer = find.byKey(const ValueKey('notepad-did-you-mean:typo'));
      expect(offer, findsOneWidget);
      expect(find.byType(ActionChip), findsOneWidget);
      await tester.tap(offer);
      for (var i = 0; i < 100 && doc.lines.first.cachedResult == null; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
      }
      await tester.pump(const Duration(seconds: 1));
      expect(doc.lines.first.source, 'sqrt(9)');
      expect(doc.lines.first.cachedResult, '3');
      expect(offer, findsNothing);
      expect(find.text('sqrt(9)'), findsOneWidget);
    }, variant: desktop);
  }

  testWidgets('a name without a value is said, or put right', (tester) async {
    final doc = await open(tester, const Size(390, 844), [
      line('rent = 950', '950'),
      line('rnet * 12', '12*rnet')..cachedFreeVars = ['rnet'],
      line('tax * 12', '12*tax')..cachedFreeVars = ['tax'],
      // The result says that c is open; the last line is not finished.
      line('5 + c', 'c + 5')..cachedFreeVars = ['c'],
      line('width =', '')..cachedFreeVars = ['width'],
    ]);
    expect(find.text('No value: tax'), findsOneWidget);
    expect(find.textContaining('No value'), findsOneWidget);
    expect(find.byType(ActionChip), findsOneWidget);
    await tester.tap(
        find.byKey(const ValueKey('notepad-did-you-mean:rnet * 12')));
    await tester.pump(const Duration(seconds: 1));
    expect(doc.lines[1].source, 'rent * 12');
  }, variant: phone);

  testWidgets('a sine of 30 radians asks whether degrees were meant',
      (tester) async {
    final doc = await open(tester, const Size(390, 844), [
      line('sin(30)', '-0.988031624093'),
      line('sin 45', '0.850903524534'),
      line('sin(1)', '0.841470984808'),
      line('sin(60°)', '0.866025403784'),
    ]);
    Finder offer(String id) => find.byKey(ValueKey('notepad-did-you-mean:$id'));
    expect(offer('sin 45'), findsOneWidget);
    expect(find.byType(ActionChip), findsNWidgets(2));
    await tester.tap(offer('sin(30)'));
    await tester.pump(const Duration(seconds: 1));
    expect(doc.lines.first.source, 'sin(30°)');
    expect(find.byType(ActionChip), findsOneWidget);

    // Nothing to ask where degrees are set.
    AppState().setAngleMode(CalcAngleMode.degrees);
    addTearDown(() => AppState().setAngleMode(CalcAngleMode.radians));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ActionChip), findsNothing);
  }, variant: phone);

  testWidgets('a phone puts a short result beside the input', (tester) async {
    await open(tester, const Size(390, 844), [
      line('a*2', '6'),
      line('expand((a+b)^3)', 'a^3+3*a^2*b+3*a*b^2+b^3+a^3+3*a^2*b'),
    ]);
    Rect input(String source) => tester.getRect(find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == source));
    Rect result(String id) =>
        tester.getRect(find.byKey(ValueKey('notepad-result:$id')));
    expect(result('a*2').center.dy, closeTo(input('a*2').center.dy, 4));
    expect(result('a*2').right, greaterThan(350));
    expect(result('expand((a+b)^3)').top,
        greaterThanOrEqualTo(input('expand((a+b)^3)').bottom - 1));
    expect(visible(tester, Icons.close), 0);

    // The line being edited has its buttons, and keeps the editor.
    await tester.tap(find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'a*2'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(visible(tester, Icons.close), 1);
    expect(tester.testTextInput.isVisible, isTrue);
  }, semanticsEnabled: false, variant: phone);

  testWidgets('an empty document offers examples and is ready for typing',
      (tester) async {
    final doc = await open(tester, const Size(1280, 800),
        [NotepadLine(id: 'only', source: '')]);
    await tester.tap(find.byKey(const ValueKey('example:Rent: 950 €')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect([for (final l in doc.lines) l.source], ['Rent: 950 €', '']);
    expect(find.byKey(const ValueKey('example:Rent: 950 €')), findsNothing);
    tester.testTextInput.enterText('rent*12');
    await tester.pump(const Duration(seconds: 1));
    expect(doc.lines.last.source, 'rent*12');
  }, semanticsEnabled: false, variant: desktop);

  testWidgets('opening the tab puts the cursor into the empty line',
      (tester) async {
    final doc = await open(tester, const Size(1280, 800),
        [line('a = 3', '3'), NotepadLine(id: 'last', source: '')]);
    await tester.tap(find.text('Analysis').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Notepad').first);
    await tester.pumpAndSettle();
    tester.testTextInput.enterText('a+1');
    await tester.pump(const Duration(seconds: 1));
    expect(doc.lines.last.source, 'a+1');
  }, semanticsEnabled: false, variant: desktop);

  testWidgets('a finished unit leaves the next line free to click',
      (tester) async {
    await open(tester, const Size(1280, 800),
        [line('1 atm', '1 atm'), line('a*2', '6')]);
    final list = find.byKey(const ValueKey('calc-suggestions'));
    final first = find.byType(TextField).first;
    final second = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == 'a*2');
    await tester.tap(first);
    await tester.enterText(first, '1 atm in ba');
    await tester.pump();
    expect(list, findsOneWidget);
    await tester.enterText(first, '1 atm in bar');
    await tester.pump();
    expect(list, findsNothing);
    await tester.tap(second);
    await tester.pumpAndSettle();
    expect(tester.widget<TextField>(second).focusNode!.hasFocus, isTrue);
    expect(tester.widget<TextField>(first).controller!.text, '1 atm in bar');
  }, variant: desktop);
}
