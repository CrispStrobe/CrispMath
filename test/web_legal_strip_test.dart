// The web page's legal link covers no control: the app ends above it.

import 'dart:io';

import 'package:crisp_math/widgets/web_legal_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, {required bool enabled}) =>
      tester.pumpWidget(MaterialApp(
        builder: (_, child) => WebLegalStrip(enabled: enabled, child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => const SizedBox(
                      key: ValueKey('sheet'), height: 100, width: 400)),
              child: Text('${MediaQuery.sizeOf(context).height}'),
            ),
          ),
          bottomNavigationBar:
              const SizedBox(key: ValueKey('tabs'), height: 60),
        ),
      ));

  double bottom(WidgetTester tester, String key) =>
      tester.getRect(find.byKey(ValueKey(key))).bottom;

  testWidgets('tabs and sheets end above the strip', (tester) async {
    await pump(tester, enabled: true);
    expect(bottom(tester, 'tabs'), 600 - WebLegalStrip.height);
    await tester.tap(find.text('572.0'));
    await tester.pumpAndSettle();
    expect(bottom(tester, 'sheet'), 600 - WebLegalStrip.height);
  });

  testWidgets('a system inset adds to the strip and is used once',
      (tester) async {
    tester.view.viewPadding = const FakeViewPadding(bottom: 60);
    tester.view.padding = const FakeViewPadding(bottom: 60);
    addTearDown(tester.view.reset);
    await pump(tester, enabled: true);
    expect(bottom(tester, 'tabs'), 600 - WebLegalStrip.height - 20);
  });

  testWidgets('the strip yields to an on-screen keyboard', (tester) async {
    tester.view.viewInsets = const FakeViewPadding(bottom: 600);
    addTearDown(tester.view.reset);
    await pump(tester, enabled: true);
    expect(find.text('600.0'), findsOneWidget);
  });

  testWidgets('other platforms keep the full height', (tester) async {
    await pump(tester, enabled: false);
    expect(bottom(tester, 'tabs'), 600);
  });

  test('the link fits the strip', () {
    final link = RegExp(r'<a [^>]*impressum[^>]*>')
        .firstMatch(File('web/index.html').readAsStringSync())![0]!;
    int px(String pattern) =>
        int.parse(RegExp(pattern).firstMatch(link)![1]!);
    expect(px(r'bottom:calc\((\d+)px') + px(r';height:(\d+)px'),
        lessThanOrEqualTo(WebLegalStrip.height));
    expect(link, contains('position:fixed'));
  });
}
