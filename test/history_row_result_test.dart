import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/main.dart';
import 'package:crisp_math/services/engine_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('algebra is drawn, a missing solution is said in words',
      (tester) async {
    SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.binding.setSurfaceSize(null);
      await EngineService.shutdownForTest();
    });
    await AppState().load(force: true);
    AppState().setLocale(const Locale('en'));
    await tester.pumpWidget(const CrispMathApp());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    AppState().addHistoryEntry('x^2=2', 'x = {-sqrt(2), sqrt(2)}');
    await tester.pumpAndSettle();
    expect(find.byType(Math), findsWidgets);
    expect(find.text('≈ -1.4142136, 1.4142136'), findsOneWidget);

    AppState().addHistoryEntry('exp(x)=-1', 'x = (no real solutions)');
    await tester.pumpAndSettle();
    expect(find.text('No real solution'), findsOneWidget);
    expect(find.textContaining('(no real'), findsNothing);

    // A definition shows what is defined.
    AppState().addHistoryEntry('hyp(a, b) = a^2 + b/2', 'Defined hyp(a, b)');
    await tester.pumpAndSettle();
    expect(
        find.byWidgetPredicate((w) =>
            w is Math &&
            w.parseError == null),
        findsWidgets);
    expect(find.text('Defined hyp(a, b)'), findsNothing);

    // A long sum takes several lines and does not overflow.
    AppState().addHistoryEntry('expand((x+y+2)^4)',
        'x^4 + 4*x^3*y + 6*x^2*y^2 + 4*x*y^3 + y^4 + 8*x^3 + 24*x^2*y + 24*x*y^2');
    await tester.pumpAndSettle();
    expect(find.byType(Math).evaluate().length, greaterThan(2));
    expect(tester.takeException(), isNull);
  });
}
