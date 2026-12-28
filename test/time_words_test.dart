// Spans of time in results, in the words of the language.

import 'package:crisp_math/utils/result_style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String show(String text, String language) =>
      ResultStyle(language: language, decimalComma: language != 'en').show(text);

  test('days, weeks, months and years', () {
    const cases = {
      '361 days': ['361 days', '361 Tage', '361 jours', '361 días'],
      '1.5 d': ['1.5 days', '1,5 Tage', '1,5 jour', '1,5 días'],
      '1 day': ['1 day', '1 Tag', '1 jour', '1 día'],
      '-4 days': ['-4 days', '-4 Tage', '-4 jours', '-4 días'],
      '24 month': ['24 months', '24 Monate', '24 mois', '24 meses'],
      '39.63 years': ['39.63 years', '39,63 Jahre', '39,63 ans', '39,63 años'],
      '2 wk': ['2 weeks', '2 Wochen', '2 semaines', '2 semanas'],
      '1159.92 EUR per month': [
        '1159.92 € per month', '1159,92 € pro Monat', //
        '1159,92 € par mois', '1159,92 € al mes',
      ],
      '850 EUR/month': [
        '850 €/month', '850 €/Monat', '850 €/mois', '850 €/mes',
      ],
    };
    cases.forEach((stored, shown) {
      for (final (i, language) in ['en', 'de', 'fr', 'es'].indexed) {
        expect(show(stored, language), shown[i], reason: '$stored $language');
      }
    });
  });

  test('nothing else changes', () {
    for (final s in ['8 h', '3 d + 4 h', 'd', '2 days*x', 'x/d', '2026-12-28', '80 km/h', '12*d']) {
      expect(show(s, 'de'), const ResultStyle(decimalComma: true).show(s));
    }
    expect(const ResultStyle(language: 'de').show('1.5 d', typed: true), '1.5 d');
  });
}
