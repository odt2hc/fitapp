import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../models/biometrics.dart';
import '../../models/client.dart';
import '../../models/workout_session.dart';
import '../../models/workout_set.dart';
import 'biomechanical_load_standards.dart';
import 'exercise_classifier.dart';

/// Điểm dữ liệu lịch sử và dự phóng 1RM
class OneRmHistoryPoint {
  final String label; // "W1 B1", "T1", v.v.
  final double oneRm;
  final DateTime date;
  final bool isProjected;

  OneRmHistoryPoint({
    required this.label,
    required this.oneRm,
    required this.date,
    this.isProjected = false,
  });
}

/// Mô hình đánh giá toàn diện Tiến độ 1RM & Tốc độ tăng tiến DỰA TRÊN DATA THẬT
class OneRmEvaluation {
  final String exerciseName;
  final bool hasRealData; // true nếu học viên có ít nhất 1 buổi tập thực tế
  final bool hasInBodyData; // true nếu học viên có bản ghi InBody
  final double? planned1Rm; // 1RM dự kiến trong giáo án (khi chưa tập)

  final double current1Rm;
  final double previous1Rm;
  final double baseline1Rm;

  // Tốc độ tăng tiến theo buổi
  final double sessionGainKg;
  final double sessionGainPct;

  // Tốc độ tăng tiến theo tuần
  final double weeklyVelocityKg;
  final double totalGainPct;

  // Dự phóng 3 tháng (12 tuần - Macrocycle)
  final double projected3Month1Rm;
  final double projected3MonthGainKg;

  // Chỉ số tương quan thể hình & InBody thực tế
  final double relativeStrengthRatio; // 1RM / Cân nặng (RSI)
  final String strengthTier;
  final double neuromuscularEfficiency; // 1RM / SMM (Hiệu suất thần kinh cơ)
  final double? bodyWeight;
  final double? muscleMassSMM;

  // Đánh giá trạng thái tăng tiến
  final String progressionPaceStatus;
  final Color paceColor;
  final String inBodyCorrelationSummary;
  final String coachRecommendation;

  // Lịch sử điểm 1RM theo buổi, theo tuần và chu kỳ 3 tháng
  final List<OneRmHistoryPoint> sessionHistory;
  final List<OneRmHistoryPoint> weeklyHistory;
  final List<OneRmHistoryPoint> projected3MonthHistory;

  OneRmEvaluation({
    required this.exerciseName,
    required this.hasRealData,
    required this.hasInBodyData,
    this.planned1Rm,
    required this.current1Rm,
    required this.previous1Rm,
    required this.baseline1Rm,
    required this.sessionGainKg,
    required this.sessionGainPct,
    required this.weeklyVelocityKg,
    required this.totalGainPct,
    required this.projected3Month1Rm,
    required this.projected3MonthGainKg,
    required this.relativeStrengthRatio,
    required this.strengthTier,
    required this.neuromuscularEfficiency,
    this.bodyWeight,
    this.muscleMassSMM,
    required this.progressionPaceStatus,
    required this.paceColor,
    required this.inBodyCorrelationSummary,
    required this.coachRecommendation,
    required this.sessionHistory,
    required this.weeklyHistory,
    required this.projected3MonthHistory,
  });
}

/// Thuật toán và công thức tính toán tự động theo Mục 5 FITAPP_SPECIFICATION.md
class FitnessCalculators {
  /// 1. Tính BMR (Mifflin-St Jeor)
  /// - Nam: BMR = 10 * weight (kg) + 6.25 * height (cm) - 5 * age + 5
  /// - Nữ:  BMR = 10 * weight (kg) + 6.25 * height (cm) - 5 * age - 161
  static double calculateBMR({
    required double weightKg,
    required double heightCm,
    required int age,
    required bool isMale,
  }) {
    final base = (10 * weightKg) + (6.25 * heightCm) - (5 * age);
    return isMale ? base + 5 : base - 161;
  }

  /// 2. Tính TDEE từ BMR và Hệ số hoạt động (Activity Factor)
  static double calculateTDEE({
    required double bmr,
    double activityFactor = 1.55,
  }) {
    return bmr * activityFactor;
  }

  /// 3. Tính 1RM ước tính (One Rep Max) từ RPE & Brzycki formula
  /// - Reps tới thất bại (Reps to Failure) = Completed Reps + (10 - RPE)
  /// - Estimated 1RM = Weight (kg) * (1 + Reps to Failure / 30)
  static double calculateEstimated1RM({
    required double weightKg,
    required int completedReps,
    required double rpeNumeric,
  }) {
    if (completedReps <= 0 || weightKg <= 0) return 0.0;
    final repsToFailure = completedReps + (10 - rpeNumeric);
    if (repsToFailure <= 0) return weightKg;
    return weightKg * (1.0 + (repsToFailure / 30.0));
  }

  /// Phân tích RPE dạng chuỗi (VD: "@7.5", "@8", "AMRAP") sang số thập phân
  static double parseRpe(String rpeStr) {
    final cleaned = rpeStr.replaceAll('@', '').trim();
    if (cleaned.toUpperCase() == 'AMRAP' || cleaned.toUpperCase() == 'BW') {
      return 10.0;
    }
    return double.tryParse(cleaned) ?? 8.0;
  }

  /// 4. Tính tổng Volume buổi tập (Kg)
  static double calculateTotalVolume(List<Map<String, dynamic>> completedSets) {
    double total = 0;
    for (final s in completedSets) {
      final weight = (s['weightKg'] as num?)?.toDouble() ?? 0.0;
      final reps = (s['reps'] as num?)?.toInt() ?? 0;
      total += weight * reps;
    }
    return total;
  }

  /// 5. Tính Tương quan Sức mạnh / Thể trọng (Strength-to-Weight Ratio)
  static double calculateStrengthToWeightRatio({
    required double estimated1RMKg,
    required double bodyWeightKg,
  }) {
    if (bodyWeightKg <= 0 || estimated1RMKg <= 0) return 0.0;
    return estimated1RMKg / bodyWeightKg;
  }

  /// Phân hạng tiêu chuẩn sức mạnh tương đối (Strength Standards Tier)
  static String getStrengthTier({
    required String liftType,
    required double ratio,
  }) {
    if (ratio <= 0) return 'Chờ dữ liệu';
    final type = liftType.toLowerCase();
    if (type.contains('squat')) {
      if (ratio < 1.0) return 'Người mới (< 1.0x)';
      if (ratio < 1.5) return 'Trung cấp (1.0x - 1.5x)';
      if (ratio < 2.0) return 'Nâng cao (1.5x - 2.0x)';
      return 'Vận động viên (> 2.0x)';
    } else if (type.contains('bench')) {
      if (ratio < 0.75) return 'Người mới (< 0.75x)';
      if (ratio < 1.25) return 'Trung cấp (0.75x - 1.25x)';
      if (ratio < 1.75) return 'Nâng cao (1.25x - 1.75x)';
      return 'Vận động viên (> 1.75x)';
    } else if (type.contains('deadlift')) {
      if (ratio < 1.25) return 'Người mới (< 1.25x)';
      if (ratio < 1.75) return 'Trung cấp (1.25x - 1.75x)';
      if (ratio < 2.5) return 'Nâng cao (1.75x - 2.5x)';
      return 'Vận động viên (> 2.5x)';
    } else {
      if (ratio < 0.5) return 'Người mới (< 0.5x)';
      if (ratio < 0.75) return 'Trung cấp (0.5x - 0.75x)';
      if (ratio < 1.0) return 'Nâng cao (0.75x - 1.0x)';
      return 'Vận động viên (> 1.0x)';
    }
  }

  static bool isExerciseMatch(String exName, String targetName) {
    final ca = ExerciseClassifier.canonicalExerciseKey(exName);
    final cb = ExerciseClassifier.canonicalExerciseKey(targetName);
    if (ca.isNotEmpty && ca == cb) return true;
    final a = exName.toLowerCase().trim();
    final b = targetName.toLowerCase().trim();
    if (a == b) return true;
    if (a.contains(b) || b.contains(a)) return true;
    if (b.contains('squat') && a.contains('squat')) return true;
    if (b.contains('bench') && a.contains('bench')) return true;
    if (b.contains('deadlift') && (a.contains('deadlift') || a.contains('rdl'))) return true;
    if (b.contains('lat') && a.contains('lat')) return true;
    return false;
  }

  // =========================================================================
  // 6. THUẬT TOÁN ĐÁNH GIÁ 1RM DỰA TRÊN 100% DATA THẬT CỦA HỌC VIÊN
  // Tuyệt đối không sinh dữ liệu ảo (No mock data)
  // =========================================================================
  static OneRmEvaluation evaluate1RmProgression({
    required String exerciseName,
    required List<WorkoutSession> sessions,
    Biometrics? latestBiometrics,
    Biometrics? previousBiometrics,
    List<Biometrics>? biometricsHistory,
    Client? client,
    double? clientWeight,
  }) {
    final lowerName = exerciseName.toLowerCase();

    // 1. Sắp xếp sessions theo tuần và buổi
    final sortedSessions = List<WorkoutSession>.from(sessions)
      ..sort((a, b) {
        final w = a.weekNumber.compareTo(b.weekNumber);
        return w != 0 ? w : a.sessionNumber.compareTo(b.sessionNumber);
      });

    // 2. Thu thập điểm 1RM từ các hiệp tập THỰC TẾ
    final List<OneRmHistoryPoint> sessionPoints = [];
    final Map<int, double> weekPeakMap = {};

    for (final s in sortedSessions) {
      double max1RmInSession = 0.0;
      for (final ex in s.exercises) {
        if (isExerciseMatch(ex.exerciseName, lowerName)) {
          // Lấy hiệp hoàn thành (isCompleted), hoặc nếu buổi đã hoàn thành thì lấy tất cả hiệp có tạ > 0 và reps > 0
          final completedSets = ex.sets.where((st) => st.isCompleted && st.weightKg > 0 && st.reps > 0).toList();
          final validSets = completedSets.isNotEmpty
              ? completedSets
              : (s.status == SessionStatus.completed
                  ? ex.sets.where((st) => st.weightKg > 0 && st.reps > 0).toList()
                  : <WorkoutSet>[]);

          for (final set in validSets) {
            // Lọc bỏ giá trị dị thường do lỗi nhập liệu bảng tính Excel
            // (Ví dụ: cột reps bị dính chuỗi ngày tháng 20250812, hoặc cột weight bị nhập 825kg với @#VALUE!)
            if (set.weightKg <= 0 || set.weightKg > 350 || set.reps <= 0 || set.reps > 35) {
              continue;
            }
            final rpe = parseRpe(set.rpe);
            final e1rm = calculateEstimated1RM(
              weightKg: set.weightKg,
              completedReps: set.reps,
              rpeNumeric: rpe,
            );
            if (e1rm > 0 && e1rm <= 450 && e1rm > max1RmInSession) {
              max1RmInSession = e1rm;
            }
          }
        }
      }

      if (max1RmInSession > 0) {
        final date = s.startTime ?? DateTime.now();
        sessionPoints.add(OneRmHistoryPoint(
          label: 'W${s.weekNumber} B${s.sessionNumber}',
          oneRm: double.parse(max1RmInSession.toStringAsFixed(1)),
          date: date,
        ));

        final currentWeekPeak = weekPeakMap[s.weekNumber] ?? 0.0;
        if (max1RmInSession > currentWeekPeak) {
          weekPeakMap[s.weekNumber] = max1RmInSession;
        }
      }
    }

    // 3. Kiểm tra xem học viên có dữ liệu thật hay không
    final bool hasRealData = sessionPoints.isNotEmpty;

    // Tìm mức tạ dự kiến trong giáo án nếu chưa có buổi tập nào hoàn thành
    double? planned1Rm;
    if (!hasRealData) {
      for (final s in sortedSessions) {
        for (final ex in s.exercises) {
          if (isExerciseMatch(ex.exerciseName, lowerName)) {
            for (final st in ex.sets) {
              if (st.weightKg > 0 && st.reps > 0) {
                planned1Rm = calculateEstimated1RM(
                  weightKg: st.weightKg,
                  completedReps: st.reps,
                  rpeNumeric: parseRpe(st.rpe),
                );
                break;
              }
            }
            if (planned1Rm != null) break;
          }
        }
        if (planned1Rm != null) break;
      }
    }

    // Xây dựng danh sách weeklyPoints từ dữ liệu THỰC TẾ
    final List<OneRmHistoryPoint> weeklyPoints = [];
    final sortedWeeks = weekPeakMap.keys.toList()..sort();
    for (final w in sortedWeeks) {
      weeklyPoints.add(OneRmHistoryPoint(
        label: 'T$w',
        oneRm: double.parse(weekPeakMap[w]!.toStringAsFixed(1)),
        date: DateTime.now().subtract(Duration(days: (sortedWeeks.last - w) * 7)),
      ));
    }

    final bool hasInBody = latestBiometrics != null;
    final double? realWeight = latestBiometrics?.weight ?? clientWeight;
    final double? realSmm = latestBiometrics?.skeletalMuscleMass;
    final double? prevSmm = previousBiometrics?.skeletalMuscleMass;

    // =========================================================================
    // TRƯỜNG HỢP A: HỌC VIÊN CHƯA CÓ BUỔI TẬP NÀO HOÀN THÀNH BÀI TẬP NÀY
    // Không bịa đặt số liệu mock, thông báo trung thực
    // =========================================================================
    if (!hasRealData) {
      return OneRmEvaluation(
        exerciseName: exerciseName,
        hasRealData: false,
        hasInBodyData: hasInBody,
        planned1Rm: planned1Rm,
        current1Rm: 0.0,
        previous1Rm: 0.0,
        baseline1Rm: 0.0,
        sessionGainKg: 0.0,
        sessionGainPct: 0.0,
        weeklyVelocityKg: 0.0,
        totalGainPct: 0.0,
        projected3Month1Rm: 0.0,
        projected3MonthGainKg: 0.0,
        relativeStrengthRatio: 0.0,
        strengthTier: 'Chờ kết quả buổi tập',
        neuromuscularEfficiency: 0.0,
        bodyWeight: realWeight,
        muscleMassSMM: realSmm,
        progressionPaceStatus: 'CHƯA CÓ KẾT QUẢ TẬP THỰC TẾ',
        paceColor: const Color(0xFF757575),
        inBodyCorrelationSummary: hasInBody
            ? 'Đã có chỉ số InBody (Thể trọng: ${realWeight?.toStringAsFixed(1)}kg, SMM: ${realSmm?.toStringAsFixed(1)}kg). Hãy hoàn thành buổi tập có bài $exerciseName để hệ thống tính toán tỷ lệ RSI và hiệu suất thần kinh cơ NME.'
            : 'Học viên chưa có bản ghi InBody và chưa hoàn thành buổi tập nào có bài $exerciseName. Hãy hoàn thành buổi tập đầu tiên để thiết lập mốc đo lường.',
        coachRecommendation: planned1Rm != null
            ? 'Giáo án đang đề xuất mức tạ dự kiến ~${planned1Rm.toStringAsFixed(1)}kg 1RM. Hãy hướng dẫn học viên thực hiện đúng form, giữ RPE ở mức @7 - @8 trong buổi tập đầu tiên.'
            : 'Bắt đầu buổi tập đầu tiên cho học viên và hoàn thành các hiệp tập để hệ thống tự động xác lập mốc 1RM cơ sở (Baseline).',
        sessionHistory: [],
        weeklyHistory: [],
        projected3MonthHistory: [],
      );
    }

    // =========================================================================
    // TRƯỜNG HỢP B: HỌC VIÊN ĐÃ CÓ BUỔI TẬP THẬT (Ít nhất 1 buổi)
    // =========================================================================
    final current1Rm = sessionPoints.last.oneRm;
    final baseline1Rm = sessionPoints.first.oneRm;
    final previous1Rm = sessionPoints.length >= 2
        ? sessionPoints[sessionPoints.length - 2].oneRm
        : current1Rm;

    final sessionGainKg = current1Rm - previous1Rm;
    final sessionGainPct = (previous1Rm > 0 && sessionPoints.length >= 2)
        ? (sessionGainKg / previous1Rm) * 100
        : 0.0;

    final totalWeeksCount = sortedWeeks.length;
    final weeklyVelocityKg = totalWeeksCount > 1
        ? (current1Rm - baseline1Rm) / (totalWeeksCount - 1)
        : (sessionPoints.length >= 2 ? sessionGainKg : 0.0);
    final totalGainPct = baseline1Rm > 0 ? ((current1Rm - baseline1Rm) / baseline1Rm) * 100 : 0.0;

    // Đánh giá ngưỡng cơ sinh học & vai trò bài tập theo thể trạng
    final assessment = BiomechanicalLoadStandards.assessExerciseLoad(
      exerciseName: exerciseName,
      currentWorkingKg: current1Rm / 1.25,
      client: client,
      latestBiometrics: latestBiometrics,
      biometricsHistory: biometricsHistory,
      fallbackWeightKg: realWeight,
    );
    final double structuralCeiling1Rm = assessment.structural1RmCeilingKg > 0
        ? assessment.structural1RmCeilingKg
        : 400.0;
    final bool isIsolationOrCore =
        assessment.role == ExerciseOverloadRole.isolationAccessory ||
            assessment.role == ExerciseOverloadRole.coreBodyweight;

    // Dự phóng 3 tháng (12 tuần - Macrocycle) có tiệm cận giảm tốc & trần cấu trúc an toàn
    final double baseVelocity = isIsolationOrCore
        ? (weeklyVelocityKg > 0 ? weeklyVelocityKg : 0.25)
        : (weeklyVelocityKg > 0 ? weeklyVelocityKg : 1.75);
    final double attenuatedVelocity = isIsolationOrCore
        ? (baseVelocity * 0.65).clamp(0.15, 0.50)
        : (baseVelocity * 0.85).clamp(0.5, 3.5);

    final List<OneRmHistoryPoint> projected3MonthHistory = List.from(weeklyPoints);
    double lastVal = current1Rm;
    final lastWeekNum = sortedWeeks.isNotEmpty ? sortedWeeks.last : 1;
    for (int w = lastWeekNum + 1; w <= 12; w++) {
      if (structuralCeiling1Rm > lastVal) {
        final gap = structuralCeiling1Rm - lastVal;
        final double step = isIsolationOrCore
            ? math.min(attenuatedVelocity, gap * 0.15)
            : math.min(attenuatedVelocity, math.max(0.0, gap * 0.18));
        lastVal += step;
      }
      projected3MonthHistory.add(OneRmHistoryPoint(
        label: 'T$w (Dự kiến)',
        oneRm: double.parse(lastVal.toStringAsFixed(1)),
        date: DateTime.now().add(Duration(days: (w - lastWeekNum) * 7)),
        isProjected: true,
      ));
    }
    final projected3Month1Rm = double.parse(
      math.max(current1Rm, math.min(lastVal, math.max(current1Rm, structuralCeiling1Rm)))
          .toStringAsFixed(1),
    );
    final projected3MonthGainKg =
        double.parse((projected3Month1Rm - current1Rm).toStringAsFixed(1));

    // Tính tương quan InBody
    final double relativeStrengthRatio = (realWeight != null && realWeight > 0)
        ? calculateStrengthToWeightRatio(estimated1RMKg: current1Rm, bodyWeightKg: realWeight)
        : 0.0;
    final String strengthTier;
    if (realWeight == null || realWeight <= 0) {
      strengthTier = 'Chờ đo InBody';
    } else if (isIsolationOrCore && assessment.optimalWorkingMaxKg > 0) {
      final optimal1Rm = assessment.optimalWorkingMaxKg * 1.25;
      final ratioToOpt = current1Rm / optimal1Rm;
      if (ratioToOpt < 0.55) {
        strengthTier = 'Nền tảng cơ bản';
      } else if (ratioToOpt < 0.85) {
        strengthTier = 'Trung cấp (Kiểm soát tốt)';
      } else if (ratioToOpt <= 1.08) {
        strengthTier = 'Vùng tối ưu (${assessment.role.labelVi})';
      } else {
        strengthTier = 'Vượt ngưỡng bài cô lập';
      }
    } else {
      strengthTier = getStrengthTier(liftType: exerciseName, ratio: relativeStrengthRatio);
    }
    final double neuromuscularEfficiency = (realSmm != null && realSmm > 0)
        ? current1Rm / realSmm
        : 0.0;

    // Đánh giá trạng thái tốc độ tăng tiến (Pace Status) & an toàn khớp theo thể trạng
    final bool exceedsStructuralCeiling = assessment.structural1RmCeilingKg > 0 &&
        current1Rm > assessment.structural1RmCeilingKg * 1.03;
    final bool inPeakSafeZone = assessment.optimalWorkingMaxKg > 0 &&
        current1Rm >= assessment.optimalWorkingMaxKg * 1.25;

    String paceStatus;
    Color paceColor;

    if (exceedsStructuralCeiling) {
      paceStatus = 'CẢNH BÁO VƯỢT NGƯỠNG AN TOÀN CƠ THỂ';
      paceColor = const Color(0xFFFF5252);
    } else if (sessionPoints.length == 1) {
      paceStatus = 'MỐC CƠ SỞ BAN ĐẦU (${current1Rm.toStringAsFixed(1)} KG)';
      paceColor = const Color(0xFF00E5FF); // Hyper Cyan
    } else if (isIsolationOrCore) {
      paceStatus = sessionGainPct >= 0
          ? 'KIỂM SOÁT CƠ PHỤ ỔN ĐỊNH (${current1Rm.toStringAsFixed(1)} KG)'
          : 'GIẢM NHẸ TẢI CƠ PHỤ (${sessionGainKg.toStringAsFixed(1)} kg)';
      paceColor = const Color(0xFF00E5FF);
    } else if (inPeakSafeZone && sessionGainPct >= -1.0) {
      paceStatus = 'ĐẠT NGƯỠNG TỐI ƯU THEO THỂ TRỌNG (${current1Rm.toStringAsFixed(1)} KG)';
      paceColor = const Color(0xFF10B981);
    } else if (sessionGainPct >= 4.0 || weeklyVelocityKg >= 3.0) {
      paceStatus = 'TĂNG TIẾN VƯỢT BẬC (+${weeklyVelocityKg.toStringAsFixed(1)} kg/tuần)';
      paceColor = const Color(0xFFCCFF00); // Neon Volt
    } else if (sessionGainPct >= 1.5 || weeklyVelocityKg >= 1.5) {
      paceStatus = 'TĂNG TIẾN TỐI ƯU (+${weeklyVelocityKg.toStringAsFixed(1)} kg/tuần)';
      paceColor = const Color(0xFF10B981); // Emerald Green
    } else if (sessionGainPct >= 0) {
      paceStatus = 'THÍCH NGHI ỔN ĐỊNH (+${weeklyVelocityKg.toStringAsFixed(1)} kg/tuần)';
      paceColor = const Color(0xFF00E5FF); // Hyper Cyan
    } else {
      paceStatus = 'CHỮNG TẠ / QUÁ TẢI (${sessionGainKg.toStringAsFixed(1)} kg - CẦN DELOAD)';
      paceColor = const Color(0xFFFF5722); // Sunset Orange
    }

    // Nhận định InBody
    String inBodySummary;
    if (!hasInBody) {
      inBodySummary = 'Đã ghi nhận 1RM thực tế ${current1Rm.toStringAsFixed(1)}kg. Chưa có dữ liệu InBody. Hãy nhập hoặc quét InBody tại Tab InBody (S4) để kích hoạt ma trận tương quan Thần kinh - Cơ bắp.';
    } else if (prevSmm != null && prevSmm > 0 && realSmm != null) {
      final deltaSmm = realSmm - prevSmm;
      if (deltaSmm > 0 && sessionGainKg > 0) {
        inBodySummary = 'Đạt trạng thái lý tưởng: Cơ bắp SMM tăng (+${deltaSmm.toStringAsFixed(1)}kg) song hành cùng 1RM tăng (+${sessionGainKg.toStringAsFixed(1)}kg). Phì đại cơ bắp và phát lực đồng vận tối đa!';
      } else if (deltaSmm <= 0 && sessionGainKg > 0) {
        inBodySummary = 'Hệ thần kinh vận động tối ưu (Neural Drive): 1RM tăng thêm +${sessionGainKg.toStringAsFixed(1)}kg dù khối lượng cơ chưa đổi nhiều. Khả năng tuyển dụng sợi cơ (Motor Unit Recruitment) cải thiện rất mạnh!';
      } else if (deltaSmm > 0 && sessionGainKg <= 0) {
        inBodySummary = 'Cơ bắp tăng (+${deltaSmm.toStringAsFixed(1)}kg) nhưng 1RM tạm đi ngang. Học viên đang tích lũy cơ khối (Hypertrophy), cần chuyển sang pha sức mạnh để tối đa hoá 1RM.';
      } else {
        inBodySummary = 'Cả cơ bắp và 1RM đều có dấu hiệu chững lại. Khuyến nghị kiểm tra lượng Calo nạp vào và giấc ngủ phục hồi.';
      }
    } else {
      inBodySummary = 'Học viên đạt tỷ lệ sức mạnh tương đối ${relativeStrengthRatio.toStringAsFixed(2)}x Thể trọng ($strengthTier).${realSmm != null && realSmm > 0 ? " Mỗi 1kg cơ bắp SMM hiện sinh ra ${neuromuscularEfficiency.toStringAsFixed(2)}kg lực 1RM." : ""}';
    }

    // Lời khuyên Huấn luyện viên (có xét vai trò bài tập & trần an toàn cơ thể)
    String coachAdvice;
    if (exceedsStructuralCeiling) {
      coachAdvice = 'Cảnh báo chấn thương: 1RM ước tính (${current1Rm.toStringAsFixed(1)}kg) đã vượt trần cấu trúc an toàn (${structuralCeiling1Rm.toStringAsFixed(1)}kg cho thể trạng ${assessment.body.profileSummaryVi}). Không tiếp tục ép tăng tạ (ego-lift), hãy giữ mức tạ làm việc ≤ ${assessment.injuryRiskCeilingKg.toStringAsFixed(1)}kg và ưu tiên chuẩn hóa kỹ thuật.';
    } else if (isIsolationOrCore) {
      coachAdvice = 'Bài cô lập/cơ phụ (${assessment.role.labelVi}): KHÔNG chạy đua 1RM hay ép tăng tạ tuyến tính. Ưu tiên mô hình Double Progression (${assessment.repRangeMin}–${assessment.repRangeMax} reps), Tempo 3-1-1-0 và bảo vệ gân/khớp.';
    } else if (inPeakSafeZone) {
      coachAdvice = 'Học viên đã đạt Vùng Sức mạnh Tối ưu an toàn theo thể trọng (trần set làm việc ≤ ${assessment.injuryRiskCeilingKg.toStringAsFixed(1)}kg). Duy trì chất lượng kỹ thuật, tăng mật độ Volume/Reps ở RPE @7.5–@8 thay vì cố phá đỉnh quá sức.';
    } else if (sessionPoints.length == 1) {
      coachAdvice = 'Mốc 1RM cơ sở ban đầu đã được thiết lập ở mức ${current1Rm.toStringAsFixed(1)}kg (trần tham chiếu ~${structuralCeiling1Rm.toStringAsFixed(0)}kg). Tiếp tục hoàn thành buổi tập tiếp theo để theo dõi Progressive Overload.';
    } else if (sessionGainKg > 0) {
      final double safeNextStep = math.min(
        attenuatedVelocity,
        math.max(0.5, structuralCeiling1Rm - current1Rm),
      );
      coachAdvice = 'Tiếp tục tăng tải lũy tiến (Progressive Overload): Tuần tiếp theo tăng +${safeNextStep.toStringAsFixed(1)}kg cho các set chính trong ngưỡng trần an toàn (RPE @8 - @8.5).';
    } else {
      coachAdvice = 'Mức 1RM đang có xu hướng đi ngang dưới ngưỡng tối ưu. Kiểm tra lại giấc ngủ, dinh dưỡng hoặc áp dụng tuần Deload (giảm 40% Volume, giữ nguyên mức tạ) nếu RPE cao kéo dài quá 2 tuần.';
    }

    return OneRmEvaluation(
      exerciseName: exerciseName,
      hasRealData: true,
      hasInBodyData: hasInBody,
      planned1Rm: null,
      current1Rm: current1Rm,
      previous1Rm: previous1Rm,
      baseline1Rm: baseline1Rm,
      sessionGainKg: sessionGainKg,
      sessionGainPct: sessionGainPct,
      weeklyVelocityKg: weeklyVelocityKg,
      totalGainPct: totalGainPct,
      projected3Month1Rm: projected3Month1Rm,
      projected3MonthGainKg: projected3MonthGainKg,
      relativeStrengthRatio: relativeStrengthRatio,
      strengthTier: strengthTier,
      neuromuscularEfficiency: neuromuscularEfficiency,
      bodyWeight: realWeight,
      muscleMassSMM: realSmm,
      progressionPaceStatus: paceStatus,
      paceColor: paceColor,
      inBodyCorrelationSummary: inBodySummary,
      coachRecommendation: coachAdvice,
      sessionHistory: sessionPoints,
      weeklyHistory: weeklyPoints,
      projected3MonthHistory: projected3MonthHistory,
    );
  }
}
