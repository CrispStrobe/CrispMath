// lib/utils/keypad_insertion.dart
//
// What a key of the calculator keypad does to a function being edited.

import '../controllers/latex_controller.dart';

/// Inserted with the cursor between the brackets.
const _templates = {
  'sqrt': r'\sqrt{}',
  'sin': r'\sin()',
  'cos': r'\cos()',
  'tan': r'\tan()',
  'ln': r'\ln()',
  'log': r'\log()',
  'abs': r'abs()',
  'asin': r'\arcsin()',
  'acos': r'\arccos()',
  'atan': r'\arctan()',
  'sinh': r'\sinh()',
  'cosh': r'\cosh()',
  'tanh': r'\tanh()',
  '^': r'^{}',
  '_': r'_{}',
};

const _symbols = {
  'π': r'\pi',
  'e': 'E',
  'γ': 'EulerGamma',
  '∞': r'\infty',
};

/// Applies key [value] to [controller]. `EXE` is up to the caller.
void insertKeypadKey(LatexController controller, String value) {
  switch (value) {
    case 'C':
      controller.clear();
    case '⌫':
      controller.backspace();
    case '◀':
      controller.moveCursor(-1);
    case '▶':
      controller.moveCursor(1);
    case '/' || 'frac':
      controller.insert(r'\frac{}{}', cursorOffsetFromEnd: -3);
    default:
      final template = _templates[value];
      if (template != null) {
        controller.insert(template, cursorOffsetFromEnd: -1);
      } else {
        controller.insert(_symbols[value] ?? value);
      }
  }
}
