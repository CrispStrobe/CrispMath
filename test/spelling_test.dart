import 'package:crisp_math/utils/spelling.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('what was probably meant', () {
    const functions = {
      'sqt(9)': 'sqrt(9)', 'sqrtt(9)': 'sqrt(9)', 'sine(30)': 'sin(30)', //
      'cosinus(0)': 'cos(0)', 'facotrial(5)': 'factorial(5)',
      'integrat(x^2, x)': 'integrate(x^2, x)', 'medain(3,5,8)': 'median(3,5,8)',
      'solv(x^2=4, x)': 'solve(x^2=4, x)', 'aks(-3)': 'abs(-3)', 'foo(3)': null,
      'zz(1)': null, 'population(3)': null, 'halfe(2)': 'half(2)',
    };
    functions.forEach((typed, meant) {
      final name = typed.split('(').first;
      expect(correctedInput(typed, 'Error: unknown function $name', own: ['half']),
          meant,
          reason: typed);
    });
    const words = {
      ('5 kilomters to miles', 'kilomters'): '5 kilometers to miles',
      ('10 dolars in euro', 'dolars'): '10 dollars in euro',
      ('averge of 3 and 5', 'averge'): 'average of 3 and 5',
      ('3 inchs in cm', 'inchs'): '3 inch in cm',
      ('hello wrld', 'hello, wrld'): null,
      ('population of france', 'population, france'): null,
    };
    words.forEach((typed, meant) => expect(
        correctedInput(typed.$1, 'Error: unknown words: ${typed.$2}'), meant,
        reason: typed.$1));
    expect(correctedInput('1/0', 'Error: division by zero'), isNull);
  });
}
