import 'dart:math' as math;

import '../../models/biometrics.dart';
import '../../models/client.dart';
import '../../models/workout_exercise.dart';
import '../../models/workout_session.dart';
import '../../models/workout_set.dart';
import 'biomechanical_load_standards.dart';
import 'exercise_classifier.dart';
import 'fitness_calculators.dart';

/// Định hướng gợi ý mức tạ cho lần tập tới.
enum WeightSuggestionMode {
  progression,
  maintain,
  optimalCeiling,
  injuryGuard,
  deload,
  estimated,
}

/// Hồ sơ mức tạ quen tập & gợi ý thông minh theo thể trạng cho từng bài tập.
class ExerciseWeightProfile {
  final String canonicalKey;
  final bool hasHistory;
  final double habitualWeightKg;
  final double? lastWeightKg;
  final int? lastReps;
  final String? lastRpe;
  final int typicalReps;
  final int typicalSetCount;
  final double bestWeightKg;
  final double bestE1RmKg;
  final double suggestedWeightKg;
  final int suggestedReps;
  final WeightSuggestionMode mode;
  final String reasonLabel;
  final List<double> quickPresetsKg;
  final int loggedSetsCount;
  final int sessionsCount;
  final ExerciseOverloadRole overloadRole;
  final double safeMaxWeightKg;
  final double optimalMaxWeightKg;
  final double relativeBwRatio;
  final bool exceedsSafeCeiling;
  final double currentBodyWeightKg;
  final double? weightDeltaSinceLastSessionKg;
  final String? weightTrendNote;

  const ExerciseWeightProfile({
    required this.canonicalKey,
    required this.hasHistory,
    required this.habitualWeightKg,
    this.lastWeightKg,
    this.lastReps,
    this.lastRpe,
    required this.typicalReps,
    required this.typicalSetCount,
    required this.bestWeightKg,
    required this.bestE1RmKg,
    required this.suggestedWeightKg,
    required this.suggestedReps,
    required this.mode,
    required this.reasonLabel,
    required this.quickPresetsKg,
    required this.loggedSetsCount,
    required this.sessionsCount,
    this.overloadRole = ExerciseOverloadRole.primaryCompound,
    this.safeMaxWeightKg = 0.0,
    this.optimalMaxWeightKg = 0.0,
    this.relativeBwRatio = 0.0,
    this.exceedsSafeCeiling = false,
    this.currentBodyWeightKg = 0.0,
    this.weightDeltaSinceLastSessionKg,
    this.weightTrendNote,
  });

  static String formatKg(double kg) {
    if (kg <= 0) return 'BW';
    return kg % 1 == 0 ? '${kg.toInt()} kg' : '${kg.toStringAsFixed(1)} kg';
  }

  static String formatCompactKg(double kg) {
    if (kg <= 0) return 'BW';
    return kg % 1 == 0 ? '${kg.toInt()}kg' : '${kg.toStringAsFixed(1)}kg';
  }
}

class _SessionWorkingSummary {
  final List<WorkoutSet> workingSets;
  final WorkoutSet topSet;
  final int rawSetCount;
  final DateTime? sessionDate;

  const _SessionWorkingSummary({
    required this.workingSets,
    required this.topSet,
    required this.rawSetCount,
    this.sessionDate,
  });
}

/// Engine phân tích lịch sử mức tạ từng bài tập để nắm bắt mức tạ quen tập & gợi ý an toàn theo thể trạng.
class ExerciseWeightAdvisor {
  static String canonicalKey(String exerciseName) => _canonical(exerciseName);

  static String _canonical(String exerciseName) {
    final cleaned = ExerciseClassifier.cleanExerciseName(exerciseName);
    return ExerciseClassifier.canonicalExerciseKey(cleaned);
  }

  /// Bước tăng/giảm hợp lý (kg) tuỳ theo vai trò bài tập, thiết bị và ngưỡng tạ.
  static double incrementStepFor({
    required String exerciseName,
    required String primaryMuscle,
    String equipment = '',
    String category = '',
    double referenceWeightKg = 20,
  }) {
    final role = BiomechanicalLoadStandards.classifyRole(
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
      category: category,
      equipment: equipment,
    );
    final lowerName = exerciseName.toLowerCase();
    final lowerEq = equipment.toLowerCase();

    if (role == ExerciseOverloadRole.coreBodyweight) {
      return 1.0;
    }

    if (role == ExerciseOverloadRole.isolationAccessory) {
      if (referenceWeightKg >= 35 ||
          lowerEq.contains('machine') ||
          lowerEq.contains('cable')) {
        return referenceWeightKg >= 20 ? 2.0 : 1.0;
      }
      return 1.0;
    }

    if (referenceWeightKg >= 40 ||
        lowerName.contains('squat') ||
        lowerName.contains('deadlift') ||
        lowerName.contains('rdl') ||
        lowerName.contains('leg press') ||
        lowerName.contains('hip thrust')) {
      return 2.5;
    }

    if (referenceWeightKg > 0 &&
        referenceWeightKg < 15 &&
        !lowerEq.contains('barbell')) {
      return 1.0;
    }

    if (lowerEq.contains('barbell') ||
        lowerEq.contains('machine') ||
        lowerEq.contains('smith')) {
      return 2.5;
    }

    return 2.0;
  }

  static double _roundToStep(double value, double step) {
    if (value <= 0) return 0.0;
    final effectiveStep = step <= 0 ? 1.0 : step;
    final rounded = (value / effectiveStep).round() * effectiveStep;
    return double.parse(rounded.clamp(0.5, 500.0).toStringAsFixed(1));
  }

  /// Phân tích mức tạ quen tập và đề xuất mức tạ an toàn cho một bài tập cụ thể.
  static ExerciseWeightProfile suggestForExercise({
    required String exerciseName,
    required String primaryMuscle,
    String equipment = '',
    String category = '',
    required List<WorkoutSession> historySessions,
    Client? client,
    Biometrics? latestBiometrics,
    List<Biometrics>? biometricsHistory,
    String? excludeSessionId,
  }) {
    final key = _canonical(exerciseName);
    final List<({WorkoutSession session, WorkoutExercise exercise})> matching =
        [];

    for (final s in historySessions) {
      if (excludeSessionId != null && s.id == excludeSessionId) continue;
      for (final ex in s.exercises) {
        if (ex.exerciseName.trim().isEmpty) continue;
        if (_canonical(ex.exerciseName) == key) {
          matching.add((session: s, exercise: ex));
          break;
        }
      }
    }

    matching.sort((a, b) {
      final w = a.session.weekNumber.compareTo(b.session.weekNumber);
      if (w != 0) return w;
      final sn = a.session.sessionNumber.compareTo(b.session.sessionNumber);
      if (sn != 0) return sn;
      final at = a.session.startTime ?? DateTime(2000);
      final bt = b.session.startTime ?? DateTime(2000);
      return at.compareTo(bt);
    });

    final List<_SessionWorkingSummary> summaries = [];
    for (final item in matching) {
      final sets = item.exercise.sets;
      final completedWeighted =
          sets.where((s) => s.isCompleted && s.weightKg > 0).toList();
      final sourceSets = completedWeighted.isNotEmpty
          ? completedWeighted
          : sets.where((s) => s.weightKg > 0).toList();
      if (sourceSets.isEmpty) continue;

      final maxKg = sourceSets
          .map((s) => s.weightKg)
          .reduce((a, b) => a > b ? a : b);
      final distinctKg =
          sourceSets.map((s) => (s.weightKg * 2).round() / 2.0).toSet();

      // Loại bỏ các set khởi động quá nhẹ (< 65% mức đỉnh của buổi nếu buổi có nhiều mức tạ)
      final workingSets = distinctKg.length >= 2
          ? sourceSets.where((s) => s.weightKg >= maxKg * 0.65).toList()
          : sourceSets;
      final effectiveWorking =
          workingSets.isNotEmpty ? workingSets : sourceSets;

      WorkoutSet topSet = effectiveWorking.first;
      for (final st in effectiveWorking) {
        if (st.weightKg > topSet.weightKg ||
            (st.weightKg == topSet.weightKg && st.reps > topSet.reps)) {
          topSet = st;
        }
      }

      summaries.add(
        _SessionWorkingSummary(
          workingSets: effectiveWorking,
          topSet: topSet,
          rawSetCount: sets.isNotEmpty ? sets.length : 3,
          sessionDate: item.session.startTime ?? item.session.endTime,
        ),
      );
    }

    if (summaries.isEmpty) {
      return _buildEstimatedStarterProfile(
        canonicalKey: key,
        exerciseName: exerciseName,
        primaryMuscle: primaryMuscle,
        equipment: equipment,
        category: category,
        client: client,
        latestBiometrics: latestBiometrics,
        biometricsHistory: biometricsHistory,
      );
    }

    // 1. Tính mức tạ quen tập theo mode có trọng số thời gian (buổi gần nhất ưu tiên cao hơn)
    final Map<double, double> weightedWeightFreq = {};
    final Map<int, int> repsFreq = {};
    final List<int> setCounts = [];
    double bestWeightKg = 0.0;
    double bestE1RmKg = 0.0;
    int totalLoggedSets = 0;

    for (int i = 0; i < summaries.length; i++) {
      final summary = summaries[i];
      final recencyWeight = 1.0 + (0.6 * (i + 1) / summaries.length);
      setCounts.add(summary.rawSetCount);

      for (final st in summary.workingSets) {
        totalLoggedSets++;
        final bucketKg = (st.weightKg * 2).round() / 2.0;
        weightedWeightFreq[bucketKg] =
            (weightedWeightFreq[bucketKg] ?? 0.0) + recencyWeight;

        if (st.reps > 0) {
          repsFreq[st.reps] = (repsFreq[st.reps] ?? 0) + 1;
        }

        if (st.weightKg > bestWeightKg) {
          bestWeightKg = st.weightKg;
        }

        final e1rm = FitnessCalculators.calculateEstimated1RM(
          weightKg: st.weightKg,
          completedReps: st.reps > 0 ? st.reps : 1,
          rpeNumeric: FitnessCalculators.parseRpe(st.rpe),
        );
        if (e1rm > bestE1RmKg) {
          bestE1RmKg = e1rm;
        }
      }
    }

    double habitualWeightKg = summaries.last.topSet.weightKg;
    double bestFreqScore = -1.0;
    weightedWeightFreq.forEach((kg, score) {
      if (score > bestFreqScore ||
          (score == bestFreqScore && kg > habitualWeightKg)) {
        bestFreqScore = score;
        habitualWeightKg = kg;
      }
    });

    final lastTop = summaries.last.topSet;
    final double lastWeightKg = lastTop.weightKg;
    final int lastReps = lastTop.reps > 0 ? lastTop.reps : 8;
    final String lastRpe = lastTop.rpe;

    int typicalReps = lastReps;
    int bestRepCount = -1;
    repsFreq.forEach((rep, cnt) {
      if (cnt > bestRepCount) {
        bestRepCount = cnt;
        typicalReps = rep;
      }
    });

    setCounts.sort();
    final int medianSetCount = setCounts[setCounts.length ~/ 2].clamp(2, 5);

    // 2. Lượng giá trần an toàn & vai trò cơ sinh học dựa trên cân nặng & lịch sử InBody
    final assessment = BiomechanicalLoadStandards.assessExerciseLoad(
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
      equipment: equipment,
      category: category,
      currentWorkingKg: lastWeightKg,
      client: client,
      latestBiometrics: latestBiometrics,
      biometricsHistory: biometricsHistory,
    );

    final double step = incrementStepFor(
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
      equipment: equipment,
      category: category,
      referenceWeightKg: lastWeightKg > 0 ? lastWeightKg : habitualWeightKg,
    );

    // 3. Quy đổi allometric theo biến động cân nặng giữa buổi tập gần nhất và hiện tại
    final double currentBw = assessment.body.actualWeightKg;
    final double sessionBw = BiomechanicalLoadStandards.resolveWeightAtDate(
      date: summaries.last.sessionDate,
      biometricsHistory: biometricsHistory,
      fallbackWeightKg: currentBw,
    );
    final double bwDelta = currentBw - sessionBw;
    final double bwRatio = sessionBw > 0 ? currentBw / sessionBw : 1.0;
    final bool hasSignificantBwShift = (bwRatio - 1.0).abs() >= 0.03 &&
        assessment.role != ExerciseOverloadRole.coreBodyweight;
    final double allometric = hasSignificantBwShift
        ? math.pow(bwRatio, 0.67).toDouble().clamp(0.82, 1.18)
        : 1.0;
    final double effectiveLastKg = hasSignificantBwShift
        ? _roundToStep(lastWeightKg * allometric, step)
        : lastWeightKg;
    final double effectiveHabitualKg = hasSignificantBwShift
        ? _roundToStep(habitualWeightKg * allometric, step)
        : habitualWeightKg;

    final double parsedRpe = FitnessCalculators.parseRpe(lastRpe);
    final double maxProgRpe =
        assessment.body.weightTrajectory?.progressionMaxRpe ?? 7.5;
    final double ceilingKg = assessment.injuryRiskCeilingKg;
    final double optimalMaxKg = assessment.optimalWorkingMaxKg;
    final bool exceedsSafeCeiling =
        ceilingKg > 0 && (effectiveLastKg > ceilingKg || lastWeightKg > ceilingKg);

    late final WeightSuggestionMode mode;
    late final double suggestedWeightKg;
    late final int suggestedReps;
    late String reasonLabel;

    if (assessment.role == ExerciseOverloadRole.coreBodyweight) {
      mode = WeightSuggestionMode.maintain;
      suggestedWeightKg = 0.0;
      suggestedReps = (lastReps + 1).clamp(10, 25);
      reasonLabel =
          'Bài Core/Bodyweight: giữ kiểm soát trục thân và tăng lên $suggestedReps reps';
    } else if (exceedsSafeCeiling) {
      // Ưu tiên 1: Vượt trần an toàn cơ thể -> hạ về ngưỡng an toàn chống chấn thương
      mode = WeightSuggestionMode.injuryGuard;
      if (effectiveHabitualKg <= ceilingKg &&
          effectiveHabitualKg >= optimalMaxKg * 0.85) {
        suggestedWeightKg = effectiveHabitualKg;
      } else {
        suggestedWeightKg = optimalMaxKg > 0 ? optimalMaxKg : ceilingKg;
      }
      suggestedReps = assessment.repRangeMin;
      reasonLabel =
          '⚠️ Buổi trước (${ExerciseWeightProfile.formatCompactKg(lastWeightKg)}) vượt trần an toàn cơ thể (${ExerciseWeightProfile.formatCompactKg(ceilingKg)}) → hạ về ${ExerciseWeightProfile.formatKg(suggestedWeightKg)} phòng chấn thương';
    } else if (parsedRpe >= 9.5) {
      // Ưu tiên 2: RPE quá cao -> Deload / giữ tạ phục hồi
      mode = WeightSuggestionMode.deload;
      if (parsedRpe >= 9.8 && effectiveLastKg > step * 2) {
        final rawDeload = _roundToStep(effectiveLastKg - step, step);
        suggestedWeightKg =
            ceilingKg > 0 ? math.min(rawDeload, ceilingKg) : rawDeload;
        reasonLabel =
            'Buổi trước rất nặng ($lastRpe) → giảm nhẹ về ${ExerciseWeightProfile.formatKg(suggestedWeightKg)} để đảm bảo form & hồi phục';
      } else {
        suggestedWeightKg = ceilingKg > 0
            ? math.min(effectiveHabitualKg, ceilingKg)
            : effectiveHabitualKg;
        reasonLabel =
            'Buổi trước chạm ngưỡng ($lastRpe) → giữ mức quen ${ExerciseWeightProfile.formatKg(suggestedWeightKg)}';
      }
      suggestedReps = typicalReps;
    } else if (optimalMaxKg > 0 && effectiveLastKg >= optimalMaxKg) {
      // Ưu tiên 3: Đã chạm vùng tải tối ưu theo thể trọng
      final canMicroAdvance = assessment.role ==
              ExerciseOverloadRole.primaryCompound &&
          lastRpe.trim().isNotEmpty &&
          parsedRpe <= math.min(7.0, maxProgRpe) &&
          lastReps >= assessment.repRangeMax &&
          _roundToStep(effectiveLastKg + step, step) <= ceilingKg;

      if (canMicroAdvance) {
        mode = WeightSuggestionMode.progression;
        suggestedWeightKg = _roundToStep(effectiveLastKg + step, step);
        suggestedReps = assessment.repRangeMin;
        reasonLabel =
            'Form vững trong vùng trần tối ưu ($lastRpe • $lastReps reps) → nhích nhẹ lên ${ExerciseWeightProfile.formatKg(suggestedWeightKg)} (trần ${ExerciseWeightProfile.formatCompactKg(ceilingKg)})';
      } else {
        mode = WeightSuggestionMode.optimalCeiling;
        suggestedWeightKg = ceilingKg > 0
            ? effectiveLastKg.clamp(0.0, ceilingKg)
            : effectiveLastKg;
        suggestedReps = lastReps < assessment.repRangeMax
            ? lastReps + 1
            : lastReps;
        reasonLabel =
            'Đã chạm vùng tải tối ưu theo thể trọng (${ExerciseWeightProfile.formatCompactKg(suggestedWeightKg)}) → giữ tạ chuẩn form, ưu tiên Tempo/$suggestedReps reps (trần an toàn ${ExerciseWeightProfile.formatCompactKg(ceilingKg)})';
      }
    } else if (assessment.role == ExerciseOverloadRole.isolationAccessory) {
      // Ưu tiên 4a: Bài cô lập -> Double Progression (tăng Reps đến đỉnh ngưỡng trước khi nhích tạ)
      final canAdvanceIso = lastRpe.trim().isNotEmpty &&
          parsedRpe <= maxProgRpe &&
          lastReps >= assessment.repRangeMax &&
          (optimalMaxKg <= 0 ||
              _roundToStep(effectiveLastKg + step, step) <= optimalMaxKg);

      if (canAdvanceIso) {
        mode = WeightSuggestionMode.progression;
        suggestedWeightKg = _roundToStep(effectiveLastKg + step, step);
        suggestedReps = assessment.repRangeMin;
        reasonLabel =
            'Đã đạt đỉnh $lastReps reps ($lastRpe) ở bài cô lập → tăng nhẹ +${step % 1 == 0 ? step.toInt() : step}kg (${ExerciseWeightProfile.formatCompactKg(suggestedWeightKg)})';
      } else {
        mode = WeightSuggestionMode.maintain;
        suggestedWeightKg =
            (ceilingKg > 0 && effectiveHabitualKg > ceilingKg)
                ? optimalMaxKg
                : effectiveHabitualKg;
        suggestedReps = (parsedRpe <= 8.5 && lastReps < assessment.repRangeMax)
            ? lastReps + 1
            : typicalReps;
        reasonLabel =
            'Bài cô lập: giữ mức quen ${ExerciseWeightProfile.formatKg(suggestedWeightKg)}, tăng lên $suggestedReps reps & kiểm soát Tempo thay vì ép tạ nặng';
      }
    } else if (assessment.role == ExerciseOverloadRole.secondaryCompound) {
      // Ưu tiên 4b: Bài phụ đa khớp -> ưu tiên hoàn thành mốc rep rồi mới tăng tải
      final readySecondary = lastRpe.trim().isNotEmpty &&
          parsedRpe <= maxProgRpe &&
          (lastReps >= 10 || (lastReps >= typicalReps && parsedRpe <= 7.0));
      if (readySecondary) {
        final rawNext = _roundToStep(effectiveLastKg + step, step);
        final cappedNext =
            ceilingKg > 0 ? math.min(rawNext, ceilingKg) : rawNext;
        if (cappedNext > effectiveLastKg) {
          mode = WeightSuggestionMode.progression;
          suggestedWeightKg = cappedNext;
          suggestedReps = assessment.repRangeMin;
          reasonLabel =
              'Bài phụ đa khớp nhẹ ($lastRpe • $lastReps reps) → tăng lên ${ExerciseWeightProfile.formatKg(suggestedWeightKg)}';
        } else {
          mode = WeightSuggestionMode.optimalCeiling;
          suggestedWeightKg = effectiveLastKg;
          suggestedReps =
              lastReps < assessment.repRangeMax ? lastReps + 1 : lastReps;
          reasonLabel =
              'Tiến sát trần an toàn (${ExerciseWeightProfile.formatCompactKg(ceilingKg)}) → giữ tạ & tăng lên $suggestedReps reps';
        }
      } else {
        mode = WeightSuggestionMode.maintain;
        final double rawSuggested =
            effectiveLastKg >= effectiveHabitualKg
                ? effectiveLastKg
                : effectiveHabitualKg;
        suggestedWeightKg =
            (ceilingKg > 0 && rawSuggested > ceilingKg) ? ceilingKg : rawSuggested;
        suggestedReps = (parsedRpe <= 8.5 && lastReps < assessment.repRangeMax)
            ? lastReps + 1
            : typicalReps;
        reasonLabel =
            'Mức quen ${ExerciseWeightProfile.formatKg(suggestedWeightKg)} → ưu tiên nâng lên $suggestedReps reps chuẩn form';
      }
    } else {
      // Ưu tiên 4c: Bài đa khớp chủ lực (Squat, RDL, DL, Bench, Row...) -> Progressive Overload có trần bảo vệ
      if (lastRpe.trim().isNotEmpty &&
          parsedRpe <= maxProgRpe &&
          lastReps >= typicalReps) {
        final rawNext = _roundToStep(effectiveLastKg + step, step);
        suggestedWeightKg =
            ceilingKg > 0 ? math.min(rawNext, ceilingKg) : rawNext;
        mode = WeightSuggestionMode.progression;
        suggestedReps = typicalReps;
        reasonLabel =
            'Bài chính nhẹ ($lastRpe • ${ExerciseWeightProfile.formatCompactKg(lastWeightKg)}×$lastReps) → gợi ý tăng lên ${ExerciseWeightProfile.formatKg(suggestedWeightKg)} (trần ${ExerciseWeightProfile.formatCompactKg(ceilingKg)})';
      } else {
        mode = WeightSuggestionMode.maintain;
        final double rawSuggested =
            effectiveLastKg >= effectiveHabitualKg
                ? effectiveLastKg
                : effectiveHabitualKg;
        suggestedWeightKg =
            (ceilingKg > 0 && rawSuggested > ceilingKg) ? ceilingKg : rawSuggested;
        suggestedReps = typicalReps;
        reasonLabel =
            'Mức tạ quen tập (${ExerciseWeightProfile.formatKg(suggestedWeightKg)} × $typicalReps) qua ${summaries.length} buổi • Trần an toàn ${ExerciseWeightProfile.formatCompactKg(ceilingKg)}';
      }
    }

    if (hasSignificantBwShift) {
      reasonLabel =
          '$reasonLabel • Cân nặng ${sessionBw.toStringAsFixed(1)}→${currentBw.toStringAsFixed(1)}kg';
    }

    final List<double> presets = _buildQuickPresets(
      suggestedWeightKg: suggestedWeightKg,
      habitualWeightKg: effectiveHabitualKg,
      lastWeightKg: effectiveLastKg,
      step: step,
      maxSafeKg: ceilingKg,
    );

    return ExerciseWeightProfile(
      canonicalKey: key,
      hasHistory: true,
      habitualWeightKg: habitualWeightKg,
      lastWeightKg: lastWeightKg,
      lastReps: lastReps,
      lastRpe: lastRpe,
      typicalReps: typicalReps,
      typicalSetCount: medianSetCount,
      bestWeightKg: bestWeightKg,
      bestE1RmKg: bestE1RmKg,
      suggestedWeightKg: suggestedWeightKg,
      suggestedReps: suggestedReps,
      mode: mode,
      reasonLabel: reasonLabel,
      quickPresetsKg: presets,
      loggedSetsCount: totalLoggedSets,
      sessionsCount: summaries.length,
      overloadRole: assessment.role,
      safeMaxWeightKg: ceilingKg,
      optimalMaxWeightKg: optimalMaxKg,
      relativeBwRatio: assessment.currentRelativeBwRatio,
      exceedsSafeCeiling: exceedsSafeCeiling,
      currentBodyWeightKg: currentBw,
      weightDeltaSinceLastSessionKg: hasSignificantBwShift
          ? double.parse(bwDelta.toStringAsFixed(1))
          : null,
      weightTrendNote: assessment.body.weightTrajectory?.summaryVi,
    );
  }

  static ExerciseWeightProfile _buildEstimatedStarterProfile({
    required String canonicalKey,
    required String exerciseName,
    required String primaryMuscle,
    required String equipment,
    required String category,
    Client? client,
    Biometrics? latestBiometrics,
    List<Biometrics>? biometricsHistory,
  }) {
    final assessment = BiomechanicalLoadStandards.assessExerciseLoad(
      exerciseName: exerciseName,
      primaryMuscle: primaryMuscle,
      equipment: equipment,
      category: category,
      currentWorkingKg: 0.0,
      client: client,
      latestBiometrics: latestBiometrics,
      biometricsHistory: biometricsHistory,
    );

    if (assessment.role == ExerciseOverloadRole.coreBodyweight) {
      return ExerciseWeightProfile(
        canonicalKey: canonicalKey,
        hasHistory: false,
        habitualWeightKg: 0.0,
        typicalReps: 12,
        typicalSetCount: 3,
        bestWeightKg: 0.0,
        bestE1RmKg: 0.0,
        suggestedWeightKg: 0.0,
        suggestedReps: 12,
        mode: WeightSuggestionMode.estimated,
        reasonLabel: 'Bài trọng lượng cơ thể (BW) • Bắt đầu 3 × 12 reps',
        quickPresetsKg: const [0.0, 5.0, 10.0],
        loggedSetsCount: 0,
        sessionsCount: 0,
        overloadRole: assessment.role,
        safeMaxWeightKg: 0.0,
        optimalMaxWeightKg: 0.0,
        relativeBwRatio: 0.0,
        exceedsSafeCeiling: false,
      );
    }

    final double starterKg = assessment.starterWorkingKg;
    final double step = assessment.recommendedStepKg;
    final presets = _buildQuickPresets(
      suggestedWeightKg: starterKg,
      habitualWeightKg: starterKg,
      lastWeightKg: null,
      step: step,
      maxSafeKg: assessment.injuryRiskCeilingKg,
    );

    return ExerciseWeightProfile(
      canonicalKey: canonicalKey,
      hasHistory: false,
      habitualWeightKg: starterKg,
      typicalReps: assessment.repRangeMin,
      typicalSetCount: 3,
      bestWeightKg: 0.0,
      bestE1RmKg: 0.0,
      suggestedWeightKg: starterKg,
      suggestedReps: assessment.repRangeMin,
      mode: WeightSuggestionMode.estimated,
      reasonLabel:
          'Khởi điểm an toàn theo thể trạng (${assessment.body.profileSummaryVi}) • Trần bảo vệ ≤ ${ExerciseWeightProfile.formatKg(assessment.injuryRiskCeilingKg)}',
      quickPresetsKg: presets,
      loggedSetsCount: 0,
      sessionsCount: 0,
      overloadRole: assessment.role,
      safeMaxWeightKg: assessment.injuryRiskCeilingKg,
      optimalMaxWeightKg: assessment.optimalWorkingMaxKg,
      relativeBwRatio: 0.0,
      exceedsSafeCeiling: false,
      currentBodyWeightKg: assessment.body.actualWeightKg,
      weightTrendNote: assessment.body.weightTrajectory?.summaryVi,
    );
  }

  static List<double> _buildQuickPresets({
    required double suggestedWeightKg,
    required double habitualWeightKg,
    required double? lastWeightKg,
    required double step,
    double maxSafeKg = 0.0,
  }) {
    final Set<double> candidates = {};
    if (suggestedWeightKg > step) {
      candidates.add(_roundToStep(suggestedWeightKg - step, step));
    }
    if (habitualWeightKg > 0) {
      candidates.add(habitualWeightKg);
    }
    if (lastWeightKg != null && lastWeightKg > 0) {
      candidates.add(lastWeightKg);
    }
    if (suggestedWeightKg > 0) {
      candidates.add(suggestedWeightKg);
      candidates.add(_roundToStep(suggestedWeightKg + step, step));
    }

    var filtered = candidates.where((w) => w >= 0);
    if (maxSafeKg > 0) {
      final safeOnly = filtered.where((w) => w <= maxSafeKg + 0.01).toList();
      if (safeOnly.isNotEmpty) {
        filtered = safeOnly;
      }
    }

    final list = filtered.toList()..sort();
    if (list.length > 4) {
      return list.sublist(0, 4);
    }
    return list;
  }

  /// Tạo bản đồ hồ sơ mức tạ cho toàn bộ bài tập đã từng xuất hiện trong lịch sử.
  static Map<String, ExerciseWeightProfile> buildProfilesMap({
    required List<WorkoutSession> historySessions,
    Client? client,
    Biometrics? latestBiometrics,
    List<Biometrics>? biometricsHistory,
    String? excludeSessionId,
  }) {
    final Map<String, WorkoutExercise> representatives = {};
    for (final s in historySessions) {
      if (excludeSessionId != null && s.id == excludeSessionId) continue;
      for (final ex in s.exercises) {
        if (ex.exerciseName.trim().isEmpty) continue;
        final k = _canonical(ex.exerciseName);
        representatives.putIfAbsent(k, () => ex);
      }
    }

    final Map<String, ExerciseWeightProfile> result = {};
    representatives.forEach((key, ex) {
      result[key] = suggestForExercise(
        exerciseName: ex.exerciseName,
        primaryMuscle: ex.primaryMuscle,
        historySessions: historySessions,
        client: client,
        latestBiometrics: latestBiometrics,
        biometricsHistory: biometricsHistory,
        excludeSessionId: excludeSessionId,
      );
    });
    return result;
  }

  /// Sinh danh sách `WorkoutSet` mặc định đã điền sẵn mức tạ & rep gợi ý + Ghost Text buổi trước.
  static List<WorkoutSet> buildInitialSets({
    required ExerciseWeightProfile profile,
    int? setCountOverride,
  }) {
    final count = (setCountOverride ?? profile.typicalSetCount).clamp(1, 6);
    return List.generate(
      count,
      (i) => WorkoutSet(
        setNumber: i + 1,
        weightKg: profile.suggestedWeightKg,
        reps: profile.suggestedReps,
        rpe: '@8',
        isCompleted: false,
        previousWeight: profile.lastWeightKg,
        previousReps: profile.lastReps,
      ),
    );
  }
}
