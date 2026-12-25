// lib/engine/converter_units.dart
//
// What the unit converter offers: the catalog of the notepad, and currencies,
// data, energy, power, pressure and fuel from the units of the calculator, so
// that both always agree.

import 'calc/calc_units.dart';
import 'currency_evaluator.dart';
import 'unit_catalog.dart';

enum ConverterKind {
  currency,
  length,
  area,
  volume,
  mass,
  temperature,
  velocity,
  time,
  data,
  energy,
  power,
  pressure,
  fuel,
  angle,
}

class ConverterUnit {
  const ConverterUnit(this.symbol, this.name, this.toBase, this.fromBase);

  final String symbol;

  /// In English, a key of the translated library texts.
  final String name;
  final double Function(double) toBase, fromBase;
}

const _named = {
  ConverterKind.data: [
    'bit', 'B', 'kB', 'MB', 'GB', 'TB', 'PB', 'KiB', 'MiB', 'GiB', 'TiB', //
    'kbit', 'Mbit', 'Gbit',
  ],
  ConverterKind.energy: [
    'J', 'kJ', 'MJ', 'Wh', 'kWh', 'MWh', 'cal', 'kcal', 'eV', 'Btu', 'therm', //
  ],
  ConverterKind.power: ['W', 'kW', 'MW', 'GW', 'hp', 'PS'],
  ConverterKind.pressure: [
    'Pa', 'hPa', 'kPa', 'MPa', 'bar', 'mbar', 'atm', 'psi', 'mmHg', 'inHg', 'Torr', //
  ],
};

const _ofCatalog = {
  ConverterKind.length: UnitDimension.length,
  ConverterKind.area: UnitDimension.area,
  ConverterKind.volume: UnitDimension.volume,
  ConverterKind.mass: UnitDimension.mass,
  ConverterKind.temperature: UnitDimension.temperature,
  ConverterKind.velocity: UnitDimension.velocity,
  ConverterKind.time: UnitDimension.time,
  ConverterKind.angle: UnitDimension.angle,
};

/// What a converter is mostly opened for.
const _usual = {
  ConverterKind.currency: ('USD', 'EUR'),
  ConverterKind.length: ('km', 'mi'),
  ConverterKind.area: ('m²', 'sq ft'),
  ConverterKind.volume: ('L', 'gal'),
  ConverterKind.time: ('h', 'min'),
  ConverterKind.mass: ('kg', 'lb'),
  ConverterKind.temperature: ('°C', '°F'),
  ConverterKind.velocity: ('km/h', 'mph'),
  ConverterKind.angle: ('°', 'rad'),
  ConverterKind.data: ('GB', 'GiB'),
  ConverterKind.energy: ('kWh', 'MJ'),
  ConverterKind.power: ('kW', 'PS'),
  ConverterKind.pressure: ('bar', 'psi'),
  ConverterKind.fuel: ('L/100 km', 'mpg'),
};

ConverterUnit _proportional(String symbol, String name, double scale) =>
    ConverterUnit(symbol, name, (v) => v * scale, (v) => v / scale);

// Kilometres per litre; `L/100 km` is the other way round.
double _reciprocal(double v) => 100 / v;
const _litre = 3.785411784, _imperialLitre = 4.54609, _mile = 1.609344;

/// The units of [kind], and the pair it starts with.
(List<ConverterUnit>, ConverterUnit, ConverterUnit) converterUnits(
    ConverterKind kind) {
  final units = switch (kind) {
    ConverterKind.currency => [
        for (final MapEntry(key: code, value: perUsd)
            in CurrencyEvaluator.ratesPerUsd.entries)
          _proportional(code, currencyNames[code] ?? code, 1 / perUsd),
      ],
    ConverterKind.fuel => [
        const ConverterUnit(
            'L/100 km', 'liters per 100 km', _reciprocal, _reciprocal),
        _proportional('km/L', 'kilometers per liter', 1),
        _proportional('mpg', 'miles per US gallon', _mile / _litre),
        _proportional(
            'mpg (UK)', 'miles per imperial gallon', _mile / _imperialLitre),
      ],
    _ => switch (_ofCatalog[kind]) {
        final dimension? => [
            for (final u in UnitCatalog.unitsFor(dimension))
              ConverterUnit(u.symbol, u.name, u.toBase, u.fromBase),
          ],
        null => [
            for (final symbol in _named[kind]!)
              if (CalcUnits.byName(symbol) case final u?)
                _proportional(u.symbol, _plainNames[symbol] ?? u.name, u.scale.re),
          ],
      },
  };
  ConverterUnit? named(String symbol) =>
      units.where((u) => u.symbol == symbol).firstOrNull;
  final (from, to) = _usual[kind]!;
  return (units, named(from) ?? units.first, named(to) ?? units.last);
}

/// Without the fine print of the full catalog.
const _plainNames = {
  'cal': 'calorie',
  'kcal': 'kilocalorie',
  'Btu': 'British thermal unit',
  'therm': 'therm',
  'atm': 'atmosphere',
};

const currencyNames = {
  'USD': 'US dollar', 'EUR': 'Euro', 'GBP': 'Pound sterling', //
  'JPY': 'Japanese yen', 'CHF': 'Swiss franc', 'CAD': 'Canadian dollar',
  'AUD': 'Australian dollar', 'NZD': 'New Zealand dollar',
  'CNY': 'Chinese yuan', 'INR': 'Indian rupee', 'BRL': 'Brazilian real',
  'MXN': 'Mexican peso', 'KRW': 'South Korean won', 'SGD': 'Singapore dollar',
  'HKD': 'Hong Kong dollar', 'NOK': 'Norwegian krone', 'SEK': 'Swedish krona',
  'DKK': 'Danish krone', 'PLN': 'Polish złoty', 'CZK': 'Czech koruna',
  'HUF': 'Hungarian forint', 'TRY': 'Turkish lira',
  'ZAR': 'South African rand', 'THB': 'Thai baht', 'TWD': 'New Taiwan dollar',
  'ILS': 'Israeli shekel', 'PHP': 'Philippine peso',
  'IDR': 'Indonesian rupiah', 'MYR': 'Malaysian ringgit',
  'VND': 'Vietnamese dong', 'AED': 'UAE dirham', 'SAR': 'Saudi riyal',
  'RUB': 'Russian ruble', 'ARS': 'Argentine peso', 'CLP': 'Chilean peso',
  'COP': 'Colombian peso', 'EGP': 'Egyptian pound', 'NGN': 'Nigerian naira',
  'KES': 'Kenyan shilling', 'ISK': 'Icelandic króna', 'BGN': 'Bulgarian lev',
  'RON': 'Romanian leu', 'HRK': 'Croatian kuna', 'UAH': 'Ukrainian hryvnia',
};
