// lib/services/exchange_rates.dart
//
// Newer exchange rates, only when somebody asks for them. The request holds
// nothing but the name of the base currency.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../engine/app_state.dart';
import '../engine/currency_evaluator.dart';
import '../localization/app_localizations.dart';

class ExchangeRateService {
  static final source =
      Uri.parse('https://api.frankfurter.dev/v1/latest?base=USD');

  /// Replaced in tests: they never reach the network.
  @visibleForTesting
  static http.Client Function() client = http.Client.new;

  static Future<ExchangeRates> fetch() async {
    final connection = client();
    try {
      final answer = await connection
          .get(source)
          .timeout(const Duration(seconds: 15));
      if (answer.statusCode != 200) {
        throw http.ClientException('Status ${answer.statusCode}', source);
      }
      return ExchangeRates.read(jsonDecode(answer.body), DateTime.now());
    } finally {
      connection.close();
    }
  }

  static bool _busy = false;

  /// Fetches, keeps and reports; the old rates stay after a failure.
  static Future<void> update(BuildContext context) async {
    if (_busy) return;
    _busy = true;
    final t = AppLocalizations.of(context);
    final dates = MaterialLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    String text;
    try {
      final rates = await fetch();
      AppState().setExchangeRates(rates);
      text = t.ratesUpdated(dates.formatMediumDate(rates.of));
    } catch (error) {
      debugPrint('Exchange rates: $error');
      text = t.ratesFailed;
    } finally {
      _busy = false;
    }
    messenger?.showSnackBar(SnackBar(content: Text(text)));
  }
}
