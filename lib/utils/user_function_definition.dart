// Reads the definition of a function as it is written: `f(x) = x^2 + 1`,
// `dist(a, b) = sqrt(a^2 + b^2)`.

import '../engine/app_state.dart' show UserFunction;
import 'expression_preprocessing_utils.dart';
import 'latex_conversion_utils.dart';

final _definition = RegExp(
    r'^([a-zA-Z][a-zA-Z0-9]*)\s*\(\s*([a-zA-Z][a-zA-Z0-9]*(?:\s*,\s*[a-zA-Z][a-zA-Z0-9]*)*)\s*\)\s*=(?!=)\s*(.+)$');

enum DefinitionProblem {
  /// Not of the form `name(parameters) = body`.
  form,

  /// The name has a meaning already: `sin`, `gcd`, `Y1`.
  reserved,
}

/// The function that [text] defines, or why it defines none.
({UserFunction? function, DefinitionProblem? problem, String name})
    readUserFunction(String text) {
  final match = _definition.firstMatch(text.trim());
  if (match == null) {
    return (function: null, problem: DefinitionProblem.form, name: '');
  }
  final name = match[1]!.toLowerCase();
  if (ExpressionPreprocessingUtils.isReservedName(name) ||
      RegExp(r'^[FY]\d+$').hasMatch(match[1]!)) {
    return (
      function: null,
      problem: DefinitionProblem.reserved,
      name: match[1]!
    );
  }
  final params = [for (final p in match[2]!.split(',')) p.trim()];
  // Which `x` would `f(x, x)` mean?
  if (params.toSet().length != params.length) {
    return (function: null, problem: DefinitionProblem.form, name: name);
  }
  return (
    function: UserFunction(
        name: name,
        params: params,
        body: LatexConversionUtils.fromLatex(match[3]!.trim())),
    problem: null,
    name: name
  );
}
