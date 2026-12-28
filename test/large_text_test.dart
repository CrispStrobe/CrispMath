// The largest text of the settings on a phone, and a phone held sideways

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/widgets/list_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('the cards of Analysis are as high as their text',
      (tester) async {
    SharedPreferences.setMockInitialValues(
        {'crisp.onboardingDismissed': true, 'crisp.textScale': 1.6});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await AppState().load(force: true);
    await tester.pumpWidget(const CrispMathApp());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Analysis').first);
    await tester.pumpAndSettle();
    var seen = 0;
    for (final text in ['In coordinate or parametric form',
        'Circles, ellipses, parabolas, hyperbolas']) {
      final words = tester.getRect(find.text(text));
      final card = tester.getRect(find
          .ancestor(of: find.text(text), matching: find.byType(Card))
          .first);
      // Two lines, and room below them
      expect(words.height, greaterThan(50), reason: text);
      expect(card.bottom - words.bottom, greaterThanOrEqualTo(12), reason: text);
      seen++;
    }
    expect(seen, 2);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a list has the whole screen of a phone held sideways',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<double> height(Size size) async {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const MaterialApp(
          localizationsDelegates: [AppLocalizationsDelegate()],
          home: ListDialog(title: 'List', child: SizedBox.expand(key: Key('list')))));
      await tester.pumpAndSettle();
      return tester.getSize(find.byKey(const Key('list'))).height;
    }

    expect(await height(const Size(844, 390)), greaterThan(300));
    expect(await height(const Size(1280, 800)), 480);
  });
}
