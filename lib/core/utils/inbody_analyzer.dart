import '../../models/biometrics.dart';
import '../../models/client.dart';

/// Xu hướng tiến triển thể hình giữa hai lần đo InBody liên tiếp.
enum InBodyProgressTrend {
  recomp,
  leanBulk,
  fatLoss,
  muscleGain,
  stable,
  needsAdjustment,
}

/// Đánh giá trạng thái hiện tại của học viên dựa trên lần đo InBody mới nhất.
class InBodyStatusAssessment {
  final double bmi;
  final String bmiLabel;
  final double? muscleRatioPct;
  final String muscleGrade;
  final String bodyFatGrade;
  final String visceralFatGrade;
  final String overallHeadline;
  final List<String> recommendations;

  const InBodyStatusAssessment({
    required this.bmi,
    required this.bmiLabel,
    required this.muscleRatioPct,
    required this.muscleGrade,
    required this.bodyFatGrade,
    required this.visceralFatGrade,
    required this.overallHeadline,
    required this.recommendations,
  });
}

/// So sánh chi tiết tiến độ giữa hai lần đo InBody (Mới nhất vs Trước đó).
class InBodyProgressComparison {
  final DateTime previousDate;
  final DateTime latestDate;
  final int daysBetween;
  final double previousWeight;
  final double latestWeight;
  final double weightDelta;
  final double? previousSmm;
  final double? latestSmm;
  final double? smmDelta;
  final double? previousBodyFatPct;
  final double? latestBodyFatPct;
  final double? bodyFatDelta;
  final int? previousVisceralFat;
  final int? latestVisceralFat;
  final int? visceralFatDelta;
  final int? previousScore;
  final int? latestScore;
  final int? scoreDelta;
  final double bmrDelta;
  final double tdeeDelta;
  final InBodyProgressTrend trend;
  final String verdictBadge;
  final String verdictSummary;

  const InBodyProgressComparison({
    required this.previousDate,
    required this.latestDate,
    required this.daysBetween,
    required this.previousWeight,
    required this.latestWeight,
    required this.weightDelta,
    this.previousSmm,
    this.latestSmm,
    this.smmDelta,
    this.previousBodyFatPct,
    this.latestBodyFatPct,
    this.bodyFatDelta,
    this.previousVisceralFat,
    this.latestVisceralFat,
    this.visceralFatDelta,
    this.previousScore,
    this.latestScore,
    this.scoreDelta,
    required this.bmrDelta,
    required this.tdeeDelta,
    required this.trend,
    required this.verdictBadge,
    required this.verdictSummary,
  });
}

/// Bộ phân tích chỉ số InBody thuần Dart (100% tương thích Web & Mobile).
class InBodyAnalyzer {
  InBodyAnalyzer._();

  static double _round1(double v) => (v * 10).roundToDouble() / 10;

  static String _formatSigned(double val, String unit) {
    final rounded = _round1(val);
    final sign = rounded > 0 ? '+' : '';
    final numStr = rounded % 1 == 0
        ? rounded.toInt().toString()
        : rounded.toStringAsFixed(1);
    return '$sign$numStr$unit';
  }

  /// Đánh giá toàn diện trạng thái hiện tại dựa trên `latest` và hồ sơ `client`.
  static InBodyStatusAssessment evaluateCurrentStatus({
    required Biometrics latest,
    required Client client,
  }) {
    final double heightM = client.height > 0 ? client.height / 100.0 : 0.0;
    final double rawBmi =
        (heightM > 0 && latest.weight > 0) ? latest.weight / (heightM * heightM) : 0.0;
    final double bmi = _round1(rawBmi);

    final String bmiLabel;
    if (rawBmi <= 0) {
      bmiLabel = 'Chưa rõ';
    } else if (rawBmi < 18.5) {
      bmiLabel = 'Thiếu cân';
    } else if (rawBmi < 23.0) {
      bmiLabel = 'Cân đối';
    } else if (rawBmi < 25.0) {
      bmiLabel = 'Thừa cân';
    } else {
      bmiLabel = 'Béo phì';
    }

    final double? muscleRatioPct =
        (latest.skeletalMuscleMass != null && latest.weight > 0)
            ? _round1((latest.skeletalMuscleMass! / latest.weight) * 100.0)
            : null;

    final String muscleGrade = _gradeMuscleRatio(
      muscleRatioPct: muscleRatioPct,
      isMale: client.isMale,
    );
    final String bodyFatGrade = _gradeBodyFat(
      bodyFatPct: latest.bodyFatPct,
      isMale: client.isMale,
    );
    final String visceralFatGrade = _gradeVisceralFat(latest.visceralFatLevel);

    final String overallHeadline = _buildOverallHeadline(
      bmiLabel: bmiLabel,
      muscleGrade: muscleGrade,
      bodyFatGrade: bodyFatGrade,
      visceralFatGrade: visceralFatGrade,
      primaryGoal: client.primaryGoal,
    );

    final List<String> recommendations = _buildRecommendations(
      latest: latest,
      client: client,
      bmiLabel: bmiLabel,
      muscleRatioPct: muscleRatioPct,
      muscleGrade: muscleGrade,
      bodyFatGrade: bodyFatGrade,
      visceralFatGrade: visceralFatGrade,
    );

    return InBodyStatusAssessment(
      bmi: bmi,
      bmiLabel: bmiLabel,
      muscleRatioPct: muscleRatioPct,
      muscleGrade: muscleGrade,
      bodyFatGrade: bodyFatGrade,
      visceralFatGrade: visceralFatGrade,
      overallHeadline: overallHeadline,
      recommendations: recommendations,
    );
  }

  static String _gradeMuscleRatio({
    required double? muscleRatioPct,
    required bool isMale,
  }) {
    if (muscleRatioPct == null) return 'Chưa có SMM';
    if (isMale) {
      if (muscleRatioPct >= 46.0) return 'Rất tốt';
      if (muscleRatioPct >= 42.0) return 'Khá tốt';
      if (muscleRatioPct >= 38.0) return 'Trung bình';
      return 'Cần tăng cơ';
    } else {
      if (muscleRatioPct >= 39.0) return 'Rất tốt';
      if (muscleRatioPct >= 35.0) return 'Khá tốt';
      if (muscleRatioPct >= 31.0) return 'Trung bình';
      return 'Cần tăng cơ';
    }
  }

  static String _gradeBodyFat({
    required double? bodyFatPct,
    required bool isMale,
  }) {
    if (bodyFatPct == null) return 'Chưa đo';
    if (isMale) {
      if (bodyFatPct < 12.0) return 'Rất săn chắc';
      if (bodyFatPct <= 18.0) return 'Chuẩn thể thao';
      if (bodyFatPct <= 23.0) return 'Trung bình';
      return 'Cần giảm mỡ';
    } else {
      if (bodyFatPct < 20.0) return 'Rất săn chắc';
      if (bodyFatPct <= 26.0) return 'Chuẩn thể thao';
      if (bodyFatPct <= 31.0) return 'Trung bình';
      return 'Cần giảm mỡ';
    }
  }

  static String _gradeVisceralFat(int? visceralFat) {
    if (visceralFat == null) return 'Chưa đo';
    if (visceralFat <= 9) return 'An toàn';
    if (visceralFat <= 14) return 'Cảnh báo nhẹ';
    return 'Nguy cơ cao';
  }

  static String _buildOverallHeadline({
    required String bmiLabel,
    required String muscleGrade,
    required String bodyFatGrade,
    required String visceralFatGrade,
    required String primaryGoal,
  }) {
    if (visceralFatGrade == 'Nguy cơ cao') {
      return 'Ưu tiên kiểm soát mỡ nội tạng & giảm mỡ an toàn';
    }
    if ((muscleGrade == 'Rất tốt' || muscleGrade == 'Khá tốt') &&
        (bodyFatGrade == 'Rất săn chắc' || bodyFatGrade == 'Chuẩn thể thao')) {
      return 'Hình thể nền tảng thể thao cân đối — tối ưu hiệu suất ($primaryGoal)';
    }
    if (muscleGrade == 'Cần tăng cơ' && bodyFatGrade == 'Cần giảm mỡ') {
      return 'Thừa mỡ thiếu cơ — phù hợp lộ trình Body Recomposition';
    }
    if (bodyFatGrade == 'Cần giảm mỡ') {
      return 'Tỷ lệ mỡ cao ($bmiLabel) — cần thâm hụt calo & giữ tạ nặng';
    }
    if (muscleGrade == 'Cần tăng cơ') {
      return 'Khối cơ xương còn thấp — tập trung Progressive Overload & Protein';
    }
    return 'Thể trạng $bmiLabel ($muscleGrade) — bám sát mục tiêu $primaryGoal';
  }

  static List<String> _buildRecommendations({
    required Biometrics latest,
    required Client client,
    required String bmiLabel,
    required double? muscleRatioPct,
    required String muscleGrade,
    required String bodyFatGrade,
    required String visceralFatGrade,
  }) {
    final List<String> recs = [];
    final String lowerGoal = client.primaryGoal.toLowerCase();

    if (visceralFatGrade == 'Nguy cơ cao' || visceralFatGrade == 'Cảnh báo nhẹ') {
      recs.add(
        'Mỡ nội tạng ở mức ${latest.visceralFatLevel} ($visceralFatGrade): thêm 2–3 buổi Cardio Zone 2 (25–30 phút) và hạn chế đường tinh luyện.',
      );
    }

    if (bodyFatGrade == 'Cần giảm mỡ') {
      final targetCutKcal =
          latest.tdee > 0 ? (latest.tdee - 350).round() : 1800;
      recs.add(
        'Duy trì nạp khoảng $targetCutKcal kcal/ngày (thâm hụt ~350 kcal) kèm 2.0g Protein/kg để siết mỡ mà không mất cơ.',
      );
    } else if (muscleGrade == 'Cần tăng cơ' || lowerGoal.contains('tăng cân')) {
      final targetBulkKcal =
          latest.tdee > 0 ? (latest.tdee + 250).round() : 2500;
      recs.add(
        'Ưu tiên Progressive Overload các bài Compound (Squat/Bench/Deadlift) và nạp ~${(latest.weight * 2.0).round()}g Protein với $targetBulkKcal kcal/ngày.',
      );
    } else if (lowerGoal.contains('sức mạnh')) {
      recs.add(
        'Nền cơ bắp ${muscleRatioPct != null ? '${muscleRatioPct.toStringAsFixed(1)}% BW' : muscleGrade}: giữ ngưỡng RPE 7.5–9 ở các bài chính và nạp đủ Carb quanh buổi tập.',
      );
    }

    if (recs.length < 2) {
      if (bmiLabel == 'Thiếu cân') {
        recs.add(
          'Cân nặng hiện ở ngưỡng thiếu cân (BMI ${latest.weight > 0 && client.height > 0 ? _round1(latest.weight / ((client.height / 100) * (client.height / 100))) : 0}): tăng dần +250–300 kcal/ngày từ thực phẩm giàu đạm & tinh bột chậm.',
        );
      } else {
        recs.add(
          'Duy trì 3–4 buổi kháng lực/tuần và đo lại InBody sau 3–4 tuần vào cùng khung giờ sáng để theo dõi biến động SMM & BF%.',
        );
      }
    }

    if (recs.length < 2) {
      recs.add(
        'Đảm bảo ngủ 7–8 tiếng/đêm và uống tối thiểu ${(latest.weight * 0.04).clamp(2.0, 4.0).toStringAsFixed(1)}L nước mỗi ngày để tối ưu phục hồi cơ.',
      );
    }

    return recs.take(3).toList();
  }

  /// So sánh tiến độ giữa `latest` và `previous`. Trả về `null` nếu chưa có lần đo trước đó.
  static InBodyProgressComparison? compareProgress({
    required Biometrics latest,
    required Biometrics? previous,
    required Client client,
  }) {
    if (previous == null) return null;

    final latestUtc = DateTime.utc(latest.date.year, latest.date.month, latest.date.day);
    final prevUtc = DateTime.utc(previous.date.year, previous.date.month, previous.date.day);
    final int daysBetween = latestUtc.difference(prevUtc).inDays.clamp(0, 36500);

    final double weightDelta = _round1(latest.weight - previous.weight);
    final double? smmDelta =
        (latest.skeletalMuscleMass != null && previous.skeletalMuscleMass != null)
            ? _round1(latest.skeletalMuscleMass! - previous.skeletalMuscleMass!)
            : null;
    final double? bodyFatDelta =
        (latest.bodyFatPct != null && previous.bodyFatPct != null)
            ? _round1(latest.bodyFatPct! - previous.bodyFatPct!)
            : null;
    final int? visceralFatDelta =
        (latest.visceralFatLevel != null && previous.visceralFatLevel != null)
            ? (latest.visceralFatLevel! - previous.visceralFatLevel!)
            : null;
    final int? scoreDelta =
        (latest.inBodyScore != null && previous.inBodyScore != null)
            ? (latest.inBodyScore! - previous.inBodyScore!)
            : null;
    final double bmrDelta = _round1(latest.bmr - previous.bmr);
    final double tdeeDelta = _round1(latest.tdee - previous.tdee);

    final bool wantsWeightGain =
        client.primaryGoal.toLowerCase().contains('tăng cân');

    final InBodyProgressTrend trend;
    if (smmDelta != null &&
        smmDelta >= 0.2 &&
        bodyFatDelta != null &&
        bodyFatDelta <= -0.3) {
      trend = InBodyProgressTrend.recomp;
    } else if (smmDelta != null &&
        smmDelta >= 0.2 &&
        (bodyFatDelta == null || bodyFatDelta <= 0.3)) {
      trend = InBodyProgressTrend.leanBulk;
    } else if (bodyFatDelta != null &&
        bodyFatDelta <= -0.4 &&
        (smmDelta == null || smmDelta >= -0.3)) {
      trend = InBodyProgressTrend.fatLoss;
    } else if (smmDelta != null && smmDelta >= 0.2) {
      trend = InBodyProgressTrend.muscleGain;
    } else if ((smmDelta != null && smmDelta <= -0.4) ||
        (bodyFatDelta != null && bodyFatDelta >= 0.8 && !wantsWeightGain)) {
      trend = InBodyProgressTrend.needsAdjustment;
    } else {
      trend = InBodyProgressTrend.stable;
    }

    final String verdictBadge;
    switch (trend) {
      case InBodyProgressTrend.recomp:
        verdictBadge = 'BODY RECOMP';
        break;
      case InBodyProgressTrend.leanBulk:
        verdictBadge = 'LEAN BULK';
        break;
      case InBodyProgressTrend.fatLoss:
        verdictBadge = 'GIẢM MỠ GIỮ CƠ';
        break;
      case InBodyProgressTrend.muscleGain:
        verdictBadge = 'TĂNG CƠ TỐT';
        break;
      case InBodyProgressTrend.needsAdjustment:
        verdictBadge = 'CẦN ĐIỀU CHỈNH';
        break;
      case InBodyProgressTrend.stable:
        verdictBadge = 'ỔN ĐỊNH';
        break;
    }

    final List<String> parts = [];
    if (smmDelta != null) {
      parts.add('SMM ${_formatSigned(smmDelta, 'kg')}');
    }
    if (bodyFatDelta != null) {
      parts.add('Mỡ ${_formatSigned(bodyFatDelta, '%')}');
    }
    parts.add('Cân nặng ${_formatSigned(weightDelta, 'kg')}');

    final String timeSpanLabel = daysBetween > 0 ? 'Sau $daysBetween ngày' : 'So với lần trước';
    final String verdictSummary = '$timeSpanLabel: ${parts.join(' • ')}.';

    return InBodyProgressComparison(
      previousDate: previous.date,
      latestDate: latest.date,
      daysBetween: daysBetween,
      previousWeight: previous.weight,
      latestWeight: latest.weight,
      weightDelta: weightDelta,
      previousSmm: previous.skeletalMuscleMass,
      latestSmm: latest.skeletalMuscleMass,
      smmDelta: smmDelta,
      previousBodyFatPct: previous.bodyFatPct,
      latestBodyFatPct: latest.bodyFatPct,
      bodyFatDelta: bodyFatDelta,
      previousVisceralFat: previous.visceralFatLevel,
      latestVisceralFat: latest.visceralFatLevel,
      visceralFatDelta: visceralFatDelta,
      previousScore: previous.inBodyScore,
      latestScore: latest.inBodyScore,
      scoreDelta: scoreDelta,
      bmrDelta: bmrDelta,
      tdeeDelta: tdeeDelta,
      trend: trend,
      verdictBadge: verdictBadge,
      verdictSummary: verdictSummary,
    );
  }

  /// Trích xuất ngày đo InBody từ tên file ảnh tải lên (VD: `inbody_2026-11-18.jpg`, `18_11_2026.png`, `20261118.jpg`).
  static DateTime? inferDateFromFileName(String fileName) {
    if (fileName.trim().isEmpty) return null;

    DateTime? tryBuild(int year, int month, int day) {
      if (year < 2020 || year > 2035) return null;
      if (month < 1 || month > 12) return null;
      if (day < 1 || day > 31) return null;
      final dt = DateTime(year, month, day);
      if (dt.year != year || dt.month != month || dt.day != day) return null;
      return dt;
    }

    // 1. YYYY-MM-DD / YYYY_MM_DD / YYYY.MM.DD
    final ymdSep = RegExp(r'(?<!\d)(20\d{2})[-_.](\d{1,2})[-_.](\d{1,2})(?!\d)');
    final m1 = ymdSep.firstMatch(fileName);
    if (m1 != null) {
      final dt = tryBuild(
        int.parse(m1.group(1)!),
        int.parse(m1.group(2)!),
        int.parse(m1.group(3)!),
      );
      if (dt != null) return dt;
    }

    // 2. DD-MM-YYYY / DD_MM_YYYY / DD.MM.YYYY
    final dmySep = RegExp(r'(?<!\d)(\d{1,2})[-_.](\d{1,2})[-_.](20\d{2})(?!\d)');
    final m2 = dmySep.firstMatch(fileName);
    if (m2 != null) {
      final dt = tryBuild(
        int.parse(m2.group(3)!),
        int.parse(m2.group(2)!),
        int.parse(m2.group(1)!),
      );
      if (dt != null) return dt;
    }

    // 3. YYYYMMDD
    final ymdCompact = RegExp(r'(?<!\d)(20\d{2})(\d{2})(\d{2})(?!\d)');
    final m3 = ymdCompact.firstMatch(fileName);
    if (m3 != null) {
      final dt = tryBuild(
        int.parse(m3.group(1)!),
        int.parse(m3.group(2)!),
        int.parse(m3.group(3)!),
      );
      if (dt != null) return dt;
    }

    return null;
  }
}
