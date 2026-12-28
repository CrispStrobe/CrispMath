import 'package:crisp_math/utils/pasted_rows.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every line is a row', () {
    expect(rowsOf('a = 5\nb = 6\n\na + b'), ['a = 5', 'b = 6', '', 'a + b']);
    expect(rowsOf('a = 5\r\nb = 6\r\n'), ['a = 5', 'b = 6']);
    expect(rowsOf('• 2 + 3  \n  • 4'), ['2 + 3', '4']);
  });

  test('Enter of a keyboard on the screen starts an empty row', () {
    expect(rowsOf('2 + 3\n'), ['2 + 3', '']);
    expect(rowsOf('\n'), ['', '']);
  });

  test('a matrix over several lines stays together', () {
    expect(rowsOf('m = [[1, 2],\n     [3, 4]]\ndet(m)'),
        ['m = [[1, 2], [3, 4]]', 'det(m)']);
    // A bracket that never closes does not swallow the rest.
    expect(rowsOf('first (see\n2 + 3'), ['first (see', '2 + 3']);
  });

  test('two cells of a spreadsheet are a label and its value', () {
    expect(rowsOf('Rent\t950 €\nFood\t1,300.50\nx\ty'),
        ['Rent: 950 €', 'Food: 1,300.50', 'x\ty']);
  });

  test('what stays in one row', () {
    expect(rowsOf('2 + 3'), isNull);
    expect(rowsOf('fzn:\nvar 1..3: x;\nsolve satisfy;'), isNull);
    expect(rowsOf('a\nb\nc', before: 'a\nb'), isNull);
  });

  test('one line for a field that has no more', () {
    expect(asOneLine('12\n15\n20.5\n'), '12 + 15 + 20.5');
    expect(asOneLine('12 €\n-3 €'), '12 € - 3 €');
    expect(asOneLine('rent = 950\nrent * 12'), 'rent = 950; rent * 12');
    expect(asOneLine('integral of\nx^2'), 'integral of x^2');
    expect(asOneLine('2 + 3'), '2 + 3');
  });
}
