// test/notepad_screen_test.dart
//
// Widget-level coverage for Phases 4 + 5 of the Notepad V1 plan:
// adaptive layout, line add/delete/undo, drag-reorder, AppBar
// ⋮-menu actions, doc switching, cached-result rendering, and the
// live-recalc pipeline (debounced edits, pending state, dispatcher
// → EngineService).
//
// The native SymEngine bridge isn't loaded in widget-test env, so
// the engine dispatcher returns "Error: requires native library"
// — which is enough to verify that the recalc pipeline actually
// ran end-to-end. Tests that poke `cachedResult` / `cachedError`
// directly stay reliable because no engine call is made.

import 'dart:ui' as ui;

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/notepad.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/localization/workflow_localizations.dart';
import 'package:crisp_math/engine/notepad_evaluator.dart';
import 'package:crisp_math/engine/notepad_references.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/services/document_history.dart';
import 'package:crisp_math/services/engine_service.dart';
import 'package:crisp_math/widgets/boolean_chip.dart';
import 'package:crisp_math/widgets/calc_suggestions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Resets prefs + AppState. Pre-marks onboarding dismissed so the
/// first-launch tour doesn't pop on top of the Notepad screen.
Future<void> _bootApp(WidgetTester tester, {Size? size}) async {
  SharedPreferences.setMockInitialValues({
    'crisp.onboardingDismissed': true,
  });
  if (size != null) {
    await tester.binding.setSurfaceSize(size);
  }
  await AppState().load(force: true);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.binding.setSurfaceSize(null);
  });
  await tester.pumpWidget(const CrispMathApp());
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Navigate to the Notepad tab. Works at all three breakpoints
/// since `find.text('Notepad')` matches both the NavigationRail
/// label and the BottomNavigationBar label.
Future<void> _gotoNotepad(WidgetTester tester) async {
  final notepad = find.text('Notepad');
  expect(notepad, findsWidgets, reason: 'no Notepad destination found');
  await tester.tap(notepad.first);
  await tester.pumpAndSettle();
}

Finder _editorWithSource(String source) => find.byWidgetPredicate((widget) =>
    widget is TextField && widget.controller?.text == source);

/// Row tooltips are suppressed; find the enabled action by its accessible name.
Finder _rowIconButton(String label) => find.descendant(
    of: find.byType(ReorderableListView),
    matching: find.byWidgetPredicate((widget) =>
        widget is IconButton &&
        widget.onPressed != null &&
        widget.icon is Icon &&
        (widget.icon as Icon).semanticLabel == label));

Finder _deleteLineButtons(WidgetTester tester) => _rowIconButton(
    AppLocalizations.of(tester.element(find.byType(ReorderableListView)))
        .notepadDeleteLine);

/// The editor's path to its reorderable row must never acquire the source
/// chip's button role. On web that role change replaces an ancestor DOM node
/// and blurs an otherwise unchanged, focused textarea.
List<int> _referenceEditorSemanticsPath(
    WidgetTester tester, String source, Finder chip) {
  final chipNode = tester.getSemantics(chip);
  expect(chipNode.label, 'Result of line 1');
  expect(chipNode.flagsCollection.isButton, isTrue);
  expect(chipNode.getSemanticsData().hasAction(ui.SemanticsAction.tap), isTrue);
  final editors = find.semantics.byPredicate((node) =>
      node.flagsCollection.isTextField && node.value == source).evaluate();
  expect(editors, hasLength(1));
  final path = <int>[];
  for (SemanticsNode? node = editors.single; node != null; node = node.parent) {
    path.add(node.id);
    expect(node.id, isNot(chipNode.id),
        reason: 'The source action must not contain the editor.');
    expect(node.flagsCollection.isButton, isFalse,
        reason: 'The editor ancestry must not inherit the source action.');
    if (node.label.contains('Drag to reorder')) {
      expect(node.label, 'Drag to reorder');
      expect(node.getSemanticsData().customSemanticsActionIds, isNotEmpty,
          reason: 'The row must retain its accessible reorder actions.');
      return path;
    }
  }
  fail('The editor has no reorderable row in its semantics ancestry.');
}

Future<void> _worksheetUndo(WidgetTester tester, {bool redo = false}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
  if (redo) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
  if (redo) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
  await tester.pump(const Duration(milliseconds: 350));
  await tester.pumpAndSettle();
}

void main() {
  // Phase 5: the screen now schedules engine work via the persistent
  // worker isolate. Tear it down between tests so a hung worker
  // from a prior test can't leak into the next one.
  tearDown(() async {
    await EngineService.shutdownForTest();
  });

  for (final size in [const Size(390, 844), const Size(1280, 900)]) {
    testWidgets('Use result appends a live reference with undo/redo at $size',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await _bootApp(tester, size: size);
        await _gotoNotepad(tester);
        await tester.enterText(find.byType(TextField).first, '3+4');
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        final state = AppState();
        final doc = state.notepadDocuments[state.currentNotepadDocId]!;
        final source = doc.lines.first;
        expect(source.cachedResult, '7');
        final result = find.byKey(ValueKey('notepad-result:${source.id}'));
        if (size.width < 720) {
          await tester.longPress(result);
        } else {
          await tester.tap(result, buttons: 2);
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text('Use result'));
        await tester.pump();
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(doc.lines, hasLength(1),
            reason: 'Insertion must wait until the sheet releases its focus scope.');
        // Finish dismissal, then build/focus the appended row without advancing
        // its new 300 ms calculation debounce. This is the failing web phase:
        // the source chip exists before the first result adds sibling semantics.
        await tester.pump(const Duration(milliseconds: 400));
        for (var frame = 0; frame < 4; frame++) {
          await tester.pump();
        }
        expect(find.byType(BottomSheet), findsNothing);
        expect(doc.lines, hasLength(2));
        expect(doc.lines.last.cachedResult, isNull);
        final token = resultReferenceToken(source.id);
        final dependentId = doc.lines.last.id;
        final chip = find.byKey(
            ValueKey('notepad-reference:$dependentId:${source.id}'));
        final beforeResult = _referenceEditorSemanticsPath(tester, token, chip);
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(doc.lines, hasLength(2));
        expect(doc.lines.first.id, source.id);
        expect(doc.lines.last.source, token);
        expect(doc.lines.last.cachedResult, '7');
        expect(_referenceEditorSemanticsPath(tester, token, chip), beforeResult,
            reason: 'Result arrival must preserve the editor semantic ancestry.');
        final editor = tester.widget<TextField>(_editorWithSource(token));
        expect(editor.focusNode!.hasFocus, isTrue);
        expect(editor.controller!.selection.extentOffset, token.length);
        expect(find.text('Result of line 1'), findsOneWidget);

        expect(tester.testTextInput.hasAnyClients, isTrue);
        tester.testTextInput.updateEditingValue(TextEditingValue(
            text: '$token+1',
            selection: TextSelection.collapsed(offset: token.length + 2)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        await tester.pumpAndSettle();
        expect(doc.lines.first.source, '3+4');
        expect(doc.lines.last.source, '$token+1');
        expect(doc.lines.last.cachedResult, '8');
        await _worksheetUndo(tester);
        expect(doc.lines.last.source, token);
        expect(doc.lines.last.cachedResult, '7');

        await _worksheetUndo(tester);
        expect(doc.lines, hasLength(1));
        await _worksheetUndo(tester, redo: true);
        expect(doc.lines.last.id, dependentId);
        expect(doc.lines.last.source, token);
        expect(doc.lines.last.cachedResult, '7');
        expect(_editorWithSource(token), findsOneWidget);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('autocomplete owns one keyboard node across editor rebuilds',
      (tester) async {
    final controller = TextEditingController();
    final editorFocus = FocusNode();
    late StateSetter rebuild;
    var names = <String>{'sigma'};
    try {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(builder: (context, setState) {
            rebuild = setState;
            return CalcSuggestions(
              controller: controller,
              focusNode: editorFocus,
              scopeNames: names,
              child: TextField(controller: controller, focusNode: editorFocus),
            );
          }),
        ),
      ));
      await tester.tap(find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'si');
      await tester.pump();
      final listener = find.descendant(
          of: find.byType(CalcSuggestions),
          matching: find.byWidgetPredicate(
              (w) =>
                  w is Focus &&
                  w.onKeyEvent != null &&
                  w.focusNode != null &&
                  w.focusNode != editorFocus)).first;
      final keyboardNode = tester.widget<Focus>(listener).focusNode!;
      rebuild(() => names = {'customAngle'});
      await tester.pump();
      expect(tester.widget<Focus>(listener).focusNode, same(keyboardNode));
      expect(editorFocus.hasFocus, isTrue);
      expect(controller.selection, const TextSelection.collapsed(offset: 2));
      expect(tester.testTextInput.hasAnyClients, isTrue);
      // Continue through the existing input client, without a tap or the
      // implicit focus request made by WidgetTester.enterText.
      tester.testTextInput.updateEditingValue(const TextEditingValue(
          text: 'cust', selection: TextSelection.collapsed(offset: 4)));
      await tester.pump();
      expect(controller.text, 'cust');
      expect(find.text('customAngle'), findsOneWidget);
      await tester.tap(find.text('customAngle'));
      await tester.pump();
      expect(controller.text, 'customAngle');
      await tester.pumpWidget(const SizedBox.shrink());
      expect(() => keyboardNode.addListener(() {}), throwsFlutterError,
          reason: 'The autocomplete owner must dispose its keyboard node.');
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      controller.dispose();
      editorFocus.dispose();
    }
  });

  testWidgets('semantic deletion of a focused source preserves its dependent and Undo',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await _bootApp(tester, size: const Size(1280, 900));
      await _gotoNotepad(tester);
      await tester.enterText(find.byType(TextField).first, '5+4');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      final state = AppState();
      final doc = state.notepadDocuments[state.currentNotepadDocId]!;
      final sourceId = doc.lines.first.id;
      expect(doc.lines.first.cachedResult, '9');
      await tester.tap(find.byKey(ValueKey('notepad-result:$sourceId')),
          buttons: 2);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use result'));
      await tester.pumpAndSettle();
      final dependentId = doc.lines.last.id;
      final expression = '10+${resultReferenceToken(sourceId)}';
      await tester.enterText(
          _editorWithSource(resultReferenceToken(sourceId)), expression);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(doc.lines.last.cachedResult, '19');
      final dependentController =
          tester.widget<TextField>(_editorWithSource(expression)).controller;
      tester.semantics.tap(find.semantics.byPredicate((node) =>
          node.label == 'Result of line 1' &&
          node.getSemanticsData().hasAction(ui.SemanticsAction.tap)));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_editorWithSource('5+4'))
          .focusNode!.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      // Hover the surviving row's source chip while the source stays focused.
      // Deleting the source then moves this row from index 1 to index 0.
      final mouse =
          await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      final sourceChip = find.byKey(
          ValueKey('notepad-reference:$dependentId:$sourceId'));
      await mouse.moveTo(tester.getCenter(sourceChip));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(tester.getSemantics(sourceChip).hint, 'Open source: 5+4');
      expect(tester.widget<TextField>(_editorWithSource('5+4'))
          .focusNode!.hasFocus, isTrue);

      // Accessibility activation invokes the Delete action directly; it does
      // not send a pointer press that can first blur the focused source.
      final deleteActions = find.semantics.byPredicate((node) =>
          (RegExp(r'^Delete line(?:\s+Delete line)?$').hasMatch(node.label) ||
              node.tooltip == 'Delete line') &&
          node.getSemanticsData().hasAction(ui.SemanticsAction.tap));
      expect(deleteActions.evaluate(), hasLength(2));
      tester.semantics.tap(deleteActions.first);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(doc.lines, hasLength(1));
      expect(doc.lines.single.id, dependentId);
      expect(doc.lines.single.source, expression);
      expect(doc.lines.single.cachedResult, isNull);
      expect(doc.lines.single.cachedError, contains('missing'));
      expect(find.text('Missing result'), findsOneWidget);
      expect(tester.widget<TextField>(_editorWithSource(expression)).controller,
          same(dependentController));
      await tester.tap(_editorWithSource(expression));
      await tester.pump();
      expect(tester.widget<TextField>(_editorWithSource(expression))
          .focusNode!.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(doc.lines.map((line) => line.id), [sourceId, dependentId]);
      expect(doc.lines.map((line) => line.cachedResult), ['9', '19']);
      expect(find.text('Missing result'), findsNothing);
      expect(find.text('Result of line 1'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('on a phone a result stays in its place while its line is edited',
      (tester) async {
    await _bootApp(tester, size: const Size(390, 844));
    await _gotoNotepad(tester);
    await tester.enterText(find.byType(TextField).first, '5+4');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final state = AppState();
    final id = state.notepadDocuments[state.currentNotepadDocId]!.lines.first.id;
    final result = find.byKey(ValueKey('notepad-result:$id'));
    final edited = tester.getRect(result);
    expect(edited.right, greaterThan(360));
    final delete = _deleteLineButtons(tester);
    expect(tester.getRect(delete.first).top, greaterThan(edited.bottom - 8));
    final width = tester.getSize(_editorWithSource('5+4')).width;
    expect(width, greaterThan(340));

    // Another line is edited now.
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    expect(
        tester.widget<TextField>(_editorWithSource('5+4')).focusNode!.hasFocus,
        isFalse);
    expect(tester.getRect(result), edited);
    expect(tester.getSize(_editorWithSource('5+4')).width, width);
  });

  testWidgets('phone Undo preserves a reference after hovering the surviving Delete action',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await _bootApp(tester, size: const Size(390, 844));
      await _gotoNotepad(tester);
      await tester.enterText(find.byType(TextField).first, '5+4');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      final state = AppState();
      final doc = state.notepadDocuments[state.currentNotepadDocId]!;
      final sourceId = doc.lines.first.id;
      expect(doc.lines.first.cachedResult, '9');
      await tester.longPress(find.byKey(ValueKey('notepad-result:$sourceId')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use result'));
      await tester.pumpAndSettle();
      final dependentId = doc.lines.last.id;
      final expression = '10+${resultReferenceToken(sourceId)}';
      await tester.enterText(
          _editorWithSource(resultReferenceToken(sourceId)), expression);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(doc.lines.last.cachedResult, '19');
      await tester.tap(find.text('Result of line 1'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_editorWithSource('5+4'))
          .focusNode!.hasFocus, isTrue);

      final mouse =
          await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      final deletePosition = tester.getCenter(_deleteLineButtons(tester).first);
      await mouse.moveTo(deletePosition);
      await mouse.down(deletePosition);
      await mouse.up();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(doc.lines, hasLength(1));
      expect(doc.lines.single.id, dependentId);
      expect(doc.lines.single.source, expression);
      expect(doc.lines.single.cachedResult, isNull);
      expect(doc.lines.single.cachedError, contains('missing'));
      expect(find.text('Missing result'), findsOneWidget);

      // The pointer hovers the surviving row's control. Keep its accessible
      // action available without a floating portal that could be grafted during
      // Undo. A line that has an error offers no graph.
      final remainingDelete = _deleteLineButtons(tester);
      expect(remainingDelete, findsOneWidget);
      await mouse.moveTo(tester.getCenter(remainingDelete));
      await tester.pumpAndSettle();
      expect(find.text('Delete line', findRichText: true), findsNothing);
      for (final (label, count) in [
        ('Delete line', 1),
        ('Link line to graph', 0),
      ]) {
        final actions = find.semantics.byPredicate((node) =>
            node.label == label &&
            node.getSemanticsData().hasAction(ui.SemanticsAction.tap));
        expect(actions.evaluate(), hasLength(count), reason: label);
      }
      final undoPosition = tester.getCenter(find.text('Undo'));
      await mouse.moveTo(undoPosition);
      await mouse.down(undoPosition);
      await mouse.up();
      // Restore directly; do not add an editor tap or a hover-dismissal delay.
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(doc.lines.map((line) => line.id), [sourceId, dependentId]);
      expect(doc.lines.map((line) => line.cachedResult), ['9', '19']);
      final dependentResult = find.byKey(ValueKey('notepad-result:$dependentId'));
      expect(dependentResult, findsOneWidget);
      expect(tester.getSemantics(dependentResult).label, '19');
      expect(find.text('Missing result'), findsNothing);
      expect(find.text('Result of line 1'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  for (final latex in [false, true]) {
    testWidgets('References preserves selection after semantic-menu blur (LaTeX: $latex)',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
      await _bootApp(tester, size: const Size(390, 844));
      await _gotoNotepad(tester);
      final state = AppState();
      final doc = state.notepadDocuments[state.currentNotepadDocId]!;
      if (latex) {
        doc.useLatexInput = true;
        state.setNotepadDocument(doc);
        tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
        addTearDown(
            tester.binding.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pump();
      }
      await tester.enterText(find.byType(TextField).first, '3+4');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add line'));
      await tester.pumpAndSettle();
      await tester.enterText(_editorWithSource(''), '10+0');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      final destination = tester.widget<TextField>(_editorWithSource('10+0'));
      expect(destination.controller!.selection.start, 3);
      expect(destination.controller!.selection.end, 4);

      // Browser accessibility activation can blur the editor before Flutter
      // receives the menu action, and does not send Listener.onPointerDown.
      destination.focusNode!.unfocus();
      await tester.pump();
      expect(destination.focusNode!.hasFocus, isFalse);
      final documentMenuAction = find.semantics.byPredicate((node) =>
          (node.label == 'Document menu' || node.tooltip == 'Document menu') &&
          node.getSemanticsData().hasAction(ui.SemanticsAction.tap));
      tester.semantics.tap(documentMenuAction);
      await tester.pumpAndSettle();
      // Cancelling a menu clears that transaction, not the editing position.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      tester.semantics.tap(documentMenuAction);
      await tester.pumpAndSettle();
      await tester.tap(find.text('References…'));
      await tester.pumpAndSettle();
      expect(find.byKey(ValueKey(
          'notepad-reference-choice:${doc.lines.last.id}')), findsNothing,
          reason: 'The destination cannot reference itself.');
      await tester.tap(find.byKey(ValueKey(
          'notepad-reference-choice:${doc.lines.first.id}')));
      await tester.pump();
      expect(find.byKey(const ValueKey('notepad-reference-picker')),
          findsOneWidget);
      expect(doc.lines.last.source, '10+0',
          reason: 'The picker must release its focus scope before editing resumes.');
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      final text = '10+${resultReferenceToken(doc.lines.first.id)}';
      expect(doc.lines, hasLength(2));
      expect(doc.lines.last.source, text);
      expect(doc.lines.last.cachedResult, '17');
      final insertedEditor = tester.widget<TextField>(_editorWithSource(text));
      expect(insertedEditor.focusNode!.hasFocus, isTrue);
      expect(insertedEditor.controller!.selection.extentOffset, text.length);

      await _worksheetUndo(tester);
      expect(doc.lines.last.source, '10+0');
      expect(_editorWithSource('10+0'), findsOneWidget,
          reason: 'Undo must also update a still-focused editor.');
      await _worksheetUndo(tester, redo: true);
      expect(doc.lines.last.source, text);
      expect(_editorWithSource(text), findsOneWidget);
      final chip = find.byKey(ValueKey(
          'notepad-reference:${doc.lines.last.id}:${doc.lines.first.id}'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_editorWithSource('3+4'))
          .focusNode!.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    });
  }

  testWidgets('a title with one # folds its section, a comment does not',
      (tester) async {
    await _bootApp(tester, size: const Size(390, 844));
    await _gotoNotepad(tester);
    final state = AppState();
    final doc = state.notepadDocuments[state.currentNotepadDocId]!;
    doc.lines
      ..clear()
      ..add(NotepadLine(id: 'trip', source: '# Trip to Rome'))
      ..add(NotepadLine(id: 'a', source: '3+4', cachedResult: '7'))
      ..add(NotepadLine(id: 'c', source: '# only a note'))
      ..add(NotepadLine(id: 'b', source: '5+6', cachedResult: '11'))
      ..add(NotepadLine(id: 'next', source: '# Shopping'))
      ..add(NotepadLine(id: 'd', source: '8+9', cachedResult: '17'));
    state.setNotepadDocument(doc);
    await tester.pumpAndSettle();
    expect(_rowIconButton('Collapse section'), findsNWidgets(2));
    await tester.tap(_rowIconButton('Collapse section').first);
    await tester.pumpAndSettle();
    expect(_editorWithSource('3+4'), findsNothing);
    expect(_editorWithSource('5+6'), findsNothing);
    expect(_editorWithSource('8+9'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('source chips reveal distant rows inside collapsed sections',
      (tester) async {
    await _bootApp(tester, size: const Size(390, 844));
    await _gotoNotepad(tester);
    final state = AppState();
    final doc = state.notepadDocuments[state.currentNotepadDocId]!;
    doc.lines
      ..clear()
      ..add(NotepadLine(id: 'section', source: '## Source'))
      ..add(NotepadLine(id: 'source', source: '3+4', cachedResult: '7'))
      ..add(NotepadLine(id: 'work', source: '## Calculations'));
    for (var i = 0; i < 45; i++) {
      doc.lines.add(NotepadLine(id: 'filler-$i', source: '$i', cachedResult: '$i'));
    }
    doc.lines.add(NotepadLine(id: 'dependent',
        source: '${resultReferenceToken('source')}*2', cachedResult: '14'));
    state.setNotepadDocument(doc);
    await tester.pumpAndSettle();
    await tester.tap(_rowIconButton('Collapse section').first);
    await tester.pumpAndSettle();
    expect(_editorWithSource('3+4'), findsNothing);
    final chip = find.byKey(
        const ValueKey('notepad-reference:dependent:source'));
    final scrollable = find.descendant(of: find.byType(ReorderableListView),
        matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(chip, 500,
        scrollable: scrollable, maxScrolls: 40);
    await tester.pumpAndSettle();
    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(_editorWithSource('3+4').hitTestable(), findsOneWidget);
    expect(tester.widget<TextField>(_editorWithSource('3+4'))
        .focusNode!.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening a linked manager copy recalculates its cleared caches',
      (tester) async {
    await _bootApp(tester, size: const Size(390, 844));
    await _gotoNotepad(tester);
    final state = AppState();
    final original = state.notepadDocuments[state.currentNotepadDocId]!;
    original.name = 'Linked sheet';
    final source = original.lines.first;
    source.source = '3+4';
    source.cachedResult = '7';
    original.lines.add(NotepadLine.fresh(
        source: '${resultReferenceToken(source.id)}*2')..cachedResult = '14');
    state.setNotepadDocument(original);
    await tester.pumpAndSettle();
    final labels = AppLocalizations.of(
        tester.element(find.byType(AppBar).first));
    await tester.tap(find.byTooltip(labels.notepadDocumentMenu));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text(labels.notepadManageNotepads),
        160, scrollable: find.byType(Scrollable).last);
    await tester.tap(find.text(labels.notepadManageNotepads));
    await tester.pumpAndSettle();
    final originalRow = find.widgetWithText(ListTile, original.name);
    await tester.tap(find.descendant(of: originalRow,
        matching: find.byType(PopupMenuButton<String>)));
    await tester.pumpAndSettle();
    await tester.tap(find.text(labels.notepadDuplicate));
    await tester.pumpAndSettle();
    final copy = state.notepadDocuments.values
        .singleWhere((doc) => doc.name == 'Linked sheet (copy)');
    expect(copy.lines.every((line) => line.cachedResult == null), isTrue);
    expect(resultReferencesIn(copy.lines.last.source).single.lineId,
        copy.lines.first.id);
    await tester.tap(find.widgetWithText(ListTile, copy.name));
    // Opening schedules the debounce after the controller-switch frame.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    // Multiplication uses the real engine worker, unlike the local small-sum
    // path. Let isolate messages arrive between fake-clock frame pumps;
    // pumpAndSettle alone spins on the pending indicator without real I/O.
    for (var i = 0; i < 30; i++) {
      if (copy.lines.every((line) =>
          line.cachedResult != null || line.cachedError != null)) {
        break;
      }
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pump();
    }
    await tester.pump();
    expect(state.currentNotepadDocId, copy.id);
    expect(copy.lines.first.cachedResult, '7');
    expect(copy.lines.last.cachedResult, '14');
    expect(copy.lines.every((line) => line.cachedError == null), isTrue);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(original.lines.last.source,
        '${resultReferenceToken(source.id)}*2');
    expect(tester.takeException(), isNull);
  });

  testWidgets('computed multi-digit result exposes its complete accessible value',
      (tester) async {
    final semantics = tester.ensureSemantics();
    try {
    await _bootApp(tester, size: const Size(390, 844));
    await _gotoNotepad(tester);
    await tester.enterText(find.byType(TextField).first, '2+37');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    final state = AppState();
    final line = state.notepadDocuments[state.currentNotepadDocId]!.lines.first;
    expect(line.cachedResult, '39');
    final result = find.byKey(ValueKey('notepad-result:${line.id}'));
    expect(result, findsOneWidget);
    expect(tester.getSemantics(result).label, '39');
    expect(find.byTooltip('Result details'), findsNothing,
        reason: 'result metadata must not add an icon to every line');
    await tester.tap(result, buttons: 2);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Result details'));
    await tester.pumpAndSettle();
    expect(find.text('Exact · Integer arithmetic'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('Copy as Markdown exports an entered plot as readable metadata',
      (tester) async {
    String? copiedText;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copiedText = (call.arguments as Map)['text'] as String;
      } else if (call.method == 'Clipboard.getData') {
        return copiedText == null ? null : {'text': copiedText};
      }
      return null;
    });
    addTearDown(() =>
        messenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await _bootApp(tester, size: const Size(390, 844));
    await _gotoNotepad(tester);
    const source = 'plot(x^2,x,-2,2)';
    await tester.enterText(find.byType(TextField).first, source);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    final state = AppState();
    final line = state.notepadDocuments[state.currentNotepadDocId]!.lines.first;
    expect(line.source, source);
    expect(line.cachedError, isNull);
    expect(line.cachedResult, startsWith('__plot__:'));

    // Exercise the real menu callback. Bounded pumps avoid waiting for the
    // independent graph sampling isolate in the widget test's fake clock.
    await tester.tap(find.byTooltip('Document menu'));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.text('Export…'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 350));
    }
    await tester.tap(find.text('Copy as Markdown'));
    await tester.pump(const Duration(milliseconds: 350));
    expect(copiedText, contains('`$source`'));
    expect(copiedText, contains('Plot of x^2; x in [-2, 2]'));
    expect(copiedText, isNot(contains('__plot__')));
    expect(line.cachedResult, startsWith('__plot__:'),
        reason: 'Copying must not rewrite the stored mathematical output.');
    expect(tester.takeException(), isNull);
  });

  for (final configuration in [
    (const Size(390, 844), 1.0),
    (const Size(390, 844), 2.0),
    (const Size(1280, 900), 1.0),
  ]) {
    testWidgets('long computed math scrolls completely at $configuration',
        (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        String? copiedText;
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copiedText = (call.arguments as Map)['text'] as String;
          } else if (call.method == 'Clipboard.getData') {
            return copiedText == null ? null : {'text': copiedText};
          }
          return null;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
        await _bootApp(tester, size: configuration.$1);
        await _gotoNotepad(tester);
        tester.binding.platformDispatcher.textScaleFactorTestValue = configuration.$2;
        addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);
        const value = 'x^6 + 6*x^5*y + 15*x^4*y^2 + 20*x^3*y^3 + '
            '15*x^2*y^4 + 6*x*y^5 + y^6';
        final state = AppState();
        final doc = state.notepadDocuments[state.currentNotepadDocId]!;
        doc.lines.add(NotepadLine(id: 'long-result',
            source: 'expand((x+y)^6)', cachedResult: value));
        state.setNotepadDocument(doc);
        await tester.pumpAndSettle();
        final result = find.byKey(const ValueKey('notepad-result:long-result'));
        final viewport = find.byKey(const ValueKey('notepad-result-scroll:long-result'));
        final scroll = find.descendant(of: viewport, matching: find.byType(Scrollable));
        expect(tester.takeException(), isNull);
        expect(tester.getSemantics(result).label, value);
        final position = tester.state<ScrollableState>(scroll).position;
        expect(position.maxScrollExtent, greaterThan(0));
        final bounds = tester.getRect(viewport);
        expect(bounds.left, greaterThanOrEqualTo(0));
        expect(bounds.right, lessThanOrEqualTo(configuration.$1.width));
        await tester.drag(viewport,
            Offset(-(position.maxScrollExtent + bounds.width), 0));
        await tester.pumpAndSettle();
        expect(position.pixels, position.maxScrollExtent);
        expect(tester.getSemantics(result).label, value);
        await tester.tap(viewport, buttons: 2);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final actions = find.byKey(const ValueKey('notepad-result-actions-scroll'));
        expect(actions, findsOneWidget);
        final lastAction = find.descendant(of: actions, matching: find.byType(ListTile)).last;
        await tester.ensureVisible(lastAction);
        await tester.pumpAndSettle();
        final lastBounds = tester.getRect(lastAction);
        expect(lastBounds.top, greaterThanOrEqualTo(0));
        expect(lastBounds.bottom, lessThanOrEqualTo(configuration.$1.height));
        await tester.ensureVisible(find.text('Copy result'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy result'));
        await tester.pumpAndSettle();
        expect(copiedText, value);
        final clipboard = await tester.runAsync(
            () => Clipboard.getData(Clipboard.kTextPlain));
        expect(clipboard?.text, value);
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    }, timeout: const Timeout(Duration(seconds: 30)));
  }

  testWidgets('guided creation preserves existing source and cancels stale linking',
      (tester) async {
    await _bootApp(tester, size: const Size(390, 844));
    await _gotoNotepad(tester);
    final state = AppState();
    final existing = state.notepadDocuments[state.currentNotepadDocId]!;
    existing.lines.first.source = '// My existing work';
    state.setNotepadDocument(existing);
    await tester.pumpAndSettle();
    final created = <String>[];
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Templates and examples…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Explore a linked worksheet'));
      final id = state.currentNotepadDocId!;
      created.add(id);
      expect(id, isNot(existing.id));
      expect(state.notepadDocuments[id]!.lines.map((line) => line.source),
          ['a=3', 'f(x)=x^2+a', 'f(4)']);
      // Switch before the creation continuation's real evaluation starts.
      state.setCurrentNotepadDoc(existing.id);
      await tester.pumpAndSettle();
      expect(state.graphLinks.values.where((link) => link.documentId == id), isEmpty);
    }
    expect(created.toSet().length, 2);
    expect(state.notepadDocuments[existing.id]!.lines.first.source, '// My existing work');
    expect(tester.takeException(), isNull);
  });

  for (final locale in ['en', 'de', 'fr', 'es']) {
    testWidgets('worksheet actions stay reachable in $locale at phone text scale 2',
        (tester) async {
      await _bootApp(tester, size: const Size(390, 844));
      await _gotoNotepad(tester);
      tester.binding.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.binding.platformDispatcher.clearTextScaleFactorTestValue);
      final state = AppState();
      state.setLocale(Locale(locale));
      final doc = state.notepadDocuments[state.currentNotepadDocId]!;
      doc.lines.first.source = '// Existing source';
      state.setNotepadDocument(doc);
      await tester.pumpAndSettle();
      final labels = WorkflowLocalizations(locale);
      // Regression: history and export used to be text buttons on their
      // own row above the document, which cost a full line. On a phone
      // they live in the document menu, so the title keeps its width.
      expect(find.widgetWithText(OutlinedButton, labels.text(WorkflowLabel.worksheetHistory)),
          findsNothing,
          reason: 'history must not spend a body row');
      expect(find.widgetWithText(OutlinedButton, labels.text(WorkflowLabel.worksheetExport)),
          findsNothing,
          reason: 'export must not spend a body row');
      expect(find.byTooltip(labels.text(WorkflowLabel.worksheetHistory)),
          findsNothing,
          reason: 'compact app bar keeps only the essentials');
      expect(find.byTooltip(labels.text(WorkflowLabel.worksheetExport)),
          findsNothing,
          reason: 'compact app bar keeps only the essentials');
      expect(tester.takeException(), isNull,
          reason: 'App bar must not overflow at phone text scale 2');
      final context = tester.element(find.byType(AppBar).first);
      final words = AppLocalizations.of(context);
      await tester.tap(find.byTooltip(AppLocalizations.of(context).notepadDocumentMenu));
      await tester.pumpAndSettle();
      expect(find.text('${words.notepadExportMenu}…'), findsOneWidget);
      final own = find.text('${words.notepadThisDocument}…');
      await tester.scrollUntilVisible(own, 120,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(own);
      await tester.pumpAndSettle();
      expect(find.text(labels.text(WorkflowLabel.worksheetHistory)), findsOneWidget);
      await tester.scrollUntilVisible(
          find.text(labels.text(WorkflowLabel.worksheetHistory)), 120,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text(labels.text(WorkflowLabel.worksheetHistory)));
      await tester.pumpAndSettle();
      expect(find.text(labels.text(WorkflowLabel.historySave)), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: 'History instructions must scroll instead of overflowing');
      await tester.tap(find.text(labels.text(WorkflowLabel.close)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppLocalizations.of(context).notepadDocumentMenu));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.text('${words.notepadExportMenu}…'), 120,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('${words.notepadExportMenu}…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(labels.text(WorkflowLabel.worksheetExport)));
      await tester.pumpAndSettle();
      expect(find.text(labels.text(WorkflowLabel.exportSave, 'MD')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(labels.text(WorkflowLabel.close)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip(AppLocalizations.of(context).notepadDocumentMenu));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
          find.text('${words.notepadExamplesMenu}…'), 120,
          scrollable: find.byType(Scrollable).last);
      await tester.tap(find.text('${words.notepadExamplesMenu}…'));
      await tester.pumpAndSettle();
      expect(find.text(labels.text(WorkflowLabel.exploreWorksheet)), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final size in [const Size(390, 844), const Size(1280, 900)]) {
    testWidgets('blank worksheet can preview and restore history at $size',
        (tester) async {
      // The static persistence queue belongs to this test's fake-async zone.
      DocumentHistory.resetForTest();
      await _bootApp(tester, size: size);
      await _gotoNotepad(tester);
      final state = AppState();
      final doc = state.notepadDocuments[state.currentNotepadDocId]!;
      await tester.enterText(find.byType(TextField).first, '2+37');
      await tester.pump(const Duration(milliseconds: 350));
      await DocumentHistory().save(doc, label: 'Saved calculation');
      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(doc.lines.first.source, isEmpty);

      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      expect(find.text('This document…'), findsOneWidget);
      expect(find.text('View linked graph'), findsNothing);
      await tester.tap(find.text('Export…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Worksheet export preview'));
      await tester.pumpAndSettle();
      expect(find.text('Save MD'), findsOneWidget);
      await tester.tap(find.text('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This document…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Document history'));
      await tester.pumpAndSettle();
      expect(find.text('Saved calculation'), findsOneWidget);
      await tester.ensureVisible(find.text('Compare'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compare'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore checkpoint'));
      await tester.pumpAndSettle();
      expect(state.notepadDocuments[doc.id]!.lines.first.source, '2+37');
      expect(tester.takeException(), isNull);
    });
  }

  for (final locale in const {
    'en': 'Insert template',
    'de': 'Vorlage einfügen',
    'fr': 'Insérer un modèle',
    'es': 'Insertar plantilla',
  }.entries) {
    testWidgets(
        'template picker uses ${locale.key} labels and creates a document',
        (tester) async {
      await _bootApp(tester, size: const Size(390, 844));
      await _gotoNotepad(tester);
      final state = AppState();
      final originalId = state.currentNotepadDocId;
      state.setLocale(Locale(locale.key));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(AppBar).first);
      await tester.tap(
          find.byTooltip(AppLocalizations.of(context).notepadDocumentMenu));
      await tester.pumpAndSettle();
      final examples =
          find.text('${AppLocalizations.of(context).notepadExamplesMenu}…');
      await tester.ensureVisible(examples);
      await tester.pumpAndSettle();
      await tester.tap(examples);
      await tester.pumpAndSettle();
      final menuItem =
          find.widgetWithText(PopupMenuItem<String>, '${locale.value}…');
      expect(menuItem, findsOneWidget);
      await tester.ensureVisible(menuItem);
      await tester.pumpAndSettle();
      await tester.tap(menuItem);
      await tester.pumpAndSettle();
      expect(find.descendant(
          of: find.byType(SimpleDialog), matching: find.text(locale.value)),
          findsOneWidget);
      final budget = AppLocalizations.of(context)
          .notepadTemplateName('budget', 'Budget Calculator');
      await tester.tap(find.text(budget));
      await tester.pump();
      expect(state.currentNotepadDocId, isNot(originalId));
      expect(state.notepadDocuments[state.currentNotepadDocId]!.name, budget);
      expect(tester.takeException(), isNull);
    });
  }

  group('NotepadScreen — breakpoints', () {
    testWidgets('tab visible at narrow (bottom nav) breakpoint',
        (tester) async {
      await _bootApp(tester, size: const Size(400, 800));
      expect(find.text('Notepad'), findsOneWidget);
      await _gotoNotepad(tester);
      // First-launch seed creates an `Untitled` doc.
      expect(find.text('Untitled'), findsOneWidget);
    });

    testWidgets('tab visible at medium (nav rail) breakpoint', (tester) async {
      await _bootApp(tester, size: const Size(900, 800));
      expect(find.text('Notepad'), findsWidgets);
      await _gotoNotepad(tester);
      expect(find.text('Untitled'), findsOneWidget);
    });

    testWidgets('tab visible at wide (extended rail) breakpoint',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      expect(find.text('Notepad'), findsWidgets);
      await _gotoNotepad(tester);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Untitled')),
          findsOneWidget);
      expect(find.widgetWithText(ListTile, 'Untitled'), findsOneWidget);
    });
  });

  group('NotepadScreen — line operations', () {
    testWidgets('+ button appends a line to the active doc', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final docBefore =
          AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      final beforeCount = docBefore.lines.length;
      await tester.tap(find.byTooltip('Add line'));
      await tester.pumpAndSettle();
      final docAfter =
          AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      expect(docAfter.lines.length, beforeCount + 1);
    });

    testWidgets('delete line shows snackbar with Undo that restores it',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      // Append a second line so we have something to delete that's
      // distinguishable from the empty seeded line.
      doc.lines.add(NotepadLine.fresh(source: 'will-be-deleted'));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      // Delete it via the per-row close icon. Use bounded pumps
      // rather than pumpAndSettle so the test doesn't block on the
      // Phase-5 300 ms-debounced recalc timer that fires after a
      // delete (the recalc itself is exercised by its own tests).
      // The snackbar's slide-in animation takes ~250 ms; pump in
      // chunks so its Undo button is hit-testable before the
      // recalc timer fires at +300 ms.
      final deleteBtns = _deleteLineButtons(tester);
      expect(deleteBtns, findsWidgets);
      await tester.tap(deleteBtns.last);
      // Pump short of 300ms — past the snackbar slide-in but
      // before the recalc timer.
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 250));
      expect(doc.lines.where((l) => l.source == 'will-be-deleted'), isEmpty,
          reason: 'line should be gone after delete');

      // Snackbar with Undo is visible + hit-testable.
      expect(find.text('Line deleted'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      // Tap Undo → line restored, with warnIfMissed disabled in
      // case the Undo button is slightly clipped by the surface
      // bottom — we just need the tap to land.
      await tester.tap(find.text('Undo'), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      final restored =
          AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      expect(
        restored.lines.any((l) => l.source == 'will-be-deleted'),
        isTrue,
        reason: 'undo should restore the line',
      );
    });

    testWidgets('delete feedback expires and has a dismiss control', (tester) async {
      await _bootApp(tester, size: const Size(390, 844));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.add(NotepadLine.fresh(source: 'temporary'));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      await tester.tap(_deleteLineButtons(tester).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Line deleted'), findsOneWidget);
      expect(find.descendant(
          of: find.byType(SnackBar), matching: find.byIcon(Icons.close)),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Line deleted'), findsNothing);
    });

    testWidgets('snackbar undo and keyboard undo do not duplicate a deleted line',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      final line = NotepadLine.fresh(source: 'restore-once');
      doc.lines.add(line);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      await tester.tap(_deleteLineButtons(tester).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Undo'));
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(doc.lines.where((item) => item.id == line.id), hasLength(1));
    });

    testWidgets('keyboard undo dismisses deletion feedback and redo works',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      final line = NotepadLine.fresh(source: 'keep-format')
        ..resultFormat = LineResultFormat.hex;
      doc.lines.add(line);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      await tester.tap(_deleteLineButtons(tester).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump(const Duration(milliseconds: 300));
      expect(doc.lines.where((item) => item.id == line.id), hasLength(1));
      expect(doc.lines.firstWhere((item) => item.id == line.id).resultFormat,
          LineResultFormat.hex);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Line deleted'), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(doc.lines.where((item) => item.id == line.id), isEmpty);
    });

    testWidgets('a later edit dismisses the obsolete deletion undo',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      final line = NotepadLine.fresh(source: 'deleted');
      doc.lines.add(line);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      await tester.tap(_deleteLineButtons(tester).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Line deleted'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'new edit');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Line deleted'), findsNothing);
      expect(doc.lines.where((item) => item.id == line.id), isEmpty);
    });

    testWidgets('edit clears stale cached result immediately', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      final line = NotepadLine(
        id: 'fixed-id',
        source: '1+1',
        cachedResult: '2',
      );
      doc.lines.add(line);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      // Edit the row's text field. Bounded pump so we don't block
      // on the 300 ms debounce + engine recalc; the cache is
      // cleared synchronously inside `_onLineEdited`.
      await tester.enterText(find.byType(TextField).last, '2+2');
      await tester.pump(const Duration(milliseconds: 50));

      final after =
          AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      final edited = after.lines.firstWhere((l) => l.id == 'fixed-id');
      expect(edited.source, '2+2');
      expect(edited.cachedResult, isNull,
          reason:
              'edit drops stale cache synchronously; recalc runs after debounce');
    });
  });

  group('NotepadScreen — ⋮ menu', () {
    testWidgets('document search is reachable without a keyboard', (tester) async {
      await _bootApp(tester, size: const Size(390, 844));
      await _gotoNotepad(tester);
      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search document'));
      await tester.pumpAndSettle();
      final search = find.byWidgetPredicate((widget) => widget is TextField &&
          widget.decoration?.hintText == 'Search…');
      expect(search, findsOneWidget);
      await tester.tap(find.byIcon(Icons.close).first);
      await tester.pumpAndSettle();
      expect(search, findsNothing);
    });

    testWidgets('search counts only rows the user can see', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId]!;
      doc.lines
        ..clear()
        ..addAll([
          NotepadLine(id: 'heading', source: '## Section'),
          NotepadLine(id: 'hidden', source: 'alpha hidden'),
        ]);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      // Collapse the section so its only match is out of view.
      await tester.tap(_rowIconButton('Collapse section'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search document'));
      await tester.pumpAndSettle();
      final field = find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.hintText == 'Search…');
      await tester.enterText(field, 'alpha');
      await tester.pumpAndSettle();
      expect(find.text('0 shown · 1 hidden'), findsOneWidget);
      await tester.tap(_rowIconButton('Expand section'));
      await tester.pumpAndSettle();
      expect(find.text('1 matches'), findsOneWidget);
      // A matching heading is highlighted like any other matching row.
      await tester.enterText(field, 'Section');
      await tester.pumpAndSettle();
      final heading = tester.widget<Container>(find
          .ancestor(
              of: find.byKey(const ValueKey('row-heading')),
              matching: find.byType(Container))
          .first);
      expect(heading.color, isNotNull,
          reason: 'a heading match must be visibly highlighted');
    });

    testWidgets('New document creates Untitled 2 and switches to it',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);

      // Listed beside the page, so the menu does not repeat it.
      await tester.tap(find.text('New document'));
      await tester.pumpAndSettle();

      // Sequential naming (decision #8): `Untitled` is taken by the
      // first-launch seed, so the second is `Untitled 2`.
      final state = AppState();
      final current = state.notepadDocuments[state.currentNotepadDocId!]!;
      expect(current.name, 'Untitled 2');
      // AppBar title reflects it.
      expect(find.text('Untitled 2'), findsWidgets);
    });

    testWidgets('the Welcome doc is one click away',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);

      await tester.tap(find.text('Welcome'));
      // Its lines recalculate, which a test clock does not finish.
      await tester.pump(const Duration(milliseconds: 300));

      expect(AppState().currentNotepadDocId, kWelcomeNotepadDocId);
      // AppBar title shows "Welcome".
      expect(find.text('Welcome'), findsWidgets);
    });

    testWidgets('Open Welcome sample recreates the doc if previously deleted',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      // Delete Welcome before navigating.
      AppState().deleteNotepadDocument(kWelcomeNotepadDocId);
      expect(AppState().notepadDocuments.containsKey(kWelcomeNotepadDocId),
          isFalse);
      await tester.pumpAndSettle();

      await _gotoNotepad(tester);
      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      // The empty document offers it as well.
      final inMenu = find.descendant(
          of: find.byType(PopupMenuItem<String>),
          matching: find.text('Open Welcome sample'));
      await tester.tap(find.text('Templates and examples…'));
      await tester.pumpAndSettle();
      await tester.tap(inMenu);
      await tester.pumpAndSettle();

      expect(AppState().notepadDocuments.containsKey(kWelcomeNotepadDocId),
          isTrue);
      expect(AppState().currentNotepadDocId, kWelcomeNotepadDocId);
    });

    testWidgets('Delete document shows snackbar with Undo that restores it',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);

      // Create a doc we can safely delete.
      // Listed beside the page, so the menu does not repeat it.
      await tester.tap(find.text('New document'));
      await tester.pumpAndSettle();
      final state = AppState();
      final victimId = state.currentNotepadDocId!;
      final victimName = state.notepadDocuments[victimId]!.name;

      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This document…'));
      await tester.pumpAndSettle();
      final deleteItem = find.text('Delete document');
      await tester.ensureVisible(deleteItem);
      await tester.pumpAndSettle();
      await tester.tap(deleteItem);
      await tester.pumpAndSettle();

      expect(state.notepadDocuments.containsKey(victimId), isFalse);
      expect(find.text('Document "$victimName" deleted'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(state.notepadDocuments.containsKey(victimId), isTrue);
    });
  });

  group('NotepadScreen — rendering', () {
    testWidgets('formulas are typeset, amounts are text', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.addAll([
        NotepadLine(id: 'r1', source: '2 + 2', cachedResult: '4'),
        NotepadLine(id: 'r2', source: '1 € + 2 €', cachedResult: '3 EUR'),
        NotepadLine(id: 'r4', source: '9:00 + 1 h', cachedResult: '10:00'),
        NotepadLine(id: 'r5', source: 'today', cachedResult: '2026-12-25'),
      ]);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      expect(find.byType(Math), findsNothing);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('3 €'), findsOneWidget);
      expect(find.text('10:00'), findsOneWidget);
      expect(find.text('Friday, December 25, 2026'), findsOneWidget);
      // A name that the answer does not need is no slip.
      doc.lines.addAll([
        NotepadLine(id: 'r6', source: 'weekday x', cachedResult: 'Friday')
          ..cachedFreeVars = ['weekday'],
        NotepadLine(id: 'r8', source: 'x + 5', cachedResult: '[3 in, 2 in]')
          ..cachedFreeVars = ['in'],
        NotepadLine(id: 'r7', source: 'rnet*2', cachedResult: '2*rnet')
          ..cachedFreeVars = ['rnet'],
      ]);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      expect(find.textContaining('weekday'), findsOneWidget);
      expect(find.textContaining('No value'), findsOneWidget);
      expect(find.textContaining(RegExp('No value.*rnet')), findsOneWidget);
      doc.lines.removeRange(doc.lines.length - 3, doc.lines.length);

      doc.lines.add(NotepadLine(
          id: 'r3', source: 'x*x/2', cachedResult: 'x^2/2'));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      expect(find.byType(Math), findsOneWidget);
    });

    testWidgets('a formula with a letter can be drawn', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines
        ..clear()
        ..add(NotepadLine(id: 'p1', source: 'x + 5', cachedResult: 'x + 5')
          ..cachedFreeVars = ['x'])
        ..add(NotepadLine(id: 'p2', source: '2 + 5', cachedResult: '7'));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.show_chart), findsNWidgets(2)); // and its tab
    });

    testWidgets('Round 113: cachedResult "true" renders a BooleanChip',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.add(NotepadLine(
        id: 'r-bool-true',
        source: '2 == 2',
        cachedResult: 'true',
      ));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      expect(find.byType(BooleanChip), findsOneWidget);
      final chip = tester.widget<BooleanChip>(find.byType(BooleanChip));
      expect(chip.value, isTrue);
      expect(find.text('true'), findsOneWidget);
    });

    testWidgets('Round 113: cachedResult "false" renders a BooleanChip',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.add(NotepadLine(
        id: 'r-bool-false',
        source: '2 == 3',
        cachedResult: 'false',
      ));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      expect(find.byType(BooleanChip), findsOneWidget);
      final chip = tester.widget<BooleanChip>(find.byType(BooleanChip));
      expect(chip.value, isFalse);
      expect(find.text('false'), findsOneWidget);
    });

    testWidgets('Round 113: non-boolean result skips the chip path',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.add(NotepadLine(
        id: 'r-num',
        source: '2 + 2',
        cachedResult: '4',
      ));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      expect(find.byType(BooleanChip), findsNothing);
      expect(find.text('4'), findsOneWidget);
    });

    testWidgets('blocked-by error renders an actionable chip with alias',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.add(NotepadLine(
        id: 'upstream',
        source: 'oops',
        cachedError: NotepadErrorPrefix.fromEngine('Error: parse failed'),
      ));
      doc.lines.add(NotepadLine(
        id: 'downstream',
        source: 'line2 + 1',
        cachedError: NotepadErrorPrefix.blocked('upstream', 'line2'),
      ));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      expect(find.text('Blocked by line2'), findsOneWidget);
      // Chip is tappable (ActionChip) — pressing shouldn't throw.
      await tester.tap(find.text('Blocked by line2'));
      await tester.pumpAndSettle();
    });
  });

  group('NotepadScreen — Phase 5 recalc', () {
    testWidgets('blank row keeps editor focus when its layout expands',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.clear();
      doc.lines.add(NotepadLine.fresh(source: ''));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      final editor = find.byType(TextField).first;
      await tester.tap(editor);
      await tester.enterText(editor, '2026-10-01');
      final before = tester.state(find.byType(EditableText).first);
      await tester.pump();
      expect(tester.state(find.byType(EditableText).first), same(before));
      expect(tester.widget<TextField>(editor).focusNode!.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await tester.enterText(editor, '2026-10-01 + 2 days');
      expect(doc.lines.first.source, '2026-10-01 + 2 days');
    });
    // Widget tests run on FakeAsync; the engine worker isolate runs
    // on real wall-clock, so we can't drive a full dispatcher round-
    // trip from a fake-clock pump. What we *can* verify is that the
    // 300 ms debounce timer fires and the screen flips into the
    // pending state — that's enough to prove the recalc pipeline is
    // wired up; the real engine round-trip is exercised in the
    // running app.

    testWidgets('typing into a line clears cache and arms a debounced recalc',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.add(NotepadLine(
        id: 'p5-eval',
        source: '',
        cachedResult: 'stale',
      ));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      // Fractions still require the asynchronous engine worker.
      await tester.enterText(find.byType(TextField).last, '2 / 3');
      // Stale cache is cleared synchronously inside _onLineEdited
      // — no wait needed.
      final line = AppState()
          .notepadDocuments[AppState().currentNotepadDocId!]!
          .lines
          .firstWhere((l) => l.id == 'p5-eval');
      expect(line.source, '2 / 3');
      expect(line.cachedResult, isNull);
      expect(line.cachedError, isNull);

      // Advance past the 300 ms debounce → recalc fires, screen
      // marks the line as pending. The CircularProgressIndicator
      // in `_NotepadResultColumn` is the visual signal.
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(CircularProgressIndicator), findsWidgets,
          reason: 'pending state should appear after the debounce fires');
    });

    testWidgets('⋮ menu Recalculate all triggers an immediate recalc',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      doc.lines.add(NotepadLine(id: 'p5-recalc-all', source: '1 / 3'));
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This document…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recalculate all'));
      // Recalculate-all calls _runRecalc synchronously; the setState
      // marking the line pending fires before any await, so a single
      // small pump is enough to observe the indicator.
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(CircularProgressIndicator), findsWidgets,
          reason: 'Recalculate all should flip the row into pending state');
    });

    testWidgets('small sums complete after debounce and update cached results',
        (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);
      final doc = AppState().notepadDocuments[AppState().currentNotepadDocId!]!;
      final line = NotepadLine(id: 'small-sum', source: '');
      doc.lines.add(line);
      AppState().setNotepadDocument(doc);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '2 + 3');
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();
      expect(line.cachedResult, '5');
      expect(line.cachedError, isNull);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('NotepadScreen — Phase 6 use directive', () {
    testWidgets('unknown import flags the use line as errored', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);

      // Build a doc with `use foo` against a variable that doesn't
      // exist in AppState.userVariables.
      final doc = NotepadDocument.fresh(name: 'P6 unknown');
      doc.lines.clear();
      doc.lines.addAll([
        NotepadLine.fresh(source: 'use foo'),
        NotepadLine.fresh(source: '2 + 3'),
      ]);
      AppState().setNotepadDocument(doc);
      AppState().setCurrentNotepadDoc(doc.id);
      await tester.pumpAndSettle();

      // Recalculate all → resolver sets the unknown-import error
      // BEFORE the evaluator runs (post-eval ordering would be
      // engine-isolate-dependent and unreliable in test env).
      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This document…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recalculate all'));
      // A short pump is enough — the use-line error is set
      // synchronously inside _runRecalcBody before any await.
      await tester.pump(const Duration(milliseconds: 100));
      final useLine = AppState()
          .notepadDocuments[AppState().currentNotepadDocId!]!
          .lines[0];
      expect(useLine.cachedError, contains('unknownImport:foo'));
    });

    testWidgets('known import populates the document scope', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      AppState().setVariable('mytax', '0.085');
      final doc = NotepadDocument.fresh(name: 'P6 known');
      doc.lines.clear();
      doc.lines.addAll([
        NotepadLine.fresh(source: 'use mytax'),
        NotepadLine.fresh(source: 'mytax'),
      ]);
      AppState().setNotepadDocument(doc);
      AppState().setCurrentNotepadDoc(doc.id);
      await _gotoNotepad(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Document menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This document…'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recalculate all'));
      await tester.pump(const Duration(milliseconds: 100));

      final useLine = AppState()
          .notepadDocuments[AppState().currentNotepadDocId!]!
          .lines[0];
      // Resolver finds mytax → no unknown-import error set.
      expect(useLine.cachedError, isNull,
          reason: 'resolved import should not set an error');
    });
  });

  group('NotepadScreen — persistence', () {
    testWidgets('doc switch survives a force-reload', (tester) async {
      await _bootApp(tester, size: const Size(1280, 800));
      await _gotoNotepad(tester);

      await tester.tap(find.text('Welcome'));
      // Its lines recalculate, which a test clock does not finish.
      await tester.pump(const Duration(milliseconds: 300));

      expect(AppState().currentNotepadDocId, kWelcomeNotepadDocId);

      // Simulate a relaunch: force-reload AppState from the same
      // prefs blob (SharedPreferences in-memory mock persists for
      // the duration of the test).
      await AppState().load(force: true);
      expect(AppState().currentNotepadDocId, kWelcomeNotepadDocId);
    });
  });

  group('NotepadScreen — text with line breaks', () {
    List<String> rows() => [
          for (final line in AppState()
              .notepadDocuments[AppState().currentNotepadDocId!]!
              .lines)
            line.source,
        ];

    Future<void> open(WidgetTester tester, String source) async {
      await _bootApp(tester, size: const Size(1280, 800));
      final doc = NotepadDocument.fresh(name: 'Rows');
      doc.lines
        ..clear()
        ..add(NotepadLine.fresh(source: source));
      AppState().setNotepadDocument(doc);
      AppState().setCurrentNotepadDoc(doc.id);
      await _gotoNotepad(tester);
      await tester.tap(_editorWithSource(source));
      await tester.pump();
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpWidget(const SizedBox.shrink());
    }

    Future<void> undo(WidgetTester tester) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
    }

    testWidgets('a pasted list has a row for every line, and one undo',
        (tester) async {
      await open(tester, '');
      await tester.enterText(
          _editorWithSource(''), 'rent = 950\nfood = 300\nrent + food\n');
      await tester.pump();
      await tester.pump();
      expect(rows(), ['rent = 950', 'food = 300', 'rent + food']);
      final last =
          tester.widget<TextField>(_editorWithSource('rent + food'));
      expect(last.focusNode!.hasFocus, isTrue);
      expect(last.controller!.selection.extentOffset, 11);

      await undo(tester);
      expect(rows(), ['']);
      await close(tester);
    });

    testWidgets('Enter of a keyboard on the screen starts a row',
        (tester) async {
      await open(tester, '2 + 3');
      await tester.enterText(_editorWithSource('2 + 3'), '2 + 3\n');
      await tester.pump();
      await tester.pump();
      expect(rows(), ['2 + 3', '']);
      expect(tester.widget<TextField>(_editorWithSource('')).focusNode!.hasFocus,
          isTrue);
      await close(tester);
    });

    testWidgets('Shift and Enter keep the line break', (tester) async {
      await open(tester, 'a note');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.enterText(_editorWithSource('a note'), 'a note\n');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(rows(), ['a note\n']);
      await close(tester);
    });

    testWidgets('Enter gives two values in one row a row each',
        (tester) async {
      await open(tester, 'a = 5; b = 6');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();
      expect(rows(), ['a = 5', 'b = 6', '']);
      await close(tester);
    });
  });
}
