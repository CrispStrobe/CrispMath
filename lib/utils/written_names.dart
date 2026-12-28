// lib/utils/written_names.dart
//
// Names as people write them, `monthly rent`, `Größe`, `α`, and the
// identifiers that the calculator uses for them: `monthly_rent`, `Groesse`,
// `alpha`.

import '../engine/calc/calc_convert.dart' show hasMeaning;

const _spelled = {
  'ä': 'ae', 'ö': 'oe', 'ü': 'ue', 'Ä': 'Ae', 'Ö': 'Oe', 'Ü': 'Ue', 'ß': 'ss', //
  'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'å': 'a', 'æ': 'ae', 'ç': 'c',
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ñ': 'n', 'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ø': 'o', 'œ': 'oe',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ý': 'y', 'ÿ': 'y',
  'α': 'alpha', 'β': 'beta', 'γ': 'gamma', 'δ': 'delta', 'ε': 'epsilon',
  'ζ': 'zeta', 'η': 'eta', 'θ': 'theta', 'ι': 'iota', 'κ': 'kappa',
  'λ': 'lambda', 'μ': 'mu', 'µ': 'mu', 'ν': 'nu', 'ξ': 'xi', 'ρ': 'rho',
  'σ': 'sigma', 'τ': 'tau', 'φ': 'phi', 'χ': 'chi', 'ψ': 'psi', 'ω': 'omega',
  'Γ': 'Gamma', 'Δ': 'Delta', 'Θ': 'Theta', 'Λ': 'Lambda', 'Σ': 'Sigma',
  'Φ': 'Phi', 'Ψ': 'Psi', 'Ω': 'Omega',
  '₀': '0', '₁': '1', '₂': '2', '₃': '3', '₄': '4', '₅': '5', '₆': '6',
  '₇': '7', '₈': '8', '₉': '9',
};

const _first = r'[\p{L}_]', _later = r'[\p{L}\p{M}0-9_₀-₉]';
const _word = '$_first$_later*';
final _words = RegExp('(?<![\\p{L}_@\\\\])(?<!@\\{)(?<!\\\\text\\{)$_word(?:[ \\u00a0]+$_word)*', unicode: true);
final _numberBefore = RegExp(r'\d\s*$');
final _plain = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$');
final _definition = RegExp(
    '^\\s*((?:let\\s+|sei\\s+|soit\\s+|sea\\s+)?)($_word(?:[ \\u00a0]+$_word){0,5})(\\s*:?=(?!=)\\s*\\S.*)\$',
    unicode: true, caseSensitive: false);

final _functions = RegExp(
    r'^(?:a?(?:sin|cos|tan|cot|sec|csc)h?|arc\w+|ln|lg|log\w*|exp|sqrt|cbrt|abs|root|roots|derivative|integral|limit)$');

/// `volume of sphere r = 3` asks for the volume.
final _measured = RegExp(
    r'^(?:the )?(?:(?:area|surface|volume|circumference|perimeter|diagonal|fläche|oberfläche|volumen|umfang|aire|périmètre|circonférence|área|superficie|perímetro|circunferencia) .*'
    r'|(?:circle|sphere|square|rectangle|cube|cylinder|cone) (?:area|surface|volume|circumference|perimeter|diagonal) .*)'
    r'(?:\b[rdha]|radius|diameter|height|side|durchmesser|höhe|seite|rayon|diamètre|côté|radio|diámetro|lado)$',
    caseSensitive: false);

/// Words that begin a question or a request and no name.
const _asking = {
  'solve', 'find', 'plot', 'graph', 'draw', 'show', 'what', 'how', 'is', 'if', //
  'when', 'where', 'calculate', 'compute', 'evaluate', 'simplify', 'factor',
  'expand', 'convert', 'line', 'function', 'curve', 'equation', 'parabola',
  'circle', 'let', 'set', 'given', 'for', 'löse', 'finde', 'bestimme',
  'berechne', 'zeichne', 'was', 'wie', 'wenn', 'résous', 'résoudre', 'trouve',
  'trace', 'résolver', 'resuelve', 'halla', 'dibuja', 'gerade', 'funktion',
};

/// `Miete für Mai` as `Miete_fuer_Mai`
String identifierOf(String name) {
  final id = name
      .trim()
      .split(RegExp(r'[ \u00a0]+'))
      .map((w) => w.replaceAllMapped(RegExp('[^A-Za-z0-9_]', unicode: true),
          (m) => _spelled[m[0]] ?? 'u${m[0]!.runes.first.toRadixString(16)}'))
      .join('_');
  // `β` is no beta function.
  return id != name && hasMeaning(id) ? '${id}_' : id;
}

final _forms = <String, String>{};

/// Remembers how [name] was written, and returns its identifier.
String rememberName(String name) {
  final id = identifierOf(name);
  _forms[id] = name.trim();
  return id;
}

/// The name behind [id] as it was written, `Größe` for `Groesse`; else with
/// spaces, `monthly rent`, which stands for `monthly_rent` just as well.
String asWritten(String id) =>
    _forms[id] ??
    (RegExp(r'^[A-Za-z]{2,}(?:_[A-Za-z]{2,})+$').hasMatch(id) ? id.replaceAll('_', ' ') : id);

/// What `monthly rent = 950` defines, or null if its left side is a plain
/// identifier or no name: `x y = 5`, `solve y = 3`, `2 pi = 6`.
({String name, String rest})? writtenDefinition(String source) {
  final m = _definition.firstMatch(source);
  // `volume of a cylinder r=3 h=5` gives measures.
  if (m == null ||
      !isWrittenName(m[2]!) ||
      RegExp(r'[^=<>!:]=[^=]').hasMatch(m[3]!.replaceFirst('=', ''))) {
    return null;
  }
  return (name: m[2]!, rest: m[3]!);
}

/// Whether [name] can stand for a value, and needs an identifier for that.
bool isWrittenName(String name) {
  if (_plain.hasMatch(name)) return false;
  final words = name.split(RegExp(r'[ \u00a0]+'));
  if (words.length == 1) {
    return !hasMeaning(name) &&
        !const {'π', 'é', 'è', 'ê', 'ë', 'ï', 'î'}.contains(name.toLowerCase());
  }
  return !_asking.contains(words.first.toLowerCase()) &&
      !_measured.hasMatch(name) &&
      // `margin of error n = 1000`
      !RegExp(r'^(?:margin of error|standard error|confidence interval|konfidenzintervall|fehlerspanne|standardfehler|ideal gas(?: law)?|ohms? law) \w+$', caseSensitive: false)
          .hasMatch(name) &&
      words.any((w) => w.length > 2) &&
      // `sum k = 1 to 10 of k^2`
      !(words.length == 2 && words[1].length == 1 &&
          const {'sum', 'product', 'summe', 'produkt', 'somme', 'produit', 'suma', 'producto', 'integral', 'limit'}
              .contains(words[0].toLowerCase())) &&
      // `sin theta = 0.5` is a question
      !_functions.hasMatch(words.first) &&
      // `number of days`, not `x of y`
      !const {'of', 'per'}.contains(words.last) &&
      !(words.contains('of') && words.first.length < 3) &&
      // `a rectangle x`: letters that calculate
      !words.any((w) => const {'x', 'y', 'z', 'pi', 'e', 'i', 'to', 'mod'}
          .contains(w.toLowerCase()));
}

/// [source] with the identifiers of [known] for the names as written, in
/// capitals or not.
String withIdentifiers(String source, Iterable<String> known) {
  if (known.isEmpty) return source;
  Map<String, String>? keys;
  return source.replaceAllMapped(_words, (m) {
    final run = m[0]!;
    if (_plain.hasMatch(run)) return run;
    keys ??= {for (final k in known) k.toLowerCase(): k};
    final parts = RegExp(_word, unicode: true).allMatches(run).toList();
    final out = StringBuffer();
    var i = 0, end = 0;
    while (i < parts.length) {
      var taken = 0;
      for (var n = parts.length - i; n > 0; n--) {
        final text = run.substring(parts[i].start, parts[i + n - 1].end);
        if (n == 1 && _plain.hasMatch(text)) break;
        final key = keys![identifierOf(text).toLowerCase()];
        if (key == null) continue;
        // `12 miles per day`, `in miles per day`: the unit
        if (text.contains(' per ') &&
            text.split(' ').every(hasMeaning) &&
            (i > 0 &&
                    const {'in', 'to', 'as'}.contains(
                        run.substring(parts[i - 1].start, parts[i - 1].end)) ||
                i == 0 && _numberBefore.hasMatch(source.substring(0, m.start)))) {
          continue;
        }
        out
          ..write(run.substring(end, parts[i].start))
          ..write(key);
        end = parts[i + n - 1].end;
        taken = n;
        break;
      }
      i += taken == 0 ? 1 : taken;
    }
    return '$out${run.substring(end)}';
  });
}
