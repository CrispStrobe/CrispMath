// Fit finds circles and points that are out of view, and keeps them round.
import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/graphing_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('fit shows a circle that is out of view as a circle',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
    for (var i = 0; i < 10; i++) {
      AppState().clearFunction(i);
    }
    AppState().updateFunction(0, '(x-300)^2 + y^2 = 100');
    addTearDown(() => AppState().clearFunction(0));
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: [AppLocalizationsDelegate()],
      home: GraphingScreen(),
    ));
    // Samples come from an isolate.
    Future<void> settle() async {
      for (var i = 0; i < 20; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    GraphPainter painter() => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<GraphPainter>()
        .single;

    await settle();
    // An empty ring: there is nothing of it in view.
    expect(find.byIcon(Icons.circle_outlined), findsOneWidget);
    await tester.tap(find.byTooltip('Fit graph'));
    await settle();
    expect(find.byIcon(Icons.circle_outlined), findsNothing);
    expect(painter().yRatio, closeTo(1, 1e-9));
    final circle = painter().samples.shapes.single.lines.single;
    final xs = [for (final p in circle) p.x]..sort();
    expect(xs.first, closeTo(290, 0.1));
    expect(xs.last, closeTo(310, 0.1));
  });
}
