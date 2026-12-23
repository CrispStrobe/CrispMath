// lib/engine/calc/calc_integers.dart
//
// Integer algorithms: primality, factorisation, sieves, sequences.

import 'dart:math' as math;
import 'dart:typed_data';

import 'calc_number.dart';

final BigInt _two = BigInt.two;

const _smallPrimes = [
  2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37, 41, 43, 47, 53, 59, 61, 67, 71,
];

/// Miller–Rabin. The first 13 prime bases are a proof below 3.3·10²⁴; above
/// that the answer is a probable prime.
bool isPrime(BigInt n) {
  if (n < _two) return false;
  for (final p in _smallPrimes) {
    final b = BigInt.from(p);
    if (n == b) return true;
    if (n % b == BigInt.zero) return false;
  }
  if (n.bitLength > 4096) throw const CalcError('number is too large to test');
  final last = n - BigInt.one;
  var d = last, r = 0;
  while (d.isEven) {
    d >>= 1;
    r++;
  }
  outer:
  for (final p in _smallPrimes) {
    var x = BigInt.from(p).modPow(d, n);
    if (x == BigInt.one || x == last) continue;
    for (var i = 1; i < r; i++) {
      x = x * x % n;
      if (x == last) continue outer;
    }
    return false;
  }
  return true;
}

BigInt nextPrime(BigInt n) {
  if (n < _two) return _two;
  n += n.isEven ? BigInt.one : _two;
  while (!isPrime(n)) {
    n += _two;
  }
  return n;
}

BigInt previousPrime(BigInt n) {
  if (n < BigInt.from(3)) throw const CalcError('there is no smaller prime');
  if (n == BigInt.from(3)) return _two;
  n -= n.isEven ? BigInt.one : _two;
  while (!isPrime(n)) {
    n -= _two;
  }
  return n;
}

/// Prime factors with multiplicity, ascending.
List<BigInt> factorize(BigInt n) {
  n = n.abs();
  if (n == BigInt.zero) throw const CalcError('zero has no factorisation');
  final out = <BigInt>[];
  for (var p = 2; p < 2000; p += p == 2 ? 1 : 2) {
    final b = BigInt.from(p);
    while (n % b == BigInt.zero) {
      out.add(b);
      n ~/= b;
    }
    if (b * b > n) break;
  }
  final work = [if (n > BigInt.one) n];
  while (work.isNotEmpty) {
    final m = work.removeLast();
    if (isPrime(m)) {
      out.add(m);
      continue;
    }
    final d = _rho(m);
    work
      ..add(d)
      ..add(m ~/ d);
  }
  return out..sort();
}

BigInt _rho(BigInt n) {
  final root = integerRoot(n, 2);
  if (root * root == n) return root;
  var budget = 600000;
  for (var c = 1; c < 20; c++) {
    final add = BigInt.from(c);
    var x = _two, y = _two, product = BigInt.one, saved = _two, savedY = _two;
    while (budget > 0) {
      saved = x;
      savedY = y;
      for (var i = 0; i < 64; i++, budget--) {
        x = (x * x + add) % n;
        y = (y * y + add) % n;
        y = (y * y + add) % n;
        product = product * (x - y).abs() % n;
      }
      final d = product.gcd(n);
      if (d == BigInt.one) continue;
      if (d != n) return d;
      // Several factors met in one batch; replay it one step at a time.
      x = saved;
      y = savedY;
      while (true) {
        x = (x * x + add) % n;
        y = (y * y + add) % n;
        y = (y * y + add) % n;
        final g = (x - y).abs().gcd(n);
        if (g == BigInt.one) continue;
        if (g != n) return g;
        break;
      }
      break;
    }
    if (budget <= 0) break;
  }
  throw const CalcError('the factors are too large to find here');
}

Map<BigInt, int> factorPowers(BigInt n) {
  final out = <BigInt, int>{};
  for (final p in factorize(n)) {
    out[p] = (out[p] ?? 0) + 1;
  }
  return out;
}

String formatFactors(BigInt n) {
  if (n.abs() < _two) return '$n';
  final text = factorPowers(n)
      .entries
      .map((e) => e.value == 1 ? '${e.key}' : '${e.key}^${e.value}')
      .join(' × ');
  return n.isNegative ? '-1 × $text' : text;
}

List<BigInt> divisorsOf(BigInt n) {
  var out = [BigInt.one];
  factorPowers(n).forEach((p, k) {
    out = [
      for (var i = 0, power = BigInt.one; i <= k; i++, power *= p)
        for (final d in out) d * power
    ];
    if (out.length > 20000) throw const CalcError('too many divisors to list');
  });
  return out..sort();
}

BigInt totient(BigInt n) {
  if (n < BigInt.one) throw const CalcError('a positive integer is required');
  var out = n;
  for (final p in factorPowers(n).keys) {
    out = out ~/ p * (p - BigInt.one);
  }
  return out;
}

/// Primes up to [limit], ascending.
Iterable<int> primesUpTo(int limit) sync* {
  if (limit > 20000000) throw const CalcError('limit is too large (20000000)');
  if (limit < 2) return;
  yield 2;
  final size = (limit - 1) ~/ 2;
  final composite = Uint8List(size + 1);
  final root = math.sqrt(limit).floor();
  for (var i = 1; i <= size; i++) {
    if (composite[i] != 0) continue;
    final p = 2 * i + 1;
    yield p;
    if (p <= root) {
      for (var j = (p * p - 1) ~/ 2; j <= size; j += p) {
        composite[j] = 1;
      }
    }
  }
}

int nthPrime(int n) {
  if (n < 1 || n > 1000000) {
    throw const CalcError('the index must be 1 to 1000000');
  }
  final bound = n < 6
      ? 13
      : (n * (math.log(n) + math.log(math.log(n)))).ceil() + 1;
  return primesUpTo(bound).elementAt(n - 1);
}

BigInt fibonacciOf(int n) {
  if (n.abs() > 100000) throw const CalcError('index is too large (limit 100000)');
  // Fast doubling: (F(k), F(k+1)) from the top bit down.
  var a = BigInt.zero, b = BigInt.one;
  final m = n.abs();
  for (var bit = m.bitLength - 1; bit >= 0; bit--) {
    final c = a * (b * _two - a), d = a * a + b * b;
    if ((m >> bit).isOdd) {
      a = d;
      b = c + d;
    } else {
      a = c;
      b = d;
    }
  }
  return n < 0 && n.isEven ? -a : a;
}

/// n · (n − step) · (n − 2·step) ⋯
BigInt multifactorial(int n, int step) {
  if (n < 0) throw const CalcError('a non-negative integer is required');
  if (n > 5000) throw const CalcError('argument is too large (limit 5000)');
  var out = BigInt.one;
  for (var k = n; k > 1; k -= step) {
    out *= BigInt.from(k);
  }
  return out;
}

BigInt chooseBig(BigInt n, int k) {
  if (k < 0) return BigInt.zero;
  if (n >= BigInt.zero && BigInt.from(k) > n) return BigInt.zero;
  if (n >= BigInt.zero && n - BigInt.from(k) < BigInt.from(k)) {
    k = (n - BigInt.from(k)).toInt();
  }
  if (k > 20000) throw const CalcError('argument is too large (limit 20000)');
  var out = BigInt.one;
  for (var i = 0; i < k; i++) {
    out = out * (n - BigInt.from(i)) ~/ BigInt.from(i + 1);
  }
  return out;
}

BigInt fallingFactorial(BigInt n, int k) {
  if (k > 5000) throw const CalcError('argument is too large (limit 5000)');
  var out = BigInt.one;
  for (var i = 0; i < k; i++) {
    out *= n - BigInt.from(i);
  }
  return out;
}
