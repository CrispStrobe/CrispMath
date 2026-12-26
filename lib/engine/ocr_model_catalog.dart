// lib/engine/ocr_model_catalog.dart
//
// OCR model variant types and catalog — platform-independent (no dart:io).
// Split from ocr_model_manager.dart so web code can import the catalog
// without pulling in dart:io.

import 'model_license_terms.dart';

export 'model_license_terms.dart';

/// A downloadable OCR model variant.
class OcrModelVariant {
  final String id;
  final String name;
  final String filename;
  final String url;
  final int sizeBytes;
  final String? sha256;
  final bool manualOnly;
  final String description;

  /// License string (e.g. 'MIT', 'CC BY-NC-SA 3.0'). If non-null and
  /// contains 'NC', the download UI should show an acceptance gate.
  final String? license;

  /// Restrictive license terms that need explicit, persisted consent (see
  /// ModelLicenseConsent) before download or use. Models with terms are
  /// never defaults and are never auto-selected.
  final ModelLicenseTerms? restrictedTerms;

  const OcrModelVariant({
    required this.id,
    required this.name,
    required this.filename,
    required this.url,
    required this.sizeBytes,
    this.sha256,
    this.manualOnly = false,
    required this.description,
    this.license,
    this.restrictedTerms,
  });

  /// Whether the model requires the user to accept non-commercial terms.
  bool get requiresLicenseAcceptance =>
      restrictedTerms != null || (license != null && license!.contains('NC'));

  /// Whether CrispMath may pick this model without the user choosing it.
  bool get autoSelectable => !manualOnly && !requiresLicenseAcceptance;

  String get sizeLabel {
    if (sizeBytes >= 1024 * 1024 * 1024) {
      return '${(sizeBytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
    return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(0)} MB';
  }
}

/// Registry of available OCR models.
class OcrModelCatalog {
  static const String _hfBaseUrl =
      'https://huggingface.co/cstr/pix2tex-mfr-gguf/resolve/main';

  static const List<OcrModelVariant> printedMath = [
    OcrModelVariant(
      id: 'pix2tex-mfr-q4k',
      name: 'Math OCR (tiny)',
      filename: 'pix2tex-mfr-q4_k.gguf',
      url: '$_hfBaseUrl/pix2tex-mfr-q4_k.gguf',
      sizeBytes: 17 * 1024 * 1024,
      description: 'Printed math recognition. Smallest model, '
          'good for mobile. 17 MB, Q4_K quantization.',
      license: 'MIT',
    ),
    OcrModelVariant(
      id: 'pix2tex-mfr-q8',
      name: 'Math OCR (balanced)',
      filename: 'pix2tex-mfr-q8_0.gguf',
      url: '$_hfBaseUrl/pix2tex-mfr-q8_0.gguf',
      sizeBytes: 31 * 1024 * 1024,
      description: 'Printed math recognition. Best quality/size '
          'balance for desktop. 31 MB, Q8_0 quantization.',
      license: 'MIT',
    ),
    OcrModelVariant(
      id: 'pix2tex-mfr-f16',
      name: 'Math OCR (full)',
      filename: 'pix2tex-mfr-f16.gguf',
      url: '$_hfBaseUrl/pix2tex-mfr-f16.gguf',
      sizeBytes: 56 * 1024 * 1024,
      description: 'Printed math recognition. Full FP16 precision. '
          '56 MB. Use when accuracy matters more than size.',
      license: 'MIT',
    ),
  ];

  static const String _hfTexoUrl =
      'https://huggingface.co/cstr/texo-distill-gguf/resolve/main';

  static const List<OcrModelVariant> printedMathTexo = [
    OcrModelVariant(
      id: 'texo-distill-q8',
      name: 'Texo Distill (best printed)',
      filename: 'texo-distill-q8_0.gguf',
      url: '$_hfTexoUrl/texo-distill-q8_0.gguf',
      sizeBytes: 22 * 1024 * 1024,
      description: 'SOTA printed math (HGNetv2+MBart, 20M params). '
          '22 MB Q8_0. BLEU 0.90 on UniMER SPE.',
      license: 'AGPL-3.0',
    ),
    OcrModelVariant(
      id: 'texo-distill-f16',
      name: 'Texo Distill (full)',
      filename: 'texo-distill-f16.gguf',
      url: '$_hfTexoUrl/texo-distill-f16.gguf',
      sizeBytes: 39 * 1024 * 1024,
      description: 'SOTA printed math (HGNetv2+MBart, 20M params). '
          '39 MB FP16. Full precision.',
      license: 'AGPL-3.0',
    ),
  ];

  static const String _hfPpfnlUrl =
      'https://huggingface.co/cstr/ppformulanet-l-gguf/resolve/main';

  static const List<OcrModelVariant> printedMathPpfnl = [
    OcrModelVariant(
      id: 'ppformulanet-l-q8',
      name: 'PP-FormulaNet-L (best quality)',
      filename: 'ppformulanet-l-q8_0.gguf',
      url: '$_hfPpfnlUrl/ppformulanet-l-q8_0.gguf',
      sizeBytes: 180 * 1024 * 1024,
      description: 'Printed math (SAM-ViT+MBart, 181M params). '
          '180 MB Q8_0. SOTA printed formula recognition.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'ppformulanet-l-q4k',
      name: 'PP-FormulaNet-L (balanced)',
      filename: 'ppformulanet-l-q4_k.gguf',
      url: '$_hfPpfnlUrl/ppformulanet-l-q4_k.gguf',
      sizeBytes: 100 * 1024 * 1024,
      description: 'Printed math (SAM-ViT+MBart, 181M params). '
          '100 MB Q4_K. Good quality/size trade-off.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'ppformulanet-l-f16',
      name: 'PP-FormulaNet-L (full)',
      filename: 'ppformulanet-l-f16.gguf',
      url: '$_hfPpfnlUrl/ppformulanet-l-f16.gguf',
      sizeBytes: 346 * 1024 * 1024,
      description: 'Printed math (SAM-ViT+MBart, 181M params). '
          '346 MB FP16. Full precision.',
      license: 'Apache-2.0',
    ),
  ];

  static const String _hfMixtexUrl =
      'https://huggingface.co/cstr/mixtex-zhen-gguf/resolve/main';

  static const List<OcrModelVariant> printedMathMixtex = [
    OcrModelVariant(
      id: 'mixtex-zhen-q8',
      name: 'MixTex (Chinese+English)',
      filename: 'mixtex-zhen-q8_0.gguf',
      url: '$_hfMixtexUrl/mixtex-zhen-q8_0.gguf',
      sizeBytes: 89 * 1024 * 1024,
      description: 'Chinese+English LaTeX OCR (Swin-Tiny+RoBERTa). '
          '89 MB Q8_0. Handles mixed CJK+math formulas.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'mixtex-zhen-q4k',
      name: 'MixTex (balanced)',
      filename: 'mixtex-zhen-q4_k.gguf',
      url: '$_hfMixtexUrl/mixtex-zhen-q4_k.gguf',
      sizeBytes: 57 * 1024 * 1024,
      description: 'Chinese+English LaTeX OCR (Swin-Tiny+RoBERTa). '
          '57 MB Q4_K. Smaller for mobile.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'mixtex-zhen-f16',
      name: 'MixTex (full)',
      filename: 'mixtex-zhen-f16.gguf',
      url: '$_hfMixtexUrl/mixtex-zhen-f16.gguf',
      sizeBytes: 165 * 1024 * 1024,
      description: 'Chinese+English LaTeX OCR (Swin-Tiny+RoBERTa). '
          '165 MB FP16. Full precision.',
      license: 'Apache-2.0',
    ),
  ];

  static const String _hfHmerUrl =
      'https://huggingface.co/cstr/hmer-handwritten-math-gguf/resolve/main';

  static const String _hfBttrUrl =
      'https://huggingface.co/cstr/bttr-handwritten-math-gguf/resolve/main';

  static const String _hfPosformerUrl =
      'https://huggingface.co/cstr/posformer-crohme-GGUF/resolve/main';

  static const List<OcrModelVariant> handwrittenMath = [
    OcrModelVariant(
      id: 'posformer-crohme-q8',
      name: 'PosFormer (handwritten)',
      filename: 'posformer-crohme-q8_0.gguf',
      url: '$_hfPosformerUrl/posformer-crohme-q8_0.gguf',
      sizeBytes: 12 * 1024 * 1024,
      description: 'Handwritten math (DenseNet+Transformer+ARM). '
          '12 MB Q8_0. Review recognized expressions before inserting.',
      license: 'CC BY-NC-SA 3.0',
    ),
    OcrModelVariant(
      id: 'posformer-crohme-q4k',
      name: 'PosFormer (mobile)',
      filename: 'posformer-crohme-q4_k.gguf',
      url: '$_hfPosformerUrl/posformer-crohme-q4_k.gguf',
      sizeBytes: 10 * 1024 * 1024,
      description: 'Handwritten math (DenseNet+Transformer+ARM). '
          '10 MB Q4_K. Review recognized expressions before inserting.',
      license: 'CC BY-NC-SA 3.0',
    ),
    OcrModelVariant(
      id: 'bttr-hw-q8',
      name: 'Handwritten Math BTTR',
      filename: 'bttr-hw-q8_0.gguf',
      url: '$_hfBttrUrl/bttr-hw-q8_0.gguf',
      sizeBytes: 13 * 1024 * 1024,
      description: 'Handwritten math (DenseNet+Transformer). '
          '13 MB Q8_0. Review recognized expressions before inserting.',
      license: 'CC BY-NC-SA 3.0',
    ),
    OcrModelVariant(
      id: 'bttr-hw-q4k',
      name: 'Handwritten Math BTTR (mobile)',
      filename: 'bttr-hw-q4_k.gguf',
      url: '$_hfBttrUrl/bttr-hw-q4_k.gguf',
      sizeBytes: 11 * 1024 * 1024,
      description: 'Handwritten math (DenseNet+Transformer). '
          '11 MB Q4_K. Smaller for mobile.',
      license: 'CC BY-NC-SA 3.0',
    ),
    OcrModelVariant(
      id: 'bttr-hw-f32',
      name: 'Handwritten Math BTTR (full)',
      filename: 'bttr-hw-f32.gguf',
      url: '$_hfBttrUrl/bttr-hw-f32.gguf',
      sizeBytes: 25 * 1024 * 1024,
      description: 'Handwritten math (DenseNet+Transformer). '
          '25 MB F32. Full precision.',
      license: 'CC BY-NC-SA 3.0',
    ),
    OcrModelVariant(
      id: 'hmer-hw-q4k',
      name: 'Handwritten Math HMER (tiny)',
      filename: 'hmer-hw-q4_k.gguf',
      url: '$_hfHmerUrl/hmer-hw-q4_k.gguf',
      sizeBytes: 4 * 1024 * 1024,
      description: 'Handwritten math (DenseNet+GRU). '
          '4 MB Q4_K. Smallest model.',
      license: 'CC BY-NC-SA 3.0',
    ),
    OcrModelVariant(
      id: 'hmer-hw-q8',
      name: 'Handwritten Math HMER (balanced)',
      filename: 'hmer-hw-q8_0.gguf',
      url: '$_hfHmerUrl/hmer-hw-q8_0.gguf',
      sizeBytes: 7 * 1024 * 1024,
      description: 'Handwritten math (DenseNet+GRU). '
          '7 MB Q8_0.',
      license: 'CC BY-NC-SA 3.0',
    ),
  ];

  static const String _hfLayoutUrl =
      'https://huggingface.co/cstr/layout-heron-gguf/resolve/main';

  static const List<OcrModelVariant> layoutDetection = [
    OcrModelVariant(
      id: 'layout-heron-q8',
      name: 'Layout Detection (RT-DETRv2)',
      filename: 'layout-heron-q8_0.gguf',
      url: '$_hfLayoutUrl/layout-heron-q8_0.gguf',
      sizeBytes: 43 * 1024 * 1024,
      description: 'Document layout detection (17 classes). '
          '43 MB Q8_0. Detects text, table, figure, formula regions.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'layout-heron-f32',
      name: 'Layout Detection (full)',
      filename: 'layout-heron-f32.gguf',
      url: '$_hfLayoutUrl/layout-heron-f32.gguf',
      sizeBytes: 161 * 1024 * 1024,
      description: 'Document layout detection (17 classes). '
          '161 MB F32. Full precision.',
      license: 'Apache-2.0',
    ),
  ];

  // -- General OCR: text detection + recognition --------------------------

  static const String _hfDbnetUrl =
      'https://huggingface.co/cstr/dbnet-ic15-gguf/resolve/main';

  static const List<OcrModelVariant> textDetection = [
    OcrModelVariant(
      id: 'dbnet-ic15-q8',
      name: 'Text Detection (DBNet)',
      filename: 'dbnet-ic15-q8_0.gguf',
      url: '$_hfDbnetUrl/dbnet-ic15-q8_0.gguf',
      sizeBytes: 12 * 1024 * 1024,
      description: 'Text region detection (ResNet-18 DBNet). '
          '12 MB Q8_0. Finds text bounding boxes in images.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'dbnet-ic15-q4k',
      name: 'Text Detection (tiny)',
      filename: 'dbnet-ic15-q4_k.gguf',
      url: '$_hfDbnetUrl/dbnet-ic15-q4_k.gguf',
      sizeBytes: 7 * 1024 * 1024,
      description: 'Text region detection (ResNet-18 DBNet). '
          '7 MB Q4_K. Smallest text detector.',
      license: 'Apache-2.0',
    ),
  ];

  static const String _hfTrocrPrintedUrl =
      'https://huggingface.co/cstr/trocr-small-printed-gguf/resolve/main';

  static const List<OcrModelVariant> textRecognition = [
    OcrModelVariant(
      id: 'trocr-small-printed-q8',
      name: 'Text Recognition (TrOCR)',
      filename: 'trocr-small-printed-q8_0.gguf',
      url: '$_hfTrocrPrintedUrl/trocr-small-printed-q8_0.gguf',
      sizeBytes: 63 * 1024 * 1024,
      description: 'Printed text recognition (DeiT+Transformer). '
          '63 MB Q8_0. Recognizes cropped text regions.',
      license: 'MIT',
    ),
    OcrModelVariant(
      id: 'trocr-small-printed-q4k',
      name: 'Text Recognition (smaller)',
      filename: 'trocr-small-printed-q4_k.gguf',
      url: '$_hfTrocrPrintedUrl/trocr-small-printed-q4_k.gguf',
      sizeBytes: 42 * 1024 * 1024,
      description: 'Printed text recognition (DeiT+Transformer). '
          '42 MB Q4_K. Good quality/size trade-off.',
      license: 'MIT',
    ),
  ];

  static const String _hfSuryaDetUrl =
      'https://huggingface.co/cstr/surya-det-gguf/resolve/main';

  static const List<OcrModelVariant> textDetectionSurya = [
    OcrModelVariant(
      id: 'surya-det-q8',
      name: 'Surya Text Detection (91 langs)',
      filename: 'surya-det-q8_0.gguf',
      url: '$_hfSuryaDetUrl/surya-det-q8_0.gguf',
      sizeBytes: 41 * 1024 * 1024,
      description: 'Surya-OCR-2 text detection (EfficientViT segformer). '
          '41 MB Q8_0. 91 languages, superior to DBNet.',
      license: 'MIT',
    ),
    OcrModelVariant(
      id: 'surya-det-q4k',
      name: 'Surya Text Detection (smaller)',
      filename: 'surya-det-q4_k.gguf',
      url: '$_hfSuryaDetUrl/surya-det-q4_k.gguf',
      sizeBytes: 23 * 1024 * 1024,
      description: 'Surya-OCR-2 text detection (EfficientViT segformer). '
          '23 MB Q4_K. Smaller for mobile.',
      license: 'MIT',
    ),
  ];

  // -- Vision-language OCR -------------------------------------------------

  static const String _hfQwen3vlUrl =
      'https://huggingface.co/cstr/qwen3-vl-2b-crispembed-GGUF/resolve/main';

  /// Qwen3-VL-2B: smaller and faster than Qwen2.5-VL-3B with DeepStack
  /// vision injection, fused flash attention, and backend KV cache.
  static const List<OcrModelVariant> visionLanguageQwen3 = [
    OcrModelVariant(
      id: 'qwen3vl-2b-q4k',
      name: 'Qwen3-VL (document OCR)',
      filename: 'qwen3-vl-2b-q4_k.gguf',
      url: '$_hfQwen3vlUrl/qwen3-vl-2b-q4_k.gguf',
      sizeBytes: 1536 * 1024 * 1024, // 1.5 GB
      description: 'Vision-language model (2B params, Qwen3-VL). '
          '1.5 GB Q4_K. Faster than Qwen2.5-VL with DeepStack '
          'vision fusion. Desktop only.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'qwen3vl-2b-q8',
      name: 'Qwen3-VL (high quality)',
      filename: 'qwen3-vl-2b-q8_0.gguf',
      url: '$_hfQwen3vlUrl/qwen3-vl-2b-q8_0.gguf',
      sizeBytes: 2253 * 1024 * 1024, // 2.2 GB
      description: 'Vision-language model (2B params, Qwen3-VL). '
          '2.2 GB Q8_0. Best quality with DeepStack vision fusion. '
          'Desktop only.',
      license: 'Apache-2.0',
    ),
  ];

  static const String _hfQwen2vlUrl =
      'https://huggingface.co/cstr/qwen2.5-vl-3b-crispembed-GGUF/resolve/main';

  /// Qwen2.5-VL-3B. The weights are Qwen2.5-VL-3B-Instruct, licensed under
  /// the non-commercial Qwen RESEARCH LICENSE AGREEMENT (the former
  /// Apache-2.0 label came from the re-host card; see CrispStrobe/CrispEmbed
  /// #92). Optional and consent-gated; Qwen3-VL-2B (Apache-2.0) is preferred.
  static const List<OcrModelVariant> visionLanguage = [
    OcrModelVariant(
      id: 'qwen2vl-3b-q4k',
      name: 'Qwen2.5-VL (document OCR, non-commercial)',
      filename: 'qwen2.5-vl-3b-q4_k.gguf',
      url: '$_hfQwen2vlUrl/qwen2.5-vl-3b-q4_k.gguf',
      sizeBytes: 2670 * 1024 * 1024, // 2.6 GB
      description: 'Vision-language model (3B params). '
          '2.6 GB Q4_K. Full document OCR with custom prompts. '
          'Desktop only — too large for mobile/web. Non-commercial '
          'Qwen Research License; prefer Qwen3-VL (Apache-2.0).',
      license: 'qwen-research',
      restrictedTerms: ModelLicenseTerms.qwenResearch,
    ),
    OcrModelVariant(
      id: 'qwen2vl-3b-q8',
      name: 'Qwen2.5-VL (high quality, non-commercial)',
      filename: 'qwen2.5-vl-3b-q8_0.gguf',
      url: '$_hfQwen2vlUrl/qwen2.5-vl-3b-q8_0.gguf',
      sizeBytes: 3930 * 1024 * 1024, // 3.9 GB
      description: 'Vision-language model (3B params). '
          '3.9 GB Q8_0. Best quality document OCR. Desktop only. '
          'Non-commercial Qwen Research License; prefer Qwen3-VL '
          '(Apache-2.0).',
      license: 'qwen-research',
      restrictedTerms: ModelLicenseTerms.qwenResearch,
    ),
  ];

  // -- DeepSeek-OCR2 (SAM-ViT + Qwen2 encoder + DeepSeek-V2 MoE) ---------

  static const String _hfDeepseekOcr2Url =
      'https://huggingface.co/cstr/deepseek-ocr2-crispembed-GGUF/resolve/main';

  static const List<OcrModelVariant> deepseekOcr2 = [
    OcrModelVariant(
      id: 'deepseek-ocr2-q4k',
      name: 'DeepSeek-OCR2 (MoE, balanced)',
      filename: 'deepseek-ocr2-q4_k.gguf',
      url: '$_hfDeepseekOcr2Url/deepseek-ocr2-q4_k.gguf',
      sizeBytes: 2120 * 1024 * 1024, // 2.1 GB
      description: 'DeepSeek-OCR2 (SAM-ViT + Qwen2 + MoE decoder, 3B). '
          '2.1 GB Q4_K. Good quality/size balance. Desktop only.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'deepseek-ocr2-q8',
      name: 'DeepSeek-OCR2 (MoE, high quality)',
      filename: 'deepseek-ocr2-q8_0.gguf',
      url: '$_hfDeepseekOcr2Url/deepseek-ocr2-q8_0.gguf',
      sizeBytes: 3441 * 1024 * 1024, // 3.4 GB
      description: 'DeepSeek-OCR2 (SAM-ViT + Qwen2 + MoE decoder, 3B). '
          '3.4 GB Q8_0. Best quality. Desktop only.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'deepseek-ocr2-f16',
      name: 'DeepSeek-OCR2 (MoE, full)',
      filename: 'deepseek-ocr2-f16.gguf',
      url: '$_hfDeepseekOcr2Url/deepseek-ocr2-f16.gguf',
      sizeBytes: 6472 * 1024 * 1024, // 6.3 GB
      description: 'DeepSeek-OCR2 (SAM-ViT + Qwen2 + MoE decoder, 3B). '
          '6.3 GB FP16. Full precision document OCR. Desktop only.',
      license: 'Apache-2.0',
    ),
  ];

  // -- Granite Vision (SigLIP ViT + Granite-3.1-2B, OCRBench 852) ----------

  static const String _hfGraniteVisionUrl =
      'https://huggingface.co/cstr/granite-vision-crispembed-GGUF/resolve/main';

  static const List<OcrModelVariant> graniteVision = [
    OcrModelVariant(
      id: 'granite-vision-q4k',
      name: 'Granite Vision (balanced)',
      filename: 'granite-vision-3.3-2b-q4_k.gguf',
      url: '$_hfGraniteVisionUrl/granite-vision-3.3-2b-q4_k.gguf',
      sizeBytes: 1913 * 1024 * 1024, // 1.9 GB
      description: 'Granite Vision 3.3-2B (SigLIP+Granite LLM). '
          '1.9 GB Q4_K. OCRBench 852. Desktop only.',
      license: 'Apache-2.0',
    ),
    OcrModelVariant(
      id: 'granite-vision-q8',
      name: 'Granite Vision (high quality)',
      filename: 'granite-vision-3.3-2b-q8_0.gguf',
      url: '$_hfGraniteVisionUrl/granite-vision-3.3-2b-q8_0.gguf',
      sizeBytes: 3212 * 1024 * 1024, // 3.1 GB
      description: 'Granite Vision 3.3-2B (SigLIP+Granite LLM). '
          '3.1 GB Q8_0. Best quality. Desktop only.',
      license: 'Apache-2.0',
    ),
  ];

  // -- LightOnOCR (Pixtral ViT + Qwen3 decoder, 1B) ----------------------

  static const String _hfLightOnOcrUrl =
      'https://huggingface.co/cstr/lightonocr-GGUF/resolve/main';

  static const List<OcrModelVariant> lightOnOcr = [
    OcrModelVariant(
      id: 'lightonocr-1b-q4k',
      name: 'LightOnOCR (fast, 1B)',
      filename: 'lightonocr-1b-q4_k.gguf',
      url: '$_hfLightOnOcrUrl/lightonocr-1b-q4_k.gguf',
      sizeBytes: 622 * 1024 * 1024, // 622 MB
      description: 'LightOnOCR-2-1B (Pixtral+Qwen3 decoder). '
          '622 MB Q4_K. Fast and lightweight. Desktop only.',
      license: 'Apache-2.0',
    ),
  ];

  /// Native page models. Excluded from the general/web list and automatic math OCR.
  /// Expose only the subset qualified for the installed desktop library.
  static const List<OcrModelVariant> lector = [
    OcrModelVariant(
      id: 'lector-2b-v1-f16',
      name: 'Lector 2B v1 F16',
      filename: 'lector-2b-v1-f16.gguf',
      url:
          'https://huggingface.co/cstr/lector-2b-v1-GGUF/resolve/56f7ad470f46edc6b16382bdd7317a7f28df2129/lector-2b-v1-f16.gguf',
      sizeBytes: 4438235072,
      sha256:
          '5337ce713a6cf7184218077889fccd10156531a834ddf654b862039bf76fe01b',
      description: 'Experimental full-page OCR for historical Latin print.',
      license: 'Apache-2.0',
      manualOnly: true,
    ),
    OcrModelVariant(
      id: 'lector-2b-v1-q8_0',
      name: 'Lector 2B v1 Q8_0',
      filename: 'lector-2b-v1-q8_0.gguf',
      url:
          'https://huggingface.co/cstr/lector-2b-v1-GGUF/resolve/56f7ad470f46edc6b16382bdd7317a7f28df2129/lector-2b-v1-q8_0.gguf',
      sizeBytes: 2389211104,
      sha256:
          'd59474030c091dc5a51bf97a460f75041a99640d2aeaaf038a9cdc44dc43b1e7',
      description: 'Experimental full-page OCR for historical Latin print.',
      license: 'Apache-2.0',
      manualOnly: true,
    ),
    OcrModelVariant(
      id: 'lector-2b-v1-q4_k',
      name: 'Lector 2B v1 Q4_K',
      filename: 'lector-2b-v1-q4_k.gguf',
      url:
          'https://huggingface.co/cstr/lector-2b-v1-GGUF/resolve/56f7ad470f46edc6b16382bdd7317a7f28df2129/lector-2b-v1-q4_k.gguf',
      sizeBytes: 1448572896,
      sha256:
          'cf7659c1689d3b7ccdf76ad8287c1969d046b851100d749466ec023950ebc5c6',
      description: 'Experimental full-page OCR for historical Latin print.',
      license: 'Apache-2.0',
      manualOnly: true,
    ),
    OcrModelVariant(
      id: 'lector-4b-v2-f16',
      name: 'Lector 4B v2 F16',
      filename: 'lector-4b-v2-f16.gguf',
      url:
          'https://huggingface.co/cstr/lector-4b-v2-GGUF/resolve/581c2ec364a32b1a98cd2e459a415a77734e10cf/lector-4b-v2-f16.gguf',
      sizeBytes: 9091117408,
      sha256:
          'f4fc2cf89720bf84de70df693401323c33e14e668d9cfa6905caf47fdd47af19',
      description: 'Experimental full-page OCR for historical Latin print.',
      license: 'Apache-2.0',
      manualOnly: true,
    ),
    OcrModelVariant(
      id: 'lector-4b-v2-q8_0',
      name: 'Lector 4B v2 Q8_0',
      filename: 'lector-4b-v2-q8_0.gguf',
      url:
          'https://huggingface.co/cstr/lector-4b-v2-GGUF/resolve/581c2ec364a32b1a98cd2e459a415a77734e10cf/lector-4b-v2-q8_0.gguf',
      sizeBytes: 4863799680,
      sha256:
          '5587d439786a56a5a9469e982324734a6def904e0822215acacee20ee2241b2f',
      description: 'Experimental full-page OCR for historical Latin print.',
      license: 'Apache-2.0',
      manualOnly: true,
    ),
    OcrModelVariant(
      id: 'lector-4b-v2-q4_k',
      name: 'Lector 4B v2 Q4_K',
      filename: 'lector-4b-v2-q4_k.gguf',
      url:
          'https://huggingface.co/cstr/lector-4b-v2-GGUF/resolve/581c2ec364a32b1a98cd2e459a415a77734e10cf/lector-4b-v2-q4_k.gguf',
      sizeBytes: 2761404800,
      sha256:
          'a7aa551887eb30a2e764c48b8aaa91c405f7ab4a069aa28add68d0a92d851c69',
      description: 'Experimental full-page OCR for historical Latin print.',
      license: 'Apache-2.0',
      manualOnly: true,
    ),
  ];

  /// The only families from which startup may auto-select the active
  /// provider. Every member must be [OcrModelVariant.autoSelectable].
  static List<List<OcrModelVariant>> get autoSelectableFamilies => [
        printedMathPpfnl,
        printedMathTexo,
        printedMath,
      ];

  static List<OcrModelVariant> get all => [
        ...printedMathPpfnl,
        ...printedMathTexo,
        ...printedMathMixtex,
        ...printedMath,
        ...handwrittenMath,
        ...layoutDetection,
        ...textDetection,
        ...textDetectionSurya,
        ...textRecognition,
        ...visionLanguageQwen3,
        ...visionLanguage,
        ...deepseekOcr2,
        ...graniteVision,
        ...lightOnOcr,
      ];
}
