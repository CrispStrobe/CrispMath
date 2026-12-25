// The web workers and the command line are compiled without Flutter. One
// import of it, however far away, breaks the release build.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The way from [entry] to an import of Flutter, or null.
List<String>? wayToFlutter(String entry) {
  final from = <String, String?>{entry: null};
  final queue = [entry];
  final directive = RegExp(
      r'''^(?:import|export|part)\s+(?!of\b)['"]([^'"]+)['"]([^;]*);''',
      multiLine: true);
  while (queue.isNotEmpty) {
    final file = queue.removeAt(0);
    for (final m in directive.allMatches(File(file).readAsStringSync())) {
      // Of a conditional import, all but the variant for Flutter itself.
      final variants = RegExp(r'''if\s*\(([^)]*)\)\s*['"]([^'"]+)['"]''')
          .allMatches(m[2]!)
          .where((v) => v[1]!.trim() != 'dart.library.ui');
      for (final uri in [m[1]!, for (final v in variants) v[2]!]) {
        if (uri.startsWith('package:flutter/') || uri.startsWith('dart:ui')) {
          final way = [uri];
          for (String? at = file; at != null; at = from[at]) {
            way.insert(0, at);
          }
          return way;
        }
        if (uri.startsWith('dart:') ||
            uri.startsWith('package:') && !uri.startsWith('package:crisp_math/')) {
          continue;
        }
        final path = uri.startsWith('package:')
            ? uri.replaceFirst('package:crisp_math/', 'lib/')
            : File(file).parent.uri.resolve(uri).toFilePath();
        if (!from.containsKey(path) && File(path).existsSync()) {
          from[path] = file;
          queue.add(path);
        }
      }
    }
  }
  return null;
}

void main() {
  for (final entry in [
    'lib/services/math_worker_entry.dart',
    'lib/diagnostics/workflow_tasks_worker.dart',
    'tool/crispmath_cli.dart',
    'tool/benchmark_notepad.dart',
    'tool/benchmark_graph_sampling.dart',
  ]) {
    test('$entry does not need Flutter', () {
      expect(File(entry).existsSync(), isTrue);
      expect(wayToFlutter(entry), isNull);
    });
  }

  test('the way is found where there is one', () {
    expect(wayToFlutter('lib/main.dart'), isNotNull);
  });
}
