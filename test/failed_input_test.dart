// Input that failed stays to be corrected instead of having to be typed again.

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({'crisp.onboardingDismissed': true});
    await AppState().load(force: true);
    AppState().clearHistory();
  });

  Future<void> type(WidgetTester tester, String text) async {
    for (final c in text.split('')) {
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA, character: c);
    }
    await tester.pump(const Duration(milliseconds: 400));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    for (var i = 0; i < 8; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  List<(String, String)> history() =>
      [for (final e in AppState().history) (e.expression, e.result)];

  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(const CrispMathApp());
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  testWidgets('an open end is completed, and its message goes', (tester) async {
    await open(tester);
    await type(tester, '2+');
    expect(history(), [('2+', 'Error: nothing after +')]);
    await type(tester, '3');
    expect(history(), [('2+3', '5')]);
    // A result clears the line.
    await type(tester, '4');
    expect(history().first, ('4', '4'));
    await close(tester);
  });

  testWidgets('a temperature below zero is no difference', (tester) async {
    await open(tester);
    await type(tester, '4');
    await type(tester, '-5 °C in °F');
    expect(history().first, ('-5 °C in °F', '23 °F'));
    await type(tester, '4');
    await type(tester, '-1');
    expect(history().first.$2, '3');
    await close(tester);
  });

  testWidgets('another input replaces the one that failed', (tester) async {
    await open(tester);
    await type(tester, 'foo(3)');
    await type(tester, '4+4');
    expect(history(), [
      ('4+4', '8'),
      ('foo(3)', 'Error: unknown function foo'),
    ]);
    await close(tester);
  });

  testWidgets('the same mistake twice is one entry', (tester) async {
    await open(tester);
    await type(tester, 'foo(3)');
    await type(tester, '');
    expect(history(), [('foo(3)', 'Error: unknown function foo')]);
    await close(tester);
  });

  testWidgets('a slip in the name of a stored value is noticed',
      (tester) async {
    await open(tester);
    await type(tester, 'rent = 950');
    await type(tester, 'rnet * 12');
    expect(find.text('Did you mean rent * 12?'), findsOneWidget);
    await type(tester, 'size * 12');
    expect(find.byKey(const ValueKey('did-you-mean')), findsNothing);
    AppState().userVariables.remove('rent');
    await close(tester);
  });

  testWidgets('a misspelled name is put right with one tap', (tester) async {
    await open(tester);
    await type(tester, 'foo(3)');
    expect(find.byKey(const ValueKey('did-you-mean')), findsNothing);
    await type(tester, 'sqt(9)');
    await tester.tap(find.text('Did you mean sqrt(9)?'));
    for (var i = 0; i < 8; i++) {
      await tester
          .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(history().first, ('sqrt(9)', '3'));
    expect(history(), hasLength(2));
    expect(find.byKey(const ValueKey('did-you-mean')), findsNothing);
    await close(tester);
  });

  testWidgets('an unclear number and a sine of 30 radians', (tester) async {
    await open(tester);
    Future<void> tap(String offer) async {
      await tester.tap(find.text(offer));
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await type(tester, '1,000 + 5');
    expect(history().first.$2, contains('ambiguous'));
    await tap('Did you mean 1000 + 5?');
    expect(history(), [('1000 + 5', '1005')]);
    await type(tester, 'sin(30)');
    expect(history().first.$2, startsWith('-0.988'));
    await tap('Did you mean sin(30°)?');
    expect(history(), [('sin(30°)', '0.5'), ('1000 + 5', '1005')]);
    expect(find.byKey(const ValueKey('did-you-mean')), findsNothing);
    await close(tester);
  });
}
