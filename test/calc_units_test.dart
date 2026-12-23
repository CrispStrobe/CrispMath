// The calculator language has its own unit registry and constants. They must
// agree with the unit converter and the constants dialog.

import 'package:crisp_math/engine/calc/calc_evaluator.dart';
import 'package:crisp_math/engine/constants_catalog.dart';
import 'package:crisp_math/engine/unit_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

double? _number(String input) {
  final out = ExtendedCalculator.evaluate(input);
  return out.isError ? null : double.tryParse((out.raw ?? out.text).split(' ').first);
}

void main() {
  test('every converter unit has the same size here', () {
    final wrong = <String>[];
    for (final dimension in UnitDimension.values) {
      final units = UnitCatalog.unitsFor(dimension);
      if (units.isEmpty) continue;
      final base = units.first;
      for (final u in units) {
        final want = (1 * u.scale + u.offset - base.offset) / base.scale;
        final got = _number('1 ${u.symbol} to ${base.symbol}');
        if (got == null || (got - want).abs() > want.abs() * 1e-6) {
          wrong.add('1 ${u.symbol} = $got ${base.symbol}, converter: $want');
        }
      }
    }
    expect(wrong, isEmpty);
  });

  test('the constants dialog shows the same values', () {
    const names = {
      'Speed of light in vacuum': 'speed_of_light',
      "Planck's constant": 'planck',
      'Reduced Planck constant': 'hbar',
      'Gravitational constant': 'G_newton',
      'Standard gravity': 'g_0',
      'Boltzmann constant': 'k_B',
      'Elementary charge': 'q_e',
      'Vacuum permittivity': 'epsilon_0',
      'Vacuum permeability': 'mu_0',
      'Electron mass': 'm_e',
      'Proton mass': 'm_p',
      'Neutron mass': 'm_n',
      'Stefan-Boltzmann constant': 'sigma_SB',
      'Rydberg constant': 'R_inf',
      'Avogadro constant': 'N_A',
      'Gas constant': 'R_gas',
      'Faraday constant': 'F_faraday',
      'Molar volume of ideal gas (273.15 K, 100 kPa)': 'V_m100',
      'Atomic mass constant': 'm_u',
      'Astronomical unit': '1 AU',
      'Parsec': '1 pc',
      'Light-year': '1 ly',
    };
    for (final MapEntry(key: name, value: own) in names.entries) {
      final dialog = ConstantsCatalog.all.firstWhere((c) => c.name == name);
      final got = _number('$own to si');
      expect(got, isNotNull, reason: own);
      // The dialog shows ten digits.
      expect(got! / dialog.value, closeTo(1, 1e-9), reason: name);
    }
  });
}
