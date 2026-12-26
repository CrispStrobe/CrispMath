// Run explicitly per alias against an installed candidate package.
// Missing pins, environment gates or a failed native decode must fail the test.
import 'dart:io';

import 'package:crisp_math/engine/lector_runtime.dart';
import 'package:crisp_math/engine/ocr_model_catalog.dart';
import 'package:crisp_math/engine/ocr_providers_init.dart';
import 'package:crisp_math/services/ocr_library_path.dart';
import 'package:crispembed/crispembed.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('packaged desktop library transcribes the pinned Latin page', () async {
    final env = Platform.environment;
    final model = OcrModelCatalog.lector
        .singleWhere((m) => m.id == env['CRISPMATH_LECTOR_ALIAS']);
    expect(lectorGatesOpen(model, env), isTrue);
    expect(env['CRISPEMBED_OFFLINE'], '1');
    final app = File(env['CRISPMATH_OCR_APP_EXECUTABLE']!).absolute;
    expect(app.existsSync(), isTrue);
    final library = findBundledOcrLibrary(executable: app.path)!;
    final digest = await sha256.bind(File(library).openRead()).first;
    expect(digest.toString(), env['CRISPMATH_OCR_LIBRARY_SHA256']);
    final modelFile = File(env['CRISPMATH_OCR_MODEL']!);
    expect(await matchesOcrPin(modelFile, model), isTrue);
    final image = File(env['CRISPMATH_LECTOR_PAGE']!);
    expect(sha256.convert(await image.readAsBytes()).toString(),
        '4c0650cbbe11607f531412004af5315c19d4b908200b29326b0ea88d048c5a6d');
    final pipeline = CrispOcrOrchestrator.fromStages(
        [lectorPageStage(modelFile.path)],
        nThreads: 2, libPath: library);
    try {
      final result = pipeline.run(image.path);
      expect(result.nRegions, greaterThan(0));
      expect(result.text.trim(), 'In principio erat Verbum.');
    } finally {
      pipeline.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 30)));
}
