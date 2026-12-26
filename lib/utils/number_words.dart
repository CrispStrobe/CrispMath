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

/// [counted]: something follows, `veintiún mil`, `treinta y un millones`.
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
