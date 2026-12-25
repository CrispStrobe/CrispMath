# SpeedCrunch and Qalculate! parity

Compared on 23 December 2026 with the
[SpeedCrunch 1.2 manual](https://speedcrunch.org/reference/index.html) and the
[Qalculate! manual](https://qalculate.github.io/manual/index.html). Coverage
was counted against the names in those reference lists. A counted name exists
here and does the same job; it does not mean that every option matches.

| Reference list | Covered | Not covered |
| --- | --- | --- |
| SpeedCrunch functions | 151 of 151 | |
| SpeedCrunch units | 156 of 158 | imperial tablespoon and teaspoon |
| Qalculate! functions | 413 of 424 | listed below |
| Qalculate! units | 281 of 434 by its spelling | about 105 currencies; the rest have another spelling here |
| Qalculate! variables | 87 of 194 by its spelling | listed below; most physical constants have another spelling here |

The new language adds 477 functions, 83 physical constants and 364 units, not
counting prefixes. **Calculator library** (calculator toolbar, notepad menu,
function reference and command palette) searches all of them, with an example each,
and inserts an entry at the cursor. The same names are suggested while typing: Tab
or a tap accepts, the arrow keys choose, and Enter still calculates.

## How it works

`lib/engine/calc/` is a pure-Dart evaluator, so it is the same on every
platform and needs no native library. It has exact rational numbers, real and
complex numbers, units with dimensions, first-order correlated uncertainty,
lists, matrices, dates and text.

It answers only input that the established routes do not handle, such as
`0xFF + 1`, `5 ± 0.2`, `to hex` or a function only it knows. Symbolic input
stays with the computer algebra system. If a name has no value, the evaluator
declines the line.

```
5 ft 3 in to cm                     160.02 cm
electron_mass * c^2 to MeV          0.510998950692 MeV
(5 ± 0.2) * (3 ± 0.1)               15.00 ± 0.78
0xFF xor 0x0F to hex                0xF0
x^2 + y where x = 3, y = 4          13
2026-01-31 + 1 month                2026-02-28
100 km * 6 L/(100 km) * 1.8 EUR/L   10.8 EUR
multisolve([x + y = 5, x - y = 1], [x, y])   [3, 2]
```

Angles are in radians, degrees or gradians, chosen with the toolbar button or
in the settings. The choice applies to calculator and notepad numbers. Symbolic
input and graphs always use radians.

## Choices that differ from one or both programs

| Input | Here |
| --- | --- |
| `log(x)` | base 10; `ln(x)` is natural |
| `-7 mod 5` | 3, the sign of the divisor; `rem` gives -2 |
| `5!!` | 15, the double factorial |
| `80 + 15%` | 92, relative to the first term |
| `h` | hour; the Planck constant is `planck` |
| `20 °C + 5 °C` | refused, because it is ambiguous |
| `1,500 km` | refused; `1500` or `1.500` is clear. `1,234,567` is accepted |
| `30 dBm + 3 dB` | 33 dBm; `30 dBm + 30 dBm` is refused, `levelsum` adds the powers |
| `100 to dB` | refused; `powerlevel` uses 10·log10 and `fieldlevel` 20·log10 |
| `percentile` | type 7 (as in spreadsheets) unless another type 1–9 is given |
| Physical constants | exact values without uncertainty; `codata(name)` includes it |
| `extremum` | numeric, needs an interval; Qalculate! solves symbolically |
| `multisolve`, `solve2` | exact for linear equations, otherwise one numeric solution |

## Not covered

- **Precision.** Both programs compute functions to more digits; Qalculate! has
  arbitrary precision. Rational arithmetic is exact here, and `evalf(…, N)`,
  `pi(N)`, `sqrt(2) to 50 digits` and similar give more digits, but functions
  of this language have about 15.
- **Exchange rates.** The 44 currencies in the app's offline table work.
  **Update rates**, in the settings and below a conversion, fetches the
  reference rates of the European Central Bank; nothing is downloaded without
  that tap. The remaining currencies are missing.
- **Uncertainty.** First-order propagation only, no interval arithmetic.
- **Qalculate! functions:** `multilimit`, `export`, `load`, `save`, `command`,
  `message`, `warning`, `title`, `latex`, `register`, `stack`. Postfix input
  such as `3 4 + 5 *` is read, but there is no RPN mode with a stack. Running commands from an expression is left out on purpose.
- **Variables:** the unit-pair relations such as `Hz_to_J`, and `uptime`. Masses
  in MeV/c² or u come from a conversion. `ans2` to `ans5` work in the
  calculator; the notepad refers to lines instead.
- **Calendars:** the Chinese one covers 1901 to 2099.
- **Element data** has mass, name, number and density, without melting and
  boiling points.
- **Bases** must be whole numbers from 2 to 62.

## Evidence

- `test/calc_reference_test.dart`: 364 numbers and 282 texts computed with
  SciPy, NumPy, SymPy, pint, GeographicLib, ephem and convertdate.
- `test/calc_special_functions_test.dart`: special functions against mpmath with
  30 digits. The generators are in
  [tool/calc_references](../tool/calc_references).
- `test/calc_catalogue_test.dart`: the example of every function.
- `test/calc_levels_calendars_test.dart`: levels, particle masses from the
  Particle Data Group 2024, Chinese dates against lunardate, and Persian dates
  against the equinox computed by ephem.
- `test/calc_language_test.dart`: syntax, errors, runaway input, and the inputs
  that must stay with the established routes.
- `test/calc_units_test.dart`: agreement with the unit converter and the
  constants dialog.
- `test/calc_language_ui_test.dart`: the real calculator screen and notepad.

The comparison is with the published manuals. Neither program was run.
