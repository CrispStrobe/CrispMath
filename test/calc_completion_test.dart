// Suggestions, argument guide and result formats, without widgets.

import 'package:crisp_math/engine/calc/calc_completion.dart';
import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/calc/calc_library.dart';
import 'package:crisp_math/engine/calc/calc_units.dart';
import 'package:crisp_math/localization/calc_library_texts.dart';
import 'package:flutter_test/flutter_test.dart';

List<String> labels(String text, {Set<String> names = const {}}) => [
      for (final c in completeCalc(text, text.length, names: names)?.items ??
          const <Completion>[])
        c.label
    ];

String? guide(String text) => switch (callAt(text, text.length)) {
      null => null,
      final c => '${c.before}<${c.argument}>${c.after}',
    };

List<String> targets(String value, [String? shown]) =>
    [for (final f in resultFormats(value, shown: shown)) f.target];

void main() {
  test('names from every source are offered', () {
    expect(labels('norm'), contains('normdist(x[, mean, stdev, cumulative])'));
    expect(labels('integ'), contains(startsWith('integrate(expression')));
    expect(labels('planck_l'), ['planck_length']);
    expect(labels('kilom'), contains('kilometer'));
    expect(labels('vel', names: {'velocity'}).first, 'velocity');
    expect(labels('si', names: {'sigma'}).first, 'sigma');
    expect(labels('2+nor').first, startsWith('norm('));
  });

  test('a unit comes first after a number, a function otherwise', () {
    expect(labels('5 me').first, 'meter');
    expect(labels('me').first, contains('('));
  });

  test('a complete constant needs no list', () {
    for (final text in ['a=pi', '2 pi', 'Ans', 'today']) {
      expect(completeCalc(text, text.length), isNull, reason: text);
    }
    expect(completeCalc('a=pin', 5), isNotNull);
    expect(completeCalc('2 pi', 4, names: {'pitch'})!.items.first.label, 'pitch');
  });

  test('a conversion to a complete unit is finished', () {
    bool? finished(String text) => completeCalc(text, text.length)?.finished;
    for (final text in ['1 atm in bar', '5 km to m', '1 kg to g']) {
      expect(finished(text), isTrue, reason: text);
    }
    expect(labels('5 km to m'), contains('mi'));
    for (final text in ['1 atm in ba', '5 km to ', '5 km to y', 'sq']) {
      expect(finished(text), isFalse, reason: text);
    }
  });

  test('a finished unit after a number needs none', () {
    for (final text in ['2 days', '2026-10-01 + 2 days', '5 km', '(1+2) min']) {
      expect(labels(text), isEmpty, reason: text);
    }
    expect(labels('2 day'), isEmpty);
    expect(labels('2 da'), contains('day'));
    expect(labels('days').first, startsWith('days('));
  });

  test('text that is not a name gets no suggestions', () {
    for (final text in [
      's', '5', '0xFa', '1e5', r'5\si', '# norm', '5 km # norm', '"norm', '', //
      'velocity',
    ]) {
      expect(labels(text, names: {'velocity'}), isEmpty, reason: text);
    }
  });

  test('after "to" only units of the same quantity are offered', () {
    for (final (source, dim) in [
      ('5 km', 'm'),
      ('30 °C', 'K'),
      ('100 km/h', 'mph'),
      ('5 kWh', 'J'),
      ('x = 3 lb', 'kg'),
      ('[1 km, 2 km]', 'm'),
      (r'5\cdot 3 km', 'm'),
    ]) {
      for (final typed in ['', 'm', 'k', 'c']) {
        final text = '$source to $typed';
        final list = completeCalc(text, text.length);
        for (final c in list?.items ?? const <Completion>[]) {
          if (c.kind == CompletionKind.format) continue;
          expect(c.kind, CompletionKind.unit, reason: '$text: ${c.label}');
          final value = ExtendedCalculator.evaluate('1 ${c.insert} to base');
          final wanted = ExtendedCalculator.evaluate('1 $dim to base');
          expect(value.text.split(' ').skip(1), wanted.text.split(' ').skip(1),
              reason: '$text: ${c.label}');
        }
        if (typed.isEmpty) {
          expect(list!.items.where((c) => c.kind == CompletionKind.unit),
              isNotEmpty,
              reason: text);
        }
      }
    }
    expect(labels('5 km to '), containsAll(['m', 'mi', 'ft']));
    expect(labels('5 km to '), isNot(contains('kg')));
    expect(labels('5 km to '), isNot(contains('km')), reason: 'already km');
    expect(labels('5 kg to '), isNot(contains('m')));
  });

  test('every offered target converts', () {
    for (final source in [
      '5 km', '2 days', '30 °C', '45 deg', '8 GB', '12 USD', '5 L', '3 bar', //
      '255', '0.75', '2 + 3i', '2026-01-31', '100 km/h',
    ]) {
      final text = '$source to ';
      for (final c in completeCalc(text, text.length)!.items) {
        final result = ExtendedCalculator.tryEvaluate('$text${c.insert}');
        expect(result?.isError, isFalse,
            reason: '$text${c.insert}: ${result?.text}');
      }
    }
  });

  test('a plain number gets notations, words get nothing', () {
    expect(labels('255 to '), containsAll(['hex', 'bin', 'factors']));
    expect(labels('0.75 to ').first, 'fraction');
    expect(labels('Ans to '), isEmpty);
    expect(
        completeCalc('Ans to ', 7, prepare: (s) => s.replaceAll('Ans', '5 kg'))!
            .items
            .map((c) => c.label),
        contains('lb'));
    expect(labels('go to '), isEmpty);
    expect(labels('5 in '), isEmpty);
  });

  test('variables with a unit are understood', () {
    final list = completeCalc('d to ', 5,
        scope: const CalcScope(variables: {'d': '5 km'}));
    expect(list!.items.map((c) => c.label), contains('mi'));
  });

  test('the guide marks the current argument', () {
    expect(guide('normdist('), 'normdist(<x>[, mean, stdev, cumulative])');
    expect(guide('normdist(1, 2'), 'normdist(x[, <mean>, stdev, cumulative])');
    expect(guide('normdist(1, max(2, 3), '),
        'normdist(x[, mean, <stdev>, cumulative])');
    expect(guide('normdist(1, [1, 2, 3], '),
        'normdist(x[, mean, <stdev>, cumulative])');
    expect(guide('2 * mean(1, 2, 3, 4'), 'mean(x, <…>)');
    for (final text in [
      'sin(',
      'normdist(1, 2)',
      'foo(1, ',
      r'\sin(',
      '(1, '
    ]) {
      expect(guide(text), isNull, reason: text);
    }
  });

  test('results offer their other forms', () {
    expect(targets('255'), ['hex', 'bin', 'factors']);
    expect(targets('255', '0xFF'), ['decimal', 'bin', 'factors'],
        reason: 'not the form it already has');
    expect(targets('251'), ['hex', 'bin'], reason: 'a prime');
    expect(targets('0.75'), ['fraction', 'percent']);
    expect(targets('0.333333333333333'), isNot(contains('fraction')));
    expect(targets('1/3'), contains('decimal'));
    expect(targets('sqrt(2)'), ['decimal']);
    expect(targets('5 km'), containsAll(['m', 'mi']));
    expect(targets('5 km'), isNot(contains('km')));
    expect(targets('5400 s'), ['mixed', 'min', 'h']);
    expect(labels('5 km to ').take(5), contains('mi'),
        reason: 'visible without scrolling');
    expect(targets('30 °C'), ['°F', 'K']);
    for (final value in [
      '0', '7', 'x + 1', '5*m', 'm', 'x = 2', 'true', '[1, 2]', '', //
      'Error: division by zero', 'Stored a = 5',
    ]) {
      expect(targets(value), isEmpty, reason: value);
    }
  });

  test('a list is answered with its sum and averages', () {
    String all(String value) => [
          for (final f in resultFormats(value)) '${f.of(value)}: ${f.outcome.text}'
        ].join('; ');
    expect(all('[2, 4, 4, 5]'),
        'sum([2, 4, 4, 5]): 15; mean([2, 4, 4, 5]): 3.75; median([2, 4, 4, 5]): 4; '
        'stdev([2, 4, 4, 5]): 1.25830573921179');
    expect(all('[12 kg, 9 kg, 3 kg]'),
        startsWith('sum([12 kg, 9 kg, 3 kg]): 24 kg; '));
    expect(briefResult('1.25830573921'), '≈ 1.2583');
    expect(briefResult('12.1666666667 EUR'), '≈ 12.17 EUR');
    expect(briefResult('0.0012345678'), '≈ 0.0012346');
    for (final s in ['15', '3.75', '2.125 kg', '2026-12-28', '1/3']) {
      expect(briefResult(s), s);
    }
    expect(targets('[3, 1, 2]').last, 'sort');
    expect(targets('[1 kg, 2 m, 3 s]'), isEmpty);
    expect(targets('[[1, 2], [3, 4]]'), isEmpty);
  });

  test('a format shows the same value', () {
    for (final value in ['255', '0.75', '5 km', '1.83 m', '30 °C', '5400 s']) {
      for (final f in resultFormats(value)) {
        if (const {'factors', 'percent'}.contains(f.target)) continue;
        final back = ExtendedCalculator.evaluate(
            '(${f.outcome.raw ?? f.outcome.text}) to base');
        final original = ExtendedCalculator.evaluate('($value) to base');
        double number(String s) =>
            double.parse(RegExp(r'^-?[\d.]+').firstMatch(s)![0]!);
        expect(number(back.text), closeTo(number(original.text), 1e-6),
            reason: '$value to ${f.target}');
      }
    }
  });

  test('what an entry inserts is understood by the calculator', () {
    for (final e in calcLibrary) {
      expect('|'.allMatches(e.insert).length, lessThan(2), reason: e.title);
      if (e.kind == LibraryKind.constants) {
        expect(ExtendedCalculator.evaluate(e.insert).isError, isFalse,
            reason: e.insert);
      } else if (e.kind == LibraryKind.units) {
        expect(CalcUnits.byName(e.insert), isNotNull, reason: e.insert);
      } else if (e.kind == LibraryKind.functions) {
        expect(e.title, startsWith(e.insert.split('(').first));
      }
    }
  });

  test('what a syntax entry inserts works after a value', () {
    const before = {
      ' to ': ('5 km', 'm'), ' to polar': ('3 + 4i', ''), //
      ' to mixed': ('5400 s', ''), ' to ?': ('1500 W', ''), //
      ' to hebrew': ('2026-06-01', ''), '0x': ('', 'FF'), 'today': ('', ''), //
      ' & ': ('6', '3'), ' where x = ': ('x^2', '3'), ' ± ': ('5', '0.2'), //
      ' mod ': ('7', '5'), ' .* ': ('[1, 2]', '[3, 4]'), //
      ' ∥ ': ('10', '15'), '[|]': ('', ''), '!': ('7', ''), //
    };
    for (final e in calcLibrary) {
      if (e.kind != LibraryKind.syntax) continue;
      final (left, right) = before[e.insert] ?? ('7.25', '');
      final text = '$left${e.insert.replaceFirst('|', '1, 2')}$right';
      final result = ExtendedCalculator.evaluate(text);
      expect(result.isError, isFalse, reason: '$text: ${result.text}');
    }
  });

  test('every text of the library is translated', () {
    final missing = <String>{};
    for (final e in calcLibrary) {
      for (final text in [e.group, e.description]) {
        if (text.isEmpty || RegExp(r'^[A-Z]{3}$').hasMatch(text)) continue;
        if (!libraryTexts.containsKey(text)) missing.add(text);
      }
    }
    for (final text in [
      '255 to ',
      '0.75 to ',
      '2 + 3i to ',
      '5 km to ',
      '2026-01-31 to '
    ]) {
      for (final c in completeCalc(text, text.length)!.items) {
        if (c.kind == CompletionKind.format &&
            c.detail.isNotEmpty &&
            !libraryTexts.containsKey(c.detail)) {
          missing.add(c.detail);
        }
      }
    }
    expect(missing, isEmpty);
    expect(libraryTextFor('de', 'foot'), 'Fuß');
    expect(libraryTextFor('fr', 'foot'), 'pied');
    expect(libraryTextFor('es', 'foot'), 'pie');
    expect(libraryTextFor('en', 'foot'), 'foot');
    for (final (language, names) in [
      ('de', ['Zentimeter', 'Milliliter', 'Kilogramm', 'Mebibyte']),
      ('fr', ['centimètre', 'millilitre', 'kilogramme', 'mébioctet']),
      ('es', ['centímetro', 'mililitro', 'kilogramo', 'mebibyte']),
    ]) {
      expect([
        for (final s in ['centimeter', 'milliliter', 'kilogram', 'mebibyte'])
          libraryTextFor(language, s)
      ], names);
    }
    expect(libraryTextFor('de', 'no such text'), 'no such text');
  });

  test('the library is searchable in the language of the app', () {
    String german(String s) => libraryTextFor('de', s);
    expect(searchCalcLibrary('Seemeile'), isEmpty);
    expect(searchCalcLibrary('Seemeile', null, german).map((e) => e.title),
        contains('nmi'));
    expect(searchCalcLibrary('nautical', null, german).map((e) => e.title),
        contains('nmi'),
        reason: 'English keeps working');
  });

  test('infinity has no other forms, and asking for one is no crash', () {
    for (final value in ['∞', '-∞', 'oo']) {
      expect(resultFormats(value), isEmpty, reason: value);
      for (final target in [
        'sci', 'eng', 'fraction', 'hex', 'percent', 'factors', 'date', //
        'time', 'dms', 'polar', 'base 7'
      ]) {
        expect(ExtendedCalculator.tryEvaluate('$value to $target'), isNotNull,
            reason: '$value to $target');
      }
    }
    expect(ExtendedCalculator.tryEvaluate('-∞ to sci')!.text, '-∞');
  });
}
