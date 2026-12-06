import '../../models/biometrics.dart';
import '../../models/client.dart';
import 'exercise_classifier.dart';

/// Vai trò cơ sinh học của bài tập trong chiến lược Quá tải tăng tiến (Progressive Overload).
enum ExerciseOverloadRole {
  /// Bài đa khớp chủ lực (Squat, RDL, Deadlift, Bench, Row, OHP, Hip Thrust, Leg Press, Pulldown):
  /// Áp dụng tăng tạ/e1RM trực tiếp (trong ngưỡng trần an toàn theo thể trọng).
  primaryCompound,

  /// Bài đa khớp phụ / đơn phương (Bulgarian Split Squat, Lunge, DB Press, Machine Press):
  /// Ưu tiên Double Progression (đạt đỉnh rep trước khi nhích tạ).
  secondaryCompound,

  /// Bài cô lập đơn khớp (Lateral Raise, Rear Delt Fly, Curl, Pushdown, Leg Ext/Curl...):
  /// KHÔNG ép tăng tạ thuần túy; ưu tiên Reps, Tempo, ROM & kiểm soát khớp/gân.
  isolationAccessory,

  /// Bài trọng lượng cơ thể / Core (Plank, Dead Bug, Crunch, Ab Wheel...):
  /// Đánh giá qua Reps / Time / Control, không đo bằng kg tạ.
  coreBodyweight,
}

extension ExerciseOverloadRoleX on ExerciseOverloadRole {
  bool get isCompoundOverloadTarget =>
      this == ExerciseOverloadRole.primaryCompound ||
      this == ExerciseOverloadRole.secondaryCompound;

  bool get usesWeightProgressiveOverload =>
      this == ExerciseOverloadRole.primaryCompound;

  String get labelVi {
    switch (this) {
      case ExerciseOverloadRole.primaryCompound:
        return 'Bài chính (Overload)';
      case ExerciseOverloadRole.secondaryCompound:
        return 'Bài phụ đa khớp';
      case ExerciseOverloadRole.isolationAccessory:
        return 'Cô lập • Kiểm soát';
      case ExerciseOverloadRole.coreBodyweight:
        return 'Core / Bodyweight';
    }
  }
}

/// Phân vùng an toàn mức tạ hiện tại so với thể trạng & cơ cấu cơ thể học viên.
enum LoadSafetyZone {
  belowStarter,
  progressiveZone,
  optimalCeilingZone,
  injuryRiskZone,
}

/// Xu hướng biến động cân nặng từ lịch sử InBody / Cân nặng.
enum WeightTrendPhase {
  stable,
  leanGain,
  rapidBulk,
  steadyCut,
  rapidCut,
}

/// Tóm tắt quỹ đạo cân nặng & hệ số điều tiết mức tạ khuyến nghị.
class WeightTrajectorySummary {
  final double latestWeightKg;
  final double? previousWeightKg;
  final double? baselineWeightKg;
  final double recentDeltaKg;
  final double totalDeltaKg;
  final double weeklyVelocityKg;
  final int entriesCount;
  final WeightTrendPhase phase;
  final double trendLoadFactor;
  final double trendCeilingFactor;
  final double progressionMaxRpe;
  final String summaryVi;

  const WeightTrajectorySummary({
    required this.latestWeightKg,
    this.previousWeightKg,
    this.baselineWeightKg,
    required this.recentDeltaKg,
    required this.totalDeltaKg,
    required this.weeklyVelocityKg,
    required this.entriesCount,
    required this.phase,
    required this.trendLoadFactor,
    required this.trendCeilingFactor,
    required this.progressionMaxRpe,
    required this.summaryVi,
  });
}

/// Hồ sơ sức tải cơ học ước tính dựa trên nhân trắc học & InBody của học viên.
class BodyCapacityProfile {
  final double actualWeightKg;
  final double effectiveMassKg;
  final double heightCm;
  final double bmi;
  final int age;
  final bool isMale;
  final double? bodyFatPct;
  final double? skeletalMuscleMassKg;
  final double ageFactor;
  final double injuryFactor;
  final double experienceStarterFactor;
  final double experienceCeilingFactor;
  final bool hasInjuryCaution;
  final bool hasExplicitClientData;
  final WeightTrajectorySummary? weightTrajectory;
  final String profileSummaryVi;

  const BodyCapacityProfile({
    required this.actualWeightKg,
    required this.effectiveMassKg,
    required this.heightCm,
    required this.bmi,
    required this.age,
    required this.isMale,
    this.bodyFatPct,
    this.skeletalMuscleMassKg,
    required this.ageFactor,
    required this.injuryFactor,
    required this.experienceStarterFactor,
    required this.experienceCeilingFactor,
    required this.hasInjuryCaution,
    required this.hasExplicitClientData,
    this.weightTrajectory,
    required this.profileSummaryVi,
  });
}

/// Kết quả lượng giá ngưỡng tạ an toàn & chiến lược tăng tải cho một bài tập cụ thể.
class ExerciseLoadAssessment {
  final ExerciseOverloadRole role;
  final BodyCapacityProfile body;
  final double starterWorkingKg;
  final double optimalWorkingMaxKg;
  final double injuryRiskCeilingKg;
  final double structural1RmCeilingKg;
  final double currentRelativeBwRatio;
  final LoadSafetyZone zone;
  final int repRangeMin;
  final int repRangeMax;
  final double recommendedStepKg;
  final String safetySummaryVi;

  const ExerciseLoadAssessment({
    required this.role,
    required this.body,
    required this.starterWorkingKg,
    required this.optimalWorkingMaxKg,
    required this.injuryRiskCeilingKg,
    required this.structural1RmCeilingKg,
    required this.currentRelativeBwRatio,
    required this.zone,
    required this.repRangeMin,
    required this.repRangeMax,
    required this.recommendedStepKg,
    required this.safetySummaryVi,
  });
}

class _BiomechRatioSpec {
  final double starterMult;
  final double optimalMaxMult;
  final double ceilingMult;
  final double femaleRatio;
  final int repMin;
  final int repMax;
  final double minStepKg;

  const _BiomechRatioSpec({
    required this.starterMult,
    required this.optimalMaxMult,
    required this.ceilingMult,
    required this.femaleRatio,
    required this.repMin,
    required this.repMax,
    required this.minStepKg,
  });
}

/// Chuẩn cơ sinh học S&C: phân loại vai trò bài tập & tính trần tải an toàn theo thể trạng cơ thể.
class BiomechanicalLoadStandards {
  static const List<String> _isolationKeywords = [
    'lateral raise',
    'side raise',
    'front raise',
    'rear delt',
    'reverse fly',
    'face pull',
    'rotator cuff',
    'external rotation',
    'shrug',
    'fly',
    'pec deck',
    'crossover',
    'pullover',
    'curl',
    'extension',
    'pushdown',
    'pressdown',
    'kickback',
    'skullcrusher',
    'skull crusher',
    'abduction',
    'abductor',
    'adduction',
    'adductor',
    'clamshell',
    'calf',
    'tibialis',
    'forearm',
  ];

  static const List<String> _coreKeywords = [
    'plank',
    'dead bug',
    'bird dog',
    'crunch',
    'sit-up',
    'sit up',
    'ab wheel',
    'hanging leg raise',
    'leg raise',
    'pallof',
    'russian twist',
    'mountain climber',
    'hollow',
    'vacuum',
    'bicycle',
  ];

  static const List<String> _secondaryCompoundKeywords = [
    'bulgarian',
    'split squat',
    'goblet',
    'sissy',
    'lunge',
    'step-up',
    'step up',
    'single-leg',
    'single leg',
    'sl rdl',
    'one-arm',
    'one arm',
    'arnold',
    'push-up',
    'push up',
  ];

  static const List<String> _primaryCompoundKeywords = [
    'squat',
    'deadlift',
    'rdl',
    'hip thrust',
    'leg press',
    'bench press',
    'incline bench',
    'incline barbell',
    'incline dumbbell press',
    'dumbbell bench press',
    'overhead press',
    'overhead shoulder press',
    'military press',
    'barbell shoulder press',
    'barbell row',
    'pendlay row',
    't-bar row',
    'lat pulldown',
    'pull-up',
    'pullup',
    'chin-up',
    'chinup',
    'seated cable row',
    'chest-supported row',
    'dip',
  ];

  static const List<String> _injuryNoteKeywords = [
    'thoát vị',
    'thoái hóa',
    'thoai hoa',
    'đau lưng',
    'võng lưng',
    'đau gối',
    'đau vai',
    'dây chằng',
    'chấn thương',
    'gai cột sống',
    'lệch',
    'hernia',
    'injury',
  ];

  /// Phân loại vai trò Quá tải tăng tiến chuẩn xác cho từng bài tập.
  static ExerciseOverloadRole classifyRole({
    required String exerciseName,
    String primaryMuscle = '',
    String category = '',
    String equipment = '',
  }) {
    final lowerName =
        ExerciseClassifier.cleanExerciseName(exerciseName).toLowerCase();
    final lowerCat = category.trim().toLowerCase();
    final lowerEq = equipment.trim().toLowerCase();
    final lowerMuscle = primaryMuscle.trim().toLowerCase();

    // 1. Core / Bodyweight (kiểm tra trước)
    final isWeightedBodyweightCompound = (lowerName.contains('pull-up') ||
            lowerName.contains('pullup') ||
            lowerName.contains('chin-up') ||
            lowerName.contains('chinup') ||
            lowerName.contains('dip')) &&
        !lowerEq.contains('bodyweight');

    if ((lowerEq.contains('bodyweight') && !isWeightedBodyweightCompound) ||
        lowerMuscle == 'bụng' ||
        lowerMuscle == 'core' ||
        lowerCat == 'core' ||
        _coreKeywords.any(lowerName.contains)) {
      return ExerciseOverloadRole.coreBodyweight;
    }

    // 2. Cô lập đơn khớp (kiểm tra TRƯỚC từ khóa compound để tránh nhầm Leg Ext / Pushdown)
    if (lowerCat == 'isolation' || _isolationKeywords.any(lowerName.contains)) {
      return ExerciseOverloadRole.isolationAccessory;
    }

    // 3. Đa khớp phụ / đơn phương / máy đẩy thân trên
    if (_secondaryCompoundKeywords.any(lowerName.contains)) {
      return ExerciseOverloadRole.secondaryCompound;
    }

    if (lowerEq.contains('machine') &&
        !lowerName.contains('leg press') &&
        !lowerName.contains('hack squat') &&
        !lowerName.contains('hip thrust') &&
        (lowerName.contains('chest press') ||
            lowerName.contains('shoulder press'))) {
      return ExerciseOverloadRole.secondaryCompound;
    }

    // 4. Đa khớp chủ lực (Squat, RDL, Deadlift, Bench, Row, OHP, Hip Thrust, Leg Press, Pulldown)
    if (_primaryCompoundKeywords.any(lowerName.contains)) {
      return ExerciseOverloadRole.primaryCompound;
    }

    return ExerciseOverloadRole.secondaryCompound;
  }

  static double _round1(double v) => (v * 10).roundToDouble() / 10;

  static String _fmtSignedKg(double val) {
    final r = _round1(val);
    final sign = r > 0 ? '+' : '';
    final str = r % 1 == 0 ? r.toInt().toString() : r.toStringAsFixed(1);
    return '$sign$str kg';
  }

  /// Phân tích xu hướng thay đổi cân nặng từ chuỗi lịch sử đo InBody / Cân nặng.
  static WeightTrajectorySummary analyzeWeightTrajectory({
    List<Biometrics>? biometricsHistory,
    Biometrics? latestBiometrics,
    Client? client,
    double? fallbackWeightKg,
  }) {
    final rawValid = <Biometrics>[];
    if (biometricsHistory != null) {
      for (final b in biometricsHistory) {
        if (b.weight >= 25 && b.weight <= 250) {
          rawValid.add(b);
        }
      }
    }
    if (rawValid.isEmpty &&
        latestBiometrics != null &&
        latestBiometrics.weight >= 25 &&
        latestBiometrics.weight <= 250) {
      rawValid.add(latestBiometrics);
    }

    rawValid.sort((a, b) => a.date.compareTo(b.date));

    final bool isMale = client?.isMale ?? true;
    final double latestWeightKg;
    if (rawValid.isNotEmpty) {
      latestWeightKg = rawValid.last.weight;
    } else if (client?.weight != null &&
        client!.weight! >= 25 &&
        client.weight! <= 250) {
      latestWeightKg = client.weight!;
    } else if (fallbackWeightKg != null &&
        fallbackWeightKg >= 25 &&
        fallbackWeightKg <= 250) {
      latestWeightKg = fallbackWeightKg;
    } else {
      latestWeightKg = isMale ? 68.0 : 54.0;
    }

    final double? previousWeightKg =
        rawValid.length >= 2 ? rawValid[rawValid.length - 2].weight : null;
    final double? baselineWeightKg =
        rawValid.isNotEmpty ? rawValid.first.weight : null;
    final double recentDeltaKg = previousWeightKg != null
        ? _round1(latestWeightKg - previousWeightKg)
        : 0.0;
    final double totalDeltaKg = baselineWeightKg != null
        ? _round1(latestWeightKg - baselineWeightKg)
        : 0.0;

    double weeklyVelocityKg = 0.0;
    if (rawValid.length >= 2) {
      final latestEntry = rawValid.last;
      final latestUtc = DateTime.utc(
          latestEntry.date.year, latestEntry.date.month, latestEntry.date.day);

      Biometrics ref = rawValid[rawValid.length - 2];
      for (final candidate in rawValid) {
        if (identical(candidate, latestEntry)) continue;
        final candUtc = DateTime.utc(
            candidate.date.year, candidate.date.month, candidate.date.day);
        final days = latestUtc.difference(candUtc).inDays;
        if (days >= 7 && days <= 35) {
          ref = candidate;
          break;
        }
      }

      final refUtc =
          DateTime.utc(ref.date.year, ref.date.month, ref.date.day);
      final diffDays = latestUtc.difference(refUtc).inDays.abs();
      final dw = latestEntry.weight - ref.weight;
      if (diffDays == 0) {
        weeklyVelocityKg = 0.0;
      } else if (diffDays < 4) {
        weeklyVelocityKg = dw * (diffDays / 7.0);
      } else {
        weeklyVelocityKg = (dw / diffDays) * 7.0;
      }
      weeklyVelocityKg = double.parse(weeklyVelocityKg.toStringAsFixed(2));
    }

    final double pctFromPrev = (previousWeightKg != null && previousWeightKg > 0)
        ? ((latestWeightKg - previousWeightKg) / previousWeightKg) * 100.0
        : 0.0;

    final WeightTrendPhase phase;
    final double trendLoadFactor;
    final double trendCeilingFactor;
    final double progressionMaxRpe;
    final String summaryVi;

    if (rawValid.length >= 2 &&
        (weeklyVelocityKg <= -0.65 || pctFromPrev <= -4.0)) {
      phase = WeightTrendPhase.rapidCut;
      trendLoadFactor = 0.96;
      trendCeilingFactor = 0.94;
      progressionMaxRpe = 7.0;
      summaryVi =
          'Giảm cân nhanh (${_fmtSignedKg(recentDeltaKg)}) • Giữ tạ bảo vệ khớp';
    } else if (rawValid.length >= 2 && weeklyVelocityKg <= -0.18) {
      phase = WeightTrendPhase.steadyCut;
      trendLoadFactor = 0.99;
      trendCeilingFactor = 0.98;
      progressionMaxRpe = 7.2;
      summaryVi = 'Giảm cân kiểm soát (${_fmtSignedKg(totalDeltaKg)})';
    } else if (rawValid.length >= 2 && weeklyVelocityKg >= 0.65) {
      phase = WeightTrendPhase.rapidBulk;
      trendLoadFactor = 1.00;
      trendCeilingFactor = 1.00;
      progressionMaxRpe = 7.5;
      summaryVi =
          'Tăng cân nhanh (${_fmtSignedKg(recentDeltaKg)}) • Kiểm soát tải khớp';
    } else if (rawValid.length >= 2 && weeklyVelocityKg >= 0.12) {
      phase = WeightTrendPhase.leanGain;
      trendLoadFactor = 1.02;
      trendCeilingFactor = 1.03;
      progressionMaxRpe = 7.5;
      summaryVi =
          'Tăng cân ổn định (${_fmtSignedKg(totalDeltaKg)}) • Thuận lợi tăng tải';
    } else {
      phase = WeightTrendPhase.stable;
      trendLoadFactor = 1.00;
      trendCeilingFactor = 1.00;
      progressionMaxRpe = 7.5;
      summaryVi = rawValid.length >= 2
          ? 'Cân nặng ổn định (${_fmtKg(latestWeightKg)})'
          : 'Mốc cân nặng ${_fmtKg(latestWeightKg)}';
    }

    return WeightTrajectorySummary(
      latestWeightKg: latestWeightKg,
      previousWeightKg: previousWeightKg,
      baselineWeightKg: baselineWeightKg,
      recentDeltaKg: recentDeltaKg,
      totalDeltaKg: totalDeltaKg,
      weeklyVelocityKg: weeklyVelocityKg,
      entriesCount: rawValid.length,
      phase: phase,
      trendLoadFactor: trendLoadFactor,
      trendCeilingFactor: trendCeilingFactor,
      progressionMaxRpe: progressionMaxRpe,
      summaryVi: summaryVi,
    );
  }

  /// Tra cứu cân nặng cơ thể của học viên tại thời điểm diễn ra một buổi tập trong lịch sử.
  static double resolveWeightAtDate({
    DateTime? date,
    List<Biometrics>? biometricsHistory,
    required double fallbackWeightKg,
  }) {
    if (date == null ||
        biometricsHistory == null ||
        biometricsHistory.isEmpty) {
      return fallbackWeightKg;
    }

    final valid = biometricsHistory
        .where((b) => b.weight >= 25 && b.weight <= 250)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    if (valid.isEmpty) return fallbackWeightKg;

    final cutoff = date.add(const Duration(hours: 12));
    Biometrics? matched;
    for (final entry in valid) {
      if (!entry.date.isAfter(cutoff)) {
        matched = entry;
      } else {
        break;
      }
    }
    return matched?.weight ?? valid.first.weight;
  }

  /// Giải mã năng lực chịu tải hiệu dụng dựa trên cân nặng, lịch sử cân nặng, InBody (SMM, % mỡ), tuổi & ghi chú chấn thương.
  static BodyCapacityProfile resolveBodyProfile({
    Client? client,
    Biometrics? latestBiometrics,
    List<Biometrics>? biometricsHistory,
    double? fallbackWeightKg,
  }) {
    final bool hasHistory =
        biometricsHistory != null && biometricsHistory.isNotEmpty;
    final Biometrics? effectiveBio = hasHistory
        ? Biometrics.compositeFromHistory(biometricsHistory)
        : latestBiometrics;

    final trajectory = analyzeWeightTrajectory(
      biometricsHistory: biometricsHistory,
      latestBiometrics: effectiveBio,
      client: client,
      fallbackWeightKg: fallbackWeightKg,
    );

    final bool hasExplicitClientData = client != null ||
        effectiveBio != null ||
        hasHistory ||
        (fallbackWeightKg != null && fallbackWeightKg > 30);
    final bool isMale = client?.isMale ?? true;

    int age = 28;
    if (client != null &&
        client.birthYear >= 1930 &&
        client.birthYear <= DateTime.now().year) {
      age = (DateTime.now().year - client.birthYear).clamp(12, 90);
    }

    double heightCm = isMale ? 172.0 : 160.0;
    if (client != null && client.height >= 120 && client.height <= 230) {
      heightCm = client.height;
    }
    final double heightM = heightCm / 100.0;
    final double defaultRefWeight =
        heightM * heightM * (isMale ? 24.0 : 21.5);

    double actualWeightKg;
    if (effectiveBio != null &&
        effectiveBio.weight >= 30 &&
        effectiveBio.weight <= 250) {
      actualWeightKg = effectiveBio.weight;
    } else if (client?.weight != null &&
        client!.weight! >= 30 &&
        client.weight! <= 250) {
      actualWeightKg = client.weight!;
    } else if (fallbackWeightKg != null &&
        fallbackWeightKg >= 30 &&
        fallbackWeightKg <= 250) {
      actualWeightKg = fallbackWeightKg;
    } else {
      actualWeightKg = double.parse(defaultRefWeight.toStringAsFixed(1));
    }

    final double bmi = actualWeightKg / (heightM * heightM);

    // Khối lượng cơ học hiệu dụng (chiết khấu mỡ thừa khi % mỡ cao hoặc BMI cao)
    final double refBf = isMale ? 16.0 : 24.0;
    final double? rawBf = effectiveBio?.bodyFatPct;
    final double? validBf =
        (rawBf != null && rawBf >= 4.0 && rawBf <= 60.0) ? rawBf : null;

    double effectiveMassKg;
    if (validBf != null) {
      final leanMass = actualWeightKg * (1.0 - validBf / 100.0);
      final leanEqMass = leanMass / (1.0 - refBf / 100.0);
      if (validBf > (isMale ? 22.0 : 30.0)) {
        effectiveMassKg = (0.80 * leanEqMass + 0.20 * actualWeightKg)
            .clamp(32.0, actualWeightKg);
      } else {
        effectiveMassKg =
            (0.65 * leanEqMass + 0.35 * actualWeightKg).clamp(32.0, 140.0);
      }
    } else {
      final healthyMaxWeight = heightM * heightM * (isMale ? 24.8 : 23.2);
      if (actualWeightKg > healthyMaxWeight) {
        effectiveMassKg =
            healthyMaxWeight + (actualWeightKg - healthyMaxWeight) * 0.30;
      } else {
        effectiveMassKg = actualWeightKg;
      }
    }

    final double? rawSmm = effectiveBio?.skeletalMuscleMass;
    final double? validSmm =
        (rawSmm != null && rawSmm > 10.0 && rawSmm <= 90.0) ? rawSmm : null;
    if (validSmm != null) {
      final expectedSmm = effectiveMassKg * (isMale ? 0.44 : 0.36);
      final smmFactor = (validSmm / expectedSmm).clamp(0.80, 1.16);
      effectiveMassKg *= smmFactor;
    }

    final double ageFactor;
    if (age < 18) {
      ageFactor = 0.82;
    } else if (age <= 35) {
      ageFactor = 1.00;
    } else if (age <= 45) {
      ageFactor = 0.92;
    } else if (age <= 55) {
      ageFactor = 0.83;
    } else {
      ageFactor = 0.72;
    }

    final lowerNotes = (client?.notes ?? '').toLowerCase();
    final bool hasInjuryCaution =
        _injuryNoteKeywords.any(lowerNotes.contains);
    final double injuryFactor = hasInjuryCaution ? 0.82 : 1.00;

    final int cycle = client?.cycleNumber ?? 1;
    final double experienceStarterFactor = client == null
        ? 1.00
        : (cycle <= 1 ? 0.90 : (cycle == 2 ? 0.97 : 1.03));
    final double experienceCeilingFactor =
        (client != null && cycle >= 3) ? 1.05 : 1.00;

    final List<String> tags = [
      '${actualWeightKg % 1 == 0 ? actualWeightKg.toInt() : actualWeightKg.toStringAsFixed(1)}kg',
      if (validSmm != null) 'SMM ${validSmm.toStringAsFixed(1)}kg',
      if (validBf != null) 'Mỡ ${validBf.toStringAsFixed(0)}%',
      if (age >= 36) '$age tuổi',
      if (hasInjuryCaution) 'Bảo vệ chấn thương',
    ];

    return BodyCapacityProfile(
      actualWeightKg: actualWeightKg,
      effectiveMassKg: double.parse(effectiveMassKg.toStringAsFixed(1)),
      heightCm: heightCm,
      bmi: double.parse(bmi.toStringAsFixed(1)),
      age: age,
      isMale: isMale,
      bodyFatPct: validBf,
      skeletalMuscleMassKg: validSmm,
      ageFactor: ageFactor,
      injuryFactor: injuryFactor,
      experienceStarterFactor: experienceStarterFactor,
      experienceCeilingFactor: experienceCeilingFactor,
      hasInjuryCaution: hasInjuryCaution,
      hasExplicitClientData: hasExplicitClientData,
      weightTrajectory: trajectory,
      profileSummaryVi: tags.join(' • '),
    );
  }

  /// Đánh giá mức tạ khởi điểm, vùng tải tối ưu và trần rủi ro chấn thương cho một bài tập.
  static ExerciseLoadAssessment assessExerciseLoad({
    required String exerciseName,
    String primaryMuscle = '',
    String equipment = '',
    String category = '',
    double currentWorkingKg = 0.0,
    Client? client,
    Biometrics? latestBiometrics,
    List<Biometrics>? biometricsHistory,
    double? fallbackWeightKg,
  }) {
    final role = classifyRole(
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
      category: category,
      equipment: equipment,
    );
    final body = resolveBodyProfile(
      client: client,
      latestBiometrics: latestBiometrics,
      biometricsHistory: biometricsHistory,
      fallbackWeightKg: fallbackWeightKg,
    );

    if (role == ExerciseOverloadRole.coreBodyweight) {
      return ExerciseLoadAssessment(
        role: role,
        body: body,
        starterWorkingKg: 0.0,
        optimalWorkingMaxKg: 0.0,
        injuryRiskCeilingKg: 0.0,
        structural1RmCeilingKg: 0.0,
        currentRelativeBwRatio: 0.0,
        zone: LoadSafetyZone.progressiveZone,
        repRangeMin: 12,
        repRangeMax: 20,
        recommendedStepKg: 1.0,
        safetySummaryVi:
            'Core / Bodyweight: ưu tiên kiểm soát trục cột sống & tăng Reps/Time.',
      );
    }

    final lowerName =
        ExerciseClassifier.cleanExerciseName(exerciseName).toLowerCase();
    final lowerEq = equipment.trim().toLowerCase();
    final spec = _specForExercise(
      lowerName: lowerName,
      lowerEq: lowerEq,
      primaryMuscle: primaryMuscle.trim().toLowerCase(),
      role: role,
    );

    final double genderFactor = body.isMale ? 1.0 : spec.femaleRatio;
    final double baseScale =
        body.effectiveMassKg * genderFactor * body.ageFactor * body.injuryFactor;
    final double trendLoad = body.weightTrajectory?.trendLoadFactor ?? 1.0;
    final double trendCeiling =
        body.weightTrajectory?.trendCeilingFactor ?? 1.0;

    final double starterStep =
        (baseScale * spec.starterMult) >= 20.0 ? 2.5 : 1.0;
    final double starterWorkingKg = _roundToStep(
      baseScale * spec.starterMult * body.experienceStarterFactor * trendLoad,
      starterStep,
    );
    final double optimalWorkingMaxKg = _roundToStep(
      baseScale *
          spec.optimalMaxMult *
          body.experienceCeilingFactor *
          trendCeiling,
      spec.minStepKg,
    );
    double injuryRiskCeilingKg = _roundToStep(
      baseScale *
          spec.ceilingMult *
          body.experienceCeilingFactor *
          trendCeiling,
      spec.minStepKg,
    );
    if (injuryRiskCeilingKg < optimalWorkingMaxKg + spec.minStepKg) {
      injuryRiskCeilingKg =
          _roundToStep(optimalWorkingMaxKg + spec.minStepKg, spec.minStepKg);
    }

    final double ceiling1RmMult =
        role.isCompoundOverloadTarget ? 1.28 : 1.20;
    final double structural1RmCeilingKg = _roundToStep(
      injuryRiskCeilingKg * ceiling1RmMult,
      spec.minStepKg,
    );

    final double relativeRatio = (body.actualWeightKg > 0 && currentWorkingKg > 0)
        ? currentWorkingKg / body.actualWeightKg
        : 0.0;

    final LoadSafetyZone zone;
    final String safetySummaryVi;
    if (currentWorkingKg <= 0) {
      zone = LoadSafetyZone.progressiveZone;
      safetySummaryVi =
          'Khởi điểm an toàn ${_fmtKg(starterWorkingKg)} • Trần bảo vệ ≤ ${_fmtKg(injuryRiskCeilingKg)} (${body.profileSummaryVi})';
    } else if (currentWorkingKg > injuryRiskCeilingKg) {
      zone = LoadSafetyZone.injuryRiskZone;
      safetySummaryVi =
          '⚠️ ${_fmtKg(currentWorkingKg)} (${relativeRatio.toStringAsFixed(2)}x BW) vượt trần an toàn ${_fmtKg(injuryRiskCeilingKg)} — rủi ro chấn thương khớp/cột sống';
    } else if (currentWorkingKg >= optimalWorkingMaxKg) {
      zone = LoadSafetyZone.optimalCeilingZone;
      safetySummaryVi =
          'Đạt vùng tải tối ưu theo thể trọng (${_fmtKg(currentWorkingKg)}, trần ${_fmtKg(injuryRiskCeilingKg)}) — giữ tạ & siết Tempo';
    } else if (currentWorkingKg < starterWorkingKg * 0.85) {
      zone = LoadSafetyZone.belowStarter;
      safetySummaryVi =
          'Dưới ngưỡng nền ${_fmtKg(starterWorkingKg)} — dễ dàng tăng đều tới vùng tối ưu ${_fmtKg(optimalWorkingMaxKg)}';
    } else {
      zone = LoadSafetyZone.progressiveZone;
      safetySummaryVi =
          'Trong vùng tăng tiến an toàn (${_fmtKg(starterWorkingKg)}–${_fmtKg(optimalWorkingMaxKg)}, trần ${_fmtKg(injuryRiskCeilingKg)})';
    }

    return ExerciseLoadAssessment(
      role: role,
      body: body,
      starterWorkingKg: starterWorkingKg,
      optimalWorkingMaxKg: optimalWorkingMaxKg,
      injuryRiskCeilingKg: injuryRiskCeilingKg,
      structural1RmCeilingKg: structural1RmCeilingKg,
      currentRelativeBwRatio: relativeRatio,
      zone: zone,
      repRangeMin: spec.repMin,
      repRangeMax: spec.repMax,
      recommendedStepKg: spec.minStepKg,
      safetySummaryVi: safetySummaryVi,
    );
  }

  static _BiomechRatioSpec _specForExercise({
    required String lowerName,
    required String lowerEq,
    required String primaryMuscle,
    required ExerciseOverloadRole role,
  }) {
    final bool isDumbbell =
        lowerEq.contains('dumbbell') || lowerName.contains('dumbbell') || lowerName.startsWith('db ');
    final bool isBarbell =
        lowerEq.contains('barbell') || lowerName.contains('barbell') || lowerName.startsWith('bb ');

    // 1. RDL / SLDL (kiểm tra trước Deadlift thông thường)
    if (lowerName.contains('rdl') ||
        lowerName.contains('romanian') ||
        lowerName.contains('stiff')) {
      if (isDumbbell || lowerName.contains('single')) {
        return const _BiomechRatioSpec(
          starterMult: 0.22,
          optimalMaxMult: 0.48,
          ceilingMult: 0.58,
          femaleRatio: 0.72,
          repMin: 8,
          repMax: 12,
          minStepKg: 2.0,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.58,
        optimalMaxMult: 1.35,
        ceilingMult: 1.55,
        femaleRatio: 0.76,
        repMin: 6,
        repMax: 10,
        minStepKg: 2.5,
      );
    }

    // 2. Deadlift chuẩn / Sumo / Trap Bar
    if (lowerName.contains('deadlift')) {
      return const _BiomechRatioSpec(
        starterMult: 0.68,
        optimalMaxMult: 1.65,
        ceilingMult: 1.90,
        femaleRatio: 0.76,
        repMin: 5,
        repMax: 8,
        minStepKg: 2.5,
      );
    }

    // 3. Biến thể chân đơn phương / Goblet
    if (lowerName.contains('bulgarian') ||
        lowerName.contains('split squat') ||
        lowerName.contains('lunge') ||
        lowerName.contains('step-up') ||
        lowerName.contains('step up') ||
        lowerName.contains('goblet')) {
      if (isBarbell) {
        return const _BiomechRatioSpec(
          starterMult: 0.35,
          optimalMaxMult: 0.80,
          ceilingMult: 0.95,
          femaleRatio: 0.74,
          repMin: 8,
          repMax: 12,
          minStepKg: 2.5,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.18,
        optimalMaxMult: 0.44,
        ceilingMult: 0.54,
        femaleRatio: 0.72,
        repMin: 8,
        repMax: 12,
        minStepKg: 2.0,
      );
    }

    // 4. Leg Press / Hack / Front Squat / Back Squat / Hip Thrust
    if (lowerName.contains('leg press')) {
      return const _BiomechRatioSpec(
        starterMult: 1.00,
        optimalMaxMult: 2.50,
        ceilingMult: 2.90,
        femaleRatio: 0.78,
        repMin: 8,
        repMax: 12,
        minStepKg: 2.5,
      );
    }
    if (lowerName.contains('hip thrust')) {
      return const _BiomechRatioSpec(
        starterMult: 0.62,
        optimalMaxMult: 1.65,
        ceilingMult: 1.95,
        femaleRatio: 0.82,
        repMin: 8,
        repMax: 12,
        minStepKg: 2.5,
      );
    }
    if (lowerName.contains('front squat') || lowerName.contains('hack squat')) {
      return const _BiomechRatioSpec(
        starterMult: 0.50,
        optimalMaxMult: 1.25,
        ceilingMult: 1.45,
        femaleRatio: 0.76,
        repMin: 6,
        repMax: 10,
        minStepKg: 2.5,
      );
    }
    if (lowerName.contains('squat')) {
      return const _BiomechRatioSpec(
        starterMult: 0.60,
        optimalMaxMult: 1.50,
        ceilingMult: 1.75,
        femaleRatio: 0.76,
        repMin: 5,
        repMax: 10,
        minStepKg: 2.5,
      );
    }

    // 5. Cô lập Vai & Face Pull (trước Shoulder Press)
    if (lowerName.contains('face pull')) {
      return const _BiomechRatioSpec(
        starterMult: 0.20,
        optimalMaxMult: 0.45,
        ceilingMult: 0.55,
        femaleRatio: 0.68,
        repMin: 12,
        repMax: 15,
        minStepKg: 2.0,
      );
    }
    if (lowerName.contains('lateral raise') ||
        lowerName.contains('side raise') ||
        lowerName.contains('front raise') ||
        lowerName.contains('rear delt') ||
        lowerName.contains('reverse fly') ||
        lowerName.contains('rotator') ||
        lowerName.contains('external rotation')) {
      return const _BiomechRatioSpec(
        starterMult: 0.07,
        optimalMaxMult: 0.17,
        ceilingMult: 0.21,
        femaleRatio: 0.60,
        repMin: 12,
        repMax: 15,
        minStepKg: 1.0,
      );
    }

    // 6. Chest Fly / Pec Deck / Crossover
    if (lowerName.contains('fly') ||
        lowerName.contains('pec deck') ||
        lowerName.contains('crossover')) {
      if (isDumbbell) {
        return const _BiomechRatioSpec(
          starterMult: 0.14,
          optimalMaxMult: 0.30,
          ceilingMult: 0.36,
          femaleRatio: 0.60,
          repMin: 10,
          repMax: 15,
          minStepKg: 1.0,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.28,
        optimalMaxMult: 0.68,
        ceilingMult: 0.82,
        femaleRatio: 0.62,
        repMin: 10,
        repMax: 15,
        minStepKg: 2.5,
      );
    }

    // 7. Calf / Leg Ext / Leg Curl / Hip Abd-Add (trước Press/Extension tay)
    if (lowerName.contains('calf')) {
      return const _BiomechRatioSpec(
        starterMult: 0.50,
        optimalMaxMult: 1.20,
        ceilingMult: 1.50,
        femaleRatio: 0.78,
        repMin: 12,
        repMax: 15,
        minStepKg: 2.5,
      );
    }
    if (lowerName.contains('leg extension') ||
        lowerName.contains('quad extension') ||
        lowerName.contains('leg curl') ||
        lowerName.contains('hamstring curl') ||
        lowerName.contains('abduction') ||
        lowerName.contains('abductor') ||
        lowerName.contains('adduction') ||
        lowerName.contains('adductor')) {
      return const _BiomechRatioSpec(
        starterMult: 0.36,
        optimalMaxMult: 0.88,
        ceilingMult: 1.05,
        femaleRatio: 0.76,
        repMin: 10,
        repMax: 15,
        minStepKg: 2.5,
      );
    }

    // 8. Tay trước / Tay sau cô lập
    if (lowerName.contains('curl')) {
      if (isDumbbell ||
          lowerName.contains('hammer') ||
          lowerName.contains('concentration') ||
          lowerName.contains('incline')) {
        return const _BiomechRatioSpec(
          starterMult: 0.11,
          optimalMaxMult: 0.24,
          ceilingMult: 0.29,
          femaleRatio: 0.58,
          repMin: 10,
          repMax: 15,
          minStepKg: 1.0,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.25,
        optimalMaxMult: 0.52,
        ceilingMult: 0.62,
        femaleRatio: 0.60,
        repMin: 10,
        repMax: 12,
        minStepKg: 2.0,
      );
    }
    if (lowerName.contains('pushdown') ||
        lowerName.contains('pressdown') ||
        lowerName.contains('tricep') ||
        lowerName.contains('skullcrusher') ||
        lowerName.contains('skull crusher') ||
        lowerName.contains('kickback') ||
        (lowerName.contains('extension') && primaryMuscle == 'tay')) {
      if (isDumbbell || lowerName.contains('kickback')) {
        return const _BiomechRatioSpec(
          starterMult: 0.10,
          optimalMaxMult: 0.22,
          ceilingMult: 0.28,
          femaleRatio: 0.58,
          repMin: 10,
          repMax: 15,
          minStepKg: 1.0,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.22,
        optimalMaxMult: 0.50,
        ceilingMult: 0.60,
        femaleRatio: 0.62,
        repMin: 10,
        repMax: 15,
        minStepKg: 2.0,
      );
    }

    // 9. Đẩy Vai (OHP / Arnold / DB Shoulder Press)
    if (lowerName.contains('overhead') ||
        lowerName.contains('shoulder press') ||
        lowerName.contains('military press') ||
        lowerName.contains('arnold') ||
        (lowerName.contains('press') && primaryMuscle == 'vai')) {
      if (isDumbbell || lowerName.contains('arnold')) {
        return const _BiomechRatioSpec(
          starterMult: 0.16,
          optimalMaxMult: 0.36,
          ceilingMult: 0.43,
          femaleRatio: 0.58,
          repMin: 8,
          repMax: 12,
          minStepKg: 1.0,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.32,
        optimalMaxMult: 0.75,
        ceilingMult: 0.88,
        femaleRatio: 0.58,
        repMin: 6,
        repMax: 10,
        minStepKg: 2.5,
      );
    }

    // 10. Đẩy Ngực (Bench Press / Incline / Chest Press / Dip)
    if (lowerName.contains('bench') ||
        lowerName.contains('chest press') ||
        lowerName.contains('dip') ||
        (lowerName.contains('press') && primaryMuscle == 'ngực')) {
      if (isDumbbell) {
        return const _BiomechRatioSpec(
          starterMult: 0.20,
          optimalMaxMult: 0.48,
          ceilingMult: 0.56,
          femaleRatio: 0.58,
          repMin: 8,
          repMax: 12,
          minStepKg: 2.0,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.50,
        optimalMaxMult: 1.28,
        ceilingMult: 1.48,
        femaleRatio: 0.58,
        repMin: 6,
        repMax: 10,
        minStepKg: 2.5,
      );
    }

    // 11. Kéo Lưng (Rows, Pulldown, Pull-up, Chin-up)
    if (lowerName.contains('row') ||
        lowerName.contains('pulldown') ||
        lowerName.contains('pull-up') ||
        lowerName.contains('pullup') ||
        lowerName.contains('chin-up') ||
        lowerName.contains('chinup') ||
        primaryMuscle == 'lưng') {
      if (lowerName.contains('one-arm') ||
          lowerName.contains('one arm') ||
          (isDumbbell && lowerName.contains('row'))) {
        return const _BiomechRatioSpec(
          starterMult: 0.22,
          optimalMaxMult: 0.50,
          ceilingMult: 0.60,
          femaleRatio: 0.64,
          repMin: 8,
          repMax: 12,
          minStepKg: 2.0,
        );
      }
      return const _BiomechRatioSpec(
        starterMult: 0.46,
        optimalMaxMult: 1.12,
        ceilingMult: 1.30,
        femaleRatio: 0.64,
        repMin: 8,
        repMax: 12,
        minStepKg: 2.5,
      );
    }

    // Fallback theo role
    if (role == ExerciseOverloadRole.isolationAccessory) {
      return const _BiomechRatioSpec(
        starterMult: 0.16,
        optimalMaxMult: 0.36,
        ceilingMult: 0.45,
        femaleRatio: 0.62,
        repMin: 10,
        repMax: 15,
        minStepKg: 1.0,
      );
    }
    return const _BiomechRatioSpec(
      starterMult: 0.32,
      optimalMaxMult: 0.72,
      ceilingMult: 0.88,
      femaleRatio: 0.68,
      repMin: 8,
      repMax: 12,
      minStepKg: 2.5,
    );
  }

  static double _roundToStep(double value, double step) {
    if (value <= 0) return 0.0;
    final effectiveStep = step <= 0 ? 1.0 : step;
    final rounded = (value / effectiveStep).round() * effectiveStep;
    return double.parse(rounded.clamp(0.5, 500.0).toStringAsFixed(1));
  }

  static String _fmtKg(double kg) {
    return kg % 1 == 0 ? '${kg.toInt()} kg' : '${kg.toStringAsFixed(1)} kg';
  }
}
