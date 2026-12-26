import 'dart:io';

import 'package:crypto/crypto.dart';

import '../services/ocr_library_path.dart';
import 'ocr_model_catalog.dart';

/// Add a desktop library digest only after qualifying its matching Dart
/// binding and each listed alias through the packaged provider offline.
/// The current 0.17.15 lock cannot execute stage 27.
const _qualifiedLibraries = <String, Set<String>>{};

bool lectorGatesOpen(OcrModelVariant model, Map<String, String> env) =>
    OcrModelCatalog.lector.contains(model) &&
    env['CRISPEMBED_QWEN35_OCR'] == '1' &&
    env['CRISPEMBED_LECTOR_OCR'] == '1' &&
    (model.id.endsWith('-f16') || env['CRISPEMBED_QWEN35_QUANT'] == '1');

Future<List<OcrModelVariant>> availableLectorModels() async {
  final path = bundledOcrLibraryPath;
  if (path == null || _qualifiedLibraries.isEmpty) return const [];
  final candidates = OcrModelCatalog.lector
      .where((m) => lectorGatesOpen(m, Platform.environment));
  if (candidates.isEmpty) return const [];
  try {
    final digest = await sha256.bind(File(path).openRead()).first;
    final aliases = _qualifiedLibraries[digest.toString()];
    if (aliases == null) return const [];
    return candidates.where((m) => aliases.contains(m.id)).toList();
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
