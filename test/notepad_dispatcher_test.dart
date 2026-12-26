import 'package:crisp_math/engine/inequality_solver.dart';
import 'package:crisp_math/services/notepad_dispatcher.dart';
import 'package:crisp_math/services/engine_op.dart';
import 'package:crisp_math/utils/input_notation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('batch scheduling avoids a second dispatcher timer', () async {
    final dispatcher = NotepadDispatcher(
        yieldLocalWork: false,
        formatNumber: (value) => value,
        evaluateExpression: (_) async => throw StateError('unexpected worker'));
    var yielded = false;
    final timer = Future<void>.delayed(Duration.zero, () => yielded = true);
    expect(await dispatcher.evaluate('(3) + 1'), '4');
    expect(yielded, isFalse);
    await timer;
    expect(yielded, isTrue);
  });
  test('a derivative is put into a point as the engine wrote it', () async {
    final ops = <EngineOp>[];
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => 'formatted:$value',
        evaluateExpression: (_) async => throw StateError('unexpected worker'),
        runOperation: (op) async {
          ops.add(op);
          return op.kind == 'differentiate' ? '3*x^2' : '12';
        });
    expect(await dispatcher.evaluate('subst(diff(x^3, x), x, 2)'),
        'formatted:12');
    // `3x²` is for the page and no engine reads it.
    expect(ops.last.arg1, isNot(contains('²')));
    expect(ops.last.arg1, contains('(2)'));
  });
  test('a derivative at a point is a number without computer algebra', () async {
    final asked = <String>[];
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => value,
        evaluateExpression: (e) async {
          asked.add(e);
          return '12';
        },
        runOperation: (op) async => op.kind == 'differentiate'
            ? '3*x^2'
            : 'Error: simplify requires native library');
    expect(await dispatcher.evaluate('subst(diff(x^3, x), x, 2)'), '12');
    expect(asked.single, contains('(2)'));
    // With a letter left there is no number.
    expect(await dispatcher.evaluate('subst(diff(x^3, x), x, a)'),
        startsWith('Error'));
    expect(asked, hasLength(1));
  });
  test('a question with limits is no inequality', () {
    for (final s in ['solvewithin(x^2 = 2, x > 0)', 'maxpoint(x^2, x < 3)']) {
      expect(InequalitySolver.isOpen(s), isFalse, reason: s);
    }
    expect(InequalitySolver.isOpen('x^2 > 2'), isTrue);
    // Was put into itself, although the reference shows it like this.
    const call = 'solvewithin(sin(x) = 1/2, 0 <= x <= 2pi)';
    expect(readNotation(call), call);
    expect(readNotation('x^2 = 4, x > 0'), 'solvewithin(x^2 = 4, x > 0)');
  });
  test('calendar literals and differences retain priority over integer sums',
      () async {
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => 'formatted:$value',
        evaluateExpression: (_) async => throw StateError('unexpected worker'));
    expect(await dispatcher.evaluate('2026-10-01'), 'Thursday, 1 October 2026');
    expect(await dispatcher.evaluate('2026-10-01 - 2026-09-30'), '1 days');
    expect(await dispatcher.evaluate('2026-10-01 + 2 days'), '2026-10-03');
    expect(await dispatcher.evaluate('2026 - 10 - 1'), 'formatted:2015');
  });
  test('bounded integer sums are exact, formatted and yield between rows',
      () async {
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => 'formatted:$value',
        evaluateExpression: (_) async => throw StateError('unexpected worker'));
    var yielded = false;
    Future<void>.delayed(Duration.zero, () => yielded = true);
    expect(await dispatcher.evaluate('2147483647 + (2147483647 - 1)'),
        'formatted:4294967293');
    expect(yielded, isTrue);
    expect(await dispatcher.evaluate('-(7 + 5) + 2'), 'formatted:-10');
    expect(await dispatcher.evaluate('(2)+(-3)'), 'formatted:-1');
  });

  test('conditional calendar branches retain date handling', () async {
    final conditions = <String>[];
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => 'formatted:$value',
        evaluateExpression: (condition) async {
          conditions.add(condition);
          return 'true';
        });
    expect(await dispatcher.evaluate('if(true, 2026-10-01, 2026-09-30)'),
        'Thursday, 1 October 2026');
    expect(conditions, hasLength(1));
  });

  test('conditional calendar arithmetic preserves selected branch spacing',
      () async {
    final conditions = <String>[];
    var verdict = 'true';
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => value,
        evaluateExpression: (condition) async {
          conditions.add(condition);
          return verdict;
        });
    expect(
        await dispatcher
            .evaluate('if (2 > 1, 2026-10-01 + 2 days, 2026-10-01 - 2 days)'),
        '2026-10-03');
    verdict = 'false';
    expect(
        await dispatcher
            .evaluate('if(true, 2026-10-01, 2026-10-01 - 2026-09-30)'),
        '1 days');
    expect(conditions, hasLength(2));
  });

  test('conditional math normalization applies only to the selected branch',
      () async {
    final conditions = <String>[];
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => value,
        evaluateExpression: (source) async {
          conditions.add(source);
          return source == 'true' || source.startsWith('Gt(') ? 'true' : '3';
        });
    expect(
        await dispatcher
            .evaluate(r'if(\frac{4}{2} > 1, 2026-10-01 + 2 days, invalid())'),
        '2026-10-03');
    expect(conditions, hasLength(1));
    expect(conditions.single, contains('Gt('));
    expect(conditions.single, isNot(contains(r'\frac')));
    expect(await dispatcher.evaluate(r'if(true, \frac{6}{2}, invalid())'), '3');
    expect(conditions, hasLength(3));
    expect(conditions.last, contains('6'));
    expect(conditions.last, isNot(contains(r'\frac')));
  });

  test('fractions, implicit products and unsafe sums retain engine routing',
      () async {
    final routed = <String>[];
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => value,
        evaluateExpression: (source) async {
          routed.add(source);
          return '123456';
        });
    for (final source in [
      '2147483648+1',
      '9007199254740993+1',
      '1/3',
      '1.5+2',
      '2^3',
      '2(3)',
      '(2)(3)',
      '(2)3',
      'sin(2)',
      '1+',
      List.filled(41, '1').join('+'),
    ]) {
      expect(await dispatcher.evaluate(source), '123456', reason: source);
    }
    // Gluing these together, 12+3, would be a silent mistake.
    expect(await dispatcher.evaluate('1 2+3'),
        'Error: no operator between 1 and 2');
    expect(routed, hasLength(11));
  });
  test(
      'exact literals and precision calls bypass the worker and retain formatting',
      () async {
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => 'formatted:$value',
        evaluateExpression: (_) async => throw StateError('unexpected worker'),
        runOperation: (_) async => throw StateError('unexpected CAS'));
    expect(await dispatcher.evaluate('90071992547409931234567890'),
        'formatted:90071992547409931234567890');
    expect(await dispatcher.evaluate('pi(30)'), startsWith('formatted:3.14'));
  });
  test(
      'CAS routing preserves nested arguments, equation rewriting and formatting',
      () async {
    final operations = <EngineOp>[];
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => 'formatted:$value',
        evaluateExpression: (_) async =>
            throw StateError('unexpected generic dispatch'),
        runOperation: (operation) async {
          operations.add(operation);
          return 'result';
        });
    expect(await dispatcher.evaluate('integrate(sin(x), x, 0, pi)'),
        'formatted:result');
    expect(operations.last.kind, 'integrate');
    expect(operations.last.arg1, 'sin(x)');
    expect([operations.last.arg2, operations.last.arg3, operations.last.arg4],
        ['x', '0', 'pi']);
    await dispatcher.evaluate('solve(x^2 = 4, x)');
    expect(operations.last.kind, 'solve');
    expect(operations.last.arg1, contains('4'));
    expect(operations.last.arg1, isNot(contains('=')));
    expect(operations.last.arg2, 'x');
  });
  test(
      'worker errors and cancellation remain errors; negative values format correctly',
      () async {
    var result = '- 5';
    final dispatcher = NotepadDispatcher(
        formatNumber: (value) => 'formatted:$value',
        evaluateExpression: (_) async {
          if (result == 'cancel') throw const EngineCancelled();
          return result;
        });
    expect(await dispatcher.evaluate('x+1'), 'formatted:-5');
    result = 'Error: unavailable';
    expect(await dispatcher.evaluate('x+1'), result);
    result = 'cancel';
    expect(await dispatcher.evaluate('x+1'), 'Error: cancelled');
  });
}
