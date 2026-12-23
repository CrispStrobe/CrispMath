// Levels in decibels, particle masses and the newer calendars.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calc_calendar_references.dart';

String of(String input) => ExtendedCalculator.evaluate(input).text;

void main() {
  test('levels', () {
    const expected = {
      '30 dBm to W': '1 W',
      '-30 dBm to mW': '0.001 mW',
      '1 V to dBu': '2.21848749616 dBu',
      '94 dBSPL to Pa': '1.00237446725 Pa',
      '20 dB to Np': '2.30258509299 Np',
      '30 dBm + 3 dB': '33 dBm',
      '3 dB + 30 dBm': '33 dBm',
      '30 dBm - 0.5 bel': '25 dBm',
      '30 dBm - 20 dBm': '10 dB',
      '60 dB/km * 2 km': '120 dB',
      '40 dBmV to dBμV': '100 dBμV',
      '30 dBm == 1 W': 'true',
      '(10 ± 1) W to dBm': '(40.00 ± 0.43) dBm',
      'levelsum([3 dB, 3 dB])': '6.01029995664 dB',
      'powerratio(powerlevel(7))': '7',
      '18 karat to percent': '75%',
      '-7 °C to K': '266.15 K',
    };
    expect({for (final e in expected.keys) e: of(e)}, expected);
  });

  test('ambiguous levels are refused', () {
    for (final input in [
      '30 dBm + 30 dBm', '2 * 30 dBm', '3 dB - 30 dBm', '100 to dB', //
      '0 W to dBm', '1 W + 3 dB', '30 dBm to V', '10 dB to bit', 'levelsum(1, 2)', //
      'powerlevel(1 W, 1 V)', '20 °C + 5 °C',
    ]) {
      expect(of(input), startsWith('Error'), reason: input);
    }
  });

  test('masses in GeV/c² are those of the Particle Data Group', () {
    const masses = {
      'm_W': 80.3692, 'm_Z': 91.1880, 'm_H': 125.20, //
      'up_quark_mass': 0.00216, 'down_quark_mass': 0.0047, //
      'strange_quark_mass': 0.0935, 'charm_quark_mass': 1.273, //
      'bottom_quark_mass': 4.183, 'top_quark_mass': 172.57,
    };
    masses.forEach((name, gev) {
      final got = double.parse(of('$name * c^2 to GeV').split(' ').first);
      expect(got, closeTo(gev, gev * 1e-10), reason: name);
    });
  });

  test('Pauli matrices', () {
    expect(of('pauli(1) * pauli(2)'), '[[i, 0], [0, -i]]');
    expect(of('pauli(4)'), startsWith('Error'));
  });

  test('Chinese and Persian dates', () {
    const months = [
      'Farvardin', 'Ordibehesht', 'Khordad', 'Tir', 'Mordad', 'Shahrivar', //
      'Mehr', 'Aban', 'Azar', 'Dey', 'Bahman', 'Esfand',
    ];
    final wrong = <String>[];
    for (final (date, calendar, reference) in calcCalendarReferences) {
      final p = reference.split('/').map(int.parse).toList();
      final expected = calendar == 'persian'
          ? '${p[2]} ${months[p[1] - 1]} ${p[0]}'
          : '${p[3] == 1 ? 'leap ' : ''}month ${p[1]}, day ${p[2]}, ${p[0]} (';
      final got = of('$date to $calendar');
      if (!got.startsWith(expected)) wrong.add('$date $got, not $expected');
    }
    expect(wrong, isEmpty);
    expect(of('2024-02-10 to chinese'), 'month 1, day 1, 2024 (Dragon)');
    expect(of('1901-02-18 to chinese'), startsWith('Error'));
    expect(of('2100-02-09 to chinese'), startsWith('Error'));
  });

  test('Milanković and Egyptian dates', () {
    // Counted day by day from 1923-10-14, the first day in use.
    const expected = {
      '2024-02-29': '2024-02-29', '2100-03-01': '2100-03-01', //
      '2800-02-28': '2800-02-28', '2800-02-29': '2800-03-01', //
      '2800-03-01': '2800-03-02', '2899-12-31': '2900-01-01', //
      '2900-02-28': '2900-02-29', '2900-03-01': '2900-03-01', //
      '3200-02-29': '3200-03-01', '3300-03-01': '3300-03-01', //
      '3600-12-31': '3601-01-01',
    };
    expected.forEach((g, own) =>
        expect(of('$g to milankovic'), '$own (Milanković)', reason: g));
    // Censorinus: 1 Thoth 986 of Nabonassar was 25 June 238 (Julian).
    expect(of('0238-06-25 to julian'), '238-06-25 (Julian)');
    expect(of('0238-06-25 to egyptian'), '1 Thoth 986');
  });
}
