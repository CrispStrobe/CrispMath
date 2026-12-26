// lib/engine/ocr_providers_init.dart
//
// Registers available OCR providers at app startup.
// Called from main.dart after platform init.

import 'dart:io';
import 'dart:typed_data';

import 'package:crispembed/crispembed.dart'
    show
        CrispEmbedOcr,
        CrispGraniteVision,
        CrispLayout,
        CrispLightOnOcr,
        CrispOcrOrchestrator,
        CrispOcrPipeline,
        CrispOcrStageSpec,
        LayoutRegion;

import 'lector_runtime.dart';
import 'model_license_consent.dart';
import 'ocr_cloud_llm.dart';
import 'ocr_provider.dart';
import '../services/ocr_service.dart';
import '../services/native_env.dart';
import '../services/ocr_library_path.dart';
import 'ocr_model_manager.dart';

/// Adaptive thread count based on available cores.
final int _ocrThreads = (Platform.numberOfProcessors ~/ 2).clamp(1, 8);

/// Shared grayscale conversion for all on-device OCR providers.
Float32List toGrayscaleForIsolate(Uint8List imageBytes, int width, int height) {
  final channels = imageBytes.length ~/ (width * height);
  final gray = Float32List(width * height);
  for (var i = 0; i < width * height; i++) {
    if (channels == 1) {
      gray[i] = imageBytes[i] / 255.0;
    } else if (channels >= 3) {
      final base = i * channels;
      gray[i] = (0.299 * imageBytes[base] +
              0.587 * imageBytes[base + 1] +
              0.114 * imageBytes[base + 2]) /
          255.0;
    }
  }
  return gray;
}

/// Generic interface for any CrispEmbed OCR model that has
/// recognizeGray(Float32List, int, int) → String? and dispose().
abstract class OcrBackendBase {
  String? recognizeGray(Float32List pixels, int width, int height);
  void dispose();
}

/// Wraps CrispEmbedOcr (printed math — pix2tex / TrOCR).
class Pix2TexBackend implements OcrBackendBase {
  late final CrispEmbedOcr _ocr;
  Pix2TexBackend(String path) {
    _ocr = CrispEmbedOcr(path,
        nThreads: _ocrThreads, libPath: bundledOcrLibraryPath);
  }
  @override
  String? recognizeGray(Float32List p, int w, int h) =>
      _ocr.recognizeGray(p, w, h);
  @override
  void dispose() => _ocr.dispose();
}

/// Wraps CrispEmbedOcr for handwritten math models (HMER/BTTR).
/// The C++ layer auto-detects model architecture from the GGUF file.
class HandwrittenBackend implements OcrBackendBase {
  late final CrispEmbedOcr _ocr;
  HandwrittenBackend(String path) {
    _ocr = CrispEmbedOcr(path,
        nThreads: _ocrThreads, libPath: bundledOcrLibraryPath);
  }
  @override
  String? recognizeGray(Float32List p, int w, int h) =>
      _ocr.recognizeGray(p, w, h);
  @override
  void dispose() => _ocr.dispose();
}

/// On-device OCR provider backed by CrispEmbed. Works for all model types
/// (pix2tex, HMER, BTTR). The persistent worker auto-detects the GGUF model.
class _CrispEmbedProvider implements OcrProvider, HandwritingOcrProvider {
  final String _modelPath;
  final String _name;

  @override
  final bool supportsHandwriting;
  @override
  String? get licenseToAccept =>
      null; // native models are gated when downloaded
  _CrispEmbedProvider(this._modelPath, this._name,
      {this.supportsHandwriting = false});

  @override
  String get name => _name;

  @override
  bool get isAvailable => true;

  @override
  bool get requiresNetwork => false;

  @override
  bool get requiresApiKey => false;

  @override
  Future<OcrResult?> recognize(Uint8List imageBytes, int width, int height,
      {void Function(int, int, double, double, double, double)?
          onProgress}) async {
    try {
      final op = OcrOp('math_gray', _modelPath, imageBytes, width, height);
      final latex = await OcrService.recognizeAsync(op);
      if (latex == null || latex.isEmpty) return null;

      // All models output LaTeX — convert to engine syntax.
      // latexToEngineSyntax handles BPE markers, spaced braces, nested fracs.
      final engineSyntax = latexToEngineSyntax(latex);

      return OcrResult(
        text: engineSyntax,
        rawOutput: latex.replaceAll('\u0120', ' ').trim(),
        providerName: name,
      );
    } catch (e) {
      return null;
    }
  }
}

/// On-device VLM provider that sends color images directly (no grayscale
/// conversion). VLMs benefit from color cues in diagrams, tables, etc.
class _CrispEmbedVlmProvider implements OcrProvider {
  final String _modelPath;
  final String _name;

  /// Restrictive license of the weights; null for permissive models.
  final ModelLicenseTerms? _terms;

  _CrispEmbedVlmProvider(this._modelPath, this._name,
      {ModelLicenseTerms? terms})
      : _terms = terms;

  @override
  String get name => _name;

  /// Unavailable once consent to a restrictive license is withdrawn.
  @override
  bool get isAvailable => ModelLicenseConsent.allows(_terms);

  @override
  bool get requiresNetwork => false;

  @override
  bool get requiresApiKey => false;

  @override
  Future<OcrResult?> recognize(Uint8List imageBytes, int width, int height,
      {void Function(int, int, double, double, double, double)?
          onProgress}) async {
    // Fail closed: never run restricted weights without recorded consent.
    final terms = _terms;
    if (terms != null) {
      if (!ModelLicenseConsent.allows(terms)) return null;
      ModelLicenseConsent.applyRuntimeGate(terms);
    }
    try {
      final op = OcrOp('vlm_raw', _modelPath, imageBytes, width, height);
      final latex = await OcrService.recognizeAsync(op);
      if (latex == null || latex.isEmpty) return null;

      final engineSyntax = latexToEngineSyntax(latex);
      return OcrResult(
        text: engineSyntax,
        rawOutput: latex.replaceAll('\u0120', ' ').trim(),
        providerName: name,
      );
    } catch (e) {
      return null;
    }
  }
}

/// On-device Granite Vision provider (SigLIP ViT + Granite-3.1-2B).
/// Color images, no grayscale conversion.
class _GraniteVisionProvider implements OcrProvider {
  final String _modelPath;
  final String _name;
  CrispGraniteVision? _model;

  _GraniteVisionProvider(this._modelPath, this._name);

  @override
  String get name => _name;
  @override
  bool get isAvailable => true;
  @override
  bool get requiresNetwork => false;
  @override
  bool get requiresApiKey => false;

  @override
  Future<OcrResult?> recognize(Uint8List imageBytes, int width, int height,
      {void Function(int, int, double, double, double, double)?
          onProgress}) async {
    try {
      _model ??= _tryInit();
      if (_model == null) return null;

      final channels = imageBytes.length ~/ (width * height);
      final text =
          _model!.recognize(imageBytes, width, height, channels: channels);
      if (text.isEmpty) return null;

      final engineSyntax = latexToEngineSyntax(text);
      return OcrResult(
        text: engineSyntax,
        rawOutput: text.trim(),
        providerName: name,
      );
    } catch (e) {
      return null;
    }
  }

  CrispGraniteVision? _tryInit() {
    try {
      return CrispGraniteVision(_modelPath,
          nThreads: _ocrThreads, libPath: bundledOcrLibraryPath);
    } catch (e) {
      return null;
    }
  }
}

/// On-device LightOnOCR provider (Pixtral ViT + Qwen3 decoder).
/// Color images, no grayscale conversion.
class _LightOnOcrProvider implements OcrProvider {
  final String _modelPath;
  final String _name;
  CrispLightOnOcr? _model;

  _LightOnOcrProvider(this._modelPath, this._name);

  @override
  String get name => _name;
  @override
  bool get isAvailable => true;
  @override
  bool get requiresNetwork => false;
  @override
  bool get requiresApiKey => false;

  @override
  Future<OcrResult?> recognize(Uint8List imageBytes, int width, int height,
      {void Function(int, int, double, double, double, double)?
          onProgress}) async {
    try {
      _model ??= _tryInit();
      if (_model == null) return null;

      final channels = imageBytes.length ~/ (width * height);
      final text =
          _model!.recognize(imageBytes, width, height, channels: channels);
      if (text.isEmpty) return null;

      final engineSyntax = latexToEngineSyntax(text);
      return OcrResult(
        text: engineSyntax,
        rawOutput: text.trim(),
        providerName: name,
      );
    } catch (e) {
      return null;
    }
  }

  CrispLightOnOcr? _tryInit() {
    try {
      return CrispLightOnOcr(_modelPath,
          nThreads: _ocrThreads, libPath: bundledOcrLibraryPath);
    } catch (e) {
      return null;
    }
  }
}

/// Single page, trained prompt, no detector, routing or scan cleanup.
/// The pinned Dart package predates the named stage 27 constant.
CrispOcrStageSpec lectorPageStage(String path) =>
    CrispOcrStageSpec(engine: 27, modelA: path, maxTokens: 3500);

/// Historical text must bypass the calculator's LaTeX normalization.
class LectorPageProvider implements OcrProvider {
  LectorPageProvider(this.model, this.path, {this.executable});

  /// The packaged test runs from flutter_tester beside a separate app bundle.
  /// Both paths require identical library digests and experiment gates.
  final String? executable;

  final OcrModelVariant model;
  final String path;

  @override
  String get name => model.name;
  @override
  bool get isAvailable => File(path).existsSync();
  @override
  bool get requiresNetwork => false;
  @override
  bool get requiresApiKey => false;

  @override
  Future<OcrResult?> recognize(Uint8List imageBytes, int width, int height,
      {void Function(int, int, double, double, double, double)?
          onProgress}) async {
    if (width <= 0 || height <= 0) return null;
    final channels = imageBytes.length ~/ (width * height);
    if (![1, 3, 4].contains(channels) ||
        imageBytes.length != width * height * channels) {
      return null;
    }
    final library = findBundledOcrLibrary(executable: executable);
    if (library == null ||
        !(await availableLectorModels(executable: executable)).contains(model) ||
        !await matchesOcrPin(File(path), model)) {
      return null;
    }
    final tmp = await Directory.systemTemp.createTemp('lector_page_');
    CrispOcrOrchestrator? pipeline;
    try {
      final image = File('${tmp.path}/page.ppm');
      await image.writeAsBytes(_toPpm(imageBytes, width, height, channels));
      pipeline = CrispOcrOrchestrator.fromStages([lectorPageStage(path)],
          nThreads: _ocrThreads, libPath: library);
      final raw = pipeline.run(image.path).text;
      if (raw.trim().isEmpty) return null;
      return OcrResult(text: raw, rawOutput: raw, providerName: name);
    } on Exception {
      return null;
    } finally {
      pipeline?.dispose();
      await tmp.delete(recursive: true);
    }
  }
}

/// On-device general OCR provider backed by CrispEmbed (DBNet + TrOCR).
/// Detects text regions in the image, then recognizes each region.
/// Returns all recognized text concatenated with newlines.
class _GeneralOcrProvider implements OcrProvider {
  final String _detPath;
  final String _recPath;
  CrispOcrPipeline? _pipeline;
  Directory? _tmpDir;

  _GeneralOcrProvider(this._detPath, this._recPath);

  @override
  String get name => 'General OCR (DBNet+TrOCR)';

  @override
  bool get isAvailable => true;

  @override
  bool get requiresNetwork => false;

  @override
  bool get requiresApiKey => false;

  @override
  Future<OcrResult?> recognize(Uint8List imageBytes, int width, int height,
      {void Function(int, int, double, double, double, double)?
          onProgress}) async {
    try {
      _pipeline ??= _tryInit();
      if (_pipeline == null) return null;

      // CrispOcrPipeline.run() takes a file path — reuse a single temp dir.
      _tmpDir ??= await Directory.systemTemp.createTemp('ocr_');
      final tmpFile = File('${_tmpDir!.path}/input.ppm');
      // Write raw pixels as PPM (simplest uncompressed format).
      final channels = imageBytes.length ~/ (width * height);
      final ppm = _toPpm(imageBytes, width, height, channels);
      await tmpFile.writeAsBytes(ppm);

      final results = _pipeline!.run(tmpFile.path);

      if (results.isEmpty) return null;

      final text = results.map((r) => r.text).join(' ');
      return OcrResult(
        text: text,
        rawOutput: text,
        providerName: name,
      );
    } catch (e) {
      return null;
    }
  }

  CrispOcrPipeline? _tryInit() {
    try {
      return CrispOcrPipeline(_detPath, _recPath,
          nThreads: _ocrThreads, libPath: bundledOcrLibraryPath);
    } catch (e) {
      return null;
    }
  }
}

/// Layout-aware OCR provider. Runs RT-DETRv2 layout detection on the image,
/// then dispatches math OCR for formula regions and returns region annotations
/// for text/table/figure regions.
class _LayoutOcrProvider implements OcrProvider {
  final String _layoutPath;
  final OcrProvider? _mathProvider;
  CrispLayout? _layout;
  Directory? _tmpDir;

  _LayoutOcrProvider(this._layoutPath, this._mathProvider);

  @override
  String get name => 'Layout-aware OCR';

  @override
  bool get isAvailable => true;

  @override
  bool get requiresNetwork => false;

  @override
  bool get requiresApiKey => false;

  @override
  Future<OcrResult?> recognize(Uint8List imageBytes, int width, int height,
      {void Function(int, int, double, double, double, double)?
          onProgress}) async {
    try {
      _layout ??= _tryInit();
      if (_layout == null) return null;

      // Write image to temp file for CrispLayout (file-based API) — reuse dir.
      final channels = imageBytes.length ~/ (width * height);
      _tmpDir ??= await Directory.systemTemp.createTemp('layout_');
      final tmpFile = File('${_tmpDir!.path}/input.ppm');
      await tmpFile.writeAsBytes(_toPpm(imageBytes, width, height, channels));

      final regions = _layout!.detect(tmpFile.path, threshold: 0.3);

      if (regions.isEmpty) return null;

      final parts = <String>[];

      for (var i = 0; i < regions.length; i++) {
        final region = regions[i];
        onProgress?.call(
            regions.length, i, region.x1, region.y1, region.x2, region.y2);
        if (_isFormulaRegion(region) && _mathProvider != null) {
          // Crop the formula region and run math OCR on it.
          final cropped = _cropRegion(
              imageBytes,
              width,
              height,
              channels,
              region.x1.round(),
              region.y1.round(),
              region.x2.round(),
              region.y2.round());
          if (cropped != null) {
            final cropW = region.x2.round() - region.x1.round();
            final cropH = region.y2.round() - region.y1.round();
            final mathResult =
                await _mathProvider.recognize(cropped, cropW, cropH);
            if (mathResult != null) {
              parts.add(mathResult.text);
              continue;
            }
          }
        }
        // For non-formula regions, annotate with region type.
        parts.add('[${region.labelName}]');
      }

      if (parts.isEmpty) return null;
      final text = parts.join(' ');
      return OcrResult(
        text: text,
        rawOutput: regions
            .map((r) => '${r.labelName}(${r.x1.toInt()},${r.y1.toInt()}-'
                '${r.x2.toInt()},${r.y2.toInt()} '
                'score=${r.score.toStringAsFixed(2)})')
            .join('; '),
        providerName: name,
      );
    } catch (e) {
      return null;
    }
  }

  CrispLayout? _tryInit() {
    try {
      return CrispLayout(_layoutPath,
          nThreads: _ocrThreads, libPath: bundledOcrLibraryPath);
    } catch (e) {
      return null;
    }
  }

  static bool _isFormulaRegion(LayoutRegion r) {
    final name = r.labelName.toLowerCase();
    return name.contains('formula') ||
        name.contains('equation') ||
        name.contains('math');
  }

  /// Crop raw pixel data to a bounding box region.
  static Uint8List? _cropRegion(Uint8List pixels, int srcW, int srcH,
      int channels, int x1, int y1, int x2, int y2) {
    // Clamp to image bounds.
    final cx1 = x1.clamp(0, srcW);
    final cy1 = y1.clamp(0, srcH);
    final cx2 = x2.clamp(0, srcW);
    final cy2 = y2.clamp(0, srcH);
    final cropW = cx2 - cx1;
    final cropH = cy2 - cy1;
    if (cropW <= 0 || cropH <= 0) return null;

    final cropped = Uint8List(cropW * cropH * channels);
    for (var row = 0; row < cropH; row++) {
      final srcOffset = ((cy1 + row) * srcW + cx1) * channels;
      final dstOffset = row * cropW * channels;
      cropped.setRange(
          dstOffset, dstOffset + cropW * channels, pixels, srcOffset);
    }
    return cropped;
  }
}

/// Encode raw RGBA/RGB/Gray pixels as PPM (P6) for CrispEmbed file-based API.
Uint8List _toPpm(Uint8List pixels, int w, int h, int channels) {
  final header = 'P6\n$w $h\n255\n';
  final headerBytes = header.codeUnits;
  final rgb = Uint8List(w * h * 3);
  for (var i = 0; i < w * h; i++) {
    if (channels == 1) {
      rgb[i * 3] = rgb[i * 3 + 1] = rgb[i * 3 + 2] = pixels[i];
    } else if (channels >= 3) {
      final base = i * channels;
      rgb[i * 3] = pixels[base];
      rgb[i * 3 + 1] = pixels[base + 1];
      rgb[i * 3 + 2] = pixels[base + 2];
    }
  }
  final result = Uint8List(headerBytes.length + rgb.length);
  result.setRange(0, headerBytes.length, headerBytes);
  result.setRange(headerBytes.length, result.length, rgb);
  return result;
}

/// Try to register available OCR providers in priority order.
/// Called once at app startup.
Future<void> initOcrProviders() async {
  // Restrictive-license consent gates registration and the runtime env gate.
  ModelLicenseConsent.runtimeGateSetter = setCrispEmbedLicenseGate;
  await ModelLicenseConsent.load();

  // Pre-resolve all model paths in parallel (avoids serial File.exists calls).
  final allModels = OcrModelCatalog.all;
  final allPaths =
      await Future.wait(allModels.map((m) => OcrModelManager.localPath(m)));
  final pathMap = <String, String>{};
  for (var i = 0; i < allModels.length; i++) {
    if (allPaths[i] != null) pathMap[allModels[i].id] = allPaths[i]!;
  }

  // Tier 5: On-device handwritten math (BTTR preferred, then HMER)
  for (final model in OcrModelCatalog.handwrittenMath) {
    final path = pathMap[model.id];
    if (path != null) {
      final String label;
      if (model.id.startsWith('posformer-')) {
        label = 'PosFormer (handwriting)';
      } else if (model.id.startsWith('bttr-')) {
        label = 'BTTR (handwriting)';
      } else if (model.id.startsWith('hmer-')) {
        label = 'HMER (handwriting)';
      } else {
        continue;
      }
      OcrProviders.register(_CrispEmbedProvider(
          path, '$label — ${model.sizeLabel}',
          supportsHandwriting: true));
      // Every downloaded variant remains selectable for handwriting.
    }
  }

  // Tier 4a: On-device printed math — PP-FormulaNet-L (SOTA, Apache-2.0)
  for (final model in OcrModelCatalog.printedMathPpfnl) {
    final path = pathMap[model.id];
    if (path != null) {
      final provider = _CrispEmbedProvider(
        path,
        'PP-FormulaNet-L (printed, 181M)',
      );
      OcrProviders.register(provider);
      if (model.autoSelectable) OcrProviders.active = provider;
      break;
    }
  }

  // Tier 4b: On-device printed math — MixTex (Chinese+English, Apache-2.0)
  for (final model in OcrModelCatalog.printedMathMixtex) {
    final path = pathMap[model.id];
    if (path != null) {
      final provider = _CrispEmbedProvider(
        path,
        'MixTex (Chinese+English)',
      );
      OcrProviders.register(provider);
      break;
    }
  }

  // Tier 4d: On-device printed math — Texo-distill (AGPL)
  for (final model in OcrModelCatalog.printedMathTexo) {
    final path = pathMap[model.id];
    if (path != null) {
      final provider = _CrispEmbedProvider(
        path,
        'Texo (printed, BLEU 0.90)',
      );
      OcrProviders.register(provider);
      if (model.autoSelectable) OcrProviders.active = provider;
      break;
    }
  }

  // Tier 4e: On-device printed math — pix2tex / TrOCR (fallback)
  if (OcrProviders.active == null) {
    for (final model in OcrModelCatalog.printedMath) {
      final path = pathMap[model.id];
      if (path != null) {
        final provider = _CrispEmbedProvider(
          path,
          'pix2tex (printed)',
        );
        OcrProviders.register(provider);
        if (model.autoSelectable) OcrProviders.active = provider;
        break;
      }
    }
  }

  // Tier 3b: General OCR (text detection + TrOCR recognition)
  // Prefer Surya (91 languages, better accuracy) over DBNet.
  String? detPath;
  String? recPath;
  for (final model in OcrModelCatalog.textDetectionSurya) {
    detPath = pathMap[model.id];
    if (detPath != null) break;
  }
  if (detPath == null) {
    for (final model in OcrModelCatalog.textDetection) {
      detPath = pathMap[model.id];
      if (detPath != null) break;
    }
  }
  for (final model in OcrModelCatalog.textRecognition) {
    recPath = pathMap[model.id];
    if (recPath != null) break;
  }
  if (detPath != null && recPath != null) {
    OcrProviders.register(_GeneralOcrProvider(detPath, recPath));
  }

  // Tier 3a: Layout-aware OCR (RT-DETRv2 + math OCR for formula regions)
  for (final model in OcrModelCatalog.layoutDetection) {
    final layoutPath = pathMap[model.id];
    if (layoutPath != null) {
      // Use the current active math provider for formula region OCR.
      OcrProviders.register(
          _LayoutOcrProvider(layoutPath, OcrProviders.active));
      break;
    }
  }

  // Tier 2a: Qwen3-VL vision-language (desktop only, 1.5–2.2 GB)
  // Preferred over Qwen2.5-VL: smaller (2B vs 3B), faster (fused attn,
  // backend KV cache), and better (DeepStack vision fusion).
  bool hasQwen3vl = false;
  for (final model in OcrModelCatalog.visionLanguageQwen3) {
    final path = pathMap[model.id];
    if (path != null) {
      OcrProviders.register(
          _CrispEmbedVlmProvider(path, 'Qwen3-VL (document OCR, 2B)'));
      hasQwen3vl = true;
      break;
    }
  }

  // Tier 2b: Qwen2.5-VL vision-language (optional fallback, 2.6–3.9 GB).
  // Non-commercial Qwen Research License: registered only when downloaded
  // AND the user has consented; never auto-selected as active.
  if (!hasQwen3vl) {
    for (final model in OcrModelCatalog.visionLanguage) {
      final path = pathMap[model.id];
      if (path != null && ModelLicenseConsent.allows(model.restrictedTerms)) {
        final terms = model.restrictedTerms;
        if (terms != null) ModelLicenseConsent.applyRuntimeGate(terms);
        OcrProviders.register(_CrispEmbedVlmProvider(
            path, 'Qwen2.5-VL (document OCR, 3B, non-commercial)',
            terms: terms));
        break;
      }
    }
  }

  // Tier 2c: DeepSeek-OCR2 (desktop only, 2.1–6.3 GB)
  for (final model in OcrModelCatalog.deepseekOcr2) {
    final path = pathMap[model.id];
    if (path != null) {
      OcrProviders.register(
          _CrispEmbedVlmProvider(path, 'DeepSeek-OCR2 (MoE, 3B)'));
      break;
    }
  }

  // Tier 2d: Granite Vision (desktop only, 1.9–3.1 GB, OCRBench 852)
  for (final model in OcrModelCatalog.graniteVision) {
    final path = pathMap[model.id];
    if (path != null) {
      OcrProviders.register(
          _GraniteVisionProvider(path, 'Granite Vision (2B, OCRBench 852)'));
      break;
    }
  }

  // Tier 2e: LightOnOCR (desktop only, 622 MB, fast 1B model)
  for (final model in OcrModelCatalog.lightOnOcr) {
    final path = pathMap[model.id];
    if (path != null) {
      OcrProviders.register(_LightOnOcrProvider(path, 'LightOnOCR (1B, fast)'));
      break;
    }
  }

  // Page transcription always requires an explicit selection.
  for (final model in await availableLectorModels()) {
    final path = await OcrModelManager.localPath(model);
    if (path != null && !OcrProviders.all.any((p) => p.name == model.name)) {
      OcrProviders.register(LectorPageProvider(model, path));
    }
  }

  // Tier 3: Cloud LLM (handwritten + printed, requires API key)
  final cloudProvider = CloudLlmOcrProvider();
  OcrProviders.register(cloudProvider);
  if (OcrProviders.active == null && cloudProvider.isAvailable) {
    OcrProviders.active = cloudProvider;
  }
}

/// Check if OCR is ready to use.
bool get isOcrAvailable => OcrProviders.active != null;
