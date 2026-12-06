import 'dart:math' as math;

import '../../models/biometrics.dart';
import '../../models/client.dart';
import '../../models/workout_session.dart';
import 'biomechanical_load_standards.dart';
import 'exercise_classifier.dart';
import 'fitness_calculators.dart';
import 'muscle_development_analyzer.dart';

/// Kết luận tổng hợp tương quan giữa Tập luyện (Overload / Fatigue / Compensation) và InBody.
enum SynergyVerdict {
  cleanHypertrophy,
  neuralAdaptation,
  caloricExcessLowStimulus,
  catabolicOverload,
  alignedBaseline,
  awaitingData,
}

/// Báo cáo tương quan chéo Tập luyện × InBody dùng chung cho màn hình InBody và Tiến độ.
class InBodyTrainingSynergy {
  final SynergyVerdict verdict;
  final String badgeLabel;
  final String headline;
  final String hypertrophyInsight;
  final String recoveryNutritionInsight;
  final String compensationMuscleInsight;
  final int? recommendedDailyKcal;
  final String recommendedKcalLabel;
  final double? smmDelta;
  final double? bodyFatDelta;
  final double overloadScorePct;
  final double acwr;
  final int readinessScore;
  final String laggingFocusMuscle;
  final bool hasTrainingData;

  const InBodyTrainingSynergy({
    required this.verdict,
    required this.badgeLabel,
    required this.headline,
    required this.hypertrophyInsight,
    required this.recoveryNutritionInsight,
    required this.compensationMuscleInsight,
    required this.recommendedDailyKcal,
    required this.recommendedKcalLabel,
    required this.smmDelta,
    required this.bodyFatDelta,
    required this.overloadScorePct,
    required this.acwr,
    required this.readinessScore,
    required this.laggingFocusMuscle,
    required this.hasTrainingData,
  });
}

/// Trạng thái quá tải tăng tiến (Progressive Overload) của một bài tập.
enum OverloadStatus {
  progressing,
  optimalCeiling,
  plateau,
  regressing,
  overloadedRisk,
  maintaining,
  baseline,
}

/// Dữ liệu tổng hợp theo tuần cho một bài tập.
class WeeklyExerciseSnapshot {
  final int weekNumber;
  final double bestWeightKg;
  final int repsAtBestWeight;
  final double best1RmKg;
  final double totalVolumeKg;
  final double avgRpe;
  final int completedSets;

  const WeeklyExerciseSnapshot({
    required this.weekNumber,
    required this.bestWeightKg,
    required this.repsAtBestWeight,
    required this.best1RmKg,
    required this.totalVolumeKg,
    required this.avgRpe,
    required this.completedSets,
  });
}

/// Đánh giá Progressive Overload cho từng bài tập kèm ngưỡng an toàn cơ thể & mục tiêu buổi tiếp theo.
class ExerciseOverloadInsight {
  final String exerciseName;
  final String primaryMuscle;
  final OverloadStatus status;
  final ExerciseOverloadRole role;
  final double safeCeilingKg;
  final double optimalMaxKg;
  final double relativeBwRatio;
  final int weeksTracked;
  final int latestWeek;
  final double latestWeightKg;
  final int latestReps;
  final double latest1RmKg;
  final double latestAvgRpe;
  final double e1RmDeltaPct;
  final double weightDeltaKg;
  final int repsDelta;
  final double volumeDeltaPct;
  final String nextTargetLabel;
  final String nextTargetDetail;

  const ExerciseOverloadInsight({
    required this.exerciseName,
    required this.primaryMuscle,
    required this.status,
    this.role = ExerciseOverloadRole.primaryCompound,
    this.safeCeilingKg = 0.0,
    this.optimalMaxKg = 0.0,
    this.relativeBwRatio = 0.0,
    required this.weeksTracked,
    required this.latestWeek,
    required this.latestWeightKg,
    required this.latestReps,
    required this.latest1RmKg,
    required this.latestAvgRpe,
    required this.e1RmDeltaPct,
    required this.weightDeltaKg,
    required this.repsDelta,
    required this.volumeDeltaPct,
    required this.nextTargetLabel,
    required this.nextTargetDetail,
  });

  String get statusLabelVi {
    switch (status) {
      case OverloadStatus.progressing:
        return 'Tăng tiến';
      case OverloadStatus.optimalCeiling:
        return 'Đạt ngưỡng an toàn';
      case OverloadStatus.plateau:
        return 'Chững tải';
      case OverloadStatus.regressing:
        return 'Sụt tải';
      case OverloadStatus.overloadedRisk:
        return 'Vượt trần • Rủi ro';
      case OverloadStatus.maintaining:
        return 'Ổn định';
      case OverloadStatus.baseline:
        return 'Tuần nền';
    }
  }
}

/// Báo cáo tổng hợp Progressive Overload toàn giáo án.
class OverloadReport {
  final double overloadScorePct;
  final int multiWeekExercisesCount;
  final int progressingCount;
  final int optimalCeilingCount;
  final int plateauCount;
  final int regressingCount;
  final int overloadedRiskCount;
  final List<ExerciseOverloadInsight> trackedExercises;
  final String summaryAdvice;

  const OverloadReport({
    required this.overloadScorePct,
    required this.multiWeekExercisesCount,
    required this.progressingCount,
    this.optimalCeilingCount = 0,
    required this.plateauCount,
    required this.regressingCount,
    this.overloadedRiskCount = 0,
    required this.trackedExercises,
    required this.summaryAdvice,
  });
}

/// Mức độ rủi ro bù trừ cơ / mất cân bằng vận động.
enum CompensationRiskLevel {
  balanced,
  caution,
  warning,
}

/// Chỉ số tỷ lệ cân bằng sinh cơ học (Push/Pull, Upper/Lower, Quad/Posterior).
class CompensationRatioMetric {
  final String title;
  final String leftLabel;
  final String rightLabel;
  final double leftValue;
  final double rightValue;
  final double ratioValue;
  final double idealMin;
  final double idealMax;
  final CompensationRiskLevel severity;
  final String statusLabel;
  final String detail;

  const CompensationRatioMetric({
    required this.title,
    required this.leftLabel,
    required this.rightLabel,
    required this.leftValue,
    required this.rightValue,
    required this.ratioValue,
    required this.idealMin,
    required this.idealMax,
    required this.severity,
    required this.statusLabel,
    required this.detail,
  });

  /// Tỷ trọng bên trái (0..1) để hiển thị thanh đối xứng trực quan.
  double get leftShare {
    final total = leftValue + rightValue;
    if (total <= 0) return 0.5;
    return (leftValue / total).clamp(0.08, 0.92);
  }
}

/// Cảnh báo dấu hiệu bù trừ (Ego-lift/Grind hoặc ghi chú đau/lệch từ buổi tập).
class CompensationAlert {
  final String type; // 'load_grind' | 'coach_note' | 'ratio'
  final CompensationRiskLevel severity;
  final String title;
  final String detail;

  const CompensationAlert({
    required this.type,
    required this.severity,
    required this.title,
    required this.detail,
  });
}

/// Báo cáo tổng hợp Compensation Tracking.
class CompensationReport {
  final int balanceScore;
  final CompensationRiskLevel riskLevel;
  final List<CompensationRatioMetric> ratios;
  final List<CompensationAlert> alerts;
  final String summaryAdvice;

  const CompensationReport({
    required this.balanceScore,
    required this.riskLevel,
    required this.ratios,
    required this.alerts,
    required this.summaryAdvice,
  });

  String get riskLabelVi {
    switch (riskLevel) {
      case CompensationRiskLevel.balanced:
        return 'Cân bằng tốt';
      case CompensationRiskLevel.caution:
        return 'Chú ý bù trừ nhẹ';
      case CompensationRiskLevel.warning:
        return 'Cảnh báo lệch tải';
    }
  }
}

/// Trạng thái mệt mỏi & phục hồi (Fatigue Management / Supercompensation).
enum FatigueStatus {
  optimal,
  moderate,
  high,
  deloadRecommended,
}

/// Điểm dữ liệu tải tập & cường độ RPE theo tuần.
class WeeklyLoadPoint {
  final int weekNumber;
  final double totalVolumeKg;
  final int completedSets;
  final double avgRpe;
  final int highRpeSets;
  final double highRpePct;
  final int sessionCount;

  const WeeklyLoadPoint({
    required this.weekNumber,
    required this.totalVolumeKg,
    required this.completedSets,
    required this.avgRpe,
    required this.highRpeSets,
    required this.highRpePct,
    required this.sessionCount,
  });
}

/// Báo cáo Quản lý mệt mỏi (Fatigue Management) dựa trên ACWR & mật độ RPE.
class FatigueReport {
  final int readinessScore;
  final FatigueStatus status;
  final double acwr;
  final String acwrZoneLabel;
  final double acuteVolumeKg;
  final double chronicVolumeKg;
  final double latestAvgRpe;
  final double latestHighRpePct;
  final int consecutiveHardWeeks;
  final bool hasPerformanceDrift;
  final bool deloadRecommended;
  final List<WeeklyLoadPoint> weeklyLoads;
  final String recoveryProtocol;

  const FatigueReport({
    required this.readinessScore,
    required this.status,
    required this.acwr,
    required this.acwrZoneLabel,
    required this.acuteVolumeKg,
    required this.chronicVolumeKg,
    required this.latestAvgRpe,
    required this.latestHighRpePct,
    required this.consecutiveHardWeeks,
    required this.hasPerformanceDrift,
    required this.deloadRecommended,
    required this.weeklyLoads,
    required this.recoveryProtocol,
  });

  String get statusLabelVi {
    switch (status) {
      case FatigueStatus.optimal:
        return 'Sẵn sàng • Siêu bù đắp';
      case FatigueStatus.moderate:
        return 'Tải tích lũy vừa';
      case FatigueStatus.high:
        return 'Mệt mỏi tích lũy cao';
      case FatigueStatus.deloadRecommended:
        return 'Cần tuần Deload';
    }
  }
}

/// Báo cáo Khoa học Tập luyện tổng hợp (Progressive Overload, Compensation, Fatigue).
class TrainingIntelligenceReport {
  final bool hasTrainingData;
  final int activeWeeksCount;
  final int completedSessionsCount;
  final OverloadReport overload;
  final CompensationReport compensation;
  final FatigueReport fatigue;
  final String headlineRecommendation;

  const TrainingIntelligenceReport({
    required this.hasTrainingData,
    required this.activeWeeksCount,
    required this.completedSessionsCount,
    required this.overload,
    required this.compensation,
    required this.fatigue,
    required this.headlineRecommendation,
  });
}

class _ExerciseWeekBucket {
  final String displayName;
  final String primaryMuscle;
  final Map<int, List<_ValidSetRecord>> byWeek = {};

  _ExerciseWeekBucket({
    required this.displayName,
    required this.primaryMuscle,
  });
}

class _ValidSetRecord {
  final double weightKg;
  final int reps;
  final double rpe;
  final double e1Rm;

  const _ValidSetRecord({
    required this.weightKg,
    required this.reps,
    required this.rpe,
    required this.e1Rm,
  });
}

class _WeekLoadAccumulator {
  double totalVolumeKg = 0;
  int completedSets = 0;
  double rpeSum = 0;
  int highRpeSets = 0;
  final Set<String> sessionIds = {};
}

/// Bộ phân tích Khoa học Tập luyện thuần Dart cho FitApp.
class TrainingIntelligenceAnalyzer {
  static const List<String> _compensationKeywords = [
    'bù trừ',
    'lệch',
    'võng lưng',
    'đau',
    'nhói',
    'căng lưng',
    'gối',
    'vai',
    'mất form',
    'compensation',
    'shift',
    'asymmetry',
  ];

  static TrainingIntelligenceReport evaluate({
    required List<WorkoutSession> sessions,
    BodyDevelopmentReport? bodyReport,
    Client? client,
    Biometrics? latestBiometrics,
    List<Biometrics>? biometricsHistory,
  }) {
    final resolvedBodyReport = bodyReport ??
        MuscleDevelopmentAnalyzer.evaluate(
          sessions: sessions,
          selectedWeek: null,
        );

    final sortedSessions = List<WorkoutSession>.from(sessions)
      ..sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
      });

    final Map<String, _ExerciseWeekBucket> exerciseBuckets = {};
    final Map<int, _WeekLoadAccumulator> weekAccumulators = {};
    int completedSessionsCount = 0;
    int totalCompletedSets = 0;

    for (final session in sortedSessions) {
      if (session.status == SessionStatus.completed) {
        completedSessionsCount++;
      }

      for (final ex in session.exercises) {
        final rawName = ex.exerciseName.trim();
        if (rawName.isEmpty) continue;

        final validRecords = <_ValidSetRecord>[];
        for (final st in ex.sets) {
          final isDone = st.isCompleted || session.status == SessionStatus.completed;
          if (!isDone || st.reps <= 0 || st.reps > 50) continue;
          if (st.weightKg < 0 || st.weightKg > 400) continue;

          final rpe = FitnessCalculators.parseRpe(st.rpe).clamp(5.0, 10.0);
          final e1Rm = st.weightKg > 0
              ? FitnessCalculators.calculateEstimated1RM(
                  weightKg: st.weightKg,
                  completedReps: st.reps,
                  rpeNumeric: rpe,
                )
              : 0.0;

          validRecords.add(
            _ValidSetRecord(
              weightKg: st.weightKg,
              reps: st.reps,
              rpe: rpe,
              e1Rm: e1Rm,
            ),
          );

          totalCompletedSets++;
          final weekAcc = weekAccumulators.putIfAbsent(
            session.weekNumber,
            _WeekLoadAccumulator.new,
          );
          weekAcc.completedSets++;
          weekAcc.rpeSum += rpe;
          if (rpe >= 9.0) {
            weekAcc.highRpeSets++;
          }
          if (st.weightKg > 0) {
            weekAcc.totalVolumeKg += st.weightKg * st.reps;
          }
          weekAcc.sessionIds.add(session.id);
        }

        if (validRecords.isEmpty) continue;

        final cleanedDisplay = ExerciseClassifier.cleanExerciseName(rawName);
        final key = _resolveExerciseKey(exerciseBuckets, cleanedDisplay);
        final bucket = exerciseBuckets.putIfAbsent(
          key,
          () => _ExerciseWeekBucket(
            displayName: cleanedDisplay,
            primaryMuscle: ex.primaryMuscle,
          ),
        );
        bucket.byWeek
            .putIfAbsent(session.weekNumber, () => [])
            .addAll(validRecords);
      }
    }

    if (totalCompletedSets == 0) {
      return _buildEmptyReport();
    }

    final overload = _evaluateOverload(
      exerciseBuckets,
      client: client,
      latestBiometrics: latestBiometrics,
      biometricsHistory: biometricsHistory,
    );
    final compensation = _evaluateCompensation(
      sessions: sortedSessions,
      bodyReport: resolvedBodyReport,
      overloadInsights: overload.trackedExercises,
    );
    final fatigue = _evaluateFatigue(
      weekAccumulators: weekAccumulators,
      overload: overload,
    );

    final headline = _buildHeadlineRecommendation(
      overload: overload,
      compensation: compensation,
      fatigue: fatigue,
    );

    return TrainingIntelligenceReport(
      hasTrainingData: true,
      activeWeeksCount: weekAccumulators.length,
      completedSessionsCount: completedSessionsCount,
      overload: overload,
      compensation: compensation,
      fatigue: fatigue,
      headlineRecommendation: headline,
    );
  }

  static String _resolveExerciseKey(
    Map<String, _ExerciseWeekBucket> existing,
    String candidateName,
  ) {
    final canonical = ExerciseClassifier.canonicalExerciseKey(candidateName);
    if (canonical.isNotEmpty && existing.containsKey(canonical)) {
      return canonical;
    }
    return canonical.isNotEmpty ? canonical : candidateName.trim().toLowerCase();
  }

  static OverloadReport _evaluateOverload(
    Map<String, _ExerciseWeekBucket> buckets, {
    Client? client,
    Biometrics? latestBiometrics,
    List<Biometrics>? biometricsHistory,
  }) {
    final List<ExerciseOverloadInsight> insights = [];
    int multiWeekCount = 0;
    int progressingCount = 0;
    int optimalCeilingCount = 0;
    int plateauCount = 0;
    int regressingCount = 0;
    int overloadedRiskCount = 0;

    for (final bucket in buckets.values) {
      final weeks = bucket.byWeek.keys.toList()..sort();
      if (weeks.isEmpty) continue;

      final snapshots = <WeeklyExerciseSnapshot>[];
      for (final w in weeks) {
        final records = bucket.byWeek[w]!;
        double bestWeight = 0.0;
        int repsAtBest = 0;
        double best1Rm = 0.0;
        double volumeKg = 0.0;
        double rpeSum = 0.0;

        for (final r in records) {
          rpeSum += r.rpe;
          volumeKg += r.weightKg * r.reps;
          if (r.e1Rm > best1Rm) {
            best1Rm = r.e1Rm;
          }
          if (r.weightKg > bestWeight ||
              (r.weightKg == bestWeight && r.reps > repsAtBest)) {
            bestWeight = r.weightKg;
            repsAtBest = r.reps;
          }
        }

        snapshots.add(
          WeeklyExerciseSnapshot(
            weekNumber: w,
            bestWeightKg: bestWeight,
            repsAtBestWeight: repsAtBest,
            best1RmKg: best1Rm,
            totalVolumeKg: volumeKg,
            avgRpe: rpeSum / records.length,
            completedSets: records.length,
          ),
        );
      }

      final latest = snapshots.last;
      final assessment = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: bucket.displayName,
        primaryMuscle: bucket.primaryMuscle,
        currentWorkingKg: latest.bestWeightKg,
        client: client,
        latestBiometrics: latestBiometrics,
        biometricsHistory: biometricsHistory,
      );

      OverloadStatus status = OverloadStatus.baseline;
      double e1RmDeltaPct = 0.0;
      double weightDeltaKg = 0.0;
      int repsDelta = 0;
      double volumeDeltaPct = 0.0;

      if (snapshots.length >= 2) {
        multiWeekCount++;
        final prev = snapshots[snapshots.length - 2];
        e1RmDeltaPct = prev.best1RmKg > 0
            ? ((latest.best1RmKg - prev.best1RmKg) / prev.best1RmKg) * 100.0
            : 0.0;
        weightDeltaKg = latest.bestWeightKg - prev.bestWeightKg;
        repsDelta = latest.repsAtBestWeight - prev.repsAtBestWeight;
        volumeDeltaPct = prev.totalVolumeKg > 0
            ? ((latest.totalVolumeKg - prev.totalVolumeKg) / prev.totalVolumeKg) * 100.0
            : 0.0;

        final isProgressing = e1RmDeltaPct >= 1.5 ||
            (weightDeltaKg > 0 && repsDelta >= -1) ||
            (weightDeltaKg == 0 && repsDelta >= 1);
        final bool wasOverCeilingPrev = assessment.injuryRiskCeilingKg > 0 &&
            prev.bestWeightKg > assessment.injuryRiskCeilingKg;
        final isRegressing =
            (e1RmDeltaPct <= -2.5 || (weightDeltaKg < 0 && repsDelta <= 0)) &&
                !(wasOverCeilingPrev &&
                    latest.bestWeightKg <= assessment.injuryRiskCeilingKg);

        if (assessment.injuryRiskCeilingKg > 0 &&
            latest.bestWeightKg > assessment.injuryRiskCeilingKg) {
          status = OverloadStatus.overloadedRisk;
          overloadedRiskCount++;
        } else if (isProgressing) {
          status = OverloadStatus.progressing;
          progressingCount++;
        } else if (isRegressing) {
          status = OverloadStatus.regressing;
          regressingCount++;
        } else if (assessment.optimalWorkingMaxKg > 0 &&
            latest.bestWeightKg >= assessment.optimalWorkingMaxKg) {
          status = OverloadStatus.optimalCeiling;
          optimalCeilingCount++;
        } else if (assessment.role ==
                ExerciseOverloadRole.isolationAccessory ||
            assessment.role == ExerciseOverloadRole.coreBodyweight) {
          status = OverloadStatus.maintaining;
        } else if (_hasRecentPlateau(snapshots)) {
          status = OverloadStatus.plateau;
          plateauCount++;
        } else {
          status = OverloadStatus.maintaining;
        }
      } else if (assessment.injuryRiskCeilingKg > 0 &&
          latest.bestWeightKg > assessment.injuryRiskCeilingKg) {
        status = OverloadStatus.overloadedRisk;
        overloadedRiskCount++;
      }

      final target = _buildNextSessionTarget(
        assessment: assessment,
        latest: latest,
        status: status,
      );

      insights.add(
        ExerciseOverloadInsight(
          exerciseName: bucket.displayName,
          primaryMuscle: bucket.primaryMuscle,
          status: status,
          role: assessment.role,
          safeCeilingKg: assessment.injuryRiskCeilingKg,
          optimalMaxKg: assessment.optimalWorkingMaxKg,
          relativeBwRatio: assessment.currentRelativeBwRatio,
          weeksTracked: snapshots.length,
          latestWeek: latest.weekNumber,
          latestWeightKg: latest.bestWeightKg,
          latestReps: latest.repsAtBestWeight,
          latest1RmKg: latest.best1RmKg,
          latestAvgRpe: latest.avgRpe,
          e1RmDeltaPct: e1RmDeltaPct,
          weightDeltaKg: weightDeltaKg,
          repsDelta: repsDelta,
          volumeDeltaPct: volumeDeltaPct,
          nextTargetLabel: target.$1,
          nextTargetDetail: target.$2,
        ),
      );
    }

    insights.sort((a, b) {
      final p = _overloadSortWeight(a.status).compareTo(_overloadSortWeight(b.status));
      if (p != 0) return p;
      return b.e1RmDeltaPct.abs().compareTo(a.e1RmDeltaPct.abs());
    });

    final compoundMultiWeek = insights
        .where((e) => e.weeksTracked >= 2 && e.role.isCompoundOverloadTarget)
        .toList();
    final denomList = compoundMultiWeek.isNotEmpty
        ? compoundMultiWeek
        : insights.where((e) => e.weeksTracked >= 2).toList();
    final int scoreNumerator = denomList
        .where((e) =>
            e.status == OverloadStatus.progressing ||
            e.status == OverloadStatus.optimalCeiling)
        .length;

    final overloadScorePct = denomList.isNotEmpty
        ? (scoreNumerator / denomList.length) * 100.0
        : (insights.isNotEmpty ? 75.0 : 0.0);

    final String advice;
    if (overloadedRiskCount > 0) {
      advice =
          '⚠️ Có $overloadedRiskCount bài tập đang vượt trần an toàn theo thể trạng/InBody — ưu tiên hạ về dưới ngưỡng bảo vệ để phòng chấn thương.';
    } else if (multiWeekCount == 0) {
      advice =
          'Đã ghi nhận tuần nền (${insights.length} bài). Tập thêm từ tuần thứ 2 để đo quá tải tăng tiến trên các bài đa khớp chủ lực.';
    } else if (overloadScorePct >= 65) {
      advice = optimalCeilingCount > 0
          ? '$progressingCount bài đang tăng tiến & $optimalCeilingCount bài đạt ngưỡng tối ưu an toàn theo thể trọng.'
          : '$progressingCount/${denomList.length} bài chủ lực đang tăng tiến tốt theo mô hình Double Progression.';
    } else if (plateauCount > 0 || regressingCount > 0) {
      advice =
          'Có $plateauCount bài chủ lực chững tải và $regressingCount bài sụt tải — ưu tiên siết kỹ thuật hoặc điều chỉnh nhịp tăng rep.';
    } else {
      advice =
          'Đa số bài tập đang giữ mức tạ ổn định; có thể chủ động tăng +1 rep ở các set RPE <= 8.';
    }

    return OverloadReport(
      overloadScorePct: overloadScorePct.clamp(0.0, 100.0),
      multiWeekExercisesCount: multiWeekCount,
      progressingCount: progressingCount,
      optimalCeilingCount: optimalCeilingCount,
      plateauCount: plateauCount,
      regressingCount: regressingCount,
      overloadedRiskCount: overloadedRiskCount,
      trackedExercises: insights,
      summaryAdvice: advice,
    );
  }

  static int _overloadSortWeight(OverloadStatus status) {
    switch (status) {
      case OverloadStatus.overloadedRisk:
        return 0;
      case OverloadStatus.regressing:
        return 1;
      case OverloadStatus.plateau:
        return 2;
      case OverloadStatus.progressing:
        return 3;
      case OverloadStatus.optimalCeiling:
        return 4;
      case OverloadStatus.maintaining:
        return 5;
      case OverloadStatus.baseline:
        return 6;
    }
  }

  static bool _hasRecentPlateau(List<WeeklyExerciseSnapshot> snapshots) {
    if (snapshots.length < 3) return false;
    final last = snapshots.length - 1;
    for (int i = last; i > last - 2; i--) {
      final curr = snapshots[i];
      final prev = snapshots[i - 1];
      final deltaPct = prev.best1RmKg > 0
          ? ((curr.best1RmKg - prev.best1RmKg) / prev.best1RmKg) * 100.0
          : 0.0;
      final wDelta = curr.bestWeightKg - prev.bestWeightKg;
      final rDelta = curr.repsAtBestWeight - prev.repsAtBestWeight;
      if (deltaPct.abs() >= 1.5 || wDelta > 0 || rDelta > 0) {
        return false;
      }
    }
    return true;
  }

  static (String, String) _buildNextSessionTarget({
    required ExerciseLoadAssessment assessment,
    required WeeklyExerciseSnapshot latest,
    required OverloadStatus status,
  }) {
    final ceiling = assessment.injuryRiskCeilingKg;
    final optimalMax = assessment.optimalWorkingMaxKg;
    final step = assessment.recommendedStepKg;

    if (assessment.role == ExerciseOverloadRole.coreBodyweight ||
        latest.bestWeightKg <= 0) {
      return (
        '+1–2 reps',
        'Bài bodyweight/core: giữ trục cột sống trung lập và tăng thêm 1–2 reps ở tuần ${latest.weekNumber + 1}.',
      );
    }

    if (status == OverloadStatus.overloadedRisk) {
      return (
        'Hạ về ≤ ${_fmtNum(ceiling)} kg',
        'Đang vượt trần an toàn cơ thể (${_fmtNum(latest.bestWeightKg)}kg > ${_fmtNum(ceiling)}kg): giảm tạ về ≤ ${_fmtNum(optimalMax)}–${_fmtNum(ceiling)}kg để bảo vệ cột sống, gân & khớp.',
      );
    }

    if (status == OverloadStatus.regressing && latest.avgRpe >= 9.0) {
      return (
        'Giữ tạ • Siết form',
        '1RM ước tính giảm kèm RPE cao (${latest.avgRpe.toStringAsFixed(1)}). Giữ mức ${_fmtNum(latest.bestWeightKg)} kg để hồi phục form.',
      );
    }

    if (latest.avgRpe > 9.0) {
      return (
        'Giữ tạ • Siết form',
        'RPE trung bình đạt @${latest.avgRpe.toStringAsFixed(1)} (>=9.1). Không tăng tạ vội, củng cố ${_fmtNum(latest.bestWeightKg)} kg × ${latest.repsAtBestWeight} reps.',
      );
    }

    if (status == OverloadStatus.optimalCeiling ||
        (optimalMax > 0 && latest.bestWeightKg >= optimalMax)) {
      return (
        'Giữ tạ • Chuẩn Tempo',
        'Đã chạm vùng tải tối ưu theo thể trọng (${_fmtNum(latest.bestWeightKg)}kg, trần ${_fmtNum(ceiling)}kg). Ưu tiên kiểm soát biên độ & +1 rep thay vì ép thêm tạ.',
      );
    }

    if (assessment.role == ExerciseOverloadRole.isolationAccessory) {
      final canStepIso = latest.repsAtBestWeight >= assessment.repRangeMax &&
          latest.avgRpe <= 7.5 &&
          (optimalMax <= 0 || latest.bestWeightKg + step <= optimalMax);
      if (canStepIso) {
        final nextW = latest.bestWeightKg + step;
        return (
          '+${_fmtNum(step)} kg',
          'Bài cô lập đã chạm đỉnh ${latest.repsAtBestWeight} reps nhẹ (@${latest.avgRpe.toStringAsFixed(1)}). Nhích lên ${_fmtNum(nextW)} kg × ${assessment.repRangeMin} reps.',
        );
      }
      final nextRep = (latest.repsAtBestWeight + 1).clamp(1, assessment.repRangeMax);
      return (
        '+1–2 reps • Tempo',
        'Bài cô lập ưu tiên tăng reps (${latest.repsAtBestWeight} → $nextRep–${assessment.repRangeMax}) & cảm nhận cơ thay vì đua mức tạ.',
      );
    }

    if (latest.avgRpe <= 8.0) {
      final double cappedNext = ceiling > 0
          ? math.min(latest.bestWeightKg + step, ceiling)
          : latest.bestWeightKg + step;
      if (cappedNext > latest.bestWeightKg) {
        return (
          '+${_fmtNum(cappedNext - latest.bestWeightKg)} kg',
          'Còn dư sức (RPE @${latest.avgRpe.toStringAsFixed(1)}). Mục tiêu buổi tới: ${_fmtNum(cappedNext)} kg × ${latest.repsAtBestWeight} reps (trần an toàn ${_fmtNum(ceiling)} kg).',
        );
      }
    }

    return (
      '+1 rep',
      'Đang chạm ngưỡng tải tốt (RPE @${latest.avgRpe.toStringAsFixed(1)}). Giữ ${_fmtNum(latest.bestWeightKg)} kg và nhắm ${latest.repsAtBestWeight + 1} reps.',
    );
  }

  static CompensationReport _evaluateCompensation({
    required List<WorkoutSession> sessions,
    required BodyDevelopmentReport bodyReport,
    required List<ExerciseOverloadInsight> overloadInsights,
  }) {
    final List<CompensationRatioMetric> ratios = [];
    final List<CompensationAlert> alerts = [];
    int balanceScore = 100;

    final chestSets =
        bodyReport.muscles[BodyMuscleId.chest]?.totalEffectiveSets ?? 0.0;
    final shoulderSets =
        bodyReport.muscles[BodyMuscleId.shoulders]?.totalEffectiveSets ?? 0.0;
    final backSets =
        bodyReport.muscles[BodyMuscleId.back]?.totalEffectiveSets ?? 0.0;
    final thighSets =
        bodyReport.muscles[BodyMuscleId.thighs]?.totalEffectiveSets ?? 0.0;
    final gluteSets =
        bodyReport.muscles[BodyMuscleId.glutes]?.totalEffectiveSets ?? 0.0;

    // 1. Push vs Pull Balance
    final pushSets = chestSets + shoulderSets;
    final pullSets = backSets;
    if (pushSets > 0 || pullSets > 0) {
      final pushPullRatio =
          pullSets > 0 ? pushSets / pullSets : (pushSets > 0 ? 3.0 : 1.0);
      final CompensationRiskLevel severity;
      final String statusLabel;
      final String detail;

      if (pullSets == 0 && pushSets > 0) {
        severity = CompensationRiskLevel.warning;
        statusLabel = 'Thiếu nhóm Kéo';
        detail =
            'Chưa có set kéo (Lưng/Xô) cân bằng lại ${pushSets.toStringAsFixed(0)} sets Đẩy — dễ cuộn vai trước.';
        balanceScore -= 18;
      } else if (pushSets == 0 && pullSets > 0) {
        severity = CompensationRiskLevel.caution;
        statusLabel = 'Ít nhóm Đẩy';
        detail = 'Khối lượng tập đang nghiêng về Kéo; cân nhắc bổ sung bài Đẩy.';
        balanceScore -= 8;
      } else if (pushPullRatio > 1.55 || pushPullRatio < 0.55) {
        severity = CompensationRiskLevel.warning;
        statusLabel =
            pushPullRatio > 1.55 ? 'Thiên Đẩy quá mức' : 'Thiên Kéo quá mức';
        detail = pushPullRatio > 1.55
            ? 'Tỷ lệ Đẩy/Kéo ${pushPullRatio.toStringAsFixed(2)}x (>1.55x): nguy cơ vai trước bù trừ & đau khớp vai.'
            : 'Tỷ lệ Đẩy/Kéo ${pushPullRatio.toStringAsFixed(2)}x (<0.55x): nhóm Đẩy đang hụt so với Lưng.';
        balanceScore -= 16;
      } else if (pushPullRatio > 1.35 || pushPullRatio < 0.70) {
        severity = CompensationRiskLevel.caution;
        statusLabel = 'Hơi lệch nhẹ';
        detail =
            'Tỷ lệ Đẩy/Kéo ${pushPullRatio.toStringAsFixed(2)}x (chuẩn 0.80–1.35x). Cân đối thêm 1–2 bài bổ trợ.';
        balanceScore -= 8;
      } else {
        severity = CompensationRiskLevel.balanced;
        statusLabel = 'Cân bằng tối ưu';
        detail =
            'Tỷ lệ Đẩy/Kéo ${pushPullRatio.toStringAsFixed(2)}x nằm trong vùng an toàn (0.80–1.35x).';
      }

      ratios.add(
        CompensationRatioMetric(
          title: 'Đẩy / Kéo (Push vs Pull)',
          leftLabel: 'Đẩy (${pushSets.toStringAsFixed(1)}s)',
          rightLabel: 'Kéo (${pullSets.toStringAsFixed(1)}s)',
          leftValue: pushSets,
          rightValue: pullSets,
          ratioValue: pushPullRatio,
          idealMin: 0.80,
          idealMax: 1.35,
          severity: severity,
          statusLabel: statusLabel,
          detail: detail,
        ),
      );
    }

    // 2. Upper vs Lower Balance
    final upperPct = bodyReport.upperBodyPct;
    final lowerPct = bodyReport.lowerBodyPct;
    if (upperPct > 0 || lowerPct > 0) {
      final CompensationRiskLevel severity;
      final String statusLabel;
      final String detail;

      if (upperPct > 72 || upperPct < 28) {
        severity = CompensationRiskLevel.warning;
        statusLabel = upperPct > 72 ? 'Lệch thân trên' : 'Lệch thân dưới';
        detail =
            'Thân trên ${upperPct.toStringAsFixed(0)}% / Thân dưới ${lowerPct.toStringAsFixed(0)}% lệch xa vùng chuẩn (40–62%).';
        balanceScore -= 16;
      } else if (upperPct > 65 || upperPct < 35) {
        severity = CompensationRiskLevel.caution;
        statusLabel = 'Hơi lệch vùng';
        detail =
            'Thân trên ${upperPct.toStringAsFixed(0)}% / Thân dưới ${lowerPct.toStringAsFixed(0)}%. Nên kéo về khoảng 40–62%.';
        balanceScore -= 8;
      } else {
        severity = CompensationRiskLevel.balanced;
        statusLabel = 'Hài hòa';
        detail =
            'Phân bổ Thân trên ${upperPct.toStringAsFixed(0)}% / Thân dưới ${lowerPct.toStringAsFixed(0)}% cân đối.';
      }

      ratios.add(
        CompensationRatioMetric(
          title: 'Thân trên / Thân dưới',
          leftLabel: 'Trên (${upperPct.toStringAsFixed(0)}%)',
          rightLabel: 'Dưới (${lowerPct.toStringAsFixed(0)}%)',
          leftValue: upperPct,
          rightValue: lowerPct,
          ratioValue: lowerPct > 0 ? upperPct / lowerPct : 2.0,
          idealMin: 0.67,
          idealMax: 1.63,
          severity: severity,
          statusLabel: statusLabel,
          detail: detail,
        ),
      );
    }

    // 3. Quad / Anterior Leg vs Posterior Chain (Glutes + Back support)
    if (thighSets >= 2 || gluteSets >= 2) {
      final posteriorSupport = gluteSets + (backSets * 0.35);
      final CompensationRiskLevel severity;
      final String statusLabel;
      final String detail;

      if (thighSets >= 4 && gluteSets < thighSets * 0.35) {
        severity = CompensationRiskLevel.caution;
        statusLabel = 'Thiếu chuỗi sau';
        detail =
            'Đùi (${thighSets.toStringAsFixed(1)}s) áp đảo Mông (${gluteSets.toStringAsFixed(1)}s) — dễ bù trừ vào gối & lưng dưới khi Squat.';
        balanceScore -= 10;
        alerts.add(
          const CompensationAlert(
            type: 'ratio',
            severity: CompensationRiskLevel.caution,
            title: 'Chuỗi sau (Mông/Gân kheo) đang yếu hơn Đùi',
            detail:
                'Thêm Romanian Deadlift hoặc Hip Thrust để giảm tải bù trừ lên khớp gối & thắt lưng.',
          ),
        );
      } else {
        severity = CompensationRiskLevel.balanced;
        statusLabel = 'Hỗ trợ ổn';
        detail =
            'Khối lượng Mông & chuỗi sau đủ nâng đỡ áp lực thân dưới.';
      }

      ratios.add(
        CompensationRatioMetric(
          title: 'Đùi trước / Chuỗi sau',
          leftLabel: 'Đùi (${thighSets.toStringAsFixed(1)}s)',
          rightLabel: 'Mông+Sau (${posteriorSupport.toStringAsFixed(1)}s)',
          leftValue: thighSets,
          rightValue: posteriorSupport,
          ratioValue: posteriorSupport > 0 ? thighSets / posteriorSupport : 2.0,
          idealMin: 0.6,
          idealMax: 1.4,
          severity: severity,
          statusLabel: statusLabel,
          detail: detail,
        ),
      );
    }

    // 4. Load-vs-Form Ego-Lift / Grind Compensation Detector
    for (final insight in overloadInsights) {
      if (insight.weeksTracked >= 2 &&
          insight.weightDeltaKg >= 2.5 &&
          insight.repsDelta <= -3 &&
          insight.latestAvgRpe >= 9.2) {
        balanceScore -= 12;
        alerts.add(
          CompensationAlert(
            type: 'load_grind',
            severity: CompensationRiskLevel.warning,
            title: 'Nghi vấn bù trừ form ở ${insight.exerciseName}',
            detail:
                'Tăng +${_fmtNum(insight.weightDeltaKg)} kg nhưng rớt ${insight.repsDelta.abs()} reps ở RPE @${insight.latestAvgRpe.toStringAsFixed(1)} — dấu hiệu dùng đà/cơ phụ bù trừ.',
          ),
        );
      }
    }

    // 5. Coach Notes / Session Notes Scanner
    for (final session in sessions) {
      final note = session.coachNotes.trim();
      if (note.isEmpty) continue;
      final lower = note.toLowerCase();
      final matched = _compensationKeywords.firstWhere(
        (kw) => lower.contains(kw),
        orElse: () => '',
      );
      if (matched.isNotEmpty) {
        balanceScore -= 10;
        final snippet = note.length > 72 ? '${note.substring(0, 72)}...' : note;
        alerts.add(
          CompensationAlert(
            type: 'coach_note',
            severity: CompensationRiskLevel.caution,
            title: 'Ghi chú T${session.weekNumber}•B${session.sessionNumber} ($matched)',
            detail: snippet,
          ),
        );
      }
    }

    // 6. Biomechanical Ceiling / Injury Risk Detector
    for (final insight in overloadInsights) {
      if (insight.status == OverloadStatus.overloadedRisk &&
          insight.safeCeilingKg > 0) {
        balanceScore -= 14;
        alerts.add(
          CompensationAlert(
            type: 'biomech_ceiling',
            severity: CompensationRiskLevel.warning,
            title: 'Cảnh báo vượt ngưỡng tạ cơ thể ở ${insight.exerciseName}',
            detail:
                'Mức ${_fmtNum(insight.latestWeightKg)} kg vượt trần an toàn ${_fmtNum(insight.safeCeilingKg)} kg theo cân nặng/thể trạng — nguy cơ chấn thương cao.',
          ),
        );
      }
    }

    final clampedScore = balanceScore.clamp(15, 100);
    final CompensationRiskLevel overallRisk;
    if (clampedScore >= 80) {
      overallRisk = CompensationRiskLevel.balanced;
    } else if (clampedScore >= 60) {
      overallRisk = CompensationRiskLevel.caution;
    } else {
      overallRisk = CompensationRiskLevel.warning;
    }

    final String advice;
    if (alerts.isEmpty && overallRisk == CompensationRiskLevel.balanced) {
      advice =
          'Cấu trúc Đẩy/Kéo và Thân trên/dưới đang cân bằng tốt, chưa phát hiện bù trừ form hay ego-lift.';
    } else if (overallRisk == CompensationRiskLevel.warning) {
      advice =
          'Phát hiện mất cân bằng tải hoặc dấu hiệu bù trừ form — ưu tiên bổ sung nhóm cơ đối kháng và giảm tạ để chuẩn hóa kỹ thuật.';
    } else {
      advice =
          'Có vài điểm lệch tỷ lệ nhẹ hoặc lưu ý kỹ thuật trong ghi chú — theo dõi form ở các set nặng.';
    }

    return CompensationReport(
      balanceScore: clampedScore,
      riskLevel: overallRisk,
      ratios: ratios,
      alerts: alerts,
      summaryAdvice: advice,
    );
  }

  static FatigueReport _evaluateFatigue({
    required Map<int, _WeekLoadAccumulator> weekAccumulators,
    required OverloadReport overload,
  }) {
    final sortedWeeks = weekAccumulators.keys.toList()..sort();
    final List<WeeklyLoadPoint> weeklyLoads = [];

    for (final w in sortedWeeks) {
      final acc = weekAccumulators[w]!;
      final avgRpe = acc.completedSets > 0 ? acc.rpeSum / acc.completedSets : 8.0;
      final highRpePct =
          acc.completedSets > 0 ? (acc.highRpeSets / acc.completedSets) * 100.0 : 0.0;

      weeklyLoads.add(
        WeeklyLoadPoint(
          weekNumber: w,
          totalVolumeKg: acc.totalVolumeKg,
          completedSets: acc.completedSets,
          avgRpe: avgRpe,
          highRpeSets: acc.highRpeSets,
          highRpePct: highRpePct,
          sessionCount: acc.sessionIds.length,
        ),
      );
    }

    final latest = weeklyLoads.last;
    final bool useVolume = latest.totalVolumeKg > 0 &&
        weeklyLoads.any((w) => w.totalVolumeKg > 0);

    final windowStart = weeklyLoads.length > 4 ? weeklyLoads.length - 4 : 0;
    final recentWindow = weeklyLoads.sublist(windowStart);

    final double acuteLoad =
        useVolume ? latest.totalVolumeKg : latest.completedSets.toDouble();
    final double chronicLoad = recentWindow
            .map((w) => useVolume ? w.totalVolumeKg : w.completedSets.toDouble())
            .fold(0.0, (a, b) => a + b) /
        recentWindow.length;

    final double acwr =
        chronicLoad > 0 ? (acuteLoad / chronicLoad).clamp(0.2, 2.5) : 1.0;

    final String acwrZoneLabel;
    if (acwr < 0.75) {
      acwrZoneLabel = 'Hồi phục / Tải nhẹ';
    } else if (acwr <= 1.30) {
      acwrZoneLabel = 'Vùng tối ưu (0.8–1.3)';
    } else if (acwr <= 1.50) {
      acwrZoneLabel = 'Tải cao — cần theo dõi';
    } else {
      acwrZoneLabel = 'Quá tải cấp (>1.5)';
    }

    // Count consecutive hard weeks walking backwards from latest week.
    int consecutiveHardWeeks = 0;
    for (int i = weeklyLoads.length - 1; i >= 0; i--) {
      final w = weeklyLoads[i];
      final wLoad = useVolume ? w.totalVolumeKg : w.completedSets.toDouble();
      final isHard = w.completedSets >= 10 &&
          (w.avgRpe >= 8.2 || w.highRpePct >= 30.0 || wLoad >= chronicLoad * 0.90);
      if (isHard) {
        consecutiveHardWeeks++;
      } else {
        break;
      }
    }

    final bool hasPerformanceDrift =
        (overload.regressingCount >= 2 ||
                (overload.regressingCount > overload.progressingCount &&
                    overload.regressingCount >= 1)) &&
            latest.avgRpe >= 8.5;

    int readiness = 92;
    if (acwr > 1.50) {
      readiness -= 28;
    } else if (acwr > 1.30) {
      readiness -= 14;
    } else if (acwr < 0.70) {
      readiness -= 6;
    }

    if (latest.highRpePct >= 50) {
      readiness -= 22;
    } else if (latest.highRpePct >= 35) {
      readiness -= 12;
    } else if (latest.highRpePct >= 25) {
      readiness -= 5;
    }

    if (consecutiveHardWeeks >= 5) {
      readiness -= 20;
    } else if (consecutiveHardWeeks == 4) {
      readiness -= 14;
    } else if (consecutiveHardWeeks == 3) {
      readiness -= 6;
    }

    if (hasPerformanceDrift) {
      readiness -= 15;
    }

    final int clampedReadiness = readiness.clamp(15, 100);
    final bool deloadRecommended = consecutiveHardWeeks >= 4 ||
        (acwr > 1.50 && latest.highRpePct >= 35) ||
        clampedReadiness < 55;

    final FatigueStatus status;
    if (deloadRecommended) {
      status = FatigueStatus.deloadRecommended;
    } else if (clampedReadiness < 68) {
      status = FatigueStatus.high;
    } else if (clampedReadiness < 82) {
      status = FatigueStatus.moderate;
    } else {
      status = FatigueStatus.optimal;
    }

    final String recoveryProtocol;
    if (deloadRecommended) {
      recoveryProtocol =
          'Khuyến nghị Deload 1 tuần: Giảm 35–45% số set tập, giữ mức tạ trung bình ở RPE @7 để xả mệt mỏi thần kinh và kích hoạt Siêu bù đắp (Supercompensation).';
    } else if (status == FatigueStatus.high) {
      recoveryProtocol =
          'Mệt mỏi đang tích lũy: Ưu tiên ngủ >= 7.5h, bổ sung tinh bột quanh buổi tập và hạ RPE các bài phụ xuống @7.5–@8 trong tuần tới.';
    } else if (status == FatigueStatus.moderate) {
      recoveryProtocol =
          'Tải tích lũy ở mức kiểm soát: Duy trì khối lượng hiện tại, tránh đẩy tất cả set tới ngưỡng thất bại (RPE @10).';
    } else {
      recoveryProtocol =
          'Trạng thái phục hồi tối ưu (ACWR ${acwr.toStringAsFixed(2)}): Cơ thể sẵn sàng thích nghi để tiếp tục Progressive Overload.';
    }

    return FatigueReport(
      readinessScore: clampedReadiness,
      status: status,
      acwr: acwr,
      acwrZoneLabel: acwrZoneLabel,
      acuteVolumeKg: latest.totalVolumeKg,
      chronicVolumeKg: useVolume ? chronicLoad : 0.0,
      latestAvgRpe: latest.avgRpe,
      latestHighRpePct: latest.highRpePct,
      consecutiveHardWeeks: consecutiveHardWeeks,
      hasPerformanceDrift: hasPerformanceDrift,
      deloadRecommended: deloadRecommended,
      weeklyLoads: weeklyLoads,
      recoveryProtocol: recoveryProtocol,
    );
  }

  static String _buildHeadlineRecommendation({
    required OverloadReport overload,
    required CompensationReport compensation,
    required FatigueReport fatigue,
  }) {
    if (fatigue.deloadRecommended) {
      return 'Ưu tiên tuần Deload ngay để xả mệt mỏi CNS & kích hoạt Siêu bù đắp.';
    }
    if (compensation.riskLevel == CompensationRiskLevel.warning) {
      return 'Cân bằng lại tỷ lệ cơ & chuẩn hóa kỹ thuật trước khi tiếp tục tăng tạ.';
    }
    if (overload.multiWeekExercisesCount > 0 && overload.overloadScorePct >= 60) {
      return 'Quá tải tăng tiến hiệu quả (${overload.overloadScorePct.toStringAsFixed(0)}%) trong vùng tải an toàn.';
    }
    return 'Duy trì nhịp Double Progression ở RPE @7.5–@8.5 để tối đa hóa tăng cơ & sức mạnh.';
  }

  static TrainingIntelligenceReport _buildEmptyReport() {
    return const TrainingIntelligenceReport(
      hasTrainingData: false,
      activeWeeksCount: 0,
      completedSessionsCount: 0,
      overload: OverloadReport(
        overloadScorePct: 0,
        multiWeekExercisesCount: 0,
        progressingCount: 0,
        plateauCount: 0,
        regressingCount: 0,
        trackedExercises: [],
        summaryAdvice:
            'Hoàn thành ít nhất 1 buổi tập có ghi nhận mức tạ & reps để tính toán Progressive Overload.',
      ),
      compensation: CompensationReport(
        balanceScore: 100,
        riskLevel: CompensationRiskLevel.balanced,
        ratios: [],
        alerts: [],
        summaryAdvice:
            'Chưa có dữ liệu sets để đánh giá cân bằng Đẩy/Kéo và cảnh báo bù trừ.',
      ),
      fatigue: FatigueReport(
        readinessScore: 100,
        status: FatigueStatus.optimal,
        acwr: 1.0,
        acwrZoneLabel: 'Chờ dữ liệu',
        acuteVolumeKg: 0,
        chronicVolumeKg: 0,
        latestAvgRpe: 0,
        latestHighRpePct: 0,
        consecutiveHardWeeks: 0,
        hasPerformanceDrift: false,
        deloadRecommended: false,
        weeklyLoads: [],
        recoveryProtocol:
            'Bắt đầu ghi nhận RPE & số set hoàn thành để theo dõi mệt mỏi ACWR.',
      ),
      headlineRecommendation:
          'Hoàn thành buổi tập đầu tiên để mở khóa phân tích Khoa học Tập luyện.',
    );
  }

  static String _fmtNum(double v) {
    return v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);
  }

  /// Đánh giá tương quan Tập luyện (Overload / Bù trừ / Mệt mỏi) với chỉ số InBody (SMM, % Mỡ, TDEE).
  static InBodyTrainingSynergy evaluateInBodySynergy({
    required TrainingIntelligenceReport training,
    required Biometrics latest,
    Biometrics? previous,
    required Client client,
    BodyDevelopmentReport? bodyReport,
  }) {
    final double? smmDelta = (previous?.skeletalMuscleMass != null &&
            latest.skeletalMuscleMass != null)
        ? latest.skeletalMuscleMass! - previous!.skeletalMuscleMass!
        : null;
    final double? bodyFatDelta =
        (previous?.bodyFatPct != null && latest.bodyFatPct != null)
            ? latest.bodyFatPct! - previous!.bodyFatPct!
            : null;
    final int? scoreDelta =
        (previous?.inBodyScore != null && latest.inBodyScore != null)
            ? latest.inBodyScore! - previous!.inBodyScore!
            : null;

    // Nhóm cơ ưu tiên cần bù đắp từ Compensation Tracking + Body 3D
    String laggingFocusMuscle = bodyReport?.laggingMuscle?.nameVi ?? 'Cân đối toàn thân';
    for (final ratio in training.compensation.ratios) {
      if (ratio.title.contains('Đẩy / Kéo') &&
          ratio.severity != CompensationRiskLevel.balanced) {
        laggingFocusMuscle =
            ratio.ratioValue >= 1.0 ? 'Lưng / Xô (Kéo)' : 'Ngực & Vai (Đẩy)';
        break;
      }
      if (ratio.title.contains('Thân trên / Thân dưới') &&
          ratio.severity != CompensationRiskLevel.balanced) {
        laggingFocusMuscle =
            ratio.leftValue >= ratio.rightValue ? 'Thân dưới (Chân / Mông)' : 'Thân trên';
        break;
      }
      if (ratio.title.contains('Đùi trước / Chuỗi sau') &&
          ratio.severity != CompensationRiskLevel.balanced) {
        laggingFocusMuscle = 'Mông & Chuỗi sau';
        break;
      }
    }

    final int? tdeeRounded = latest.tdee > 0 ? latest.tdee.round() : null;
    final int? recommendedDailyKcal;
    final String recommendedKcalLabel;

    if (tdeeRounded == null) {
      recommendedDailyKcal = null;
      recommendedKcalLabel = 'Chờ TDEE';
    } else if (training.hasTrainingData &&
        (training.fatigue.deloadRecommended || training.fatigue.readinessScore < 60)) {
      recommendedDailyKcal = tdeeRounded;
      recommendedKcalLabel = 'Duy trì Deload ($tdeeRounded kcal)';
    } else if (client.primaryGoal.toLowerCase().contains('giảm')) {
      recommendedDailyKcal = (tdeeRounded - 300).clamp(1200, 6000);
      recommendedKcalLabel = 'Giảm mỡ sạch (-300 kcal)';
    } else if (client.primaryGoal.toLowerCase().contains('tăng')) {
      recommendedDailyKcal = tdeeRounded + 250;
      recommendedKcalLabel = 'Tăng cơ sạch (+250 kcal)';
    } else {
      recommendedDailyKcal = tdeeRounded;
      recommendedKcalLabel = 'Recomp (Bằng TDEE)';
    }

    if (!training.hasTrainingData) {
      return InBodyTrainingSynergy(
        verdict: SynergyVerdict.awaitingData,
        badgeLabel: 'Chờ đồng bộ tập',
        headline:
            'Đã có nền tảng InBody (${_fmtNum(latest.weight)} kg). Hoàn thành buổi tập để đối chiếu tốc độ tăng cơ & phục hồi.',
        hypertrophyInsight:
            'Chưa có buổi tập nào ghi nhận để đối chiếu với khối lượng cơ SMM trên InBody.',
        recoveryNutritionInsight: tdeeRounded != null
            ? 'Mục tiêu hiện tại "${client.primaryGoal}": hướng tới ~$recommendedDailyKcal kcal/ngày.'
            : 'Cập nhật BMR/TDEE để nhận khuyến nghị Calo theo chu kỳ tải tập.',
        compensationMuscleInsight:
            'Ghi nhận buổi tập đầu tiên để phát hiện sớm lệch Đẩy/Kéo hoặc Thân trên/dưới.',
        recommendedDailyKcal: recommendedDailyKcal,
        recommendedKcalLabel: recommendedKcalLabel,
        smmDelta: smmDelta,
        bodyFatDelta: bodyFatDelta,
        overloadScorePct: 0.0,
        acwr: 1.0,
        readinessScore: 100,
        laggingFocusMuscle: laggingFocusMuscle,
        hasTrainingData: false,
      );
    }

    final overloadPct = training.overload.overloadScorePct;
    final fatigue = training.fatigue;
    final isHighFatigue = fatigue.deloadRecommended || fatigue.readinessScore < 60;
    final isInBodyDropping = (smmDelta != null && smmDelta <= -0.3) ||
        (scoreDelta != null && scoreDelta <= -2) ||
        fatigue.hasPerformanceDrift;

    final SynergyVerdict verdict;
    final String badgeLabel;
    final String headline;

    if (isHighFatigue && isInBodyDropping) {
      verdict = SynergyVerdict.catabolicOverload;
      badgeLabel = 'Quá tải dị hóa';
      headline =
          'Sẵn sàng thấp (${fatigue.readinessScore}/100) kèm dấu hiệu hụt SMM/phong độ — cần Deload & ăn đủ TDEE ngay.';
    } else if (overloadPct >= 50 &&
        smmDelta != null &&
        smmDelta >= 0.2 &&
        (bodyFatDelta == null || bodyFatDelta <= 0.6)) {
      verdict = SynergyVerdict.cleanHypertrophy;
      badgeLabel = 'Tăng cơ sạch';
      headline =
          'Kích thích Overload (${overloadPct.toStringAsFixed(0)}%) đang chuyển hóa thành +${_fmtNum(smmDelta)} kg cơ thật trên InBody.';
    } else if (overloadPct >= 50 && smmDelta != null && smmDelta <= 0.0) {
      verdict = SynergyVerdict.neuralAdaptation;
      badgeLabel = 'Thích nghi thần kinh';
      headline =
          'Tạ/1RM tăng tốt (${overloadPct.toStringAsFixed(0)}%) nhưng SMM chưa tăng (${_fmtNum(smmDelta)} kg) — kiểm tra Protein & Calo.';
    } else if (bodyFatDelta != null &&
        bodyFatDelta >= 0.7 &&
        training.overload.multiWeekExercisesCount > 0 &&
        overloadPct < 45) {
      verdict = SynergyVerdict.caloricExcessLowStimulus;
      badgeLabel = 'Dư Calo • Thiếu tải';
      headline =
          '% mỡ tăng +${_fmtNum(bodyFatDelta)}% trong khi Overload chậm (${overloadPct.toStringAsFixed(0)}%) — siết tải tập trước khi ăn thêm.';
    } else {
      verdict = SynergyVerdict.alignedBaseline;
      badgeLabel = 'Đồng bộ ổn định';
      headline =
          'Nhịp tập (ACWR ${fatigue.acwr.toStringAsFixed(2)}) và chỉ số InBody đang duy trì ở trạng thái cân bằng.';
    }

    // 1. Insight Overload x SMM/BF
    final String hypertrophyInsight;
    if (smmDelta == null) {
      hypertrophyInsight = training.overload.multiWeekExercisesCount > 0
          ? 'Overload đạt ${overloadPct.toStringAsFixed(0)}% (${training.overload.progressingCount}/${training.overload.multiWeekExercisesCount} bài tăng). Đo thêm lần InBody tiếp theo để đo tốc độ tăng cơ SMM.'
          : 'Đang thiết lập tuần nền (${training.overload.trackedExercises.length} bài) với SMM hiện tại ${latest.skeletalMuscleMass != null ? "${_fmtNum(latest.skeletalMuscleMass!)} kg" : "--"}.';
    } else if (verdict == SynergyVerdict.cleanHypertrophy) {
      hypertrophyInsight =
          'SMM tăng +${_fmtNum(smmDelta)} kg song hành cùng ${overloadPct.toStringAsFixed(0)}% bài tập tăng tiến — phì đại cơ thực chất.';
    } else if (verdict == SynergyVerdict.neuralAdaptation) {
      hypertrophyInsight =
          'Sức mạnh tăng nhờ Neural Drive dù SMM ${_fmtNum(smmDelta)} kg; ưu tiên 1.8–2.2g Protein/kg để tạo cơ mới.';
    } else if (verdict == SynergyVerdict.caloricExcessLowStimulus) {
      hypertrophyInsight =
          'Mỡ cơ thể tăng +${_fmtNum(bodyFatDelta ?? 0)}% nhanh hơn tốc độ tăng tải tập — tăng cường áp lực bài chính (RPE @8).';
    } else {
      hypertrophyInsight =
          'Biến động SMM ${_fmtNum(smmDelta)} kg | Overload ${overloadPct.toStringAsFixed(0)}%: duy trì Double Progression đều đặn.';
    }

    // 2. Insight Fatigue x Recovery Nutrition
    final String recoveryNutritionInsight;
    if (fatigue.deloadRecommended) {
      recoveryNutritionInsight = tdeeRounded != null
          ? 'ACWR ${fatigue.acwr.toStringAsFixed(2)} (${fatigue.consecutiveHardWeeks} tuần nặng): giữ $tdeeRounded kcal/ngày (không thâm hụt sâu) trong tuần Deload.'
          : 'Cần tuần Deload (giảm 35–45% số set, RPE @7) và ưu tiên ngủ >= 7.5h để hồi phục cơ.';
    } else if (fatigue.status == FatigueStatus.high) {
      recoveryNutritionInsight = tdeeRounded != null
          ? 'Mệt mỏi tích lũy (${fatigue.readinessScore}/100): bám sát $recommendedDailyKcal kcal và bổ sung Carb trước buổi nặng.'
          : 'Sẵn sàng ${fatigue.readinessScore}/100: tránh tập sát ngưỡng thất bại toàn bộ set.';
    } else {
      recoveryNutritionInsight = tdeeRounded != null
          ? 'ACWR ${fatigue.acwr.toStringAsFixed(2)} tối ưu cho mục tiêu "${client.primaryGoal}": nạp ~$recommendedDailyKcal kcal/ngày.'
          : 'Phục hồi tối ưu (ACWR ${fatigue.acwr.toStringAsFixed(2)}), sẵn sàng tiếp tục tăng tải.';
    }

    // 3. Insight Compensation x Muscle Focus
    final String muscleRatioText = latest.skeletalMuscleMass != null && latest.weight > 0
        ? '${((latest.skeletalMuscleMass! / latest.weight) * 100).toStringAsFixed(1)}% cơ'
        : 'tỷ lệ cơ';
    final String compensationMuscleInsight;
    if (training.compensation.alerts.isNotEmpty) {
      compensationMuscleInsight =
          'Điểm cân bằng ${training.compensation.balanceScore}/100 ($muscleRatioText): ưu tiên bổ sung $laggingFocusMuscle & kiểm tra form.';
    } else if (training.compensation.riskLevel != CompensationRiskLevel.balanced) {
      compensationMuscleInsight =
          'Lệch nhẹ tỷ lệ vận động ($muscleRatioText): tăng khối lượng cho $laggingFocusMuscle để tối ưu SMM toàn thân.';
    } else {
      compensationMuscleInsight =
          'Cấu trúc Đẩy/Kéo cân bằng (${training.compensation.balanceScore}/100, $muscleRatioText) — nhóm cần đẩy thêm: $laggingFocusMuscle.';
    }

    return InBodyTrainingSynergy(
      verdict: verdict,
      badgeLabel: badgeLabel,
      headline: headline,
      hypertrophyInsight: hypertrophyInsight,
      recoveryNutritionInsight: recoveryNutritionInsight,
      compensationMuscleInsight: compensationMuscleInsight,
      recommendedDailyKcal: recommendedDailyKcal,
      recommendedKcalLabel: recommendedKcalLabel,
      smmDelta: smmDelta,
      bodyFatDelta: bodyFatDelta,
      overloadScorePct: overloadPct,
      acwr: fatigue.acwr,
      readinessScore: fatigue.readinessScore,
      laggingFocusMuscle: laggingFocusMuscle,
      hasTrainingData: true,
    );
  }
}
