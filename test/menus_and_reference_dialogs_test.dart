// The arrow keys in menus on the web, and the unit converter and the constants
// opened from the Analysis tab.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/widgets/constants_dialog.dart';
import 'package:crisp_math/widgets/menu_keys.dart';
import 'package:crisp_math/widgets/unit_converter_dialog.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget body) =>
      tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizationsDelegate()],
        supportedLocales: const [Locale('en')],
        // What the arrow keys mean in a browser.
        shortcuts: {
          ...WidgetsApp.defaultShortcuts,
          const SingleActivator(LogicalKeyboardKey.arrowDown):
              const ScrollIntent(direction: AxisDirection.down),
          const SingleActivator(LogicalKeyboardKey.arrowUp):
              const ScrollIntent(direction: AxisDirection.up),
        },
        actions: {
          ...WidgetsApp.defaultActions,
          ScrollIntent: MenuArrowKeys(),
        },
        home: Scaffold(body: body),
      ));

  testWidgets('arrow keys choose in a menu where they would scroll',
      (tester) async {
    String? chosen;
    await pump(
        tester,
        PopupMenuButton<String>(
          onSelected: (value) => chosen = value,
          itemBuilder: (_) => [
            for (final name in ['one', 'two', 'three'])
              PopupMenuItem(value: name, child: Text(name)),
          ],
        ));
    await tester.tap(find.byType(PopupMenuButton<String>));
    await tester.pumpAndSettle();
    for (final key in [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.enter,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
    expect(chosen, 'two');
  });

  testWidgets('arrow keys still scroll a page', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await pump(
        tester,
        ListView(controller: scroll, children: [
          const TextButton(
              autofocus: true, onPressed: _nothing, child: Text('first')),
          for (var i = 0; i < 80; i++) Text('$i'),
        ]));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('the unit converter reads calculated numbers', (tester) async {
    await pump(tester, const UnitConverterDialog());
    String result() => tester
        .widget<SelectableText>(find.byKey(const ValueKey('unit-result')))
        .data!;
    expect(double.parse(result()), closeTo(0.621371, 1e-6));
    for (final (input, expected) in [
      ('1.609344', '1'),
      ('0,804672', '0.5'),
      ('1.609344/4', '0.25'),
      // No number, so no result either.
      ('1 2', '–'),
      ('abc', '–'),
      ('', '–'),
    ]) {
      await tester.enterText(find.byType(TextField), input);
      await tester.pump();
      expect(result(), expected, reason: input);
    }
    await tester.enterText(find.byType(TextField), '2');
    await tester.tap(find.byIcon(Icons.swap_vert));
    await tester.pump();
    expect(result(), '3.218688');

    // Every kind starts with a pair people ask for.
    for (final (kind, expected) in [
      ('Temperature', '35.6'),
      ('Time', '120'),
      ('Velocity', '1.242742'),
    ]) {
      await tester.tap(find.text(kind));
      await tester.pumpAndSettle();
      expect(double.parse(result()), closeTo(double.parse(expected), 1e-6),
          reason: kind);
    }
  });

  testWidgets('constants show every digit and copy with a tap',
      (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    await pump(tester, const ConstantsDialog());
    await tester.enterText(find.byType(TextField), 'speed of light');
    await tester.pumpAndSettle();
    // Exact by definition; a rounded 2.997925 is a different number.
    final light = find.text('2.99792458 × 10⁸ m/s');
    expect(light, findsOneWidget);
    await tester.tap(light);
    await tester.pump();
    expect(double.parse(copied.single), 299792458);
    await tester.pump(const Duration(seconds: 3));
  });
}

void _nothing() {}
