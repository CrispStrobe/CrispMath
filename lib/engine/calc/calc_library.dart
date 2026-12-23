// lib/engine/calc/calc_library.dart
//
// One searchable list of everything the extended calculator language
// understands: syntax, functions, constants and units.

import 'calc_constants.dart';
import 'calc_functions.dart';
import 'calc_units.dart';

enum LibraryKind { syntax, functions, constants, units }

class LibraryEntry {
  LibraryEntry(this.kind, this.title, this.group, this.description,
      this.example, this.insert, [this.result, this.aliases = '']);
  final LibraryKind kind;

  /// Signature or spelling.
  final String title;
  final String group;
  final String description;

  /// An input that uses the entry, and its result.
  final String example;

  /// What choosing the entry types; `|` marks where the cursor goes.
  final String insert;
  final String? result;
  final String aliases;

  late final String _text =
      '$title $aliases $group $description'.toLowerCase();

  /// Identifies the entry in the list of recently used ones.
  String get id => '${kind.name}:$title';

  /// 0 for the best match, null for none. [translate] adds the texts of
  /// another language; the English ones keep matching.
  int? rank(List<String> words, [String Function(String)? translate]) {
    if (words.isEmpty) return 0;
    if (!words.every(_text.contains)) {
      if (translate == null) return null;
      final text = '$_text ${translate(group)} ${translate(description)}'
          .toLowerCase();
      if (!words.every(text.contains)) return null;
    }
    final names = '$title $aliases'.toLowerCase();
    if (names.split(RegExp(r'[^\w°′″]+')).contains(words.first)) return 0;
    if (names.startsWith(words.first)) return 1;
    return names.contains(words.first) ? 2 : 3;
  }
}

/// Title, description, example, its result, and what inserting types; `|`
/// marks the cursor.
const List<(String, String, String, String, String)> _syntax = [
  ('value to unit', 'Convert to a unit or a product of units. in, as and -> work as well.', '100 km/h to m/s', '27.7777777778 m/s', ' to '),
  ('value to unit + unit', 'Split over several units; "to mixed" picks them.', '180 cm to ft + in', '5 ft + 10.8661417323 in', ' to mixed'),
  ('value to ?', 'Choose the best prefix; "to base" gives SI base units.', '1500 W to ?', '1.5 kW', ' to ?'),
  ('value to hex | bin | oct | base n', 'Another number base. A width as in "to bin 16" gives two\'s complement.', '-1 to bin 8', '0b11111111', ' to hex'),
  ('0x… 0b… 0o…', 'Hexadecimal, binary and octal numbers.', '0xFF + 0b11', '258', '0x'),
  ('& | xor ~ << >>', 'Bitwise operators.', '0xF0 | 0b1010', '250', ' & '),
  ('value to fraction | sci | eng | percent | factors | roman', 'Another notation.', '3.75 to fraction', '3 + 3/4', ' to fraction'),
  ('value to time | sexagesimal | latitude | longitude', 'Sixtieths of hours or degrees.', '7.25 to time', '7:15', ' to time'),
  ('z to polar | cis | phasor | exp', 'Forms of a complex number. a∠φ enters one.', '3 + 4i to phasor', '5∠0.927295218002', ' to polar'),
  ('expression where x = …, y = …', 'Values for this line only.', 'x^2 + y where x = 3, y = 4', '13', ' where x = '),
  ('level + gain in dB', 'dBm, dBW, dBV, dBu and dBSPL are levels; dB and Np are differences between them.', '30 dBm + 3 dB', '33 dBm', ' dB'),
  ('value ± uncertainty', 'Standard uncertainty, carried through the calculation to first order.', '(5 ± 0.2) cm * 2', '(10.00 ± 0.40) cm', ' ± '),
  ('a mod b, a rem b, a // b', 'Remainder with the sign of b, remainder with the sign of a, whole quotient.', '-7 mod 5', '3', ' mod '),
  ('n!, n!!', 'Factorial and double factorial; more marks take larger steps.', '7!!', '105', '!'),
  ('[a, b, c], [a, b; c, d], [1...9]', 'List, matrix and range. list[2] is the second element.', '[5, 6, 7][2]', '6', '[|]'),
  ('.* ./ .^', 'Element by element.', '[1, 2] .* [3, 4]', '[3, 8]', ' .* '),
  ('a ∥ b', 'Parallel sum, as for resistors.', '10 Ω ∥ 15 Ω', '6 Ω', ' ∥ '),
  ('year-month-day + time', 'Dates. today, tomorrow, yesterday and now are known.', '2026-01-31 + 1 month', '2026-02-28', 'today'),
  ('date to calendar or zone', 'unix, utc+2, julian, islamic, hebrew, persian, chinese, indian, coptic, ethiopian, egyptian or milankovic.', '2026-06-01 to hebrew', '16 Sivan 5786', ' to hebrew'),
  ('h:mm:ss and d° m′ s″', 'Times and angles in sixtieths.', '10:31 + 8:30 to time', '19:01', ' to sexagesimal'),
  ('… # comment', 'Text after " #" is ignored.', '5 km + 300 m # the way home', '5.3 km', ' # '),
];

final List<LibraryEntry> calcLibrary = [
  for (final (title, description, example, result, insert) in _syntax)
    LibraryEntry(LibraryKind.syntax, title, '', description, example, insert,
        result),
  for (final f in calcFunctionList)
    LibraryEntry(LibraryKind.functions, f.signature, f.category, f.description,
        f.example, functionInsert(f.signature.split('(').first, f.signature), f.expected,
        f.names.join(' ')),
  for (final (spellings, name, value, _, unit, group) in physicalConstants)
    LibraryEntry(LibraryKind.constants, spellings.split('|').first, group,
        name, spellings.split('|').first, spellings.split('|').first,
        '$value $unit'.trim(),
        spellings.replaceAll('|', ' ')),
  for (final (unit, spellings) in CalcUnits.all)
    LibraryEntry(LibraryKind.units, unit.symbol, unitKind(unit), unit.name,
        '1 ${spellings.first} to base', spellings.first, null,
        spellings.join(' ')),
];

/// `name(|)`, or `name()|` for a function without arguments.
String functionInsert(String name, String signature) =>
    signature.endsWith('()') ? '$name()' : '$name(|)';

/// Entries of [kind] (all when null) that match every word of [query].
List<LibraryEntry> searchCalcLibrary(String query,
    [LibraryKind? kind, String Function(String)? translate]) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final ranked = <(int, int, LibraryEntry)>[];
  for (final (i, e) in calcLibrary.indexed) {
    if (kind != null && e.kind != kind) continue;
    final r = e.rank(words, translate);
    if (r != null) ranked.add((r, i, e));
  }
  ranked.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  return [for (final (_, _, e) in ranked) e];
}

/// The quantity a unit measures, by its dimension.
String unitKind(CalcUnit unit) => _kinds[unit.dim] ?? '';

final Map<Dim, String> _kinds = {
  for (final (symbol, kind) in const [
    ('m', 'length'), ('kg', 'mass'), ('s', 'time'), ('A', 'electric current'), //
    ('K', 'temperature'), ('mol', 'amount of substance'), ('cd', 'luminous intensity'), //
    ('bit', 'information'), ('USD', 'money'), ('are', 'area'), ('L', 'volume'), //
    ('kn', 'speed'), ('gee', 'acceleration'), ('N', 'force'), ('Pa', 'pressure'), //
    ('J', 'energy'), ('W', 'power'), ('Hz', 'frequency'), ('C', 'electric charge'), //
    ('V', 'voltage'), ('Ω', 'resistance'), ('S', 'conductance'), ('F', 'capacitance'), //
    ('H', 'inductance'), ('Wb', 'magnetic flux'), ('T', 'magnetic field'), //
    ('rad', 'angle'), ('sr', 'solid angle'), ('lx', 'illuminance'), ('Gy', 'radiation dose'), //
    ('daraf', 'elastance'), ('kat', 'catalytic activity'), ('molar', 'concentration'), //
    ('Oe', 'magnetic field strength'), ('debye', 'electric dipole moment'), //
    ('kayser', 'wavenumber'), ('roentgen', 'radiation exposure'), //
    ('Np', 'level'), ('bps', 'data rate'), ('cfm', 'volume flow'), //
    ('mpg', 'fuel economy'), ('P', 'viscosity'), ('St', 'kinematic viscosity'), //
  ])
    if (CalcUnits.byName(symbol) case final CalcUnit u) u.dim: kind,
};
