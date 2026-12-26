import 'dart:io';

import 'package:crisp_math/engine/lector_runtime.dart';
import 'package:crisp_math/engine/ocr_model_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Lector page aliases are immutable and manual only', () async {
    const models = OcrModelCatalog.lector;
    expect(
        models.map((m) => m.id),
        unorderedEquals([
          for (final p in ['lector-2b-v1', 'lector-4b-v2'])
            for (final q in ['f16', 'q8_0', 'q4_k']) '$p-$q',
        ]));
    expect(models.map((m) => m.sha256).toSet(), hasLength(6));
    for (final m in models) {
      expect(m.filename, '${m.id}.gguf');
      expect(m.url, endsWith('/${m.filename}'));
      expect(m.url, matches(RegExp(r'/resolve/[0-9a-f]{40}/')));
      expect(m.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
      expect(m.sizeBytes, greaterThan(1000000000));
      expect(m.license, 'Apache-2.0');
      expect(m.autoSelectable, isFalse);
      expect(OcrModelCatalog.all, isNot(contains(m)));
      const base = {'CRISPEMBED_QWEN35_OCR': '1', 'CRISPEMBED_LECTOR_OCR': '1'};
      expect(lectorGatesOpen(m, const {}), isFalse);
      expect(lectorGatesOpen(m, base), m.id.endsWith('-f16'));
      expect(lectorGatesOpen(m, {...base, 'CRISPEMBED_QWEN35_QUANT': '1'}),
          isTrue);
    }
    expect(await availableLectorModels(), isEmpty);
    expect(await OcrModelManager.download(models.first), isNull);
  });

  test('an unqualified desktop bundle never exposes Lector', () async {
    final dir = await Directory.systemTemp.createTemp('lector_bundle_');
    addTearDown(() => dir.delete(recursive: true));
    final app = '${dir.path}/crisp_math';
    expect(await availableLectorModels(executable: app), isEmpty);
    final library = File('${dir.path}/lib/libcrispembed.so');
    await library.create(recursive: true);
    await library.writeAsString('wrong bytes');
    expect(await availableLectorModels(executable: app), isEmpty);
  });

  test('rejects both partial and same-size corrupt files', () async {
    const model = OcrModelVariant(
      id: 'test',
      name: 'test',
      filename: 'test.gguf',
      url: 'https://example.org/test.gguf',
      sizeBytes: 3,
      sha256:
          'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      description: 'test',
    );
    final dir = await Directory.systemTemp.createTemp('lector_test_');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/test.gguf');
    for (final value in ['ab', 'abd', 'abc']) {
      await file.writeAsString(value);
      expect(await matchesOcrPin(file, model), value == 'abc');
    }
  });
}
