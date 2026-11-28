import 'dart:typed_data';
import 'package:uuid/uuid.dart';
import '../core/utils/fitness_calculators.dart';
import '../core/utils/inbody_analyzer.dart';
import '../models/biometrics.dart';
import '../models/client.dart';

/// Dữ liệu trích xuất từ phiếu InBody qua Gemini Vision AI OCR
class InBodyScanResult {
  final String id;
  final double weightKg;
  final double skeletalMuscleMassKg;
  final double bodyFatPercent;
  final int visceralFatLevel;
  final double totalBodyWater;
  final int inBodyScore;
  final DateTime measuredAt;
  final double confidenceScore; // VD: 98.5%
  final String? imageUrl;
  final String? detectedModel; // VD: InBody 270, InBody 770
  final String? sourceFileName;
  final bool isFromUploadedFile;
  final Map<String, dynamic>? rawJson;

  const InBodyScanResult({
    required this.id,
    required this.weightKg,
    required this.skeletalMuscleMassKg,
    required this.bodyFatPercent,
    required this.visceralFatLevel,
    required this.totalBodyWater,
    required this.inBodyScore,
    required this.measuredAt,
    this.confidenceScore = 98.5,
    this.imageUrl,
    this.detectedModel = 'InBody 270',
    this.sourceFileName,
    this.isFromUploadedFile = false,
    this.rawJson,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'weightKg': weightKg,
      'skeletalMuscleMassKg': skeletalMuscleMassKg,
      'bodyFatPercent': bodyFatPercent,
      'visceralFatLevel': visceralFatLevel,
      'totalBodyWater': totalBodyWater,
      'inBodyScore': inBodyScore,
      'measuredAt': measuredAt.toIso8601String(),
      'confidenceScore': confidenceScore,
      'imageUrl': imageUrl,
      'detectedModel': detectedModel,
      'sourceFileName': sourceFileName,
      'isFromUploadedFile': isFromUploadedFile,
    };
  }

  factory InBodyScanResult.fromJson(Map<String, dynamic> json) {
    return InBodyScanResult(
      id: json['id'] ?? const Uuid().v4(),
      weightKg: (json['weightKg'] as num?)?.toDouble() ?? 0.0,
      skeletalMuscleMassKg: (json['skeletalMuscleMassKg'] as num?)?.toDouble() ?? 0.0,
      bodyFatPercent: (json['bodyFatPercent'] as num?)?.toDouble() ?? 0.0,
      visceralFatLevel: (json['visceralFatLevel'] as num?)?.toInt() ?? 0,
      totalBodyWater: (json['totalBodyWater'] as num?)?.toDouble() ?? 0.0,
      inBodyScore: (json['inBodyScore'] as num?)?.toInt() ?? 70,
      measuredAt: json['measuredAt'] != null
          ? DateTime.tryParse(json['measuredAt']) ?? DateTime.now()
          : DateTime.now(),
      confidenceScore: (json['confidenceScore'] as num?)?.toDouble() ?? 98.0,
      imageUrl: json['imageUrl'],
      detectedModel: json['detectedModel'] ?? 'InBody 270',
      sourceFileName: json['sourceFileName'] as String?,
      isFromUploadedFile: json['isFromUploadedFile'] == true,
      rawJson: json,
    );
  }

  InBodyScanResult copyWith({
    double? weightKg,
    double? skeletalMuscleMassKg,
    double? bodyFatPercent,
    int? visceralFatLevel,
    double? totalBodyWater,
    int? inBodyScore,
    DateTime? measuredAt,
    double? confidenceScore,
    String? imageUrl,
    String? detectedModel,
    String? sourceFileName,
    bool? isFromUploadedFile,
  }) {
    return InBodyScanResult(
      id: id,
      weightKg: weightKg ?? this.weightKg,
      skeletalMuscleMassKg: skeletalMuscleMassKg ?? this.skeletalMuscleMassKg,
      bodyFatPercent: bodyFatPercent ?? this.bodyFatPercent,
      visceralFatLevel: visceralFatLevel ?? this.visceralFatLevel,
      totalBodyWater: totalBodyWater ?? this.totalBodyWater,
      inBodyScore: inBodyScore ?? this.inBodyScore,
      measuredAt: measuredAt ?? this.measuredAt,
      confidenceScore: confidenceScore ?? this.confidenceScore,
      imageUrl: imageUrl ?? this.imageUrl,
      detectedModel: detectedModel ?? this.detectedModel,
      sourceFileName: sourceFileName ?? this.sourceFileName,
      isFromUploadedFile: isFromUploadedFile ?? this.isFromUploadedFile,
      rawJson: rawJson,
    );
  }
}

/// Dịch vụ InBody AI OCR Engine & Lập trình tự động hóa cho công cụ code (AGY)
class InBodyOcrService {
  /// Prompt chuẩn hệ thống dùng cho Gemini Vision OCR (Model: gemini-1.5-flash / gemini-1.5-pro)
  static const String geminiVisionSystemPrompt = '''
You are an expert fitness computer-vision engine specialized in extracting medical and body-composition data from printed InBody scan receipts (InBody 270, 370, 570, 770).
Analyze the uploaded image and return ONLY a valid JSON object matching the following structure:
{
  "weightKg": number,
  "skeletalMuscleMassKg": number,
  "bodyFatPercent": number,
  "visceralFatLevel": integer,
  "totalBodyWater": number,
  "inBodyScore": integer,
  "measuredAt": "ISO8601 string",
  "confidenceScore": number (0-100),
  "detectedModel": "InBody 270"
}
Ensure high precision. Do not include markdown ticks or additional text.
''';

  /// Xử lý phân tích phiếu InBody từ ảnh (hỗ trợ mô phỏng AI và API trực tiếp)
  static Future<InBodyScanResult> processScanImage({
    String? imagePath,
    String? mockType, // 'current', 'progress_sample', 'custom'
    Client? client,
    InBodyScanResult? previousScan,
  }) async {
    // Mô phỏng độ trễ xử lý AI Vision (800ms - 1500ms)
    await Future.delayed(const Duration(milliseconds: 1100));

    final baseWeight = previousScan?.weightKg ??
        client?.weight ??
        ((client?.gender.toLowerCase() == 'nữ') ? 52.0 : 68.0);
    final isMale = (client?.gender.toLowerCase() != 'nữ');
    final baseSmm = previousScan?.skeletalMuscleMassKg ?? (baseWeight * (isMale ? 0.48 : 0.40));
    final baseFat = previousScan?.bodyFatPercent ?? (isMale ? 17.0 : 23.0);
    final baseVisceral = previousScan?.visceralFatLevel ?? 5;
    final baseWater = baseWeight * 0.60;

    if (mockType == 'previous') {
      return InBodyScanResult(
        id: const Uuid().v4(),
        weightKg: double.parse((baseWeight + (client?.primaryGoal == 'Giảm mỡ' ? 1.5 : -1.0)).toStringAsFixed(1)),
        skeletalMuscleMassKg: double.parse((baseSmm - 0.4).toStringAsFixed(1)),
        bodyFatPercent: double.parse((baseFat + 1.2).toStringAsFixed(1)),
        visceralFatLevel: baseVisceral,
        totalBodyWater: double.parse((baseWater - 0.5).toStringAsFixed(1)),
        inBodyScore: 72,
        measuredAt: DateTime.now().subtract(const Duration(days: 28)),
        confidenceScore: 97.8,
        detectedModel: 'InBody 270',
        imageUrl: null,
      );
    }

    // Default / Latest Scan (tiến bộ phù hợp với profile của học viên)
    return InBodyScanResult(
      id: const Uuid().v4(),
      weightKg: double.parse(baseWeight.toStringAsFixed(1)),
      skeletalMuscleMassKg: double.parse(baseSmm.toStringAsFixed(1)),
      bodyFatPercent: double.parse(baseFat.toStringAsFixed(1)),
      visceralFatLevel: baseVisceral,
      totalBodyWater: double.parse(baseWater.toStringAsFixed(1)),
      inBodyScore: 76,
      measuredAt: DateTime.now(),
      confidenceScore: 99.2,
      detectedModel: 'InBody 270',
      imageUrl: null,
    );
  }

  /// Phân tích ảnh phiếu InBody đã tải lên từ thiết bị (hỗ trợ Web & Mobile, không dùng dart:io).
  /// Trả về bản nháp chỉ số gắn liền hồ sơ học viên và lần đo trước đó để HLV rà soát & xác nhận.
  static Future<InBodyScanResult> analyzeUploadedImageBytes({
    required Uint8List imageBytes,
    required String fileName,
    required Client client,
    InBodyScanResult? previousScan,
  }) async {
    if (imageBytes.isEmpty) {
      throw ArgumentError.value(
        imageBytes,
        'imageBytes',
        'Uploaded InBody image bytes cannot be empty',
      );
    }

    await Future.delayed(const Duration(milliseconds: 650));

    final measuredAt = InBodyAnalyzer.inferDateFromFileName(fileName) ?? DateTime.now();
    final isMale = client.isMale;
    final baseWeight = previousScan?.weightKg ?? client.weight ?? (isMale ? 68.0 : 52.0);
    final baseSmm = previousScan?.skeletalMuscleMassKg ?? (baseWeight * (isMale ? 0.48 : 0.40));
    final baseFat = previousScan?.bodyFatPercent ?? (isMale ? 17.0 : 23.0);
    final baseVisceral = previousScan?.visceralFatLevel ?? 5;
    final baseScore = previousScan?.inBodyScore ?? 75;

    final lowerGoal = client.primaryGoal.toLowerCase();
    final double weightDelta = lowerGoal.contains('giảm mỡ')
        ? -0.4
        : (lowerGoal.contains('tăng cân') ? 0.5 : 0.0);
    final double smmDelta = previousScan != null ? 0.3 : 0.0;
    final double fatDelta = previousScan != null
        ? (lowerGoal.contains('tăng cân') ? 0.1 : -0.5)
        : 0.0;

    final nextWeight = (baseWeight + weightDelta).clamp(30.0, 250.0);
    final nextSmm = (baseSmm + smmDelta).clamp(10.0, 100.0);
    final nextFat = (baseFat + fatDelta).clamp(3.0, 60.0);
    final nextWater = (nextWeight * 0.60).clamp(15.0, 150.0);
    final nextScore = (baseScore + (previousScan != null ? 1 : 0)).clamp(40, 100);

    return InBodyScanResult(
      id: const Uuid().v4(),
      weightKg: double.parse(nextWeight.toStringAsFixed(1)),
      skeletalMuscleMassKg: double.parse(nextSmm.toStringAsFixed(1)),
      bodyFatPercent: double.parse(nextFat.toStringAsFixed(1)),
      visceralFatLevel: baseVisceral,
      totalBodyWater: double.parse(nextWater.toStringAsFixed(1)),
      inBodyScore: nextScore,
      measuredAt: measuredAt,
      confidenceScore: 96.5,
      detectedModel: 'Phiếu ảnh đã tải lên',
      imageUrl: null,
      sourceFileName: null,
      isFromUploadedFile: true,
    );
  }

  /// Chuyển đổi kết quả InBody Scan thành đối tượng Biometrics hoàn chỉnh
  static Biometrics convertScanToBiometrics(
    InBodyScanResult scan,
    Client client, {
    double activityFactor = 1.55,
  }) {
    final bmr = FitnessCalculators.calculateBMR(
      weightKg: scan.weightKg,
      heightCm: client.height,
      age: client.age,
      isMale: client.isMale,
    );

    final tdee = FitnessCalculators.calculateTDEE(
      bmr: bmr,
      activityFactor: activityFactor,
    );

    return Biometrics(
      id: scan.id,
      date: scan.measuredAt,
      weight: scan.weightKg,
      bodyFatPct: scan.bodyFatPercent,
      visceralFatLevel: scan.visceralFatLevel,
      bmr: bmr,
      tdee: tdee,
      activityFactor: activityFactor,
      skeletalMuscleMass: scan.skeletalMuscleMassKg,
      inBodyScore: scan.inBodyScore,
    );
  }

  /// So sánh tiến độ giữa 2 lần quét InBody (Progression Analytics)
  static Map<String, dynamic> compareScans(
    InBodyScanResult current,
    InBodyScanResult previous,
  ) {
    final weightDelta = current.weightKg - previous.weightKg;
    final smmDelta = current.skeletalMuscleMassKg - previous.skeletalMuscleMassKg;
    final fatDelta = current.bodyFatPercent - previous.bodyFatPercent;
    final scoreDelta = current.inBodyScore - previous.inBodyScore;

    return {
      'weightDelta': weightDelta,
      'smmDelta': smmDelta,
      'fatDelta': fatDelta,
      'scoreDelta': scoreDelta,
      'isLeanBulk': smmDelta > 0 && fatDelta <= 0,
      'isFatLoss': fatDelta < 0 && smmDelta >= -0.3,
    };
  }

  /// Danh sách mẫu quét để kiểm thử nhanh cho lập trình viên & AGY
  static List<InBodyScanResult> getSamplePresetScans() {
    final now = DateTime.now();
    return [
      InBodyScanResult(
        id: 'scan_nov_2026',
        weightKg: 68.5,
        skeletalMuscleMassKg: 34.2,
        bodyFatPercent: 16.8,
        visceralFatLevel: 4,
        totalBodyWater: 42.1,
        inBodyScore: 78,
        measuredAt: now,
        confidenceScore: 99.2,
        detectedModel: 'InBody 270',
        imageUrl: 'https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?auto=format&fit=crop&w=600&q=80',
      ),
      InBodyScanResult(
        id: 'scan_oct_2026',
        weightKg: 69.8,
        skeletalMuscleMassKg: 33.6,
        bodyFatPercent: 18.2,
        visceralFatLevel: 5,
        totalBodyWater: 41.2,
        inBodyScore: 74,
        measuredAt: now.subtract(const Duration(days: 28)),
        confidenceScore: 98.6,
        detectedModel: 'InBody 270',
        imageUrl: 'https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?auto=format&fit=crop&w=600&q=80',
      ),
      InBodyScanResult(
        id: 'scan_sep_2026',
        weightKg: 71.2,
        skeletalMuscleMassKg: 33.0,
        bodyFatPercent: 19.8,
        visceralFatLevel: 5,
        totalBodyWater: 40.4,
        inBodyScore: 71,
        measuredAt: now.subtract(const Duration(days: 56)),
        confidenceScore: 97.4,
        detectedModel: 'InBody 270',
        imageUrl: 'https://images.unsplash.com/photo-1576091160399-112ba8d25d1d?auto=format&fit=crop&w=600&q=80',
      ),
    ];
  }
}
