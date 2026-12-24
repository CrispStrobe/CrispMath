// Smoke tests for the plot-mode selector (roadmap C5.2). Confirms the
// GraphingScreen mounts, the mode selector switches through all four
// modes, the right expression inputs appear, and nothing throws while
// the painter samples/renders each mode. The sampling math itself is
// covered by plot_types_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/graphing_screen.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> pump(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      locale: Locale('en'),
      localizationsDelegates: [AppLocalizationsDelegate()],
      supportedLocales: [Locale('en')],
      home: GraphingScreen(),
    ));
    await tester.pumpAndSettle();
  }

  /// The kinds of plot are in the menu in front of the input.
  Future<void> choose(WidgetTester tester, String mode) async {
    await tester.tap(find.byKey(const ValueKey('graph-plot-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<PlotMode>, mode));
    await tester.pumpAndSettle();
  }

  testWidgets('mode selector offers all four plot modes', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('graph-plot-mode')));
    await tester.pumpAndSettle();
    expect(find.text('y = f(x)'), findsOneWidget);
    expect(find.text('Parametric'), findsOneWidget);
    expect(find.text('Polar'), findsOneWidget);
    expect(find.text('Implicit'), findsOneWidget);
  });

  testWidgets('parametric mode shows x(t)/y(t) inputs and renders',
      (tester) async {
    await pump(tester);
    await choose(tester, 'Parametric');
    expect(find.widgetWithText(TextField, 'cos(t)'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'sin(t)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('polar mode shows r(θ) input and renders', (tester) async {
    await pump(tester);
    await choose(tester, 'Polar');
    expect(find.widgetWithText(TextField, '1 + cos(theta)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('implicit mode shows F(x,y) input and renders', (tester) async {
    await pump(tester);
    await choose(tester, 'Implicit');
    expect(find.widgetWithText(TextField, 'x^2 + y^2 - 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing a parametric expression does not throw', (tester) async {
    await pump(tester);
    await choose(tester, 'Parametric');
    await tester.enterText(
        find.widgetWithText(TextField, 'cos(t)'), '2*cos(t)');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('switching back to cartesian restores the classic view',
      (tester) async {
    await pump(tester);
    await choose(tester, 'Implicit');
    await choose(tester, 'y = f(x)');
    // The implicit input is gone in cartesian mode.
    expect(find.widgetWithText(TextField, 'x^2 + y^2 - 4'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
