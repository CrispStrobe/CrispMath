import 'dart:convert';

import 'package:crisp_math/engine/app_state.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/currency_evaluator.dart';
import 'package:crisp_math/localization/app_localizations.dart';
import 'package:crisp_math/screens/settings_screen.dart';
import 'package:crisp_math/services/exchange_rates.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> answer([Map<String, Object> rates = const {}]) => {
      'amount': 1.0,
      'base': 'USD',
      'date': '2026-12-24',
      'rates': {
        'EUR': 0.5, 'GBP': 0.78, 'JPY': 162, 'CHF': 0.86, 'CAD': 1.43, //
        'AUD': 1.53, 'NZD': 1.85, 'CNY': 6.67, 'INR': 92.8, 'BRL': 5.6,
        ...rates,
      },
    };

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState().load(force: true);
  });
  tearDown(() {
    CurrencyEvaluator.current = null;
    ExchangeRateService.client = http.Client.new;
  });

  String? calculated(String text) =>
      ExtendedCalculator.tryEvaluate(text, scope: const CalcScope())?.text;

  test('new rates reach every way to convert, and survive a restart', () async {
    expect(CurrencyEvaluator.tryEvaluate('100 USD in EUR'), '92.00 EUR');
    final before = calculated('100 USD to EUR');
    expect(before, contains('92'));
    AppState().setExchangeRates(
        ExchangeRates.read(answer(), DateTime(2026, 12, 25)));
    expect(CurrencyEvaluator.tryEvaluate('100 USD in EUR'), '50.00 EUR');
    expect(calculated('100 USD to EUR'), contains('50'));
    // The bank has no rate for the dong: the bundled one stays, with its day.
    expect(CurrencyEvaluator.tryEvaluate('1 USD in VND'), '25200 VND');
    final now = DateTime(2026, 12, 26);
    DateTime? day(String from, String to, [DateTime? at]) =>
        CurrencyEvaluator.dayOf('1 $from to $to', '2 $to', at ?? now);
    expect(day('USD', 'EUR'), DateTime(2026, 12, 24));
    expect(day('USD', 'VND'), CurrencyEvaluator.ratesOf);
    // Nobody knows the rate of an older result.
    expect(day('USD', 'EUR', DateTime(2026, 12, 1)), isNull);

    CurrencyEvaluator.current = null;
    expect(CurrencyEvaluator.tryEvaluate('100 USD in EUR'), '92.00 EUR');
    await AppState().load(force: true);
    expect(CurrencyEvaluator.tryEvaluate('100 USD in EUR'), '50.00 EUR');
  });

  test('nonsense is no exchange rate', () {
    void refuses(Object? json) => expect(
        () => ExchangeRates.read(json, DateTime(2026)), throwsFormatException);
    refuses(null);
    refuses('<html>');
    refuses({...answer(), 'base': 'EUR'});
    refuses({...answer(), 'date': 'yesterday'});
    refuses({...answer(), 'rates': {'EUR': 0.9}});
    refuses(answer({'EUR': 0}));
    refuses(answer({'EUR': -1}));
    refuses(answer({'EUR': 1e9}));
    // What it does not know it leaves alone.
    expect(
        ExchangeRates.read(answer({'XYZ': 3, 'TRY': 'x'}), DateTime(2026))
            .perUsd
            .keys,
        isNot(anyElement(isIn(['XYZ', 'TRY']))));
  });

  group('in the settings', () {
    late List<Uri> asked;
    Future<void> pump(WidgetTester tester, http.Response Function() reply) async {
      asked = [];
      ExchangeRateService.client = () => MockClient((request) async {
            asked.add(request.url);
            expect(request.body, isEmpty);
            return reply();
          });
      await tester.pumpWidget(const MaterialApp(
        localizationsDelegates: [AppLocalizationsDelegate()],
        home: SettingsScreen(),
      ));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Exchange rates'), 200,
          scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
    }

    testWidgets('nothing is asked before the tap', (tester) async {
      await pump(tester, () => http.Response(jsonEncode(answer()), 200));
      expect(asked, isEmpty);
      expect(find.textContaining('June 2026, built in'), findsOneWidget);
      await tester.ensureVisible(find.byTooltip('Update rates'));
      await tester.tap(find.byTooltip('Update rates'));
      await tester.pumpAndSettle();
      expect(asked, [ExchangeRateService.source]);
      expect(find.textContaining('European Central Bank, '), findsOneWidget);
      expect(CurrencyEvaluator.tryEvaluate('100 USD in EUR'), '50.00 EUR');
    });

    testWidgets('a failure leaves the old rates', (tester) async {
      await pump(tester, () => http.Response('busy', 503));
      await tester.ensureVisible(find.byTooltip('Update rates'));
      await tester.tap(find.byTooltip('Update rates'));
      await tester.pumpAndSettle();
      expect(find.textContaining('could not be updated'), findsOneWidget);
      expect(CurrencyEvaluator.current, isNull);
      expect(CurrencyEvaluator.tryEvaluate('100 USD in EUR'), '92.00 EUR');
    });
  });
}
