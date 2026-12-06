import 'package:cloud_firestore/cloud_firestore.dart';

class Biometrics {
  final String id;
  final DateTime date;
  final double weight; // kg
  final double? bodyFatPct; // %
  final int? visceralFatLevel; // 1-12
  final double bmr;
  final double tdee;
  final double activityFactor;
  final double? skeletalMuscleMass; // kg (SMM)
  final int? inBodyScore; // Điểm InBody (VD: 78/100)
  final String? inBodyImageUrl;
  final String? note; // Ghi chú (VD: Cân sáng khi đói, Cập nhật cân nặng nhanh)

  Biometrics({
    required this.id,
    required this.date,
    required this.weight,
    this.bodyFatPct,
    this.visceralFatLevel,
    required this.bmr,
    required this.tdee,
    this.activityFactor = 1.55,
    this.skeletalMuscleMass,
    this.inBodyScore,
    this.inBodyImageUrl,
    this.note,
  });

  /// Phân biệt phiếu InBody đầy đủ với bản ghi cập nhật cân nặng nhanh.
  bool get isFullInBodyScan =>
      skeletalMuscleMass != null || bodyFatPct != null || inBodyScore != null;

  /// Phân biệt bản ghi được đồng bộ từ màn chỉnh sửa/tạo hồ sơ học viên.
  bool get isProfileSync =>
      (note ?? '').startsWith('Cập nhật hồ sơ') ||
      (note ?? '').startsWith('Khởi tạo hồ sơ');

  /// Chuẩn hóa timestamp lần đo để nhiều lần cập nhật trong cùng ngày không bị gán 00:00:00
  /// và luôn sắp xếp mới nhất lên đầu (`b.date.compareTo(a.date)`).
  static DateTime normalizeMeasurementTimestamp(
    DateTime selectedDate,
    List<Biometrics> existingLogs,
  ) {
    final now = DateTime.now();
    DateTime candidate = (selectedDate.hour == 0 &&
            selectedDate.minute == 0 &&
            selectedDate.second == 0 &&
            selectedDate.millisecond == 0)
        ? DateTime(
            selectedDate.year,
            selectedDate.month,
            selectedDate.day,
            now.hour,
            now.minute,
            now.second,
            now.millisecond,
          )
        : selectedDate;

    DateTime? maxSameDay;
    for (final b in existingLogs) {
      if (b.date.year == candidate.year &&
          b.date.month == candidate.month &&
          b.date.day == candidate.day) {
        if (maxSameDay == null || b.date.isAfter(maxSameDay)) {
          maxSameDay = b.date;
        }
      }
    }
    if (maxSameDay != null && !candidate.isAfter(maxSameDay)) {
      candidate = maxSameDay.add(const Duration(seconds: 1));
    }
    return candidate;
  }

  /// Tổng hợp bản ghi hiệu dụng mới nhất: kết hợp cân nặng mới nhất với chỉ số SMM / % mỡ InBody gần nhất.
  static Biometrics compositeFromHistory(List<Biometrics> logs) {
    final sorted = List<Biometrics>.from(logs)
      ..sort((a, b) => b.date.compareTo(a.date));
    final newest = sorted.first;

    Biometrics? firstWhereMatch(bool Function(Biometrics b) test) {
      for (final b in sorted) {
        if (test(b)) return b;
      }
      return null;
    }

    final smmRef = firstWhereMatch((b) => b.skeletalMuscleMass != null);
    final bfRef = firstWhereMatch((b) => b.bodyFatPct != null);
    final viscRef = firstWhereMatch((b) => b.visceralFatLevel != null);
    final scoreRef = firstWhereMatch((b) => b.inBodyScore != null);

    double? effectiveSmm = newest.skeletalMuscleMass;
    if (effectiveSmm == null && smmRef != null) {
      final dw = newest.weight - smmRef.weight;
      final smmDeltaRatio = newest.weight >= smmRef.weight ? 0.35 : 0.15;
      effectiveSmm = double.parse(
        (smmRef.skeletalMuscleMass! + dw * smmDeltaRatio)
            .clamp(10.0, 90.0)
            .toStringAsFixed(1),
      );
    }

    double? effectiveBf = newest.bodyFatPct;
    if (effectiveBf == null &&
        bfRef != null &&
        bfRef.weight > 0 &&
        newest.weight > 0) {
      final dw = newest.weight - bfRef.weight;
      final fatDeltaRatio = newest.weight >= bfRef.weight ? 0.55 : 0.80;
      final prevFatKg = bfRef.weight * (bfRef.bodyFatPct! / 100.0);
      final estFatKg =
          (prevFatKg + dw * fatDeltaRatio).clamp(2.0, newest.weight * 0.60);
      effectiveBf = double.parse(
        ((estFatKg / newest.weight) * 100.0).clamp(4.0, 60.0).toStringAsFixed(1),
      );
    }

    return newest.copyWith(
      skeletalMuscleMass: effectiveSmm,
      bodyFatPct: effectiveBf,
      visceralFatLevel: newest.visceralFatLevel ?? viscRef?.visceralFatLevel,
      inBodyScore: newest.inBodyScore ?? scoreRef?.inBodyScore,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'date': Timestamp.fromDate(date),
      'weight': weight,
      'bodyFatPct': bodyFatPct,
      'visceralFatLevel': visceralFatLevel,
      'bmr': bmr,
      'tdee': tdee,
      'activityFactor': activityFactor,
      'skeletalMuscleMass': skeletalMuscleMass,
      'inBodyScore': inBodyScore,
      if (note != null && note!.trim().isNotEmpty) 'note': note,
    };
  }

  /// Chuyển đổi sang JSON thuần túy (lưu được vào SharedPreferences để bảo toàn lịch sử offline/refresh).
  Map<String, dynamic> toLocalJson() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'weight': weight,
      if (bodyFatPct != null) 'bodyFatPct': bodyFatPct,
      if (visceralFatLevel != null) 'visceralFatLevel': visceralFatLevel,
      'bmr': bmr,
      'tdee': tdee,
      'activityFactor': activityFactor,
      if (skeletalMuscleMass != null) 'skeletalMuscleMass': skeletalMuscleMass,
      if (inBodyScore != null) 'inBodyScore': inBodyScore,
      if (inBodyImageUrl != null && inBodyImageUrl!.isNotEmpty)
        'inBodyImageUrl': inBodyImageUrl,
      if (note != null && note!.trim().isNotEmpty) 'note': note,
    };
  }

  factory Biometrics.fromLocalJson(Map<String, dynamic> data) {
    final rawDate = data['date'];
    DateTime parsedDate;
    if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    } else if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else {
      parsedDate = DateTime.now();
    }
    return Biometrics(
      id: (data['id'] ?? '').toString(),
      date: parsedDate,
      weight: (data['weight'] as num?)?.toDouble() ?? 0.0,
      bodyFatPct: (data['bodyFatPct'] as num?)?.toDouble(),
      visceralFatLevel: (data['visceralFatLevel'] as num?)?.toInt(),
      bmr: (data['bmr'] as num?)?.toDouble() ?? 0.0,
      tdee: (data['tdee'] as num?)?.toDouble() ?? 0.0,
      activityFactor: (data['activityFactor'] as num?)?.toDouble() ?? 1.55,
      skeletalMuscleMass: (data['skeletalMuscleMass'] as num?)?.toDouble(),
      inBodyScore: (data['inBodyScore'] as num?)?.toInt(),
      inBodyImageUrl: data['inBodyImageUrl'] as String?,
      note: data['note'] as String?,
    );
  }

  factory Biometrics.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return Biometrics(
      id: doc.id,
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      weight: (data['weight'] as num?)?.toDouble() ?? 0.0,
      bodyFatPct: (data['bodyFatPct'] as num?)?.toDouble(),
      visceralFatLevel: (data['visceralFatLevel'] as num?)?.toInt(),
      bmr: (data['bmr'] as num?)?.toDouble() ?? 0.0,
      tdee: (data['tdee'] as num?)?.toDouble() ?? 0.0,
      activityFactor: (data['activityFactor'] as num?)?.toDouble() ?? 1.55,
      skeletalMuscleMass: (data['skeletalMuscleMass'] as num?)?.toDouble(),
      inBodyScore: (data['inBodyScore'] as num?)?.toInt(),
      inBodyImageUrl: data['inBodyImageUrl'],
      note: data['note'] as String?,
    );
  }

  Biometrics copyWith({
    String? id,
    DateTime? date,
    double? weight,
    double? bodyFatPct,
    int? visceralFatLevel,
    double? bmr,
    double? tdee,
    double? activityFactor,
    double? skeletalMuscleMass,
    int? inBodyScore,
    String? inBodyImageUrl,
    String? note,
  }) {
    return Biometrics(
      id: id ?? this.id,
      date: date ?? this.date,
      weight: weight ?? this.weight,
      bodyFatPct: bodyFatPct ?? this.bodyFatPct,
      visceralFatLevel: visceralFatLevel ?? this.visceralFatLevel,
      bmr: bmr ?? this.bmr,
      tdee: tdee ?? this.tdee,
      activityFactor: activityFactor ?? this.activityFactor,
      skeletalMuscleMass: skeletalMuscleMass ?? this.skeletalMuscleMass,
      inBodyScore: inBodyScore ?? this.inBodyScore,
      inBodyImageUrl: inBodyImageUrl ?? this.inBodyImageUrl,
      note: note ?? this.note,
    );
  }
}
