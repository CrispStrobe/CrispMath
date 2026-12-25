import 'package:crisp_math/controllers/latex_controller.dart';
import 'package:crisp_math/utils/keypad_insertion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a function key of the graph brings its brackets', () {
    for (final (key, typed) in [
      ('sin', 'sin(x)'),
      ('sqrt', 'sqrt(x)'),
      ('erf', 'erf(x)'),
      ('floor', 'floor(x)'),
      // Stands between two inputs.
      ('and', ' and x'),
      ('+', '+x'),
    ]) {
      final controller = LatexController()..plainText = true;
      insertKeypadKey(controller, key);
      controller.insert('x');
      expect(controller.text, typed, reason: key);
      controller.dispose();
    }
  });
}
