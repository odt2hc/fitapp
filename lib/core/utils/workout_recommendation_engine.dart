import '../../models/exercise.dart';
import '../../models/workout_exercise.dart';
import '../../models/workout_session.dart';
import 'exercise_classifier.dart';

/// Vùng cơ thể chính của bài tập.
enum BodyRegion {
  upper,
  lower,
  core,
  fullBody,
}

/// Mặt phẳng giải phẫu / hướng lực chính (Mặt trước vs Mặt sau).
enum BodyPlane {
  anterior,
  posterior,
  balanced,
}

/// Nhóm mẫu chuyển động sinh cơ học để tránh trùng lặp mô thức và gợi ý cặp đối kháng.
enum MovementPattern {
  horizontalPush,
  horizontalPull,
  verticalPush,
  verticalPull,
  rearDelt,
  quadDominant,
  hipHinge,
  hamstringIso,
  gluteAbduction,
  biceps,
  triceps,
  core,
  fullBody,
}

/// Mức độ mỏi/quá tải của từng nhóm cơ cụ thể.
enum MuscleFatigueLevel {
  fresh,
  moderate,
  fatigued,
}

/// Bộ lọc định hướng cho tab Gợi ý bài tiếp theo.
enum RecommendationFocus {
  auto,
  upper,
  lower,
  anterior,
  posterior,
}

/// Bộ lọc danh mục Combo / Chuỗi bài tập.
enum ComboCategory {
  all,
  upper,
  lower,
  superset,
  fullBody,
}

/// Hồ sơ sinh cơ học chi tiết của một bài tập.
class ExerciseBiomechanics {
  final BodyRegion region;
  final BodyPlane plane;
  final MovementPattern pattern;
  final String specificMuscle;
  final bool isHighCnsCompound;

  const ExerciseBiomechanics({
    required this.region,
    required this.plane,
    required this.pattern,
    required this.specificMuscle,
    required this.isHighCnsCompound,
  });

  String get regionLabel {
    switch (region) {
      case BodyRegion.upper:
        return 'Thân trên';
      case BodyRegion.lower:
        return 'Thân dưới';
      case BodyRegion.core:
        return 'Core / Bụng';
      case BodyRegion.fullBody:
        return 'Toàn thân';
    }
  }

  String get planeLabel {
    switch (plane) {
      case BodyPlane.anterior:
        return 'Mặt trước';
      case BodyPlane.posterior:
        return 'Mặt sau';
      case BodyPlane.balanced:
        return 'Cân bằng';
    }
  }
}

/// Trạng thái tải & mỏi của một nhóm cơ cụ thể.
class MuscleFatigueInfo {
  final String specificMuscle;
  final int sessionSets;
  final int sessionExerciseCount;
  final int recentSets;
  final MuscleFatigueLevel level;
  final String reason;

  const MuscleFatigueInfo({
    required this.specificMuscle,
    required this.sessionSets,
    required this.sessionExerciseCount,
    required this.recentSets,
    required this.level,
    required this.reason,
  });
}

/// Ảnh chụp cân bằng Thân trên/Dưới, Mặt trước/Sau & Thể trạng mỏi của buổi tập.
class WorkoutBalanceSnapshot {
  final int sessionUpperCount;
  final int sessionLowerCount;
  final int sessionCoreCount;
  final int sessionAnteriorCount;
  final int sessionPosteriorCount;
  final int upperPct;
  final int lowerPct;
  final int anteriorPct;
  final int posteriorPct;
  final String upperLowerStatus;
  final String anteriorPosteriorStatus;
  final Map<String, MuscleFatigueInfo> muscleFatigue;
  final List<MuscleFatigueInfo> fatiguedMuscles;
  final int highCnsCountInSession;
  final String coachingSummary;

  const WorkoutBalanceSnapshot({
    required this.sessionUpperCount,
    required this.sessionLowerCount,
    required this.sessionCoreCount,
    required this.sessionAnteriorCount,
    required this.sessionPosteriorCount,
    required this.upperPct,
    required this.lowerPct,
    required this.anteriorPct,
    required this.posteriorPct,
    required this.upperLowerStatus,
    required this.anteriorPosteriorStatus,
    required this.muscleFatigue,
    required this.fatiguedMuscles,
    required this.highCnsCountInSession,
    required this.coachingSummary,
  });
}

/// Một bài tập được chấm điểm và đề xuất làm bài tập tiếp theo.
class NextExerciseRecommendation {
  final Exercise exercise;
  final ExerciseBiomechanics biomechanics;
  final int matchScore;
  final String primaryReason;
  final List<String> tags;
  final String fatigueStatusLabel;
  final bool isSupersetWithLast;
  final bool hasFatigueWarning;

  const NextExerciseRecommendation({
    required this.exercise,
    required this.biomechanics,
    required this.matchScore,
    required this.primaryReason,
    required this.tags,
    required this.fatigueStatusLabel,
    required this.isSupersetWithLast,
    required this.hasFatigueWarning,
  });
}

/// Một gói Combo hoặc chuỗi Superset có thể tập chung trong cùng buổi.
class SuggestedExerciseCombo {
  final String id;
  final String title;
  final String subtitle;
  final ComboCategory category;
  final List<Exercise> exercises;
  final List<ExerciseBiomechanics> itemBiomechanics;
  final bool isSuperset;
  final String suggestedSupersetLabel;
  final int upperPct;
  final int lowerPct;
  final int anteriorPct;
  final int posteriorPct;
  final int newExercisesCount;
  final List<String> alreadyInSessionNames;
  final List<String> fatiguedWarnings;
  final int compatibilityScore;
  final String badgeText;

  const SuggestedExerciseCombo({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.exercises,
    required this.itemBiomechanics,
    required this.isSuperset,
    required this.suggestedSupersetLabel,
    required this.upperPct,
    required this.lowerPct,
    required this.anteriorPct,
    required this.posteriorPct,
    required this.newExercisesCount,
    required this.alreadyInSessionNames,
    required this.fatiguedWarnings,
    required this.compatibilityScore,
    required this.badgeText,
  });
}

class _ComboTemplate {
  final String id;
  final String title;
  final String subtitle;
  final ComboCategory category;
  final bool isSuperset;
  final String suggestedSupersetLabel;
  final String badgeText;
  final List<String> targetNames;
  final List<MovementPattern> fallbackPatterns;

  const _ComboTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.isSuperset,
    required this.suggestedSupersetLabel,
    required this.badgeText,
    required this.targetNames,
    required this.fallbackPatterns,
  });
}

/// Engine phân tích sinh cơ học, chống trùng mỏi cơ & gợi ý Combo/Bài tập tiếp theo.
class WorkoutRecommendationEngine {
  static const List<String> _highCnsKeywords = [
    'squat',
    'deadlift',
    'pendlay',
    'reverse grip barbell row',
    'barbell row',
    'barbell bench press',
    'z-press',
    'clean',
    'snatch',
  ];

  static const List<_ComboTemplate> _comboTemplates = [
    // 1. Thân trên
    _ComboTemplate(
      id: 'upper_balanced_push_pull',
      title: 'Combo Thân Trên Cân Bằng (Đẩy – Kéo)',
      subtitle: 'Kết hợp đẩy & kéo theo phương ngang + dọc, giữ vai khỏe và tránh lệch cơ mặt trước/sau.',
      category: ComboCategory.upper,
      isSuperset: false,
      suggestedSupersetLabel: 'Chuỗi 4 bài cân bằng',
      badgeText: 'THÂN TRÊN 100%',
      targetNames: [
        'Barbell Bench Press',
        'Chest Supported Row',
        'Shoulder Press Machine',
        'Lat Pulldown',
      ],
      fallbackPatterns: [
        MovementPattern.horizontalPush,
        MovementPattern.horizontalPull,
        MovementPattern.verticalPush,
        MovementPattern.verticalPull,
      ],
    ),
    _ComboTemplate(
      id: 'upper_posture_safe',
      title: 'Combo Thân Trên Chống Gù & Bảo Vệ Vai',
      subtitle: 'Tăng tỷ trọng mặt sau (Lưng + Vai sau Face Pull) để mở ngực và ổn định khớp vai.',
      category: ComboCategory.upper,
      isSuperset: false,
      suggestedSupersetLabel: 'Ưu tiên Mặt sau',
      badgeText: 'BẢO VỆ VAI',
      targetNames: [
        'Incline Dumbbell Bench Press',
        'Wide Grip Seated Row',
        'Cable Face Pull',
        'Cable Triceps Pushdown',
      ],
      fallbackPatterns: [
        MovementPattern.horizontalPush,
        MovementPattern.horizontalPull,
        MovementPattern.rearDelt,
        MovementPattern.triceps,
      ],
    ),
    _ComboTemplate(
      id: 'upper_arms_rear_delt',
      title: 'Combo Tay Trước – Tay Sau & Vai Sau',
      subtitle: 'Chuỗi hoàn thiện thân trên cường độ khớp nhẹ, không chồng tải cột sống.',
      category: ComboCategory.upper,
      isSuperset: false,
      suggestedSupersetLabel: 'Nhẹ khớp • Không mỏi lưng',
      badgeText: 'TAY & VAI SAU',
      targetNames: [
        'Barbell Biceps Curl',
        'Cable Overhead Triceps Extension',
        'Dumbbell Rear Delt Fly',
      ],
      fallbackPatterns: [
        MovementPattern.biceps,
        MovementPattern.triceps,
        MovementPattern.rearDelt,
      ],
    ),

    // 2. Thân dưới
    _ComboTemplate(
      id: 'lower_complete_balance',
      title: 'Combo Thân Dưới Toàn Diện (Trước – Sau)',
      subtitle: 'Phủ đều Đùi trước (Quad) và Đùi sau – Mông (Hip Hinge + Hamstring Curl).',
      category: ComboCategory.lower,
      isSuperset: false,
      suggestedSupersetLabel: 'Trước 50% / Sau 50%',
      badgeText: 'THÂN DƯỚI 100%',
      targetNames: [
        'High Bar Deep Squat',
        'Romanian Deadlift',
        'Bulgarian Split Squat',
        'Leg Curl',
      ],
      fallbackPatterns: [
        MovementPattern.quadDominant,
        MovementPattern.hipHinge,
        MovementPattern.quadDominant,
        MovementPattern.hamstringIso,
      ],
    ),
    _ComboTemplate(
      id: 'lower_spine_friendly',
      title: 'Combo Thân Dưới Giảm Tải Lưng Dưới',
      subtitle: 'Kích thích tối đa Đùi & Mông bằng máy/đơn lập, hạn chế mỏi cột sống và CNS.',
      category: ComboCategory.lower,
      isSuperset: false,
      suggestedSupersetLabel: 'Êm lưng dưới',
      badgeText: 'GIẢM TẢI CNS',
      targetNames: [
        'Leg Press 45°',
        'Barbell Hip Thrust',
        'Leg Extension',
        'Hip Abduction',
      ],
      fallbackPatterns: [
        MovementPattern.quadDominant,
        MovementPattern.hipHinge,
        MovementPattern.quadDominant,
        MovementPattern.gluteAbduction,
      ],
    ),
    _ComboTemplate(
      id: 'lower_posterior_core',
      title: 'Combo Mông – Đùi Sau & Ổn Định Core',
      subtitle: 'Bù mặt sau thân dưới (Posterior Chain) cho người ngồi nhiều hoặc thiên đùi trước.',
      category: ComboCategory.lower,
      isSuperset: false,
      suggestedSupersetLabel: 'Chuỗi Mặt sau + Core',
      badgeText: 'CHUỖI SAU',
      targetNames: [
        'Romanian Deadlift',
        'Barbell Hip Thrust',
        'Leg Curl',
        'Plank with Swiss Ball',
      ],
      fallbackPatterns: [
        MovementPattern.hipHinge,
        MovementPattern.hipHinge,
        MovementPattern.hamstringIso,
        MovementPattern.core,
      ],
    ),

    // 3. Chuỗi tập chung / Superset đối kháng
    _ComboTemplate(
      id: 'ss_chest_back',
      title: 'Superset Đối Kháng Ngực + Lưng',
      subtitle: 'Ghép 2 nhóm cơ đối kháng Mặt trước & Mặt sau: nhóm này nghỉ nhóm kia tập, không chồng mỏi.',
      category: ComboCategory.superset,
      isSuperset: true,
      suggestedSupersetLabel: 'Superset đối kháng',
      badgeText: 'SUPERSET',
      targetNames: [
        'Barbell Bench Press',
        'Chest Supported Row',
      ],
      fallbackPatterns: [
        MovementPattern.horizontalPush,
        MovementPattern.horizontalPull,
      ],
    ),
    _ComboTemplate(
      id: 'ss_quad_ham',
      title: 'Superset Đối Kháng Đùi Trước + Đùi Sau',
      subtitle: 'Cân bằng lực kéo khớp gối (Quad/Hamstring), tăng bơm máu mà không quá tải tim mạch.',
      category: ComboCategory.superset,
      isSuperset: true,
      suggestedSupersetLabel: 'Superset khớp gối',
      badgeText: 'SUPERSET',
      targetNames: [
        'Leg Extension',
        'Leg Curl',
      ],
      fallbackPatterns: [
        MovementPattern.quadDominant,
        MovementPattern.hamstringIso,
      ],
    ),
    _ComboTemplate(
      id: 'ss_arms',
      title: 'Superset Đối Kháng Tay Trước + Tay Sau',
      subtitle: 'Tập luân phiên Biceps & Triceps liên hoàn, tối ưu thời gian cuối buổi.',
      category: ComboCategory.superset,
      isSuperset: true,
      suggestedSupersetLabel: 'Superset tay đối kháng',
      badgeText: 'SUPERSET',
      targetNames: [
        'Barbell Biceps Curl',
        'Cable Triceps Pushdown',
      ],
      fallbackPatterns: [
        MovementPattern.biceps,
        MovementPattern.triceps,
      ],
    ),

    // 4. Toàn thân 4 chiều
    _ComboTemplate(
      id: 'full_4way_balance',
      title: 'Combo Toàn Thân Cân Bằng 4 Chiều',
      subtitle: 'Đủ Thân trên / Thân dưới và Mặt trước / Mặt sau ngay trong 1 buổi tập.',
      category: ComboCategory.fullBody,
      isSuperset: false,
      suggestedSupersetLabel: 'Trên/Dưới • Trước/Sau 50/50',
      badgeText: 'TOÀN THÂN 4 CHIỀU',
      targetNames: [
        'High Bar Deep Squat',
        'Incline Dumbbell Bench Press',
        'Romanian Deadlift',
        'Lat Pulldown',
      ],
      fallbackPatterns: [
        MovementPattern.quadDominant,
        MovementPattern.horizontalPush,
        MovementPattern.hipHinge,
        MovementPattern.verticalPull,
      ],
    ),
  ];

  /// Chuẩn hoá tên bài tập để so sánh trùng lặp đáng tin cậy.
  static String canonicalKey(String name) {
    final cleaned = ExerciseClassifier.cleanExerciseName(name);
    return cleaned.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Phân loại sinh cơ học của một bài tập (Vùng, Mặt trước/sau, Mẫu chuyển động, Nhóm cơ chi tiết, CNS).
  static ExerciseBiomechanics classify({
    required String exerciseName,
    required String primaryMuscle,
    String category = '',
    String equipment = '',
  }) {
    final normalized = canonicalKey(exerciseName);
    final rawLower = exerciseName.toLowerCase().trim();
    final combined = '$normalized $rawLower';
    final muscle = primaryMuscle.trim();

    final isHighCns = category.toLowerCase() == 'compound' &&
            (equipment.toLowerCase().contains('barbell') ||
                _highCnsKeywords.any((kw) => combined.contains(kw))) ||
        _highCnsKeywords.any((kw) => combined.contains(kw));

    // Core / Bụng
    if (muscle == 'Bụng' ||
        combined.contains('plank') ||
        combined.contains('leg raise') ||
        combined.contains('crunch') ||
        combined.contains('ab wheel') ||
        combined.contains('russian twist')) {
      return const ExerciseBiomechanics(
        region: BodyRegion.core,
        plane: BodyPlane.anterior,
        pattern: MovementPattern.core,
        specificMuscle: 'Bụng / Core',
        isHighCnsCompound: false,
      );
    }

    // Chân (Thân dưới)
    if (muscle == 'Chân') {
      if (combined.contains('leg curl') ||
          combined.contains('hamstring curl') ||
          combined.contains('nordic')) {
        return const ExerciseBiomechanics(
          region: BodyRegion.lower,
          plane: BodyPlane.posterior,
          pattern: MovementPattern.hamstringIso,
          specificMuscle: 'Đùi sau & Mông',
          isHighCnsCompound: false,
        );
      }

      if (combined.contains('hip abduction') ||
          combined.contains('abduction') ||
          combined.contains('kickback') ||
          combined.contains('calf')) {
        return const ExerciseBiomechanics(
          region: BodyRegion.lower,
          plane: BodyPlane.posterior,
          pattern: MovementPattern.gluteAbduction,
          specificMuscle: 'Đùi sau & Mông',
          isHighCnsCompound: false,
        );
      }

      if (combined.contains('deadlift') ||
          combined.contains('rdl') ||
          combined.contains('hip thrust') ||
          combined.contains('glute bridge') ||
          combined.contains('good morning')) {
        final cns = combined.contains('deadlift');
        return ExerciseBiomechanics(
          region: BodyRegion.lower,
          plane: BodyPlane.posterior,
          pattern: MovementPattern.hipHinge,
          specificMuscle: 'Đùi sau & Mông',
          isHighCnsCompound: cns,
        );
      }

      final cnsQuad = combined.contains('squat') &&
          !combined.contains('split') &&
          !combined.contains('hack') &&
          !combined.contains('goblet');
      return ExerciseBiomechanics(
        region: BodyRegion.lower,
        plane: BodyPlane.anterior,
        pattern: MovementPattern.quadDominant,
        specificMuscle: 'Đùi trước',
        isHighCnsCompound: cnsQuad,
      );
    }

    // Ngực
    if (muscle == 'Ngực') {
      return ExerciseBiomechanics(
        region: BodyRegion.upper,
        plane: BodyPlane.anterior,
        pattern: MovementPattern.horizontalPush,
        specificMuscle: 'Ngực',
        isHighCnsCompound: combined.contains('barbell bench press') ||
            (combined.contains('bench press') && equipment.toLowerCase().contains('barbell')),
      );
    }

    // Lưng
    if (muscle == 'Lưng') {
      if (combined.contains('hyperextension') || combined.contains('back extension')) {
        return const ExerciseBiomechanics(
          region: BodyRegion.upper,
          plane: BodyPlane.posterior,
          pattern: MovementPattern.hipHinge,
          specificMuscle: 'Lưng / Xô',
          isHighCnsCompound: false,
        );
      }

      if (combined.contains('pulldown') ||
          combined.contains('pull up') ||
          combined.contains('pull-up') ||
          combined.contains('chin up') ||
          combined.contains('iliac')) {
        return const ExerciseBiomechanics(
          region: BodyRegion.upper,
          plane: BodyPlane.posterior,
          pattern: MovementPattern.verticalPull,
          specificMuscle: 'Lưng / Xô',
          isHighCnsCompound: false,
        );
      }

      final cnsRow = combined.contains('pendlay') ||
          combined.contains('reverse grip barbell row') ||
          combined.contains('barbell row');
      return ExerciseBiomechanics(
        region: BodyRegion.upper,
        plane: BodyPlane.posterior,
        pattern: MovementPattern.horizontalPull,
        specificMuscle: 'Lưng / Xô',
        isHighCnsCompound: cnsRow,
      );
    }

    // Vai
    if (muscle == 'Vai') {
      if (combined.contains('face pull') ||
          combined.contains('rear delt') ||
          combined.contains('reverse fly')) {
        return const ExerciseBiomechanics(
          region: BodyRegion.upper,
          plane: BodyPlane.posterior,
          pattern: MovementPattern.rearDelt,
          specificMuscle: 'Vai sau',
          isHighCnsCompound: false,
        );
      }

      return ExerciseBiomechanics(
        region: BodyRegion.upper,
        plane: BodyPlane.anterior,
        pattern: MovementPattern.verticalPush,
        specificMuscle: 'Vai trước & ngang',
        isHighCnsCompound: combined.contains('z-press') ||
            (combined.contains('overhead press') && equipment.toLowerCase().contains('barbell')),
      );
    }

    // Tay
    if (muscle == 'Tay') {
      if (combined.contains('curl') || combined.contains('bicep')) {
        return const ExerciseBiomechanics(
          region: BodyRegion.upper,
          plane: BodyPlane.anterior,
          pattern: MovementPattern.biceps,
          specificMuscle: 'Tay trước',
          isHighCnsCompound: false,
        );
      }
      if (combined.contains('dip')) {
        return const ExerciseBiomechanics(
          region: BodyRegion.upper,
          plane: BodyPlane.anterior,
          pattern: MovementPattern.triceps,
          specificMuscle: 'Tay sau',
          isHighCnsCompound: false,
        );
      }
      return const ExerciseBiomechanics(
        region: BodyRegion.upper,
        plane: BodyPlane.posterior,
        pattern: MovementPattern.triceps,
        specificMuscle: 'Tay sau',
        isHighCnsCompound: false,
      );
    }

    // Toàn thân hoặc mặc định
    return ExerciseBiomechanics(
      region: BodyRegion.fullBody,
      plane: BodyPlane.balanced,
      pattern: MovementPattern.fullBody,
      specificMuscle: muscle.isNotEmpty ? muscle : 'Toàn thân',
      isHighCnsCompound: isHighCns,
    );
  }

  /// Phân tích cân bằng Thân trên/Dưới, Mặt trước/Sau và mức độ mỏi nhóm cơ hiện tại.
  static WorkoutBalanceSnapshot analyzeBalance({
    required List<WorkoutExercise> currentExercises,
    WorkoutSession? currentSession,
    List<WorkoutSession> recentProgramSessions = const [],
  }) {
    int sessionUpperCount = 0;
    int sessionLowerCount = 0;
    int sessionCoreCount = 0;
    int sessionAnteriorCount = 0;
    int sessionPosteriorCount = 0;
    int highCnsCountInSession = 0;

    final Map<String, int> sessionSetsByMuscle = {};
    final Map<String, int> sessionExCountByMuscle = {};

    for (final ex in currentExercises) {
      final bio = classify(
        exerciseName: ex.exerciseName,
        primaryMuscle: ex.primaryMuscle,
      );
      final setsCount = ex.sets.isNotEmpty ? ex.sets.length : 3;

      sessionSetsByMuscle[bio.specificMuscle] =
          (sessionSetsByMuscle[bio.specificMuscle] ?? 0) + setsCount;
      sessionExCountByMuscle[bio.specificMuscle] =
          (sessionExCountByMuscle[bio.specificMuscle] ?? 0) + 1;

      if (bio.isHighCnsCompound) highCnsCountInSession++;

      if (bio.region == BodyRegion.upper) {
        sessionUpperCount++;
      } else if (bio.region == BodyRegion.lower) {
        sessionLowerCount++;
      } else if (bio.region == BodyRegion.core) {
        sessionCoreCount++;
      } else {
        sessionUpperCount++;
        sessionLowerCount++;
      }

      if (bio.plane == BodyPlane.anterior) {
        sessionAnteriorCount++;
      } else if (bio.plane == BodyPlane.posterior) {
        sessionPosteriorCount++;
      } else {
        sessionAnteriorCount++;
        sessionPosteriorCount++;
      }
    }

    // Xác định các buổi vừa tập gần đây (liền kề trước buổi hiện tại hoặc trong 48h gần nhất)
    final Map<String, int> recentSetsByMuscle = {};
    final targetWeek = currentSession?.weekNumber ??
        (recentProgramSessions.isNotEmpty
            ? recentProgramSessions.map((s) => s.weekNumber).reduce((a, b) => a > b ? a : b)
            : 1);

    final now = DateTime.now();

    // Tính cân bằng tuần: gộp tất cả các buổi cùng tuần, thay buổi hiện tại bằng currentExercises (live)
    int weekUpperSets = 0;
    int weekLowerSets = 0;
    int weekAnteriorSets = 0;
    int weekPosteriorSets = 0;

    void accumulateSession(List<WorkoutExercise> list) {
      for (final ex in list) {
        final bio = classify(
          exerciseName: ex.exerciseName,
          primaryMuscle: ex.primaryMuscle,
        );
        final setsCount = ex.sets.isNotEmpty ? ex.sets.length : 3;
        if (bio.region == BodyRegion.upper) {
          weekUpperSets += setsCount;
        } else if (bio.region == BodyRegion.lower) {
          weekLowerSets += setsCount;
        } else if (bio.region == BodyRegion.fullBody) {
          weekUpperSets += (setsCount / 2).round();
          weekLowerSets += (setsCount / 2).round();
        }

        if (bio.plane == BodyPlane.anterior) {
          weekAnteriorSets += setsCount;
        } else if (bio.plane == BodyPlane.posterior) {
          weekPosteriorSets += setsCount;
        } else {
          weekAnteriorSets += (setsCount / 2).round();
          weekPosteriorSets += (setsCount / 2).round();
        }
      }
    }

    // Cộng phần buổi hiện tại
    accumulateSession(currentExercises);

    for (final s in recentProgramSessions) {
      if (currentSession != null && s.id == currentSession.id) continue;

      final isSameWeek = s.weekNumber == targetWeek;
      if (isSameWeek) {
        accumulateSession(s.exercises);
      }

      bool isImmediatelyPrevious = false;
      if (currentSession != null) {
        if (s.weekNumber == currentSession.weekNumber &&
            s.sessionNumber < currentSession.sessionNumber &&
            (currentSession.sessionNumber - s.sessionNumber) <= 1) {
          isImmediatelyPrevious = true;
        } else if (s.weekNumber == currentSession.weekNumber - 1 &&
            currentSession.sessionNumber == 1 &&
            s.sessionNumber >= 3) {
          isImmediatelyPrevious = true;
        }
      }

      bool isWithin48Hours = false;
      final refTime = s.endTime ?? s.startTime;
      if (refTime != null &&
          s.status != SessionStatus.pending &&
          now.difference(refTime).inHours.abs() <= 48) {
        isWithin48Hours = true;
      }

      if (isImmediatelyPrevious || isWithin48Hours) {
        // Chỉ tính tải mỏi gần đây nếu buổi đó có bài và đã hoàn thành/đang tập hoặc là buổi kế trước trong giáo án
        for (final ex in s.exercises) {
          final bio = classify(
            exerciseName: ex.exerciseName,
            primaryMuscle: ex.primaryMuscle,
          );
          final completedOrPlanned = ex.completedSetsCount > 0
              ? ex.completedSetsCount
              : (s.status == SessionStatus.pending ? ex.sets.length : 0);
          final effectiveSets = completedOrPlanned > 0 ? completedOrPlanned : ex.sets.length;
          if (effectiveSets > 0) {
            recentSetsByMuscle[bio.specificMuscle] =
                (recentSetsByMuscle[bio.specificMuscle] ?? 0) + effectiveSets;
          }
        }
      }
    }

    // Tổng hợp % Thân trên / Thân dưới và Mặt trước / Mặt sau
    final totalUL = weekUpperSets + weekLowerSets;
    final int upperPct = totalUL == 0 ? 50 : ((weekUpperSets / totalUL) * 100).round().clamp(0, 100);
    final int lowerPct = totalUL == 0 ? 50 : 100 - upperPct;

    final totalAP = weekAnteriorSets + weekPosteriorSets;
    final int anteriorPct =
        totalAP == 0 ? 50 : ((weekAnteriorSets / totalAP) * 100).round().clamp(0, 100);
    final int posteriorPct = totalAP == 0 ? 50 : 100 - anteriorPct;

    final String upperLowerStatus;
    if (totalUL == 0) {
      upperLowerStatus = 'Chưa có bài tập';
    } else if ((upperPct - lowerPct).abs() <= 16) {
      upperLowerStatus = 'Cân bằng';
    } else if (upperPct > lowerPct) {
      upperLowerStatus = 'Thiên Thân trên';
    } else {
      upperLowerStatus = 'Thiên Thân dưới';
    }

    final String anteriorPosteriorStatus;
    if (totalAP == 0) {
      anteriorPosteriorStatus = 'Chưa có bài tập';
    } else if ((anteriorPct - posteriorPct).abs() <= 16) {
      anteriorPosteriorStatus = 'Cân bằng';
    } else if (anteriorPct > posteriorPct) {
      anteriorPosteriorStatus = 'Thiên Mặt trước';
    } else {
      anteriorPosteriorStatus = 'Thiên Mặt sau';
    }

    // Trạng thái mỏi cho từng nhóm cơ
    final allMuscles = <String>{
      ...sessionSetsByMuscle.keys,
      ...recentSetsByMuscle.keys,
    };
    final Map<String, MuscleFatigueInfo> muscleFatigue = {};

    for (final m in allMuscles) {
      final sSets = sessionSetsByMuscle[m] ?? 0;
      final sCount = sessionExCountByMuscle[m] ?? 0;
      final rSets = recentSetsByMuscle[m] ?? 0;

      late final MuscleFatigueLevel level;
      late final String reason;

      if (sSets >= 6 || sCount >= 2) {
        level = MuscleFatigueLevel.fatigued;
        reason = 'Đã tập $sCount bài ($sSets sets) trong buổi này — tránh lặp thêm gây quá tải.';
      } else if (rSets >= 4) {
        level = MuscleFatigueLevel.fatigued;
        reason = 'Vừa tải $rSets sets ở buổi liền trước — nên ưu tiên nhóm cơ khác để hồi phục.';
      } else if (sSets >= 3 || rSets >= 2) {
        level = MuscleFatigueLevel.moderate;
        reason = sSets > 0
            ? 'Đang có $sSets sets trong buổi, có thể thêm tối đa 1 bài bổ trợ khác góc.'
            : 'Đã chạm nhẹ ($rSets sets) ở buổi gần đây.';
      } else {
        level = MuscleFatigueLevel.fresh;
        reason = 'Nhóm cơ đang tươi mới, sẵn sàng tiếp nhận kích thích.';
      }

      muscleFatigue[m] = MuscleFatigueInfo(
        specificMuscle: m,
        sessionSets: sSets,
        sessionExerciseCount: sCount,
        recentSets: rSets,
        level: level,
        reason: reason,
      );
    }

    final fatiguedMuscles = muscleFatigue.values
        .where((info) => info.level == MuscleFatigueLevel.fatigued)
        .toList()
      ..sort((a, b) => (b.sessionSets + b.recentSets).compareTo(a.sessionSets + a.recentSets));

    // Lời khuyên tổng hợp 1 dòng cho HLV
    final List<String> advices = [];
    if (currentExercises.isEmpty && totalUL == 0) {
      advices.add('Chưa có bài trong buổi — hãy chọn Combo Thân trên/Thân dưới hoặc bài Compound nền tảng.');
    } else {
      if (sessionAnteriorCount > sessionPosteriorCount || anteriorPct >= 58) {
        advices.add('Đang thiên Mặt trước ($anteriorPct%) → nên thêm bài Kéo / Mặt sau (Lưng, Vai sau, Đùi sau).');
      } else if (sessionPosteriorCount > sessionAnteriorCount || posteriorPct >= 58) {
        advices.add('Đang thiên Mặt sau ($posteriorPct%) → nên bổ sung Đẩy / Mặt trước (Ngực, Vai, Đùi trước).');
      }

      if (upperPct >= 62) {
        advices.add('Tuần này thiên Thân trên ($upperPct%) → ưu tiên bổ sung Thân dưới.');
      } else if (lowerPct >= 62) {
        advices.add('Tuần này thiên Thân dưới ($lowerPct%) → ưu tiên bổ sung Thân trên.');
      }

      if (fatiguedMuscles.isNotEmpty) {
        final names = fatiguedMuscles.take(2).map((e) => e.specificMuscle).join(', ');
        advices.add('Tránh thêm trùng vào $names đang mỏi.');
      }

      if (advices.isEmpty) {
        advices.add('Tỷ lệ Thân trên/Dưới và Mặt trước/Sau đang cân bằng tốt — chọn bài tươi mới tiếp theo.');
      }
    }

    return WorkoutBalanceSnapshot(
      sessionUpperCount: sessionUpperCount,
      sessionLowerCount: sessionLowerCount,
      sessionCoreCount: sessionCoreCount,
      sessionAnteriorCount: sessionAnteriorCount,
      sessionPosteriorCount: sessionPosteriorCount,
      upperPct: upperPct,
      lowerPct: lowerPct,
      anteriorPct: anteriorPct,
      posteriorPct: posteriorPct,
      upperLowerStatus: upperLowerStatus,
      anteriorPosteriorStatus: anteriorPosteriorStatus,
      muscleFatigue: muscleFatigue,
      fatiguedMuscles: fatiguedMuscles,
      highCnsCountInSession: highCnsCountInSession,
      coachingSummary: advices.join(' '),
    );
  }

  /// Gợi ý các bài tập tiếp theo tối ưu: không trùng cơ đang mỏi, cân bằng Trên/Dưới & Trước/Sau.
  static List<NextExerciseRecommendation> recommendNextExercises({
    required List<Exercise> library,
    required List<WorkoutExercise> currentExercises,
    WorkoutSession? currentSession,
    List<WorkoutSession> recentProgramSessions = const [],
    RecommendationFocus focus = RecommendationFocus.auto,
    int limit = 10,
  }) {
    final deduped = ExerciseClassifier.deduplicateExercises(library);
    final existingIds = currentExercises.map((e) => e.exerciseId).where((id) => id.isNotEmpty).toSet();
    final existingKeys = currentExercises.map((e) => canonicalKey(e.exerciseName)).toSet();

    final usedPatternsInSession = <MovementPattern>{};
    for (final ex in currentExercises) {
      usedPatternsInSession.add(
        classify(exerciseName: ex.exerciseName, primaryMuscle: ex.primaryMuscle).pattern,
      );
    }

    final snapshot = analyzeBalance(
      currentExercises: currentExercises,
      currentSession: currentSession,
      recentProgramSessions: recentProgramSessions,
    );

    final lastBio = currentExercises.isNotEmpty
        ? classify(
            exerciseName: currentExercises.last.exerciseName,
            primaryMuscle: currentExercises.last.primaryMuscle,
          )
        : null;

    final List<NextExerciseRecommendation> results = [];

    for (final ex in deduped) {
      final exKey = canonicalKey(ex.name);
      if ((ex.id.isNotEmpty && existingIds.contains(ex.id)) || existingKeys.contains(exKey)) {
        continue;
      }

      final bio = classify(
        exerciseName: ex.name,
        primaryMuscle: ex.primaryMuscle,
        category: ex.category,
        equipment: ex.equipment,
      );

      // Áp dụng bộ lọc định hướng nếu người dùng chọn thủ công
      if (focus == RecommendationFocus.upper && bio.region != BodyRegion.upper) continue;
      if (focus == RecommendationFocus.lower && bio.region != BodyRegion.lower) continue;
      if (focus == RecommendationFocus.anterior && bio.plane != BodyPlane.anterior) continue;
      if (focus == RecommendationFocus.posterior && bio.plane != BodyPlane.posterior) continue;

      int score = 55;
      final List<String> tags = [bio.regionLabel, bio.planeLabel];
      final List<String> reasons = [];
      bool hasFatigueWarning = false;
      bool isSupersetWithLast = false;

      final fatigue = snapshot.muscleFatigue[bio.specificMuscle];
      late final String fatigueStatusLabel;

      // 1. Bảo vệ mệt mỏi & chống trùng lặp nhóm cơ
      if (fatigue != null && fatigue.level == MuscleFatigueLevel.fatigued) {
        hasFatigueWarning = true;
        if (fatigue.sessionExerciseCount >= 2 || fatigue.sessionSets >= 6) {
          score -= 42;
          fatigueStatusLabel = '${bio.specificMuscle} đã tải nhiều (${fatigue.sessionSets} sets)';
        } else {
          score -= 30;
          fatigueStatusLabel = '${bio.specificMuscle} vừa tập (${fatigue.recentSets} sets buổi trước)';
        }
        reasons.add(fatigue.reason);
      } else if (fatigue != null && fatigue.sessionExerciseCount == 1) {
        score -= 18;
        fatigueStatusLabel = '${bio.specificMuscle} đã có 1 bài (${fatigue.sessionSets} sets)';
      } else if (fatigue != null && fatigue.level == MuscleFatigueLevel.moderate) {
        score -= 6;
        fatigueStatusLabel = '${bio.specificMuscle} tải nhẹ trước đó';
      } else {
        score += 14;
        fatigueStatusLabel = 'Cơ ${bio.specificMuscle} đang tươi mới';
        tags.add('Không trùng cơ mỏi');
        reasons.add('Nhóm cơ ${bio.specificMuscle} chưa bị mỏi, tránh chồng tải cục bộ');
      }

      if (usedPatternsInSession.contains(bio.pattern)) {
        score -= 20;
      }

      if (snapshot.highCnsCountInSession >= 2) {
        if (bio.isHighCnsCompound) {
          score -= 16;
        } else {
          score += 10;
          reasons.add('Đỡ tốn sức thần kinh (CNS) sau chuỗi bài nặng');
        }
      }

      // 2. Cân bằng Mặt trước <-> Mặt sau
      final sessionAnteriorSkew = snapshot.sessionAnteriorCount - snapshot.sessionPosteriorCount;
      final needPosterior = sessionAnteriorSkew > 0 || snapshot.anteriorPct >= 58;
      final needAnterior = sessionAnteriorSkew < 0 || snapshot.posteriorPct >= 58;

      if (needPosterior) {
        if (bio.plane == BodyPlane.posterior) {
          score += snapshot.anteriorPct >= 65 ? 32 : 26;
          tags.add('Bù Mặt sau');
          reasons.insert(0, 'Cân bằng lại chuỗi Mặt sau (${snapshot.posteriorPct}%) sau bài Mặt trước');
        } else if (bio.plane == BodyPlane.anterior) {
          score -= 10;
        }
      } else if (needAnterior) {
        if (bio.plane == BodyPlane.anterior) {
          score += snapshot.posteriorPct >= 65 ? 32 : 26;
          tags.add('Bù Mặt trước');
          reasons.insert(0, 'Cân bằng lại Mặt trước (${snapshot.anteriorPct}%) sau chuỗi Mặt sau');
        } else if (bio.plane == BodyPlane.posterior) {
          score -= 10;
        }
      }

      // 3. Cân bằng Thân trên <-> Thân dưới
      if (focus == RecommendationFocus.auto) {
        if (snapshot.upperPct >= 62) {
          if (bio.region == BodyRegion.lower) {
            score += 24;
            tags.add('Bù Thân dưới');
            reasons.insert(0, 'Cân bằng lại Thân dưới đang thiếu (${snapshot.lowerPct}% vs Trên ${snapshot.upperPct}%)');
          } else if (bio.region == BodyRegion.upper && currentExercises.isNotEmpty) {
            score -= 8;
          }
        } else if (snapshot.lowerPct >= 62) {
          if (bio.region == BodyRegion.upper) {
            score += 24;
            tags.add('Bù Thân trên');
            reasons.insert(0, 'Cân bằng lại Thân trên đang thiếu (${snapshot.upperPct}% vs Dưới ${snapshot.lowerPct}%)');
          } else if (bio.region == BodyRegion.lower && currentExercises.isNotEmpty) {
            score -= 8;
          }
        } else if (currentExercises.isEmpty) {
          if (ex.category.toLowerCase() == 'compound') {
            score += 8;
          }
        } else {
          if (currentExercises.length >= 4 && bio.region == BodyRegion.core) {
            score += 12;
            tags.add('Kết buổi Core');
          }
          if (currentExercises.length >= 3) {
            final sessSkew = snapshot.sessionUpperCount - snapshot.sessionLowerCount;
            if (sessSkew >= 3 && bio.region == BodyRegion.lower) {
              score += 8;
            } else if (sessSkew <= -3 && bio.region == BodyRegion.upper) {
              score += 8;
            }
          }
        }
      }

      // 4. Bắt cặp đối kháng / tập chung thông minh với bài ngay trước đó
      if (lastBio != null && _areAntagonisticPair(lastBio.pattern, bio.pattern)) {
        score += 16;
        isSupersetWithLast = true;
        tags.add('Cặp đối kháng');
        reasons.insert(0, 'Ghép đối kháng cực hợp sau "${currentExercises.last.exerciseName}" — không chồng mỏi');
      }

      final clampedScore = score.clamp(10, 99);
      final primaryReason = reasons.isNotEmpty
          ? reasons.first
          : 'Bổ sung ${bio.specificMuscle} giúp buổi tập đa dạng & cân đối.';

      results.add(
        NextExerciseRecommendation(
          exercise: ex,
          biomechanics: bio,
          matchScore: clampedScore,
          primaryReason: primaryReason,
          tags: tags.toSet().toList(),
          fatigueStatusLabel: fatigueStatusLabel,
          isSupersetWithLast: isSupersetWithLast,
          hasFatigueWarning: hasFatigueWarning,
        ),
      );
    }

    results.sort((a, b) {
      final byScore = b.matchScore.compareTo(a.matchScore);
      if (byScore != 0) return byScore;
      if (a.hasFatigueWarning != b.hasFatigueWarning) {
        return a.hasFatigueWarning ? 1 : -1;
      }
      if (currentExercises.length < 3) {
        final aComp = a.exercise.category.toLowerCase() == 'compound';
        final bComp = b.exercise.category.toLowerCase() == 'compound';
        if (aComp != bComp) return aComp ? -1 : 1;
      }
      return a.exercise.name.compareTo(b.exercise.name);
    });

    if (results.length > limit) {
      return results.sublist(0, limit);
    }
    return results;
  }

  /// Xây dựng các Combo Thân trên, Thân dưới, Chuỗi Superset & Toàn thân kèm kiểm tra mỏi/cân bằng.
  static List<SuggestedExerciseCombo> buildSuggestedCombos({
    required List<Exercise> library,
    required List<WorkoutExercise> currentExercises,
    WorkoutSession? currentSession,
    List<WorkoutSession> recentProgramSessions = const [],
    ComboCategory filter = ComboCategory.all,
  }) {
    final deduped = ExerciseClassifier.deduplicateExercises(library);
    final existingKeys = currentExercises.map((e) => canonicalKey(e.exerciseName)).toSet();
    final existingIds = currentExercises.map((e) => e.exerciseId).where((id) => id.isNotEmpty).toSet();

    final snapshot = analyzeBalance(
      currentExercises: currentExercises,
      currentSession: currentSession,
      recentProgramSessions: recentProgramSessions,
    );

    final List<SuggestedExerciseCombo> combos = [];

    for (final tpl in _comboTemplates) {
      if (filter != ComboCategory.all && tpl.category != filter) continue;

      final List<Exercise> resolved = [];
      final List<ExerciseBiomechanics> itemBios = [];
      final Set<String> usedKeysInCombo = {};

      for (int i = 0; i < tpl.targetNames.length; i++) {
        final targetName = tpl.targetNames[i];
        final fallbackPattern = i < tpl.fallbackPatterns.length
            ? tpl.fallbackPatterns[i]
            : MovementPattern.fullBody;

        final ex = _resolveExerciseForCombo(
          library: deduped,
          targetName: targetName,
          fallbackPattern: fallbackPattern,
          alreadyPickedKeys: usedKeysInCombo,
        );
        if (ex != null) {
          usedKeysInCombo.add(canonicalKey(ex.name));
          resolved.add(ex);
          itemBios.add(
            classify(
              exerciseName: ex.name,
              primaryMuscle: ex.primaryMuscle,
              category: ex.category,
              equipment: ex.equipment,
            ),
          );
        }
      }

      if (resolved.isEmpty) continue;

      int upperCount = 0;
      int lowerCount = 0;
      int antCount = 0;
      int postCount = 0;
      final List<String> alreadyInSessionNames = [];
      final Set<String> fatiguedWarningsSet = {};

      for (int i = 0; i < resolved.length; i++) {
        final ex = resolved[i];
        final bio = itemBios[i];

        if (bio.region == BodyRegion.upper) {
          upperCount++;
        } else if (bio.region == BodyRegion.lower) {
          lowerCount++;
        } else if (bio.region == BodyRegion.fullBody) {
          upperCount++;
          lowerCount++;
        }

        if (bio.plane == BodyPlane.anterior) {
          antCount++;
        } else if (bio.plane == BodyPlane.posterior) {
          postCount++;
        } else {
          antCount++;
          postCount++;
        }

        final key = canonicalKey(ex.name);
        if ((ex.id.isNotEmpty && existingIds.contains(ex.id)) || existingKeys.contains(key)) {
          alreadyInSessionNames.add(ex.name);
        }

        final fatigue = snapshot.muscleFatigue[bio.specificMuscle];
        if (fatigue != null && fatigue.level == MuscleFatigueLevel.fatigued) {
          fatiguedWarningsSet.add(bio.specificMuscle);
        }
      }

      final totalUL = upperCount + lowerCount;
      final int upperPct = totalUL == 0 ? 50 : ((upperCount / totalUL) * 100).round();
      final int lowerPct = totalUL == 0 ? 50 : 100 - upperPct;

      final totalAP = antCount + postCount;
      final int anteriorPct = totalAP == 0 ? 50 : ((antCount / totalAP) * 100).round();
      final int posteriorPct = totalAP == 0 ? 50 : 100 - anteriorPct;

      final int newCount = resolved.length - alreadyInSessionNames.length;

      // Điểm phù hợp theo thể trạng & cân bằng hiện tại
      int score = 70;
      if (fatiguedWarningsSet.isEmpty) {
        score += 15;
      } else {
        score -= fatiguedWarningsSet.length * 14;
      }

      if (newCount == 0) {
        score -= 35;
      } else if (newCount == resolved.length) {
        score += 6;
      }

      if (snapshot.upperPct >= 62 && lowerPct >= 50) score += 14;
      if (snapshot.lowerPct >= 62 && upperPct >= 50) score += 14;
      if (snapshot.anteriorPct >= 58 && posteriorPct >= 50) score += 12;
      if (snapshot.posteriorPct >= 58 && anteriorPct >= 50) score += 12;

      combos.add(
        SuggestedExerciseCombo(
          id: tpl.id,
          title: tpl.title,
          subtitle: tpl.subtitle,
          category: tpl.category,
          exercises: resolved,
          itemBiomechanics: itemBios,
          isSuperset: tpl.isSuperset,
          suggestedSupersetLabel: tpl.suggestedSupersetLabel,
          upperPct: upperPct,
          lowerPct: lowerPct,
          anteriorPct: anteriorPct,
          posteriorPct: posteriorPct,
          newExercisesCount: newCount,
          alreadyInSessionNames: alreadyInSessionNames,
          fatiguedWarnings: fatiguedWarningsSet.toList(),
          compatibilityScore: score.clamp(10, 99),
          badgeText: tpl.badgeText,
        ),
      );
    }

    combos.sort((a, b) => b.compatibilityScore.compareTo(a.compatibilityScore));
    return combos;
  }

  static bool _areAntagonisticPair(MovementPattern a, MovementPattern b) {
    bool pair(MovementPattern x, MovementPattern y) =>
        (a == x && b == y) || (a == y && b == x);

    return pair(MovementPattern.horizontalPush, MovementPattern.horizontalPull) ||
        pair(MovementPattern.horizontalPush, MovementPattern.rearDelt) ||
        pair(MovementPattern.verticalPush, MovementPattern.verticalPull) ||
        pair(MovementPattern.verticalPush, MovementPattern.rearDelt) ||
        pair(MovementPattern.quadDominant, MovementPattern.hipHinge) ||
        pair(MovementPattern.quadDominant, MovementPattern.hamstringIso) ||
        pair(MovementPattern.quadDominant, MovementPattern.gluteAbduction) ||
        pair(MovementPattern.biceps, MovementPattern.triceps);
  }

  static Exercise? _resolveExerciseForCombo({
    required List<Exercise> library,
    required String targetName,
    required MovementPattern fallbackPattern,
    required Set<String> alreadyPickedKeys,
  }) {
    final targetKey = canonicalKey(targetName);

    // 1. Khớp chính xác tên chuẩn hoá
    for (final ex in library) {
      final k = canonicalKey(ex.name);
      if (k == targetKey && !alreadyPickedKeys.contains(k)) {
        return ex;
      }
    }

    // 2. Khớp chứa từ khoá
    for (final ex in library) {
      final k = canonicalKey(ex.name);
      if (!alreadyPickedKeys.contains(k) && (k.contains(targetKey) || targetKey.contains(k))) {
        return ex;
      }
    }

    // 3. Fallback cùng mẫu chuyển động sinh cơ học trong thư viện thực tế
    for (final ex in library) {
      final k = canonicalKey(ex.name);
      if (alreadyPickedKeys.contains(k)) continue;
      final bio = classify(
        exerciseName: ex.name,
        primaryMuscle: ex.primaryMuscle,
        category: ex.category,
        equipment: ex.equipment,
      );
      if (bio.pattern == fallbackPattern) {
        return ex;
      }
    }

    return null;
  }
}
