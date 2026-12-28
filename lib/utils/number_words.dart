// lib/utils/number_words.dart
//
// Numbers written out, as on a cheque: `12345` as `twelve thousand three
// hundred forty-five`, in the languages of the app.

/// [number], such as `-12.5`, in words of [language] (`en`, `de`, `fr`, `es`),
/// or null if it is no plain number or has more than 15 digits before the point.
String? numberInWords(String number, String language) {
  final m = RegExp(r'^([-−]?)(\d+)(?:\.(\d+))?$').firstMatch(number.trim());
  if (m == null) return null;
  final whole = BigInt.parse(m[2]!);
  if (whole >= BigInt.from(10).pow(15)) return null;
  final words = switch (language) {
    'de' => _german(whole.toInt()),
    'fr' => _french(whole.toInt()),
    'es' => _spanish(whole.toInt()),
    _ => _english(whole.toInt()),
  };
  final (minus, point, digits) = switch (language) {
    'de' => ('minus', 'Komma', [for (var i = 0; i < 10; i++) _german(i)]),
    'fr' => ('moins', 'virgule', [for (var i = 0; i < 10; i++) _french(i)]),
    'es' => ('menos', 'coma', [for (var i = 0; i < 10; i++) _spanish(i)]),
    _ => ('minus', 'point', [for (var i = 0; i < 10; i++) _english(i)]),
  };
  return [
    if (m[1]!.isNotEmpty) minus,
    words,
    if (m[3] != null) ...[point, for (final d in m[3]!.split('')) digits[int.parse(d)]],
  ].join(' ');
}

// === Read back =============================================================

/// 1 to 999 by name, one table for each language: `six` is English and French.
final List<Map<String, int>> _below1000 = [
  for (final say in [_english, _german, _french, _spanish])
    {
      for (var n = 1; n < 1000; n++) ...{
        _tokens(say(n)).join(' '): n,
        // `un millón uno`, `treinta y un millones`
        if (n % 10 == 1 && n % 100 != 11 && say == _spanish)
          _tokens(_spanish(n, counted: true)).join(' '): n,
        // `cien`, `ciento`
        if (n == 100 && say == _spanish) 'ciento': n,
        // `hundertzwanzig`
        if (n >= 100 && n < 200 && say == _german) say(n).substring(3): n,
        // `doscientas`
        if (n >= 200 && say == _spanish)
          _tokens(say(n)).join(' ').replaceFirst('cientos', 'cientas'): n,
      }
    },
];

/// The words of [text] without `and`, `et`, `y` and plural endings.
List<String> _tokens(String text) => [
      for (final w in text.toLowerCase().split(RegExp(r'[\s-]+')))
        if (!const {'and', 'et', 'y', 'und', ''}.contains(w))
          const {'cents': 'cent', 'vingts': 'vingt'}[w] ?? w
    ];

const _thousands = {'thousand', 'tausend', 'mille', 'mil'};
const _millions = {
  'million', 'millions', 'millionen', 'millón', 'millon', 'millones', //
};

/// Every number of several words has one of these.
final _largeWord = RegExp(
    r'million|millón|hundred|thousand|hundert|tausend|(?<![a-zà-ÿ])(?:cents?|mille|mil|cien|ciento)(?![a-zà-ÿ])|cient[oa]s|quinient[oa]s|'
    r'vingt|trente|quarante|cinquante|soixante|treinta|cuarenta|cincuenta|sesenta|setenta|ochenta|noventa|veinti|'
    r'zwanzig|dreißig|dreissig|vierzig|fünfzig|sechzig|siebzig|achtzig|neunzig|zehn(?![a-z])|'
    r'treize|quatorze|quinze|dix|trece|catorce|dieci|(?:twen|thir|for|fif|six|seven|eigh|nine)ty[ -]',
    caseSensitive: false);
final _wordRun = RegExp(r'[a-zà-öø-ÿß]+(?:(?: +|-)[a-zà-öø-ÿß]+)*', caseSensitive: false);

/// `cent vingt`, `quatre-vingt-dix`, `zweihundertfünfzig` and `two thousand
/// and five` with digits. A small number of one word, `dix`, is left to
/// others: it may be a name. [known] are the names that have a value.
String readNumberWords(String text, {Set<String> known = const {}}) {
  if (!_largeWord.hasMatch(text)) return text;
  return text.replaceAllMapped(_wordRun, (run) {
    // `2 thousand` is no 1000.
    final afterDigit = RegExp(r'\d\s*$').hasMatch(text.substring(0, run.start));
    final words = RegExp(r'[^\s-]+').allMatches(run[0]!).toList();
    final out = StringBuffer();
    var done = 0;
    for (var i = afterDigit ? 1 : 0; i < words.length; i++) {
      // `half a million`
      if (i > 0 && const {'half', 'quarter'}.contains(words[i - 1][0]!.toLowerCase())) continue;
      final found = _numberAt([for (final w in words.skip(i)) w[0]!], known);
      if (found == null) continue;
      final (value, count) = found;
      out
        ..write(run[0]!.substring(done, words[i].start))
        ..write(value);
      done = words[i + count - 1].end;
      i += count - 1;
    }
    out.write(run[0]!.substring(done));
    return '$out';
  });
}

/// The number that [words] begin with and how many of them it takes.
(int, int)? _numberAt(List<String> words, Set<String> known) {
  (int, int)? best;
  for (final table in _below1000) {
    // The longest run of words from [at] that is a number below 1000
    (int, int)? group(int at) {
      final english = identical(table, _below1000.first);
      for (var n = 7; n > 0; n--) {
        if (at + n > words.length) continue;
        final part = words.sublist(at, at + n);
        if (_tokens(part.first).isEmpty || _tokens(part.last).isEmpty) continue;
        final tokens = _tokens(part.join(' '));
        // `a hundred and five`
        if (english && tokens.first == 'a' && tokens.length > 1) tokens[0] = 'one';
        // `two and five` are two numbers.
        if (part.any((w) => w == 'and') && !tokens.contains('hundred')) continue;
        final value = table[tokens.join(' ')];
        if (value != null) return (value, n);
      }
      return null;
    }

    var total = 0, at = 0, limit = 1000000000;
    // `eine Million`
    if (words.length > 1 &&
        const {'eine', 'a'}.contains(words[0].toLowerCase()) &&
        _millions.contains(words[1].toLowerCase())) {
      total = limit = 1000000;
      at = 2;
    }
    while (at < words.length) {
      var start = at;
      // `two thousand and five`
      if (at > 0 && const {'and', 'und'}.contains(words[at].toLowerCase())) start++;
      var compound = 0;
      final found = group(start);
      var next = start + (found?.$2 ?? 0), value = found?.$1 ?? 1;
      if (found == null && start < words.length) {
        // `zweitausendfünfhundert`
        final m = RegExp(r'^(.*)tausend(.*)$').firstMatch(words[start].toLowerCase());
        final before = m == null || m[1]!.isEmpty ? 1 : table[m[1]!] ?? table['${m[1]}s'];
        final after = m == null || m[2]!.isEmpty ? 0 : table[m[2]!];
        if (m != null && m[1]! + m[2]! != '' && before != null && after != null) {
          compound = before * 1000 + after;
        }
      }
      if (compound > 0) {
        if (limit <= 1000) break;
        total += compound;
        at = start + 1;
        break;
      }
      final word = next < words.length ? words[next].toLowerCase() : '';
      final unit = _millions.contains(word) ? 1000000 : _thousands.contains(word) ? 1000 : 1;
      // `mille deux cents`, but `a thousand`
      if (found == null &&
          !(unit == 1000 && at == 0 && next + 1 < words.length && group(next + 1) != null)) {
        if (words[start < words.length ? start : at].toLowerCase() == 'a' &&
            at == 0 && start + 1 < words.length &&
            _thousands.contains(words[start + 1].toLowerCase())) {
          total += 1000;
          at = start + 2;
          limit = 1000;
          continue;
        }
        break;
      }
      if (value * unit >= limit) break;
      total += value * unit;
      at = next + (unit > 1 ? 1 : 0);
      limit = unit;
      if (unit == 1) break;
    }
    if (total > 0 && (best == null || at > best.$2)) best = (total, at);
  }
  if (best == null) return null;
  final taken = words.take(best.$2).toList();
  if (taken.any(known.contains)) return null;
  // `dix`, `twenty`, `six cents`
  if (taken.length == 1 && !(best.$1 > 100 || best.$1 >= 13 && best.$1 < 100 && _below1000.skip(1).any((t) => t[taken.single.toLowerCase()] != null) && taken.single.length > 5)) {
    return null;
  }
  if (taken.join(' ').toLowerCase() == 'six cents') return null;
  return best;
}

const _million = 1000000, _milliard = 1000000000, _billion = 1000000000000;

// === English ===============================================================

const _en = [
  'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
  'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen',
  'sixteen', 'seventeen', 'eighteen', 'nineteen',
];
const _enTens = [
  'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety', //
];

String _english(int n) {
  if (n < 20) return _en[n];
  if (n < 100) {
    return '${_enTens[n ~/ 10 - 2]}${n % 10 == 0 ? '' : '-${_en[n % 10]}'}';
  }
  final (size, name) = n < 1000
      ? (100, 'hundred')
      : n < _million
          ? (1000, 'thousand')
          : n < _milliard
              ? (_million, 'million')
              : n < _billion
                  ? (_milliard, 'billion')
                  : (_billion, 'trillion');
  final rest = n % size;
  return '${_english(n ~/ size)} $name${rest == 0 ? '' : ' ${_english(rest)}'}';
}

// === German ================================================================

const _de = [
  'null', 'eins', 'zwei', 'drei', 'vier', 'fünf', 'sechs', 'sieben', 'acht', //
  'neun', 'zehn', 'elf', 'zwölf', 'dreizehn', 'vierzehn', 'fünfzehn',
  'sechzehn', 'siebzehn', 'achtzehn', 'neunzehn',
];
const _deTens = [
  'zwanzig', 'dreißig', 'vierzig', 'fünfzig', 'sechzig', 'siebzig', 'achtzig', 'neunzig', //
];

String _german(int n) {
  // `ein` before what is counted
  String before(int k) => k == 1 ? 'ein' : _german(k).replaceFirst(RegExp(r'eins$'), 'ein');
  if (n < 20) return _de[n];
  if (n < 100) {
    final one = n % 10;
    return '${one == 0 ? '' : '${before(one)}und'}${_deTens[n ~/ 10 - 2]}';
  }
  if (n < _million) {
    final size = n < 1000 ? 100 : 1000;
    final rest = n % size;
    return '${before(n ~/ size)}${size == 100 ? 'hundert' : 'tausend'}'
        '${rest == 0 ? '' : _german(rest)}';
  }
  final (size, one, many) = n < _milliard
      ? (_million, 'Million', 'Millionen')
      : n < _billion
          ? (_milliard, 'Milliarde', 'Milliarden')
          : (_billion, 'Billion', 'Billionen');
  final count = n ~/ size, rest = n % size;
  return '${count == 1 ? 'eine $one' : '${_german(count)} $many'}'
      '${rest == 0 ? '' : ' ${_german(rest)}'}';
}

// === French ================================================================

const _fr = [
  'zéro', 'un', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit', //
  'neuf', 'dix', 'onze', 'douze', 'treize', 'quatorze', 'quinze', 'seize',
  'dix-sept', 'dix-huit', 'dix-neuf',
];
const _frTens = ['vingt', 'trente', 'quarante', 'cinquante', 'soixante'];

/// [counted]: another numeral follows, `quatre-vingt mille`.
String _french(int n, {bool counted = false}) {
  if (n < 20) return _fr[n];
  if (n < 70) {
    final ten = _frTens[n ~/ 10 - 2], one = n % 10;
    return one == 0 ? ten : one == 1 ? '$ten et un' : '$ten-${_fr[one]}';
  }
  if (n < 80) return n == 71 ? 'soixante et onze' : 'soixante-${_fr[n - 60]}';
  if (n < 100) {
    return n == 80 ? 'quatre-vingt${counted ? '' : 's'}' : 'quatre-vingt-${_fr[n - 80]}';
  }
  if (n < 1000) {
    final count = n ~/ 100, rest = n % 100;
    return '${count == 1 ? '' : '${_fr[count]} '}cent'
        '${rest == 0 ? (count > 1 && !counted ? 's' : '') : ' ${_french(rest, counted: counted)}'}';
  }
  if (n < _million) {
    final count = n ~/ 1000, rest = n % 1000;
    return '${count == 1 ? '' : '${_french(count, counted: true)} '}mille'
        '${rest == 0 ? '' : ' ${_french(rest)}'}';
  }
  final (size, name) = n < _milliard
      ? (_million, 'million')
      : n < _billion
          ? (_milliard, 'milliard')
          : (_billion, 'billion');
  final count = n ~/ size, rest = n % size;
  return '${_french(count)} $name${count > 1 ? 's' : ''}'
      '${rest == 0 ? '' : ' ${_french(rest)}'}';
}

// === Spanish ===============================================================

const _es = [
  'cero', 'uno', 'dos', 'tres', 'cuatro', 'cinco', 'seis', 'siete', 'ocho', //
  'nueve', 'diez', 'once', 'doce', 'trece', 'catorce', 'quince', 'dieciséis',
  'diecisiete', 'dieciocho', 'diecinueve', 'veinte', 'veintiuno', 'veintidós',
  'veintitrés', 'veinticuatro', 'veinticinco', 'veintiséis', 'veintisiete',
  'veintiocho', 'veintinueve',
];
const _esTens = [
  'treinta', 'cuarenta', 'cincuenta', 'sesenta', 'setenta', 'ochenta', 'noventa', //
];
const _esHundreds = [
  'ciento', 'doscientos', 'trescientos', 'cuatrocientos', 'quinientos', //
  'seiscientos', 'setecientos', 'ochocientos', 'novecientos',
];

/// [counted]: something follows, `un millón uno`, `treinta y un millones`.
String _spanish(int n, {bool counted = false}) {
  if (counted) {
    return _spanish(n)
        .replaceFirst(RegExp(r'veintiuno$'), 'veintiún')
        .replaceFirst(RegExp(r'uno$'), 'un');
  }
  if (n < 30) return _es[n];
  if (n < 100) {
    return '${_esTens[n ~/ 10 - 3]}${n % 10 == 0 ? '' : ' y ${_es[n % 10]}'}';
  }
  if (n == 100) return 'cien';
  if (n < 1000) {
    return '${_esHundreds[n ~/ 100 - 1]}${n % 100 == 0 ? '' : ' ${_spanish(n % 100)}'}';
  }
  if (n < _million) {
    final count = n ~/ 1000, rest = n % 1000;
    return '${count == 1 ? '' : '${_spanish(count, counted: true)} '}mil'
        '${rest == 0 ? '' : ' ${_spanish(rest)}'}';
  }
  // A thousand million has no name of its own.
  final (size, one, many) = n < _billion
      ? (_million, 'millón', 'millones')
      : (_billion, 'billón', 'billones');
  final count = n ~/ size, rest = n % size;
  return '${count == 1 ? 'un $one' : '${_spanish(count, counted: true)} $many'}'
      '${rest == 0 ? '' : ' ${_spanish(rest)}'}';
}
