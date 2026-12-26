import 'dart:io';

import 'package:crypto/crypto.dart';

import '../services/ocr_library_path.dart';
import 'ocr_model_catalog.dart';

// Opt-in Linux development package only. The shipping lock stays at 0.17.15.
// The paired build checks out this binding revision before setting the define.
// Do not accept a path, digest or model list from runtime environment variables.
const _bindingRevision = 'fc3e467152e7d69ac827480e7731e3ecb1aa16dc';
const _linuxLibraries = {
  'libcrispembed.so':
      '28cc8fee150fc203a514bb91f265b5047c8094f8c2e5da8a598c0a1aa492e67b',
  'libcrispembed.so.0':
      '28cc8fee150fc203a514bb91f265b5047c8094f8c2e5da8a598c0a1aa492e67b',
  'libggml-base.so.1':
      '0fd68dc8054ce91999b5a9f6b7af160debb311b5af6994aa2163f7c401c343cd',
  'libggml-cpu.so.1':
      '247f91200deb7b2d2e2df0083a5f87b9d754780422165cd7f1a4b9f47861fb00',
  'libggml.so.1':
      '17f2655d6b44df6ee962ac106280813f8d5eb7eb70011e37b96e4020bce34188',
};
const _linuxAliases = {
  'lector-2b-v1-q4_k',
  'lector-2b-v1-q8_0',
  'lector-2b-v1-f16',
  'lector-4b-v2-q4_k',
  'lector-4b-v2-q8_0',
  'lector-4b-v2-f16',
};

bool lectorGatesOpen(OcrModelVariant model, Map<String, String> env) =>
    OcrModelCatalog.lector.contains(model) &&
    env['CRISPEMBED_QWEN35_OCR'] == '1' &&
    env['CRISPEMBED_LECTOR_OCR'] == '1' &&
    (model.id.endsWith('-f16') || env['CRISPEMBED_QWEN35_QUANT'] == '1');

Future<List<OcrModelVariant>> availableLectorModels(
    {String? executable}) async {
  if (!Platform.isLinux ||
      const String.fromEnvironment('CRISPMATH_LECTOR_BINDING') !=
          _bindingRevision) {
    return const [];
  }
  final candidates = OcrModelCatalog.lector.where((model) =>
      _linuxAliases.contains(model.id) &&
      lectorGatesOpen(model, Platform.environment));
  if (candidates.isEmpty) return const [];
  final library = findBundledOcrLibrary(executable: executable);
  if (library == null) return const [];
  final directory = File(library).parent;
  try {
    for (final entry in _linuxLibraries.entries) {
      final file = File('${directory.path}/${entry.key}');
      if ((await sha256.bind(file.openRead()).first).toString() !=
          entry.value) {
        return const [];
      }
    }
    return candidates.toList();
  } on FileSystemException {
    return const [];
  }
}

/// Stream large files and reject partial, corrupt and wrong-precision models.
Future<bool> matchesOcrPin(File file, OcrModelVariant model) async {
  if (model.sha256 == null) return !model.id.startsWith('lector-');
  try {
    if (await file.length() != model.sizeBytes) return false;
    return (await sha256.bind(file.openRead()).first).toString() ==
        model.sha256;
  } on FileSystemException {
    return false;
  }
}
