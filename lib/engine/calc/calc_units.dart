// lib/engine/calc/calc_units.dart
//
// Units for the extended calculator language. The older UnitCatalog keeps
// powering the converter dialog and single-operator unit input; this registry
// adds the dimensions that catalog cannot express (amount, luminous intensity,
// information, currency), exact scale factors, and units defined in terms of
// other units. test/calc_units_test.dart holds the two in agreement.

import 'dart:math' as math;

import '../currency_evaluator.dart';
import '../polynomial.dart' show Rational;
import 'calc_number.dart';

/// Exponents of the base quantities, stored in sixtieths so that square,
/// cube, fourth and fifth roots of a quantity stay exact.
class Dim {
  const Dim._(this._e);
  static const int one60 = 60;
  static const List<String> baseSymbols = [
    'm', 'kg', 's', 'A', 'K', 'mol', 'cd', 'bit', 'USD', 'Np', //
  ];
  static final Dim none = Dim._(List.filled(baseSymbols.length, 0));
  static Dim base(int index) => Dim._(
      List.generate(baseSymbols.length, (i) => i == index ? one60 : 0));

  final List<int> _e;
  int operator [](int i) => _e[i];
  bool get isNone => _e.every((v) => v == 0);

  Dim operator *(Dim o) =>
      Dim._([for (var i = 0; i < _e.length; i++) _e[i] + o._e[i]]);
  Dim operator /(Dim o) =>
      Dim._([for (var i = 0; i < _e.length; i++) _e[i] - o._e[i]]);

  /// Raise to the power [e60]/60.
  Dim pow60(int e60) {
    return Dim._([
      for (final v in _e)
        v * e60 % one60 == 0
            ? v * e60 ~/ one60
            : throw const CalcError('unit exponent cannot be represented'),
    ]);
  }

  @override
  bool operator ==(Object other) {
    if (other is! Dim) return false;
    for (var i = 0; i < _e.length; i++) {
      if (_e[i] != other._e[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_e);

  @override
  String toString() {
    if (isNone) return 'a plain number';
    return UnitExpr([
      for (var i = 0; i < _e.length; i++)
        if (_e[i] != 0) (CalcUnits.byName(baseSymbols[i])!, _e[i]),
    ]).toString();
  }
}

enum PrefixMode { none, si, binary }

class CalcUnit {
  const CalcUnit(this.symbol, this.name, this.scale, this.dim,
      {this.offset, this.decibels, this.prefixes = PrefixMode.none, this.baseUnit});

  final String symbol;
  final String name;

  /// Factor to coherent base units.
  final Num scale;
  final Dim dim;

  /// Added after scaling; only °C and °F have one.
  final Num? offset;

  /// Decibels per power of ten, for a level above [scale] such as dBm: 10 for
  /// powers, 20 for voltages and pressures.
  final int? decibels;

  /// Whether zero in this unit is a point on a scale and not "nothing".
  bool get isAbsolute => offset != null || decibels != null;
  final PrefixMode prefixes;

  /// The unprefixed unit this was derived from, when prefixed.
  final CalcUnit? baseUnit;

  Num toBase(Num v) => switch (decibels) {
        final int k => scale * fromDecibels(v, k),
        _ => offset == null ? v * scale : v * scale + offset!,
      };
  Num fromBase(Num v) => switch (decibels) {
        final int k => toDecibels(v / scale, k),
        _ => offset == null ? v / scale : (v - offset!) / scale,
      };
}

/// The level of [ratio] in dB; [k] is 10 for powers and 20 for amplitudes.
Num toDecibels(Num ratio, int k) {
  final r = ratio.real;
  if (r <= 0) throw const CalcError('a level needs a ratio above zero');
  final power = (math.log(r) / math.ln10).round();
  if (!ratio.isUncertain && power.abs() < 300 && r == double.parse('1e$power')) {
    return Num.int(k * power);
  }
  return ratio.map((x) => k * math.log(x) / math.ln10, (x) => k / x / math.ln10);
}

/// The ratio behind a level of [db] decibels.
Num fromDecibels(Num db, int k) => db.isUncertain
    ? db.map((x) => math.pow(10, x / k).toDouble(),
        (x) => math.pow(10, x / k) * math.ln10 / k)
    : Num.int(10).pow(db / Num.int(k));

/// A product of unit powers, e.g. `kg·m/s²`. Exponents are in sixtieths.
class UnitExpr {
  const UnitExpr(this.factors);
  final List<(CalcUnit, int)> factors;
  static const UnitExpr empty = UnitExpr([]);
  static UnitExpr of(CalcUnit u) => UnitExpr([(u, Dim.one60)]);

  bool get isEmpty => factors.isEmpty;
  CalcUnit? get single =>
      factors.length == 1 && factors.first.$2 == Dim.one60
          ? factors.first.$1
          : null;

  Num get scale {
    var out = Num.one;
    for (final (u, e) in factors) {
      out = out * u.scale.pow(_exponent(e));
    }
    return out;
  }

  Dim get dim =>
      factors.fold(Dim.none, (acc, f) => acc * f.$1.dim.pow60(f.$2));

  static Num _exponent(int e60) =>
      Num.rational(Rational(BigInt.from(e60), BigInt.from(Dim.one60)));

  Num toBase(Num v) =>
      single?.isAbsolute == true ? single!.toBase(v) : v * scale;
  Num fromBase(Num v) =>
      single?.isAbsolute == true ? single!.fromBase(v) : v / scale;

  /// Combine with [o] raised to [sign]. A repeated dimension reuses the unit
  /// already present, so `5 km * 200 m` is an area in km², not km·m.
  UnitExpr combine(UnitExpr o, int sign) {
    final out = [...factors];
    for (final (u, e) in o.factors) {
      var i = out.indexWhere((f) => f.$1.symbol == u.symbol);
      if (i < 0 && !u.dim.isNone) {
        i = out.indexWhere((f) => f.$1.dim == u.dim);
      }
      if (i < 0) {
        out.add((u, e * sign));
      } else {
        out[i] = (out[i].$1, out[i].$2 + e * sign);
      }
    }
    out.removeWhere((f) => f.$2 == 0);
    return UnitExpr(out);
  }

  UnitExpr pow60(int e60) =>
      UnitExpr([for (final (u, e) in factors) (u, e * e60 ~/ Dim.one60)]);

  @override
  String toString() {
    String part(CalcUnit u, int e) {
      if (e == Dim.one60) return u.symbol;
      if (e == 2 * Dim.one60) return '${u.symbol}²';
      if (e == 3 * Dim.one60) return '${u.symbol}³';
      final r = Rational(BigInt.from(e), BigInt.from(Dim.one60));
      return r.isInteger ? '${u.symbol}^$r' : '${u.symbol}^($r)';
    }

    final up = [for (final (u, e) in factors) if (e > 0) part(u, e)];
    final down = [for (final (u, e) in factors) if (e < 0) part(u, -e)];
    if (down.isEmpty) return up.join('·');
    if (up.isEmpty) {
      return [for (final (u, e) in factors) part(u, e)].join('·');
    }
    final below = down.length == 1 ? down.single : '(${down.join('·')})';
    return '${up.join('·')}/$below';
  }
}

/// Definitions: symbol|aliases, display name, relation to earlier units.
/// A relation is `factor unit^n unit / unit …`; the factor may be `a/b`.
/// Flags: s = SI prefixes on the symbol, l = SI prefixes on the long names,
/// b = SI and binary prefixes.
const List<(String, String, String, String)> _definitions = [
  // Length
  ('m|meter|meters|metre|metres', 'meter', '#0', 'sl'),
  ('in|inch|inches', 'inch', '0.0254 m', ''),
  ('ft|foot|feet', 'foot', '12 in', ''),
  ('yd|yard|yards', 'yard', '3 ft', ''),
  ('mi|mile|miles', 'mile', '1760 yd', ''),
  ('nmi|nautical_mile|nautical_miles', 'nautical mile', '1852 m', ''),
  ('AU|au|astronomical_unit', 'astronomical unit', '149597870700 m', ''),
  ('ly|lightyear|lightyears|light_year', 'light year', '9460730472580800 m', 's'),
  ('pc|parsec|parsecs', 'parsec', '648000/pi AU', 'sl'),
  ('light_second|light_seconds|lightsecond|ls', 'light second', '299792458 m', ''),
  ('light_minute|light_minutes|lightminute|lmin', 'light minute', '60 light_second', ''),
  ('light_hour|light_hours', 'light hour', '60 light_minute', ''),
  ('Å|angstrom|angstroms|ångström|ångströms', 'ångström', '1e-10 m', ''),
  ('micron|microns', 'micron', '1e-6 m', ''),
  ('fermi', 'fermi', '1e-15 m', ''),
  ('mil|mils|thou', 'mil (thousandth of an inch)', '0.001 in', ''),
  ('hand|hands', 'hand', '4 in', ''),
  ('rod|rods|perch', 'rod', '16.5 ft', ''),
  ('ch|chain|chains', 'chain', '66 ft', ''),
  ('link|links', 'link', '0.01 ch', ''),
  ('fur|furlong|furlongs', 'furlong', '10 ch', ''),
  ('league|leagues', 'league', '3 mi', ''),
  ('fathom|fathoms|ftm', 'fathom', '6 ft', ''),
  ('cable|cables', 'cable', '0.1 nmi', ''),
  ('ft_US|US_ft|survey_foot|survey_feet', 'US survey foot', '1200/3937 m', ''),
  ('in_US|US_in', 'US survey inch', '1/12 ft_US', ''),
  ('mi_US|US_mi|survey_mile|survey_miles', 'US survey mile', '5280 ft_US', ''),
  ('rack_unit|rack_units|RU', 'rack unit', '1.75 in', ''),
  ('pica|picas', 'pica', '1/6 in', ''),
  ('point|points|bp', 'typographic point', '1/72 in', ''),
  ('twip|twips', 'twip', '1/20 point', ''),
  ('pt_TeX|TeX_point|TeX_points', 'TeX point', '100/7227 in', ''),
  ('bohr|bohrs', 'Bohr radius', '5.29177210544e-11 m', ''),
  ('solar_radius|solar_radii', 'solar radius', '695700000 m', ''),
  ('smoot|smoots', 'smoot', '67 in', ''),
  // Area
  ('ha|hectare|hectares', 'hectare', '10000 m^2', ''),
  ('are|ares', 'are', '100 m^2', ''),
  ('decare|decares', 'decare', '1000 m^2', ''),
  ('acre|acres', 'acre', '10 ch^2', ''),
  ('rood|roods', 'rood', '1/4 acre', ''),
  ('section|sections', 'section', '1 mi_US^2', ''),
  ('township|townships', 'township', '36 section', ''),
  ('barn|barns', 'barn', '1e-28 m^2', 'l'),
  ('cmil|cmils|circular_mil', 'circular mil', 'pi/4 mil^2', ''),
  ('kcmil|MCM', 'thousand circular mils', '1000 cmil', ''),
  ('darcy|darcys', 'darcy', '1/1013250000000 m^2', 'l'),
  ('sq ft|sq_ft|sqft', 'square foot', '1 ft^2', ''),
  ('sq in|sq_in|sqin', 'square inch', '1 in^2', ''),
  ('sq mi|sq_mi|sqmi', 'square mile', '1 mi^2', ''),
  ('sq yd|sq_yd|sqyd', 'square yard', '1 yd^2', ''),
  ('sq m|sq_m|sqm', 'square meter', '1 m^2', ''),
  ('sq km|sq_km|sqkm', 'square kilometer', '1000000 m^2', ''),
  // Volume
  ('L|l|ℓ|liter|liters|litre|litres', 'liter', '0.001 m^3', 'sl'),
  ('cc|ccm', 'cubic centimeter', '1e-6 m^3', ''),
  ('gal|gallon|gallons|gallon_us|gal_us', 'US gallon', '231 in^3', ''),
  ('qt|quart|quarts|liq_qt|quart_us|qt_us', 'US quart', '1/4 gal', ''),
  ('pt|pint|pints|liq_pt|pint_us|pt_us', 'US pint', '1/2 qt', ''),
  ('cup|cups|cup_US|US_cup|cup_us', 'US cup', '1/2 pt', ''),
  ('gill|gills|gill_us', 'US gill', '1/4 pt', ''),
  ('fl oz|fl_oz|floz|fluid_ounce|fluid_ounces|fluid_ounce_us|floz_us', 'US fluid ounce', '1/16 pt', ''),
  ('tbsp|tablespoon|tablespoons|tbsp_US|tablespoon_us|tbsp_us', 'US tablespoon', '1/2 fl_oz', ''),
  ('tsp|teaspoon|teaspoons|tsp_US|teaspoon_us|tsp_us', 'US teaspoon', '1/3 tbsp', ''),
  ('fl_dr|fluid_dram|fluid_dram_us|fldr_us', 'US fluid dram', '1/8 fl_oz', ''),
  ('minim|minims', 'US minim', '1/60 fl_dr', ''),
  ('gal_UK|UK_gal|imperial_gallon|imperial_gallons|gallon_imp|gal_imp', 'imperial gallon',
      '4.54609 L', ''),
  ('qt_UK|UK_qt|imperial_quart|quart_imp|qt_imp', 'imperial quart', '1/4 gal_UK', ''),
  ('pt_UK|UK_pt|imperial_pint|imperial_pints|pint_imp|pt_imp', 'imperial pint',
      '1/8 gal_UK', ''),
  ('gill_UK|UK_gill|gill_imp', 'imperial gill', '1/4 pt_UK', ''),
  ('fl_oz_UK|UK_fl_oz|imperial_fluid_ounce|fluid_ounce_imp|floz_imp', 'imperial fluid ounce',
      '1/20 pt_UK', ''),
  ('bbl|barrel|barrels|barrel_oil|bbl_oil', 'oil barrel', '42 gal', ''),
  ('bu|bushel|bushels', 'US bushel', '2150.42 in^3', ''),
  ('peck|pecks', 'US peck', '1/4 bu', ''),
  ('dry_qt|dry_quart', 'US dry quart', '1/8 peck', ''),
  ('dry_pt|dry_pint', 'US dry pint', '1/2 dry_qt', ''),
  ('bu_UK|UK_bu|imperial_bushel', 'imperial bushel', '8 gal_UK', ''),
  ('cu ft|cu_ft|cuft', 'cubic foot', '1 ft^3', ''),
  ('cu in|cu_in|cuin', 'cubic inch', '1 in^3', ''),
  ('cu yd|cu_yd|cuyd', 'cubic yard', '1 yd^3', ''),
  ('acre_foot|acre_feet', 'acre-foot', '1 acre ft', ''),
  ('board_foot|board_feet', 'board foot', '144 in^3', ''),
  // Time and frequency
  ('s|sec|secs|second|seconds', 'second', '#2', 'sl'),
  ('min|minute|minutes', 'minute', '60 s', ''),
  ('h|hr|hrs|hour|hours', 'hour', '60 min', ''),
  ('d|day|days', 'day', '24 h', ''),
  ('wk|week|weeks', 'week', '7 d', ''),
  ('fortnight|fortnights', 'fortnight', '14 d', ''),
  ('yr|year|years|annum|year_julian|a_jul', 'Julian year', '365.25 d', ''),
  ('month|months', 'mean month', '1/12 yr', ''),
  ('quarter|quarters', 'quarter year', '3 month', ''),
  ('decade|decades', 'decade', '10 yr', ''),
  ('century|centuries|century_julian|cy_jul', 'century', '100 yr', ''),
  ('millennium|millennia', 'millennium', '1000 yr', ''),
  ('gregorian_year|gregorian_years|year_gregorian', 'mean Gregorian year', '365.2425 d', ''),
  ('tropical_year|tropical_years|year_tropical|a_trop', 'mean tropical year', '365.24219 d', ''),
  ('sidereal_day|sidereal_days', 'sidereal day', '86164.0905 s', ''),
  ('Hz|hertz', 'hertz', '1 /s', 'sl'),
  // Mass
  ('g|gram|grams|gramme|grammes', 'gram', '0.001 #1', 'sl'),
  ('t|tonne|tonnes|ton|tons|metric_ton', 'metric ton', '1000 kg', 'sl'),
  ('lb|lbs|pound|pounds|lbm', 'pound', '0.45359237 kg', ''),
  ('oz|ounce|ounces', 'ounce', '1/16 lb', ''),
  ('dram|drams', 'dram', '1/16 oz', ''),
  ('gr|grain|grains', 'grain', '1/7000 lb', ''),
  ('st|stone|stones', 'stone', '14 lb', ''),
  ('cwt|hundredweight', 'short hundredweight', '100 lb', ''),
  ('cwt_UK|long_hundredweight', 'long hundredweight', '112 lb', ''),
  ('short_ton|short_tons|ton_US|US_ton', 'short ton', '2000 lb', ''),
  ('long_ton|long_tons|ton_UK|UK_ton', 'long ton', '2240 lb', ''),
  ('slug|slugs', 'slug', '14593.90293720636483 g', ''),
  ('ct|carat|carats', 'carat', '0.2 g', ''),
  ('dwt|pennyweight|pennyweights', 'pennyweight', '24 gr', ''),
  ('ozt|oz_t|troy_oz|troy_ounce|troy_ounces', 'troy ounce', '20 dwt', ''),
  ('lb_t|troy_pound|troy_pounds', 'troy pound', '12 ozt', ''),
  ('Da|dalton|daltons|amu', 'dalton', '1.66053906892e-27 kg', 'sl'),
  ('u', 'atomic mass unit', '1 Da', ''),
  ('solar_mass|solar_masses', 'solar mass', '1.98847e30 kg', ''),
  ('earth_mass|earth_masses', 'Earth mass', '5.9722e24 kg', ''),
  // Temperature
  ('K|kelvin|kelvins', 'kelvin', '#4', 'sl'),
  ('°C|℃|degC|celsius|centigrade', 'degree Celsius', '1 K', '+273.15'),
  ('°F|℉|degF|fahrenheit', 'degree Fahrenheit', '5/9 K', '+45967/180'),
  ('°R|degR|rankine', 'degree Rankine', '5/9 K', ''),
  // Amount, light
  ('mol|mole|moles', 'mole', '#5', 'sl'),
  ('cd|candela|candelas', 'candela', '#6', 'sl'),
  ('sr|steradian|steradians', 'steradian', '1', ''),
  ('lm|lumen|lumens', 'lumen', '1 cd', 'sl'),
  ('lx|lux', 'lux', '1 lm/m^2', 'sl'),
  ('fc|foot_candle|foot_candles', 'foot-candle', '1 lm/ft^2', ''),
  ('phot|phots', 'phot', '10000 lx', ''),
  ('nit|nits', 'nit', '1 cd/m^2', ''),
  ('lambert|lamberts', 'lambert', '10000/pi cd/m^2', ''),
  ('foot_lambert|foot_lamberts', 'foot-lambert', '1/pi cd/ft^2', ''),
  ('stilb|stilbs', 'stilb', '10000 cd/m^2', ''),
  ('kat|katal|katals', 'katal', '1 mol/s', 'sl'),
  ('molar', 'molar', '1 mol/L', 'l'),
  // Angle
  ('rad|radian|radians', 'radian', '1', 'sl'),
  ('°|deg|degree|degrees', 'degree', 'pi/180', ''),
  ('gon|gons|grad|gradian|gradians|grads', 'gradian', 'pi/200', ''),
  ('turn|turns|rev|revolution|revolutions', 'turn', '360 °', ''),
  ('arcmin|arcminute|arcminutes|′', 'arcminute', '1/60 °', ''),
  ('arcsec|arcsecond|arcseconds|″', 'arcsecond', '1/60 arcmin', ''),
  ('mas|milliarcsecond|milliarcseconds', 'milliarcsecond', '0.001 arcsec', ''),
  ('rpm', 'revolutions per minute', '1 turn/min', ''),
  // Ratios
  ('ppm', 'parts per million', '1e-6', ''),
  ('ppb', 'parts per billion', '1e-9', ''),
  ('ppt', 'parts per trillion', '1e-12', ''),
  ('ppq', 'parts per quadrillion', '1e-15', ''),
  ('pcm|percent_mille', 'per cent mille', '0.00001', ''),
  ('‰|permille', 'per mille', '0.001', ''),
  ('‱|permyriad', 'per myriad', '0.0001', ''),
  // Speed, acceleration
  ('mph', 'mile per hour', '1 mi/h', ''),
  ('kph|kmph', 'kilometer per hour', '1000 m/h', ''),
  ('fps', 'foot per second', '1 ft/s', ''),
  ('kn|kt|knot|knots', 'knot', '1 nmi/h', ''),
  ('c', 'speed of light', '299792458 m/s', ''),
  ('mach', 'Mach (15 °C, sea level)', '340.29 m/s', ''),
  ('Gal|galileo|galileos', 'galileo', '0.01 m/s^2', 's'),
  ('gee|gees|g0|standard_gravity', 'standard gravity', '9.80665 m/s^2', ''),
  // Force, pressure
  ('N|newton|newtons', 'newton', '1 kg m/s^2', 'sl'),
  ('dyn|dyne|dynes', 'dyne', '1e-5 N', 's'),
  ('kgf|kp|kilopond|kiloponds', 'kilogram-force', '9.80665 N', ''),
  ('gf|pond|ponds', 'gram-force', '0.001 kgf', ''),
  ('Nm|newton_metre|newton_meter', 'newton-metre', '1 N m', 's'),
  ('lbf|pound_force', 'pound-force', '1 lb gee', ''),
  ('ozf|ounce_force', 'ounce-force', '1/16 lbf', ''),
  ('kip|kips', 'kip', '1000 lbf', ''),
  ('pdl|poundal|poundals', 'poundal', '1 lb ft/s^2', ''),
  ('Pa|pascal|pascals', 'pascal', '1 N/m^2', 'sl'),
  ('bar|bars', 'bar', '100000 Pa', 'l'),
  ('mbar', 'millibar', '100 Pa', ''),
  ('atm|atmosphere|atmospheres', 'standard atmosphere', '101325 Pa', ''),
  ('at', 'technical atmosphere', '98066.5 Pa', ''),
  ('Ba|barye', 'barye', '1 dyn/cm^2', ''),
  ('Torr|torr', 'torr', '1/760 atm', 'l'),
  ('mmHg', 'millimeter of mercury', '133.322387415 Pa', ''),
  ('inHg', 'inch of mercury', '25.4 mmHg', ''),
  ('cmH2O', 'centimeter of water', '98.0665 Pa', ''),
  ('mH2O|mWC', 'meter of water', '9806.65 Pa', ''),
  ('inH2O|inWC', 'inch of water', '249.08891 Pa', ''),
  ('psi', 'pound per square inch', '1 lbf/in^2', ''),
  ('ksi', 'kilopound per square inch', '1000 psi', ''),
  ('psf', 'pound per square foot', '1 lbf/ft^2', ''),
  // Energy, power
  ('J|joule|joules', 'joule', '1 N m', 'sl'),
  ('Wh|watt_hour|watt_hours', 'watt-hour', '3600 J', 's'),
  ('erg|ergs', 'erg', '1e-7 J', ''),
  ('eV|electronvolt|electronvolts', 'electronvolt',
      '1.602176634e-19 J', 'sl'),
  ('cal|calorie|calories', 'thermochemical calorie', '4.184 J', 'sl'),
  ('cal_IT', 'international table calorie', '4.1868 J', 's'),
  ('Cal|Calorie|Calories', 'food calorie', '1000 cal', ''),
  ('Btu|BTU|btu', 'British thermal unit (IT)', '1055.05585262 J', ''),
  ('therm|therms|thm', 'therm (IT)', '100000 Btu', ''),
  ('Hartree|hartree|hartrees|Eh', 'hartree', '4.359744722206e-18 J', ''),
  ('Ry|rydberg_energy', 'rydberg', '1/2 Hartree', ''),
  ('tTNT|ton_TNT', 'ton of TNT', '4.184e9 J', 's'),
  ('gTNT', 'gram of TNT', '4184 J', 's'),
  ('foe', 'foe', '1e44 J', ''),
  ('toe', 'tonne of oil equivalent', '41.868e9 J', 's'),
  ('ft_lbf|foot_pound|foot_pounds', 'foot-pound', '1 ft lbf', ''),
  ('W|watt|watts', 'watt', '1 J/s', 'sl'),
  ('hp|horsepower', 'mechanical horsepower', '550 ft lbf/s', ''),
  ('PS|metric_horsepower', 'metric horsepower', '735.49875 W', ''),
  ('TR|ton_refrigeration', 'ton of refrigeration', '12000 Btu/h', ''),
  ('solar_luminosity', 'solar luminosity', '3.828e26 W', ''),
  // Electricity, magnetism
  ('A|ampere|amperes|amp|amps', 'ampere', '#3', 'sl'),
  ('C|coulomb|coulombs', 'coulomb', '1 A s', 'sl'),
  ('Ah|amp_hour|amp_hours', 'ampere-hour', '3600 C', 's'),
  ('V|volt|volts', 'volt', '1 W/A', 'sl'),
  ('F|farad|farads', 'farad', '1 C/V', 'sl'),
  ('\u03A9|\u2126|ohm|ohms', 'ohm', '1 V/A', 'sl'),
  ('S|siemens|mho|℧', 'siemens', '1 A/V', 's'),
  ('Wb|weber|webers', 'weber', '1 V s', 'sl'),
  ('T|tesla|teslas', 'tesla', '1 Wb/m^2', 'sl'),
  ('H|henry|henries|henrys', 'henry', '1 Wb/A', 'sl'),
  ('gauss|Gs', 'gauss', '1e-4 T', 'l'),
  ('Mx|maxwell|maxwells', 'maxwell', '1e-8 Wb', ''),
  ('Oe|oersted|oersteds', 'oersted', '250/pi A/m', 's'),
  ('abampere|abamperes|biot', 'abampere', '10 A', ''),
  ('abcoulomb|abcoulombs', 'abcoulomb', '10 C', ''),
  ('abvolt|abvolts', 'abvolt', '1e-8 V', ''),
  ('abohm|abohms', 'abohm', '1e-9 Ω', ''),
  ('abhenry|abhenries', 'abhenry', '1e-9 H', ''),
  ('statC|statcoulomb|statcoulombs|franklin', 'statcoulomb',
      '1/2997924580 C', ''),
  ('statV|statvolt|statvolts', 'statvolt', '299.792458 V', ''),
  ('statohm|statohms', 'statohm', '898755178736.81764 Ω', ''),
  ('debye|debyes', 'debye', '1e-18 statC cm', ''),
  ('VA', 'volt-ampere', '1 V A', 's'),
  // Viscosity
  ('P|poise', 'poise', '0.1 Pa s', 's'),
  ('St|stokes', 'stokes', '0.0001 m^2/s', 's'),
  ('kayser|kaysers', 'kayser', '100 /m', ''),
  // Radioactivity
  ('Bq|becquerel|becquerels', 'becquerel', '1 /s', 'sl'),
  ('Ci|curie|curies', 'curie', '3.7e10 Bq', 'sl'),
  ('Gy|gray|grays', 'gray', '1 J/kg', 'sl'),
  ('Sv|sievert|sieverts', 'sievert', '1 J/kg', 'sl'),
  ('rem', 'rem', '0.01 Sv', 'l'),
  ('roentgen|roentgens', 'roentgen', '0.000258 C/kg', 'l'),
  // Information
  ('bit|bits|shannon|shannons', 'bit', '#7', 'b'),
  ('B|byte|bytes|octet|octets', 'byte', '8 bit', 'b'),
  ('nibble|nibbles', 'nibble', '4 bit', ''),
  ('word|words', '16-bit word', '16 bit', ''),
  ('nat|nats', 'nat', '1/ln2 bit', ''),
  ('trit|trits', 'trit', 'log2(3) bit', ''),
  ('hartley|hartleys|dit|dits', 'hartley', 'log2(10) bit', ''),
  ('baud|bauds|Bd', 'baud', '1 /s', 'sl'),
  ('bps', 'bit per second', '1 bit/s', 'b'),
  ('Bps', 'byte per second', '1 B/s', 'b'),
  // Flow, fuel
  ('cfm', 'cubic foot per minute', '1 ft^3/min', ''),
  ('cfs|cusec', 'cubic foot per second', '1 ft^3/s', ''),
  ('cumec|cumecs', 'cubic meter per second', '1 m^3/s', ''),
  ('gpm', 'US gallon per minute', '1 gal/min', ''),
  ('gph', 'US gallon per hour', '1 gal/h', ''),
  ('sverdrup|sverdrups', 'sverdrup', '1000000 m^3/s', ''),
  ('mpg', 'mile per US gallon', '1 mi/gal', ''),
  ('mpg_UK|UK_mpg', 'mile per imperial gallon', '1 mi/gal_UK', ''),
  // Less common units
  ('daraf|darafs', 'daraf', '1 /F', ''),
  ('planck_charge', 'Planck charge', '1.87554603842e-18 C', ''),
  ('cal_15|cal_fifteen', 'calorie at 15 °C', '4.1855 J', ''),
  ('cal_mean', 'mean calorie', '4.19002 J', ''),
  ('thermie|thermies', 'thermie', '1000000 cal_IT', ''),
  ('therm_US|thm_US', 'US therm', '105480400 J', ''),
  ('mHg', 'meter of mercury', '1000 mmHg', ''),
  ('declet|declets', 'declet', '10 bit', ''),
  ('nonet|nonets', 'nonet', '9 bit', ''),
  ('tribble|tribbles', 'tribble', '12 bit', ''),
  ('pied_du_roi|pieds_du_roi', 'French royal foot', '9000/27706 m', ''),
  ('pouce|pouces', 'French royal inch', '1/12 pied_du_roi', ''),
  ('ligne|lignes', 'French ligne', '1/12 pouce', ''),
  ('toise|toises', 'French toise', '6 pied_du_roi', ''),
  ('rd_US|US_rod', 'US survey rod', '16.5 ft_US', ''),
  ('Pfund|pfund', 'metric pound', '500 g', ''),
  ('zentner', 'zentner', '50 kg', ''),
  ('rutherford|rutherfords', 'rutherford', '1000000 Bq', ''),
  ('rad_dose', 'rad (absorbed dose)', '0.01 Gy', ''),
  ('einstein|einsteins', 'einstein (mole of photons)', '1 mol', ''),
  ('agate|agates', 'agate', '5.5 point', ''),
  ('didot', 'Didot point', '1/72 pouce', ''),
  ('cicero', 'cicero', '12 didot', ''),
  ('new_didot', 'new Didot point', '0.000375 m', ''),
  ('sp_TeX', 'TeX scaled point', '1/65536 pt_TeX', ''),
  ('pica_US|johnson_pica', 'Johnson pica', '0.166 in', ''),
  ('point_US|pt_US', 'American point', '1/12 pica_US', ''),
  ('dessertspoon|dessertspoons|dessert_spoon', 'US dessertspoon', '2 tsp', ''),
  ('fl_dr_UK|UK_fl_dr|fluid_dram_imp|fldr_imp', 'imperial fluid drachm', '1/8 fl_oz_UK', ''),
  ('fluid_scruple_UK', 'imperial fluid scruple', '1/3 fl_dr_UK', ''),
  ('minim_UK', 'imperial minim', '1/60 fl_dr_UK', ''),
  ('µas|uas|microarcsecond|microarcseconds', 'microarcsecond', '0.001 mas', ''),
  ('sidereal_year|sidereal_years|year_sidereal|a_sid', 'sidereal year', '365.25636 d', ''),
  ('quad|quads', 'quad', '1000000000000000 Btu', ''),
  ('barrel_beer_us|bbl_beer', 'US beer barrel', '31 gal', ''),
  ('cup_imp', 'imperial cup', '10 fl_oz_UK', ''),
  ('cup_jp', 'Japanese cup', '0.2 L', ''),
  ('tablespoon_au|tbsp_au', 'Australian tablespoon', '0.02 L', ''),
  // Levels: differences first, then levels above a reference (`@`).
  ('Np|neper|nepers', 'neper', '#9', ''),
  ('dB|decibel|decibels', 'decibel', 'ln10/20 Np', ''),
  ('bel|bels', 'bel', '10 dB', ''),
  ('dBm|dBmW', 'decibel above 1 mW', '0.001 W', '@10'),
  ('dBW', 'decibel above 1 W', '1 W', '@10'),
  ('dBV', 'decibel above 1 V', '1 V', '@20'),
  ('dBmV', 'decibel above 1 mV', '0.001 V', '@20'),
  ('dBμV|dBµV|dBuV', 'decibel above 1 μV', '0.000001 V', '@20'),
  ('dBu', 'decibel above 0.775 V', 'sqrt(0.6) V', '@20'),
  ('dBSPL|dB_SPL', 'sound pressure level (above 20 μPa)', '0.00002 Pa', '@20'),
  // Counting
  ('karat|karats', 'karat (parts of gold in 24)', '1/24', ''),
  ('dozen|dozens', 'dozen', '12', ''),
  ('gross', 'gross', '144', ''),
  ('score|scores', 'score', '20', ''),
];

const Map<String, int> _siSymbols = {
  'Q': 30, 'R': 27, 'Y': 24, 'Z': 21, 'E': 18, 'P': 15, 'T': 12, 'G': 9, //
  'M': 6, 'k': 3, 'h': 2, 'da': 1, 'd': -1, 'c': -2, 'm': -3, 'μ': -6, //
  'µ': -6, 'u': -6, 'n': -9, 'p': -12, 'f': -15, 'a': -18, 'z': -21, //
  'y': -24, 'r': -27, 'q': -30,
};
const Map<String, int> _siNames = {
  'quetta': 30, 'ronna': 27, 'yotta': 24, 'zetta': 21, 'exa': 18, //
  'peta': 15, 'tera': 12, 'giga': 9, 'mega': 6, 'kilo': 3, 'hecto': 2, //
  'deca': 1, 'deci': -1, 'centi': -2, 'milli': -3, 'micro': -6, 'nano': -9, //
  'pico': -12, 'femto': -15, 'atto': -18, 'zepto': -21, 'yocto': -24, //
  'ronto': -27, 'quecto': -30,
};
const Map<String, int> _binarySymbols = {
  'Ki': 1, 'Mi': 2, 'Gi': 3, 'Ti': 4, 'Pi': 5, 'Ei': 6, 'Zi': 7, 'Yi': 8, //
};
const Map<String, int> _binaryNames = {
  'kibi': 1, 'mebi': 2, 'gibi': 3, 'tebi': 4, 'pebi': 5, 'exbi': 6, //
  'zebi': 7, 'yobi': 8,
};

/// Irrevocable euro conversion rates (units per euro).
const Map<String, String> _legacyEuro = {
  'ATS': '13.7603', 'BEF': '40.3399', 'CYP': '0.585274', 'DEM': '1.95583', //
  'EEK': '15.6466', 'ESP': '166.386', 'FIM': '5.94573', 'FRF': '6.55957', //
  'GRD': '340.750', 'IEP': '0.787564', 'ITL': '1936.27', 'LTL': '3.45280', //
  'LUF': '40.3399', 'LVL': '0.702804', 'MTL': '0.429300', 'NLG': '2.20371', //
  'PTE': '200.482', 'SIT': '239.640', 'SKK': '30.1260',
};

const Map<String, String> currencySymbols = {
  r'$': 'USD', '€': 'EUR', '£': 'GBP', '¥': 'JPY', '₹': 'INR', '₩': 'KRW', //
  '₽': 'RUB', '₺': 'TRY', '₪': 'ILS', '₫': 'VND', '฿': 'THB', '₱': 'PHP', //
  '₴': 'UAH', '₦': 'NGN',
};
const Map<String, String> _currencyWords = {
  'dollar': 'USD', 'dollars': 'USD', 'euro': 'EUR', 'euros': 'EUR', //
  'yen': 'JPY', 'zloty': 'PLN', 'rupee': 'INR', 'rupees': 'INR',
};

class CalcUnits {
  static Map<String, CalcUnit> get _table {
    if (_rates != CurrencyEvaluator.generation) {
      _rates = CurrencyEvaluator.generation;
      _cache.clear();
      _built = _build();
    }
    return _built;
  }

  /// Names that are written out, `miles`.
  static Iterable<String> get longNames =>
      _table.keys.where((name) => name.length > 3 && !name.contains('_'));

  static int _rates = CurrencyEvaluator.generation;
  static Map<String, CalcUnit> _built = _build();

  /// Long names accept `kilo…`, symbols accept `k…`; tracked per spelling.
  static final Map<String, CalcUnit> _prefixableSymbols = {};
  static final Map<String, CalcUnit> _prefixableNames = {};
  static final Map<String, CalcUnit?> _cache = {};
  static final Map<String, List<String>> _spellings = {};

  static Map<String, CalcUnit> _build() {
    final table = <String, CalcUnit>{};
    CalcUnit? find(String name) => table[name] ?? _prefixed(name);
    for (final (spelling, name, relation, flags) in _definitions) {
      final names = spelling.split('|');
      final (scale, dim) = _relation(relation, find);
      final binary = flags.contains('b');
      final unit = CalcUnit(names.first, name, scale, dim,
          offset: flags.startsWith('+') ? _factor(flags.substring(1)) : null,
          decibels:
              flags.startsWith('@') ? int.parse(flags.substring(1)) : null,
          prefixes: binary
              ? PrefixMode.binary
              : flags.isEmpty || flags.startsWith('+') || flags.startsWith('@')
                  ? PrefixMode.none
                  : PrefixMode.si);
      for (final n in names) {
        assert(!table.containsKey(n), 'duplicate unit name $n');
        table[n] = unit;
        final isLong = n.length > 3 && !n.contains('_') ||
            const {'bar', 'rem', 'bit', 'lux', 'ton'}.contains(n);
        if (isLong && (flags.contains('l') || binary)) {
          _prefixableNames[n] = unit;
        }
        if ((flags.contains('s') || binary) &&
            (!isLong || n == 'bit' || n == 'tTNT' || n == 'gTNT')) {
          _prefixableSymbols[n] = unit;
        }
      }
      _spellings[names.first] = names;
      if (names.first == 'g') table['kg'] = _prefixed('kg')!;
    }
    final rates = CurrencyEvaluator.ratesPerUsd;
    final usd = Dim.base(8);
    void currency(String code, Num scale) {
      table[code] = CalcUnit(code, code, scale, usd);
      _spellings[code] = [code];
    }

    rates.forEach((code, rate) =>
        currency(code, code == 'USD' ? Num.one : Num.one / Num.real(rate)));
    final euro = table['EUR']!.scale;
    _legacyEuro.forEach((code, rate) => currency(code, euro / _factor(rate)));
    currencySymbols.forEach((s, code) => table[s] = table[code]!);
    _currencyWords.forEach((s, code) => table[s] = table[code]!);
    return table;
  }

  static Num _factor(String text) {
    switch (text) {
      case 'pi/4':
        return Num.real(math.pi / 4);
      case 'pi/180':
        return Num.real(math.pi / 180);
      case 'pi/200':
        return Num.real(math.pi / 200);
      case 'ln10/20':
        return Num.real(math.ln10 / 20);
      case 'sqrt(0.6)':
        return Num.real(math.sqrt(0.6));
      case '1/ln2':
        return Num.real(1 / math.ln2);
      case 'log2(3)':
        return Num.real(math.log(3) / math.ln2);
      case 'log2(10)':
        return Num.real(math.ln10 / math.ln2);
    }
    final parts = text.split('/');
    var value = parseDecimal(parts.first);
    if (parts.length == 2) {
      value = value /
          (parts[1] == 'pi' ? Num.real(math.pi) : parseDecimal(parts[1]));
    }
    return value;
  }

  static (Num, Dim) _relation(
      String relation, CalcUnit? Function(String) find) {
    final base = RegExp(r'^(?:(\S+) )?#(\d)$').firstMatch(relation);
    if (base != null) {
      return (
        base[1] == null ? Num.one : _factor(base[1]!),
        Dim.base(int.parse(base[2]!))
      );
    }
    final space = relation.indexOf(' ');
    var scale = _factor(space < 0 ? relation : relation.substring(0, space));
    var dim = Dim.none;
    if (space < 0) return (scale, dim);
    final pattern = RegExp(r'(/?)([^\s/^]+)(?:\^(\d))?');
    for (final m in pattern.allMatches(relation.substring(space + 1))) {
      final unit = find(m[2]!)!;
      final n = int.parse(m[3] ?? '1') * (m[1] == '/' ? -1 : 1);
      scale = scale * unit.scale.pow(Num.int(n));
      dim = dim * unit.dim.pow60(n * Dim.one60);
    }
    return (scale, dim);
  }

  static CalcUnit? _prefixed(String name) {
    CalcUnit make(String prefix, CalcUnit base, Num factor, String tail) =>
        CalcUnit('$prefix${base.symbol}', '$tail${base.name}',
            base.scale * factor, base.dim,
            baseUnit: base);
    Num ten(int e) => Num.int(10).pow(Num.int(e));
    for (var n = 2; n >= 1; n--) {
      if (name.length <= n) continue;
      final head = name.substring(0, n);
      final base = _prefixableSymbols[name.substring(n)];
      if (base == null) continue;
      final si = _siSymbols[head];
      if (si != null) {
        // `dB` is a decibel, never a tenth of a byte.
        if (si < 0 && base.prefixes == PrefixMode.binary) continue;
        final shown = head == 'u' || head == 'µ' ? 'μ' : head;
        return make(shown, base, ten(si), _prefixName(si));
      }
      final binary = _binarySymbols[head];
      if (binary != null && base.prefixes == PrefixMode.binary) {
        return make(head, base, Num.int(1024).pow(Num.int(binary)),
            _binaryNames.keys.elementAt(binary - 1));
      }
    }
    for (final entry in _siNames.entries) {
      if (!name.startsWith(entry.key)) continue;
      final base = _prefixableNames[name.substring(entry.key.length)];
      if (base != null) {
        final symbol = _siSymbols.entries
            .firstWhere((e) => e.value == entry.value)
            .key;
        return make(symbol, base, ten(entry.value), entry.key);
      }
    }
    for (final entry in _binaryNames.entries) {
      if (!name.startsWith(entry.key)) continue;
      final base = _prefixableNames[name.substring(entry.key.length)];
      if (base != null && base.prefixes == PrefixMode.binary) {
        return make(_binarySymbols.keys.elementAt(entry.value - 1), base,
            Num.int(1024).pow(Num.int(entry.value)), entry.key);
      }
    }
    return null;
  }

  static String _prefixName(int exponent) =>
      _siNames.entries.firstWhere((e) => e.value == exponent).key;

  /// Resolve a spelling, trying the exact name before any prefix split so
  /// `min` is a minute and `ft` a foot.
  static CalcUnit? byName(String name) =>
      _table[name] ??
      _cache.putIfAbsent(name, () => name.length > 24 ? null : _prefixed(name));

  /// The same unit with the SI prefix that puts [value] in 1…1000.
  static CalcUnit bestPrefix(CalcUnit unit, double valueInBase,
      {bool binary = false, bool all = false}) {
    final base = unit.baseUnit ?? unit;
    if (base.prefixes == PrefixMode.none || valueInBase == 0) return unit;
    final v = valueInBase.abs() / base.scale.re;
    if (binary && base.prefixes == PrefixMode.binary) {
      final step = (math.log(v) / math.ln2 / 10).floor().clamp(0, 8);
      if (step == 0) return base;
      return byName('${_binarySymbols.keys.elementAt(step - 1)}${base.symbol}')!;
    }
    final log = (math.log(v) / math.ln10 + 1e-12).floor();
    var e = (log / 3).floor() * 3;
    if (all && log.abs() < 3 && log != 0) e = log;
    e = e.clamp(-30, 30);
    if (e == 0 || (base.prefixes == PrefixMode.binary && e < 0)) return base;
    final prefix = _siSymbols.entries.firstWhere((s) => s.value == e).key;
    return byName('$prefix${base.symbol}') ?? unit;
  }

  /// Named SI unit that should replace a compound of this dimension.
  static CalcUnit? preferredFor(Dim dim) {
    for (final s in const [
      'N', 'Pa', 'J', 'W', 'C', 'V', 'F', 'Ω', 'S', 'Wb', 'T', 'H', //
    ]) {
      final u = byName(s)!;
      if (u.dim == dim) return u;
    }
    return null;
  }

  /// Every named unit with its spellings, for the catalog and completion.
  static Iterable<(CalcUnit, List<String>)> get all sync* {
    final table = _table;
    for (final entry in _spellings.entries) {
      yield (table[entry.key]!, entry.value);
    }
  }

  /// Units measuring the same quantity as [dim].
  static List<CalcUnit> compatibleWith(Dim dim) =>
      [for (final (u, _) in all) if (u.dim == dim) u];
}

/// Parse a plain decimal literal exactly.
Num parseDecimal(String text) {
  final m = RegExp(r'^([+-]?)(\d*)(?:\.(\d*))?(?:[eE]([+-]?\d+))?$')
      .firstMatch(text.replaceAll('_', ''));
  if (m == null || ((m[2] ?? '').isEmpty && (m[3] ?? '').isEmpty)) {
    throw CalcError('invalid number "$text"');
  }
  final digits = '${m[2]}${m[3] ?? ''}';
  final exponent = int.parse(m[4] ?? '0') - (m[3] ?? '').length;
  if (exponent.abs() > 4000) {
    final value = double.parse(text.replaceAll('_', ''));
    if (value.isInfinite) throw const CalcError('number is too large');
    return Num.real(value);
  }
  var value = BigInt.parse(digits.isEmpty ? '0' : digits);
  if (m[1] == '-') value = -value;
  final ten = BigInt.from(10).pow(exponent.abs());
  return Num.rational(exponent < 0
      ? Rational(value, ten)
      : Rational(value * ten, BigInt.one));
}
