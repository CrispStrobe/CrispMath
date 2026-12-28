import 'package:crisp_math/widgets/one_line_paste.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<TextEditingController> open(WidgetTester tester, String held) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform, (call) async => switch (call.method) {
              'Clipboard.getData' => {'text': held},
              'Clipboard.hasStrings' => {'value': true},
              _ => null,
            });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final controller = TextEditingController(text: '1 + ');
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: OneLinePaste(
                child: TextField(
                    controller: controller,
                    autofocus: true,
                    contextMenuBuilder: OneLinePaste.menu)))));
    await tester.pump();
    controller.selection = const TextSelection.collapsed(offset: 4);
    return controller;
  }

  Future<void> shortcut(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyV);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  testWidgets('a pasted column of numbers is a sum', (tester) async {
    final controller = await open(tester, '12\n15\n');
    await shortcut(tester);
    expect(controller.text, '1 + 12 + 15');
    expect(controller.selection.extentOffset, 11);
  });

  testWidgets('a single line is pasted as ever', (tester) async {
    final controller = await open(tester, '12');
    await shortcut(tester);
    expect(controller.text, '1 + 12');
  });

  testWidgets('the menu of the field does the same', (tester) async {
    final controller = await open(tester, '12\n15');
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();
    controller.selection = const TextSelection.collapsed(offset: 4);
    await tester.tap(find.text('Paste'));
    await tester.pumpAndSettle();
    expect(controller.text, '1 + 12 + 15');
  });
}
