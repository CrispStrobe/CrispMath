import 'package:crisp_math/utils/number_list.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void reads(String text, List<double> values,
      {List<String> skipped = const [], bool comma = false}) {
    final read = parseNumberList(text, decimalComma: comma);
    expect(read.values, values, reason: text);
    expect(read.skipped, skipped, reason: text);
  }

  test('commas, spaces, tabs, lines and semicolons separate numbers', () {
    reads('1, 2,3', [1, 2, 3]);
    reads('1 2\t3\n4', [1, 2, 3, 4]);
    reads('1; 2;3', [1, 2, 3]);
    reads('1, 2; 3, 4', [1, 2, 3, 4]);
    reads('0.125,0.25', [.125, .25]);
    reads('-2,-1,0', [-2, -1, 0]);
    reads('1,2,3;4', [1, 2, 3, 4]);
    reads('  ', []);
  });

  test('a comma belongs to the number where something else separates', () {
    reads('1,5; 2,5; 3', [1.5, 2.5, 3]);
    reads('1,5\n2,5', [1, 5, 2, 5]);
    reads('1,5\n2,5', [1.5, 2.5], comma: true);
    reads('10,20', [10, 20], comma: true);
    reads('1, 2, 3', [1, 2, 3], comma: true);
  });

  test('brackets and the typographic minus are read', () {
    reads('[1, −2, (3)]', [1, -2, 3]);
  });

  test('what is not a number is reported', () {
    reads('1, two, 3, 4..5', [1, 3], skipped: ['two', '4..5']);
  });

  test('one number', () {
    expect(parseNumber('0,05'), .05);
    expect(parseNumber(' 0.05 '), .05);
    expect(parseNumber('−3'), -3);
    expect(parseNumber('1,234.5'), 1234.5);
    expect(parseNumber('1,234'), isNull, reason: 'thousand or decimals');
    expect(parseNumber('abc'), isNull);
    expect(parseNumber(''), isNull);
  });

  test('two spreadsheet columns', () {
    expect(splitColumns('x\ty\n1\t2,5\n3\t4\n'), (x: '1, 3', y: '2.5, 4'));
    expect(splitColumns('1\t2\r\n3\t4'), (x: '1, 3', y: '2, 4'));
    expect(splitColumns('1\t2\t3\n4\t5\t6'), isNull);
    expect(splitColumns('1, 2\n3, 4'), isNull);
    expect(splitColumns('1\tx\n2\ty'), isNull);
  });
}
