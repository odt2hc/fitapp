import 'package:flutter/material.dart';
import '../../models/workout_session.dart';
import 'fitness_calculators.dart';

/// 8 nhóm cơ giải phẫu cốt lõi hiển thị 2 bên mô hình 3D, mỗi nhóm mang 1 màu phân biệt riêng
enum BodyMuscleId {
  // Cột bên trái mô hình 3D (Thân trên)
  shoulders, // Region 2: Vai
  chest, // Region 3: Ngực
  back, // Region 4: Lưng / Xô
  arms, // Region 5: Tay (Tay trước, Tay sau, Cẳng tay)

  // Cột bên phải mô hình 3D (Thân dưới & Core)
  abs, // Region 6: Bụng / Core
  glutes, // Region 7: Mông
  thighs, // Region 8: Đùi (Đùi trước & Đùi sau)
  calves, // Region 9: Chân / Bắp chân
}

extension BodyMuscleMeshRegion on BodyMuscleId {
  int get meshRegionId {
    switch (this) {
      case BodyMuscleId.shoulders:
        return 2;
      case BodyMuscleId.chest:
        return 3;
      case BodyMuscleId.back:
        return 4;
      case BodyMuscleId.arms:
        return 5;
      case BodyMuscleId.abs:
        return 6;
      case BodyMuscleId.glutes:
        return 7;
      case BodyMuscleId.thighs:
        return 8;
      case BodyMuscleId.calves:
        return 9;
    }
  }

  bool get isUpperBody {
    switch (this) {
      case BodyMuscleId.shoulders:
      case BodyMuscleId.chest:
      case BodyMuscleId.back:
      case BodyMuscleId.arms:
        return true;
      case BodyMuscleId.abs:
      case BodyMuscleId.glutes:
      case BodyMuscleId.thighs:
      case BodyMuscleId.calves:
        return false;
    }
  }

  static BodyMuscleId? fromMeshRegion(int regionId) {
    switch (regionId) {
      case 2:
        return BodyMuscleId.shoulders;
      case 3:
        return BodyMuscleId.chest;
      case 4:
        return BodyMuscleId.back;
      case 5:
        return BodyMuscleId.arms;
      case 6:
        return BodyMuscleId.abs;
      case 7:
        return BodyMuscleId.glutes;
      case 8:
        return BodyMuscleId.thighs;
      case 9:
        return BodyMuscleId.calves;
      default:
        return null;
    }
  }
}

enum MuscleGrowthTier {
  resting,
  maintenance,
  developing,
  optimal,
  peak,
}

/// Đóng góp của từng bài tập cụ thể vào một nhóm cơ (tập trung vào mức tạ Set cao nhất & Tuần đạt được)
class MuscleExerciseContribution {
  final String exerciseName;
  final bool isPrimary;
  final double effectiveSets;
  final int rawCompletedSets;
  final double maxSetWeightKg;
  final int maxSetReps;
  final int maxSetWeek;
  final double best1RmKg;
  final double baseline1RmKg;

  const MuscleExerciseContribution({
    required this.exerciseName,
    required this.isPrimary,
    required this.effectiveSets,
    required this.rawCompletedSets,
    required this.maxSetWeightKg,
    required this.maxSetReps,
    required this.maxSetWeek,
    required this.best1RmKg,
    required this.baseline1RmKg,
  });

  double get gain1RmPct =>
      (baseline1RmKg > 0 && best1RmKg > baseline1RmKg)
          ? ((best1RmKg - baseline1RmKg) / baseline1RmKg) * 100.0
          : 0.0;
}

/// Điểm dữ liệu phát triển của nhóm cơ qua từng tuần
class WeeklyMusclePoint {
  final int weekNumber;
  final double effectiveSets;
  final double maxSetWeightKg;
  final double peak1RmKg;
  final int mqScore;

  const WeeklyMusclePoint({
    required this.weekNumber,
    required this.effectiveSets,
    required this.maxSetWeightKg,
    required this.peak1RmKg,
    required this.mqScore,
  });
}

/// Kết quả đánh giá toàn diện cho 1 nhóm cơ kèm mức tạ Set cao nhất & Tuần đạt đỉnh
class MuscleGroupEvaluation {
  final BodyMuscleId id;
  final String nameVi;
  final String shortLabelVi;
  final bool isLeftColumn;
  final Color signatureColor;
  final int mqScore;
  final MuscleGrowthTier tier;
  final double effectiveSetsPerWeek;
  final double totalEffectiveSets;
  final double maxSetWeightKg;
  final int maxSetReps;
  final int? maxSetWeek;
  final String? maxSetExerciseName;
  final double progressionPct;
  final String? topExerciseName;
  final double topExercise1RmKg;
  final List<WeeklyMusclePoint> weeklyTrend;
  final List<MuscleExerciseContribution> exercises;
  final String coachInsight;

  const MuscleGroupEvaluation({
    required this.id,
    required this.nameVi,
    required this.shortLabelVi,
    required this.isLeftColumn,
    required this.signatureColor,
    required this.mqScore,
    required this.tier,
    required this.effectiveSetsPerWeek,
    required this.totalEffectiveSets,
    required this.maxSetWeightKg,
    required this.maxSetReps,
    this.maxSetWeek,
    this.maxSetExerciseName,
    required this.progressionPct,
    this.topExerciseName,
    required this.topExercise1RmKg,
    required this.weeklyTrend,
    required this.exercises,
    required this.coachInsight,
  });

  Color get heatmapColor => signatureColor;

  double get developmentIntensity {
    if (mqScore <= 0) return 0.0;
    return ((mqScore - 60) / 72.0).clamp(0.32, 1.0);
  }

  String get tierLabelVi {
    switch (tier) {
      case MuscleGrowthTier.peak:
        return 'Đỉnh cao';
      case MuscleGrowthTier.optimal:
        return 'Tối ưu';
      case MuscleGrowthTier.developing:
        return 'Đang lên';
      case MuscleGrowthTier.maintenance:
        return 'Duy trì';
      case MuscleGrowthTier.resting:
        return 'Chưa tập';
    }
  }
}

/// Báo cáo tổng thể Hệ thống Phát triển Cơ bắp 3D + Đánh giá Thân trên / Thân dưới
class BodyDevelopmentReport {
  final bool hasRealTrainingData;
  final List<int> availableWeeks;
  final int? selectedWeek;
  final int activeWeeksCount;
  final int overallMqScore;
  final double sessionCompletionPct;
  final int completedSessionsCount;
  final int totalSessionsCount;
  final int totalCompletedSets;

  // Đánh giá tỷ lệ Thân trên (Upper Body) vs Thân dưới (Lower Body)
  final double upperBodyPct;
  final double lowerBodyPct;
  final double upperBodySets;
  final double lowerBodySets;
  final String upperLowerStatusLabel;
  final String upperLowerAdvice;

  final Map<BodyMuscleId, MuscleGroupEvaluation> muscles;
  final MuscleGroupEvaluation? strongestMuscle;
  final MuscleGroupEvaluation? laggingMuscle;

  const BodyDevelopmentReport({
    required this.hasRealTrainingData,
    required this.availableWeeks,
    required this.selectedWeek,
    required this.activeWeeksCount,
    required this.overallMqScore,
    required this.sessionCompletionPct,
    required this.completedSessionsCount,
    required this.totalSessionsCount,
    required this.totalCompletedSets,
    required this.upperBodyPct,
    required this.lowerBodyPct,
    required this.upperBodySets,
    required this.lowerBodySets,
    required this.upperLowerStatusLabel,
    required this.upperLowerAdvice,
    required this.muscles,
    this.strongestMuscle,
    this.laggingMuscle,
  });

  List<MuscleGroupEvaluation> get leftSideMuscles => const [
        BodyMuscleId.shoulders,
        BodyMuscleId.chest,
        BodyMuscleId.back,
        BodyMuscleId.arms,
      ].map((id) => muscles[id]!).toList();

  List<MuscleGroupEvaluation> get rightSideMuscles => const [
        BodyMuscleId.abs,
        BodyMuscleId.glutes,
        BodyMuscleId.thighs,
        BodyMuscleId.calves,
      ].map((id) => muscles[id]!).toList();
}

class ExerciseMuscleWeight {
  final BodyMuscleId muscleId;
  final double factor;

  const ExerciseMuscleWeight(this.muscleId, this.factor);
}

class _MuscleMetadata {
  final String nameVi;
  final String shortLabelVi;
  final bool isLeftColumn;
  final Color signatureColor;
  final String suggestionIfLow;

  const _MuscleMetadata({
    required this.nameVi,
    required this.shortLabelVi,
    required this.isLeftColumn,
    required this.signatureColor,
    required this.suggestionIfLow,
  });
}

class _MutableExAgg {
  final String name;
  bool isPrimary;
  double effectiveSets = 0.0;
  int rawSets = 0;
  double maxWeightKg = 0.0;
  int maxWeightReps = 0;
  int maxWeightWeek = 1;
  double best1Rm = 0.0;
  double baseline1Rm = 0.0;

  _MutableExAgg({required this.name, required this.isPrimary});
}

class MuscleDevelopmentAnalyzer {
  static const Map<BodyMuscleId, _MuscleMetadata> _meta = {
    BodyMuscleId.shoulders: _MuscleMetadata(
      nameVi: 'Cơ Vai (Deltoids)',
      shortLabelVi: 'Vai',
      isLeftColumn: true,
      signatureColor: Color(0xFFFFB800), // Vàng Hoàng Kim
      suggestionIfLow:
          'Bổ sung Overhead Press, Lateral Raise hoặc Facepull (8–12 sets/tuần).',
    ),
    BodyMuscleId.chest: _MuscleMetadata(
      nameVi: 'Cơ Ngực (Pectorals)',
      shortLabelVi: 'Ngực',
      isLeftColumn: true,
      signatureColor: Color(0xFFCCFF00), // Xanh Neon Volt
      suggestionIfLow:
          'Tăng cường Bench Press, Incline Press và Cable/DB Fly (10–16 sets/tuần).',
    ),
    BodyMuscleId.back: _MuscleMetadata(
      nameVi: 'Cơ Lưng & Xô (Back/Lats)',
      shortLabelVi: 'Lưng',
      isLeftColumn: true,
      signatureColor: Color(0xFF10B981), // Xanh Ngọc Lục Bảo
      suggestionIfLow:
          'Phối hợp kéo dọc (Pull-up, Lat Pulldown) và kéo ngang (Row) đạt 12–18 sets/tuần.',
    ),
    BodyMuscleId.arms: _MuscleMetadata(
      nameVi: 'Cơ Tay (Biceps & Triceps)',
      shortLabelVi: 'Tay',
      isLeftColumn: true,
      signatureColor: Color(0xFFA855F7), // Tím Điện Quang
      suggestionIfLow:
          'Bổ sung Biceps Curl, Hammer Curl và Triceps Pushdown (8–14 sets/tuần).',
    ),
    BodyMuscleId.abs: _MuscleMetadata(
      nameVi: 'Cơ Bụng & Core (Abs)',
      shortLabelVi: 'Bụng',
      isLeftColumn: false,
      signatureColor: Color(0xFFFF7A1A), // Cam Hổ Phách
      suggestionIfLow:
          'Thêm Hanging Leg Raise, Cable Crunch hoặc Plank 3–4 hiệp cuối buổi.',
    ),
    BodyMuscleId.glutes: _MuscleMetadata(
      nameVi: 'Cơ Mông (Glutes)',
      shortLabelVi: 'Mông',
      isLeftColumn: false,
      signatureColor: Color(0xFFF43F5E), // Đỏ Hồng Ruby
      suggestionIfLow:
          'Kết hợp Hip Thrust, Bulgarian Split Squat (BSS), Lunge hoặc RDL.',
    ),
    BodyMuscleId.thighs: _MuscleMetadata(
      nameVi: 'Cơ Đùi (Quads & Hamstrings)',
      shortLabelVi: 'Đùi',
      isLeftColumn: false,
      signatureColor: Color(0xFF00E5FF), // Xanh Băng Cyan
      suggestionIfLow:
          'Ưu tiên Squat, Hack Squat, Leg Extension và Leg Curl / RDL đạt 12–18 sets/tuần.',
    ),
    BodyMuscleId.calves: _MuscleMetadata(
      nameVi: 'Bắp Chân (Calves)',
      shortLabelVi: 'Chân',
      isLeftColumn: false,
      signatureColor: Color(0xFF3B82F6), // Xanh Dương Lam
      suggestionIfLow:
          'Thêm Standing / Seated Calf Raise 6–10 sets/tuần để phát triển bắp chân cân đối.',
    ),
  };

  static List<ExerciseMuscleWeight> mapExerciseToAnatomy(
    String exerciseName,
    String rawPrimaryMuscle,
  ) {
    final name = exerciseName.toLowerCase().trim();
    final primary = rawPrimaryMuscle.toLowerCase().trim();

    if (name.contains('calf') || name.contains('calves') || name.contains('bắp chân')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.calves, 1.0)];
    }
    if (name.contains('leg extension') ||
        name.contains('leg curl') ||
        name.contains('leg curt') ||
        name.contains('hamstring')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.thighs, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.calves, 0.25),
      ];
    }
    if (name.contains('thrust') ||
        name.contains('thurst') ||
        name.contains('glute') ||
        name.contains('abd')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.glutes, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.thighs, 0.50),
      ];
    }
    if (name.contains('rdl') || name.contains('romanian') || name.contains('stiff')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.thighs, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.glutes, 0.90),
        ExerciseMuscleWeight(BodyMuscleId.back, 0.50),
        ExerciseMuscleWeight(BodyMuscleId.calves, 0.30),
      ];
    }
    if (name.contains('deadlift') || name == 'dl' || name.startsWith('dl ')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.back, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.glutes, 0.85),
        ExerciseMuscleWeight(BodyMuscleId.thighs, 0.85),
        ExerciseMuscleWeight(BodyMuscleId.arms, 0.40),
        ExerciseMuscleWeight(BodyMuscleId.calves, 0.35),
      ];
    }
    if (name.contains('hyperextension') ||
        name.contains('back ext') ||
        name.contains('good morning')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.back, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.glutes, 0.60),
        ExerciseMuscleWeight(BodyMuscleId.thighs, 0.40),
      ];
    }
    if (name.contains('thruster') || name.contains('thurster')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.thighs, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.shoulders, 0.90),
        ExerciseMuscleWeight(BodyMuscleId.glutes, 0.70),
        ExerciseMuscleWeight(BodyMuscleId.abs, 0.45),
        ExerciseMuscleWeight(BodyMuscleId.calves, 0.35),
      ];
    }
    if (name.contains('bss') ||
        name.contains('bbs') ||
        name.contains('bulgarian') ||
        name.contains('lunge') ||
        name.contains('split squat')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.thighs, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.glutes, 0.90),
        ExerciseMuscleWeight(BodyMuscleId.calves, 0.45),
      ];
    }
    if (name.contains('squat') || name.contains('leg press') || name.contains('hack')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.thighs, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.glutes, 0.75),
        ExerciseMuscleWeight(BodyMuscleId.calves, 0.40),
        ExerciseMuscleWeight(BodyMuscleId.abs, 0.40),
      ];
    }

    if (name.contains('fly') || name.contains('crossover') || name.contains('pec')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.chest, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.shoulders, 0.30),
      ];
    }
    if (name.contains('dip')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.chest, 0.95),
        ExerciseMuscleWeight(BodyMuscleId.arms, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.shoulders, 0.45),
      ];
    }
    if (name.contains('incline') ||
        name.contains('bench') ||
        name == 'bp' ||
        name.contains('chest') ||
        name.contains('push up') ||
        name.contains('pushup')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.chest, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.arms, 0.55),
        ExerciseMuscleWeight(BodyMuscleId.shoulders, 0.50),
      ];
    }

    if (name.contains('facepull') ||
        name.contains('face pull') ||
        name.contains('rear delt') ||
        name.contains('shrug')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.shoulders, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.back, 0.45),
      ];
    }
    if (name.contains('lateral') || name.contains('side raise')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.shoulders, 1.0)];
    }
    if (name.contains('shoulder') ||
        name.contains('ohp') ||
        name.contains('overhead') ||
        name.contains('military') ||
        name.contains('upright row') ||
        name.contains('arnold')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.shoulders, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.arms, 0.55),
      ];
    }

    if (name.contains('pull up') ||
        name.contains('chin up') ||
        name.contains('pulldown') ||
        name.contains('pull down') ||
        name.contains('row') ||
        name.contains('lat ') ||
        name.contains('lats')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.back, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.arms, 0.60),
        ExerciseMuscleWeight(BodyMuscleId.shoulders, 0.35),
      ];
    }

    if (name.contains('tricep') ||
        name.contains('pushdown') ||
        name.contains('push down') ||
        name.contains('rope down') ||
        name.contains('skull') ||
        name.contains('curl') ||
        name.contains('bicep') ||
        name.contains('hammer') ||
        name.contains('wrist') ||
        name.contains('farmer') ||
        name.contains('cẳng tay')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.arms, 1.0)];
    }

    if (name.contains('plank') ||
        name.contains('crunch') ||
        name.contains('abs') ||
        name.contains('core') ||
        name.contains('wheel') ||
        name.contains('leg raise') ||
        name.contains('twist') ||
        name.contains('bụng')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.abs, 1.0)];
    }

    if (primary.contains('ngực')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.chest, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.arms, 0.45),
      ];
    }
    if (primary.contains('lưng') || primary.contains('xô')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.back, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.arms, 0.45),
      ];
    }
    if (primary.contains('vai')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.shoulders, 1.0)];
    }
    if (primary.contains('tay')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.arms, 1.0)];
    }
    if (primary.contains('bụng') || primary.contains('core')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.abs, 1.0)];
    }
    if (primary.contains('mông')) {
      return const [ExerciseMuscleWeight(BodyMuscleId.glutes, 1.0)];
    }
    if (primary.contains('chân') || primary.contains('đùi')) {
      return const [
        ExerciseMuscleWeight(BodyMuscleId.thighs, 1.0),
        ExerciseMuscleWeight(BodyMuscleId.glutes, 0.65),
        ExerciseMuscleWeight(BodyMuscleId.calves, 0.50),
      ];
    }

    return const [
      ExerciseMuscleWeight(BodyMuscleId.thighs, 0.6),
      ExerciseMuscleWeight(BodyMuscleId.chest, 0.5),
      ExerciseMuscleWeight(BodyMuscleId.back, 0.5),
      ExerciseMuscleWeight(BodyMuscleId.abs, 0.5),
    ];
  }

  static int _computeMqScore(double setsPerWeek, double progressionPct) {
    if (setsPerWeek <= 0.01) return 0;

    double baseScore;
    if (setsPerWeek < 4.0) {
      baseScore = 68.0 + (setsPerWeek / 4.0) * 16.0;
    } else if (setsPerWeek < 8.0) {
      baseScore = 84.0 + ((setsPerWeek - 4.0) / 4.0) * 16.0;
    } else if (setsPerWeek < 12.0) {
      baseScore = 100.0 + ((setsPerWeek - 8.0) / 4.0) * 15.0;
    } else if (setsPerWeek <= 18.0) {
      baseScore = 115.0 + ((setsPerWeek - 12.0) / 6.0) * 13.0;
    } else {
      final extra = (setsPerWeek - 18.0).clamp(0.0, 10.0);
      baseScore = 128.0 + (extra / 10.0) * 8.0;
    }

    final overloadBonus = (progressionPct * 0.35).clamp(-4.0, 9.0);
    return (baseScore + overloadBonus).round().clamp(60, 145);
  }

  static MuscleGrowthTier _resolveTier(int mqScore, double setsPerWeek) {
    if (setsPerWeek <= 0.01 || mqScore == 0) return MuscleGrowthTier.resting;
    if (mqScore >= 129 || setsPerWeek > 18.0) return MuscleGrowthTier.peak;
    if (mqScore >= 115 || setsPerWeek >= 12.0) return MuscleGrowthTier.optimal;
    if (mqScore >= 92 || setsPerWeek >= 6.0) return MuscleGrowthTier.developing;
    return MuscleGrowthTier.maintenance;
  }

  static BodyDevelopmentReport evaluate({
    required List<WorkoutSession> sessions,
    int? selectedWeek,
  }) {
    final sortedSessions = List<WorkoutSession>.from(sessions)
      ..sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
      });

    final Set<int> allWeeksSet = {};
    final Set<int> trainedWeeksSet = {};
    int completedSessionsCount = 0;
    int totalCompletedSetsGlobal = 0;

    final Map<BodyMuscleId, Map<int, double>> weeklySetsByMuscle = {
      for (final id in BodyMuscleId.values) id: {},
    };
    final Map<BodyMuscleId, Map<int, double>> weeklyMaxWeightByMuscle = {
      for (final id in BodyMuscleId.values) id: {},
    };
    final Map<BodyMuscleId, Map<int, double>> weeklyPeak1RmByMuscle = {
      for (final id in BodyMuscleId.values) id: {},
    };

    final Map<BodyMuscleId, double> scopedEffectiveSets = {
      for (final id in BodyMuscleId.values) id: 0.0,
    };
    final Map<BodyMuscleId, double> scopedMaxSetWeight = {
      for (final id in BodyMuscleId.values) id: 0.0,
    };
    final Map<BodyMuscleId, int> scopedMaxSetReps = {
      for (final id in BodyMuscleId.values) id: 0,
    };
    final Map<BodyMuscleId, int?> scopedMaxSetWeek = {
      for (final id in BodyMuscleId.values) id: null,
    };
    final Map<BodyMuscleId, String?> scopedMaxSetExercise = {
      for (final id in BodyMuscleId.values) id: null,
    };
    final Map<BodyMuscleId, Map<String, _MutableExAgg>> scopedExercises = {
      for (final id in BodyMuscleId.values) id: {},
    };

    int scopedSessionsTotal = 0;

    for (final s in sortedSessions) {
      allWeeksSet.add(s.weekNumber);
      final inScope = selectedWeek == null || s.weekNumber == selectedWeek;
      if (inScope) scopedSessionsTotal++;

      bool sessionHasTrainedSets = s.status == SessionStatus.completed;

      for (final ex in s.exercises) {
        final rawExName = ex.exerciseName.trim();
        if (rawExName.isEmpty) continue;

        int exValidSets = 0;
        double exMaxSetWeight = 0.0;
        int exMaxSetReps = 0;
        double exBest1Rm = 0.0;

        for (final st in ex.sets) {
          final isSetDone = st.isCompleted ||
              (s.status == SessionStatus.completed && st.weightKg > 0 && st.reps > 0);
          if (!isSetDone) continue;

          sessionHasTrainedSets = true;
          exValidSets++;

          if (st.weightKg > 0 && st.weightKg <= 400 && st.reps > 0 && st.reps <= 50) {
            if (st.weightKg > exMaxSetWeight ||
                (st.weightKg == exMaxSetWeight && st.reps > exMaxSetReps)) {
              exMaxSetWeight = st.weightKg;
              exMaxSetReps = st.reps;
            }
            final e1rm = FitnessCalculators.calculateEstimated1RM(
              weightKg: st.weightKg,
              completedReps: st.reps,
              rpeNumeric: FitnessCalculators.parseRpe(st.rpe),
            );
            if (e1rm > exBest1Rm && e1rm <= 500) {
              exBest1Rm = e1rm;
            }
          }
        }

        if (exValidSets <= 0) continue;

        if (inScope) {
          totalCompletedSetsGlobal += exValidSets;
        }

        final weights = mapExerciseToAnatomy(rawExName, ex.primaryMuscle);
        for (final w in weights) {
          final mId = w.muscleId;
          final effSets = exValidSets * w.factor;

          weeklySetsByMuscle[mId]![s.weekNumber] =
              (weeklySetsByMuscle[mId]![s.weekNumber] ?? 0.0) + effSets;

          if (exMaxSetWeight > 0) {
            final prevMaxW = weeklyMaxWeightByMuscle[mId]![s.weekNumber] ?? 0.0;
            if (exMaxSetWeight > prevMaxW) {
              weeklyMaxWeightByMuscle[mId]![s.weekNumber] = exMaxSetWeight;
            }
          }

          if (w.factor >= 0.75 && exBest1Rm > 0) {
            final prevPeak = weeklyPeak1RmByMuscle[mId]![s.weekNumber] ?? 0.0;
            if (exBest1Rm > prevPeak) {
              weeklyPeak1RmByMuscle[mId]![s.weekNumber] = exBest1Rm;
            }
          }

          if (inScope) {
            scopedEffectiveSets[mId] = (scopedEffectiveSets[mId] ?? 0.0) + effSets;

            // Ưu tiên ghi nhận kỷ lục mức tạ Set cao nhất của nhóm cơ từ bài tập chính (hoặc mọi bài nếu chưa có bài chính)
            final curGroupMax = scopedMaxSetWeight[mId] ?? 0.0;
            if (exMaxSetWeight > 0 &&
                (exMaxSetWeight > curGroupMax ||
                    (exMaxSetWeight == curGroupMax &&
                        exMaxSetReps > (scopedMaxSetReps[mId] ?? 0)))) {
              scopedMaxSetWeight[mId] = exMaxSetWeight;
              scopedMaxSetReps[mId] = exMaxSetReps;
              scopedMaxSetWeek[mId] = s.weekNumber;
              scopedMaxSetExercise[mId] = rawExName;
            }

            final exMap = scopedExercises[mId]!;
            final agg = exMap.putIfAbsent(
              rawExName,
              () => _MutableExAgg(name: rawExName, isPrimary: w.factor >= 0.75),
            );
            if (w.factor >= 0.75) agg.isPrimary = true;
            agg.effectiveSets += effSets;
            agg.rawSets += exValidSets;

            if (exMaxSetWeight > agg.maxWeightKg ||
                (exMaxSetWeight == agg.maxWeightKg && exMaxSetReps > agg.maxWeightReps)) {
              agg.maxWeightKg = exMaxSetWeight;
              agg.maxWeightReps = exMaxSetReps;
              agg.maxWeightWeek = s.weekNumber;
            }

            if (exBest1Rm > 0) {
              if (agg.baseline1Rm <= 0) agg.baseline1Rm = exBest1Rm;
              if (exBest1Rm > agg.best1Rm) agg.best1Rm = exBest1Rm;
            }
          }
        }
      }

      if (sessionHasTrainedSets) {
        trainedWeeksSet.add(s.weekNumber);
        if (inScope) completedSessionsCount++;
      }
    }

    final availableWeeks = allWeeksSet.toList()..sort();
    final trainedWeeks = trainedWeeksSet.toList()..sort();
    final bool hasRealData = totalCompletedSetsGlobal > 0 || trainedWeeks.isNotEmpty;

    final int activeWeeksCount = selectedWeek != null
        ? 1
        : (trainedWeeks.isNotEmpty ? trainedWeeks.length : 1);

    final Map<BodyMuscleId, MuscleGroupEvaluation> muscleEvaluations = {};
    double upperEffectiveSets = 0.0;
    double lowerEffectiveSets = 0.0;

    for (final mId in BodyMuscleId.values) {
      final meta = _meta[mId]!;
      final totalEffSets = scopedEffectiveSets[mId] ?? 0.0;
      final setsPerWeek = totalEffSets / activeWeeksCount;

      if (mId.isUpperBody) {
        upperEffectiveSets += totalEffSets;
      } else {
        lowerEffectiveSets += totalEffSets;
      }

      final weekPoints = <WeeklyMusclePoint>[];
      final mWeekSets = weeklySetsByMuscle[mId]!;
      final mWeekMaxW = weeklyMaxWeightByMuscle[mId]!;
      final mWeek1Rm = weeklyPeak1RmByMuscle[mId]!;

      for (final wNum in (trainedWeeks.isNotEmpty ? trainedWeeks : availableWeeks)) {
        final wSets = mWeekSets[wNum] ?? 0.0;
        final wMaxW = mWeekMaxW[wNum] ?? 0.0;
        final w1Rm = mWeek1Rm[wNum] ?? 0.0;
        weekPoints.add(WeeklyMusclePoint(
          weekNumber: wNum,
          effectiveSets: wSets,
          maxSetWeightKg: wMaxW,
          peak1RmKg: w1Rm,
          mqScore: _computeMqScore(wSets, 0.0),
        ));
      }

      double progressionPct = 0.0;
      if (selectedWeek != null) {
        final prevWeekIdx = trainedWeeks.indexOf(selectedWeek) - 1;
        if (prevWeekIdx >= 0) {
          final prevW = trainedWeeks[prevWeekIdx];
          final prevMaxW = mWeekMaxW[prevW] ?? 0.0;
          final currMaxW = mWeekMaxW[selectedWeek] ?? 0.0;
          if (prevMaxW > 0 && currMaxW > 0) {
            progressionPct = ((currMaxW - prevMaxW) / prevMaxW) * 100.0;
          }
        }
      } else {
        final activeWWeeks = weekPoints.where((p) => p.maxSetWeightKg > 0).toList();
        if (activeWWeeks.length >= 2) {
          final firstW = activeWWeeks.first.maxSetWeightKg;
          final lastW = activeWWeeks.last.maxSetWeightKg;
          if (firstW > 0) {
            progressionPct = ((lastW - firstW) / firstW) * 100.0;
          }
        }
      }

      final mqScore = _computeMqScore(setsPerWeek, progressionPct);
      final tier = _resolveTier(mqScore, setsPerWeek);

      final contributions = scopedExercises[mId]!
          .values
          .map((e) => MuscleExerciseContribution(
                exerciseName: e.name,
                isPrimary: e.isPrimary,
                effectiveSets: e.effectiveSets,
                rawCompletedSets: e.rawSets,
                maxSetWeightKg: e.maxWeightKg,
                maxSetReps: e.maxWeightReps,
                maxSetWeek: e.maxWeightWeek,
                best1RmKg: e.best1Rm,
                baseline1RmKg: e.baseline1Rm,
              ))
          .toList()
        ..sort((a, b) {
          if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
          return b.maxSetWeightKg.compareTo(a.maxSetWeightKg);
        });

      // Ưu tiên chọn mức tạ Set cao nhất từ các bài chính (isPrimary) của nhóm cơ đó
      double bestPrimaryWeight = 0.0;
      int bestPrimaryReps = 0;
      int? bestPrimaryWeek;
      String? bestPrimaryEx;
      for (final c in contributions) {
        if (c.isPrimary && c.maxSetWeightKg > bestPrimaryWeight) {
          bestPrimaryWeight = c.maxSetWeightKg;
          bestPrimaryReps = c.maxSetReps;
          bestPrimaryWeek = c.maxSetWeek;
          bestPrimaryEx = c.exerciseName;
        }
      }
      if (bestPrimaryWeight <= 0) {
        bestPrimaryWeight = scopedMaxSetWeight[mId] ?? 0.0;
        bestPrimaryReps = scopedMaxSetReps[mId] ?? 0;
        bestPrimaryWeek = scopedMaxSetWeek[mId];
        bestPrimaryEx = scopedMaxSetExercise[mId];
      }

      String? topExName;
      double topEx1Rm = 0.0;
      for (final c in contributions) {
        if (c.isPrimary && c.best1RmKg > topEx1Rm) {
          topEx1Rm = c.best1RmKg;
          topExName = c.exerciseName;
        }
      }
      if (topExName == null && contributions.isNotEmpty) {
        topExName = contributions.first.exerciseName;
        topEx1Rm = contributions.first.best1RmKg;
      }

      String insight;
      if (tier == MuscleGrowthTier.resting) {
        insight = meta.suggestionIfLow;
      } else if (tier == MuscleGrowthTier.maintenance) {
        insight =
            'Mức duy trì (${setsPerWeek.toStringAsFixed(1)} sets/tuần). ${meta.suggestionIfLow}';
      } else if (tier == MuscleGrowthTier.developing) {
        insight =
            'Đang phát triển tốt (${setsPerWeek.toStringAsFixed(1)} sets/tuần). Có thể tăng thêm 2–3 sets để đạt ngưỡng tối ưu.';
      } else {
        insight =
            'Phát triển tối ưu (${setsPerWeek.toStringAsFixed(1)} sets/tuần)${bestPrimaryWeight > 0 && bestPrimaryWeek != null ? " • Set cao nhất ${bestPrimaryWeight.toStringAsFixed(0)}kg tại Tuần $bestPrimaryWeek" : ""}.';
      }

      muscleEvaluations[mId] = MuscleGroupEvaluation(
        id: mId,
        nameVi: meta.nameVi,
        shortLabelVi: meta.shortLabelVi,
        isLeftColumn: meta.isLeftColumn,
        signatureColor: meta.signatureColor,
        mqScore: mqScore,
        tier: tier,
        effectiveSetsPerWeek: setsPerWeek,
        totalEffectiveSets: totalEffSets,
        maxSetWeightKg: bestPrimaryWeight,
        maxSetReps: bestPrimaryReps,
        maxSetWeek: bestPrimaryWeek,
        maxSetExerciseName: bestPrimaryEx,
        progressionPct: progressionPct,
        topExerciseName: topExName,
        topExercise1RmKg: topEx1Rm,
        weeklyTrend: weekPoints,
        exercises: contributions,
        coachInsight: insight,
      );
    }

    // Tính toán % Thân trên (Vai, Ngực, Lưng, Tay) vs % Thân dưới (Bụng/Core, Mông, Đùi, Chân)
    final totalBodySets = upperEffectiveSets + lowerEffectiveSets;
    final double upperPct =
        totalBodySets > 0 ? (upperEffectiveSets / totalBodySets) * 100.0 : 0.0;
    final double lowerPct =
        totalBodySets > 0 ? (lowerEffectiveSets / totalBodySets) * 100.0 : 0.0;

    String ulStatus;
    String ulAdvice;
    if (totalBodySets <= 0.01) {
      ulStatus = 'Chưa có dữ liệu';
      ulAdvice = 'Hoàn thành buổi tập đầu tiên để hệ thống đánh giá cân bằng Thân trên & Thân dưới.';
    } else if (upperPct >= 42.0 && upperPct <= 58.0) {
      ulStatus = 'Phát triển cân đối';
      ulAdvice =
          'Tỷ lệ kích thích giữa Thân trên (${upperPct.toStringAsFixed(0)}%) và Thân dưới (${lowerPct.toStringAsFixed(0)}%) rất hài hoà, tối ưu thẩm mỹ toàn thân.';
    } else if (upperPct > 58.0) {
      ulStatus = 'Thiên về Thân trên';
      ulAdvice =
          'Thân trên đang chiếm ${upperPct.toStringAsFixed(0)}% khối lượng kích thích. Nên bổ sung thêm hiệp Squat, RDL, Hip Thrust hoặc Calf Raise cho Thân dưới.';
    } else {
      ulStatus = 'Thiên về Thân dưới';
      ulAdvice =
          'Thân dưới đang chiếm ${lowerPct.toStringAsFixed(0)}% khối lượng kích thích. Có thể tăng thêm hiệp Ngực, Lưng/Xô và Vai để cân đối khung thân trên.';
    }

    final allEvals = muscleEvaluations.values.toList();
    final workedEvals = allEvals.where((m) => m.mqScore > 0).toList()
      ..sort((a, b) => b.mqScore.compareTo(a.mqScore));

    final strongest = workedEvals.isNotEmpty ? workedEvals.first : null;
    final sortedAsc = List<MuscleGroupEvaluation>.from(allEvals)
      ..sort((a, b) => a.effectiveSetsPerWeek.compareTo(b.effectiveSetsPerWeek));
    final lagging = hasRealData ? sortedAsc.first : null;

    final int overallMq = workedEvals.isEmpty
        ? 0
        : (allEvals.fold<int>(0, (sum, m) => sum + (m.mqScore > 0 ? m.mqScore : 60)) /
                allEvals.length)
            .round();

    final double completionPct = scopedSessionsTotal > 0
        ? ((completedSessionsCount / scopedSessionsTotal) * 100.0).clamp(0.0, 100.0)
        : 0.0;

    return BodyDevelopmentReport(
      hasRealTrainingData: hasRealData && workedEvals.isNotEmpty,
      availableWeeks: availableWeeks,
      selectedWeek: selectedWeek,
      activeWeeksCount: activeWeeksCount,
      overallMqScore: overallMq,
      sessionCompletionPct: completionPct,
      completedSessionsCount: completedSessionsCount,
      totalSessionsCount: scopedSessionsTotal,
      totalCompletedSets: totalCompletedSetsGlobal,
      upperBodyPct: upperPct,
      lowerBodyPct: lowerPct,
      upperBodySets: upperEffectiveSets,
      lowerBodySets: lowerEffectiveSets,
      upperLowerStatusLabel: ulStatus,
      upperLowerAdvice: ulAdvice,
      muscles: muscleEvaluations,
      strongestMuscle: strongest,
      laggingMuscle: lagging,
    );
  }
}
