// Special functions against independent 30-digit mpmath values.
import 'dart:math' as math;

import 'package:crisp_math/engine/calc/calc_number.dart';
import 'package:crisp_math/engine/calc/special_functions.dart';
import 'package:flutter_test/flutter_test.dart';

import 'calc_special_references.dart';

double evaluateReference(String name, List<double> a) {
  switch (name) {
    case 'lgamma':
      return lgamma(a[0]);
    case 'gammaFn':
      return gammaFn(a[0]);
    case 'digamma':
      return digamma(a[0]);
    case 'gammaP':
      return gammaP(a[0], a[1]);
    case 'gammaQ':
      return gammaQ(a[0], a[1]);
    case 'upperGamma':
      return upperGamma(a[0], a[1]);
    case 'erf':
      return erf(a[0]);
    case 'erfc':
      return erfc(a[0]);
    case 'erfi':
      return erfi(a[0]);
    case 'erfinv':
      return erfinv(a[0]);
    case 'normalQuantile':
      return normalQuantile(a[0]);
    case 'betaI':
      return betaI(a[0], a[1], a[2]);
    case 'expIntegralEi':
      return expIntegralEi(a[0]);
    case 'sinIntegral':
      return sinIntegral(a[0]);
    case 'cosIntegral':
      return cosIntegral(a[0]);
    case 'sinhIntegral':
      return sinhIntegral(a[0]);
    case 'coshIntegral':
      return coshIntegral(a[0]);
    case 'fresnelC':
      return fresnel(a[0]).$1;
    case 'fresnelS':
      return fresnel(a[0]).$2;
    case 'besselJ':
      return besselJ(a[0], a[1]);
    case 'besselY':
      return besselY(a[0], a[1]);
    case 'airyAi':
      return airyAi(a[0]);
    case 'hurwitzZeta':
      return hurwitzZeta(a[0], a[1]);
    case 'zetaFn':
      return zetaFn(a[0]);
    case 'polylog':
      return polylog(a[0], Num.real(a[1])).re;
    case 'lambertW':
      return lambertW(a[0], a[1].toInt());
  }
  throw ArgumentError(name);
}

void main() {
  for (final (name, args, expected) in specialReferences) {
    test('$name$args', () {
      final actual = evaluateReference(name, args);
      // Values near a zero of the function are held to absolute accuracy.
      final scale = math.max(expected.abs(), 1e-3);
      final tolerance = expected.abs() < 1e-3 && expected.abs() > 1e-14
          ? expected.abs() * 1e-11
          : scale * 1e-12;
      expect(actual, closeTo(expected, tolerance));
    });
  }

  test('domain errors are reported, not returned as numbers', () {
    expect(() => gammaFn(-2), throwsA(isA<CalcError>()));
    expect(() => lambertW(-1), throwsA(isA<CalcError>()));
    expect(() => cosIntegral(-1), throwsA(isA<CalcError>()));
    expect(() => erfinv(1.5), throwsA(isA<CalcError>()));
  });
}
