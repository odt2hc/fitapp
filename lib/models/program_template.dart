import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import 'workout_session.dart';
import 'workout_exercise.dart';
import 'workout_set.dart';

/// Mô hình thông tin Giáo án mẫu trong Kho giáo án
class ProgramTemplate {
  final String id;
  final String title;
  final String durationLabel; // "1 Tháng", "3 Tháng", "6 Tháng", "12 Tháng"
  final String durationFilter; // '1m', '3m', '6m', '12m'
  final int totalWeeks; // 4, 12, 24, 48
  final int sessionsPerWeek; // 3, 4, 5, 6
  final String badge;
  final String targetGoal;
  final String periodizationSummary;
  final String description;
  final Color color;
  final IconData icon;
  final List<WorkoutSession> Function(DateTime Function(int week, String day)) sessionGenerator;

  const ProgramTemplate({
    required this.id,
    required this.title,
    required this.durationLabel,
    required this.durationFilter,
    required this.totalWeeks,
    required this.sessionsPerWeek,
    required this.badge,
    required this.targetGoal,
    required this.periodizationSummary,
    required this.description,
    required this.color,
    required this.icon,
    required this.sessionGenerator,
  });
}

/// Kho Giáo Án Mẫu chuẩn hoá theo chu kỳ 1 tháng, 3 tháng, 6 tháng và 12 tháng
class ProgramTemplateLibrary {
  static final List<ProgramTemplate> allTemplates = [
    // ==========================================
    // 1. CHU KỲ 1 THÁNG (4 TUẦN - KHỞI ĐỘNG & THÍCH NGHI)
    // ==========================================
    ProgramTemplate(
      id: '1m_full_body',
      title: '1 Tháng: Khởi Động & Chuẩn Hoá Kỹ Thuật',
      durationLabel: '1 Tháng',
      durationFilter: '1m',
      totalWeeks: 4,
      sessionsPerWeek: 3,
      badge: '1 THÁNG (4 TUẦN) • Người mới',
      targetGoal: 'Khảo sát thể lực & Chuẩn hoá form 3 bài lớn',
      periodizationSummary: 'Pha Thích Nghi: T1 Chuẩn hoá kỹ thuật RPE @7 -> T2 Tối ưu kết nối thần kinh cơ -> T3 Thử tải RPE @8 -> T4 Đánh giá thể lực sau 30 ngày.',
      description: 'T2: Chân & Ngực • T4: Lưng & Vai • T6: Toàn thân & Bụng. Khung Full Body 3 bài Compound nền tảng Squat / Bench / RDL.',
      color: AppColors.accentPrimary,
      icon: Icons.fitness_center,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_1m_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 8, rpe: '@7'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 3, weightKg: 55, reps: 8, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 40, reps: 8, rpe: '@7'),
                WorkoutSet(setNumber: 2, weightKg: 45, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 3, weightKg: 45, reps: 8, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              orderIndex: 3,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 45, reps: 10, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 50, reps: 10, rpe: '@8'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_1m_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T4'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 40, reps: 10, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 45, reps: 10, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_z_press',
              exerciseName: 'Barbell Z-Press',
              primaryMuscle: 'Vai',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 25, reps: 8, rpe: '@7'),
                WorkoutSet(setNumber: 2, weightKg: 30, reps: 8, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'leg_extension',
              exerciseName: 'Leg Extension',
              primaryMuscle: 'Chân',
              orderIndex: 3,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 30, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 35, reps: 10, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_1m_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T6',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T6'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 70, reps: 5, rpe: '@7'),
                WorkoutSet(setNumber: 2, weightKg: 80, reps: 5, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'db_incline_bp',
              exerciseName: 'Incline Dumbbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 18, reps: 10, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 20, reps: 8, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'hanging_leg_raise',
              exerciseName: 'Hanging Leg Raise',
              primaryMuscle: 'Bụng',
              orderIndex: 3,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 0, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 0, reps: 12, rpe: '@8.5'),
              ],
            ),
          ],
        ),
      ],
    ),

    ProgramTemplate(
      id: '1m_metabolic_burn',
      title: '1 Tháng: Giảm Mỡ Cấp Tốc (30 Ngày Metabolic Burn)',
      durationLabel: '1 Tháng',
      durationFilter: '1m',
      totalWeeks: 4,
      sessionsPerWeek: 4,
      badge: '1 THÁNG (4 TUẦN) • Đốt mỡ nhanh',
      targetGoal: 'Tối ưu tiêu hao Calo & Kích hoạt EPOC',
      periodizationSummary: 'Pha Đốt Mỡ Cấp Tốc: 4 buổi/tuần, dải 10-12 reps, nghỉ ngắn 60s kích thích nhịp tim và trao đổi chất mạnh mẽ trong 30 ngày.',
      description: 'T2: Upper Metabolic • T3: Lower Burn • T5: Full Body Conditioning • T6: Core & Cardio Core.',
      color: const Color(0xFFFF5722),
      icon: Icons.local_fire_department,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_1mb_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 45, reps: 10, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 50, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 3, weightKg: 50, reps: 10, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 40, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 45, reps: 10, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_1mb_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T3',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T3'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 55, reps: 10, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 60, reps: 10, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 45, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 50, reps: 10, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_1mb_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T5',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T5'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'db_incline_bp',
              exerciseName: 'Incline Dumbbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 18, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 20, reps: 10, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'leg_extension',
              exerciseName: 'Leg Extension',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 35, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 40, reps: 12, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_1mb_s4_${DateTime.now().millisecondsSinceEpoch + 3}',
          weekNumber: 1,
          sessionNumber: 4,
          dayOfWeek: 'T6',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T6'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 70, reps: 6, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 80, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'hanging_leg_raise',
              exerciseName: 'Hanging Leg Raise',
              primaryMuscle: 'Bụng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 0, reps: 15, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 0, reps: 12, rpe: '@9'),
              ],
            ),
          ],
        ),
      ],
    ),

    // ==========================================
    // 2. CHU KỲ 3 THÁNG (12 TUẦN - TIÊU CHUẨN PT & TĂNG SỨC MẠNH)
    // ==========================================
    ProgramTemplate(
      id: '3m_strength_phase3',
      title: '3 Tháng: Hypertrophy & Progressive Strength',
      durationLabel: '3 Tháng',
      durationFilter: '3m',
      totalWeeks: 12,
      sessionsPerWeek: 3,
      badge: '3 THÁNG (12 TUẦN) • Chuẩn PT Đề Xuất ⭐',
      targetGoal: 'Tăng cơ tối đa & Bứt phá 1RM bền vững',
      periodizationSummary: '3 Mesocycles: T1-T4 Phì đại cơ bắp (Hypertrophy) -> T5-T8 Tăng tải luỹ tiến (Overload) -> T9-T12 Đạt đỉnh 1RM & Test sức mạnh.',
      description: 'T2: High Bar Deep Squat & Barbell Bench Press • T4: Lat Pulldown & Barbell Z-Press • T6: Conventional Deadlift & Incline Dumbbell Bench Press. Cân đối toàn thân chuẩn thi đấu.',
      color: AppColors.accentPrimary,
      icon: Icons.star,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_3ms_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, rpe: '@7'),
                WorkoutSet(setNumber: 2, weightKg: 65, reps: 6, rpe: '@8'),
                WorkoutSet(setNumber: 3, weightKg: 65, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 6, rpe: '@8'),
                WorkoutSet(setNumber: 3, weightKg: 55, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              supersetGroup: 'SS1',
              orderIndex: 3,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_3ms_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T4'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 45, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 50, reps: 8, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_z_press',
              exerciseName: 'Barbell Z-Press',
              primaryMuscle: 'Vai',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 30, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 35, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'leg_extension',
              exerciseName: 'Leg Extension',
              primaryMuscle: 'Chân',
              orderIndex: 3,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 35, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 40, reps: 10, rpe: '@9'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_3ms_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T6',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T6'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 80, reps: 5, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 90, reps: 5, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'db_incline_bp',
              exerciseName: 'Incline Dumbbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 20, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 22, reps: 8, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'hanging_leg_raise',
              exerciseName: 'Hanging Leg Raise',
              primaryMuscle: 'Bụng',
              orderIndex: 3,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 0, reps: 15, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 0, reps: 12, rpe: '@9'),
              ],
            ),
          ],
        ),
      ],
    ),

    ProgramTemplate(
      id: '3m_upper_lower',
      title: '3 Tháng: Upper / Lower Tăng Cơ Toàn Diện',
      durationLabel: '3 Tháng',
      durationFilter: '3m',
      totalWeeks: 12,
      sessionsPerWeek: 4,
      badge: '3 THÁNG (12 TUẦN) • Tăng cơ 2x/tuần',
      targetGoal: 'Tối ưu tần suất kích thích cơ 2 lần/tuần',
      periodizationSummary: 'Kích thích cơ 2x/tuần. Phân bổ Volume đều giữa thân trên và thân dưới, hạn chế quá tải CNS, phù hợp tăng khối lượng nạc.',
      description: 'T2: Upper A • T3: Lower A • T5: Upper B • T6: Lower B. Cân bằng ngực, lưng, vai, đùi trước, đùi sau.',
      color: AppColors.accentSecondary,
      icon: Icons.repeat,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_3mul_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 65, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_3mul_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T3',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T3'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 70, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 75, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 55, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 60, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_3mul_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T5',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T5'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'db_incline_bp',
              exerciseName: 'Incline Dumbbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 22, reps: 8, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 24, reps: 8, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_z_press',
              exerciseName: 'Barbell Z-Press',
              primaryMuscle: 'Vai',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 35, reps: 8, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 35, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_3mul_s4_${DateTime.now().millisecondsSinceEpoch + 3}',
          weekNumber: 1,
          sessionNumber: 4,
          dayOfWeek: 'T6',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T6'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 85, reps: 5, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 95, reps: 5, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'leg_extension',
              exerciseName: 'Leg Extension',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 40, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 45, reps: 10, rpe: '@9'),
              ],
            ),
          ],
        ),
      ],
    ),

    ProgramTemplate(
      id: '3m_ppl',
      title: '3 Tháng: Push / Pull / Legs (PPL Tăng Cơ Tối Đa)',
      durationLabel: '3 Tháng',
      durationFilter: '3m',
      totalWeeks: 12,
      sessionsPerWeek: 6,
      badge: '3 THÁNG (12 TUẦN) • Nâng cao PPL',
      targetGoal: 'Phân lập nhóm cơ sâu & Thể hình đỉnh cao',
      periodizationSummary: '2 chu kỳ PPL mỗi tuần (6 buổi). Phân lập tối đa từng nhóm cơ: Đẩy (Ngực/Vai/Tay sau), Kéo (Lưng/Tay trước), Chân & Bụng.',
      description: 'T2/T5: Đẩy (Push) • T3/T6: Kéo (Pull) • T4/T7: Thân dưới (Legs). Tối ưu hóa phì đại cơ bắp.',
      color: const Color(0xFFFF9100),
      icon: Icons.flash_on,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_3mppl_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 65, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_z_press',
              exerciseName: 'Barbell Z-Press',
              primaryMuscle: 'Vai',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 30, reps: 8, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 35, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_3mppl_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T3',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T3'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 85, reps: 5, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 95, reps: 5, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_3mppl_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T4'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 70, reps: 8, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 75, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 55, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 60, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
      ],
    ),

    // ==========================================
    // 3. CHU KỲ 6 THÁNG (24 TUẦN - TÁI CẤU TRÚC HÌNH THỂ TOÀN DIỆN)
    // ==========================================
    ProgramTemplate(
      id: '6m_body_recomp',
      title: '6 Tháng: Body Recomposition Master',
      durationLabel: '6 Tháng',
      durationFilter: '6m',
      totalWeeks: 24,
      sessionsPerWeek: 4,
      badge: '6 THÁNG (24 TUẦN) • Tái tạo hình thể',
      targetGoal: 'Tăng cơ nạc đồng thời siết mỡ sâu nửa năm',
      periodizationSummary: '2 Macrocycles lớn: Phase 1 (T1-T12 Xây dựng khối cơ nạc Lean Bulk) -> Phase 2 (T13-T24 Siết nét giảm mỡ sâu Deep Cut giữ cơ).',
      description: '4 buổi/tuần luân phiên Upper/Lower kết hợp bổ trợ Cardio Zone 2. Cam kết chuyển hoá vóc dáng rõ nét trên InBody.',
      color: const Color(0xFF10B981),
      icon: Icons.change_circle,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_6mbr_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 65, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_6mbr_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T3',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T3'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 70, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 75, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 55, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 60, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_6mbr_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T5',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T5'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'db_incline_bp',
              exerciseName: 'Incline Dumbbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 20, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 22, reps: 8, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_z_press',
              exerciseName: 'Barbell Z-Press',
              primaryMuscle: 'Vai',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 30, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 35, reps: 6, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_6mbr_s4_${DateTime.now().millisecondsSinceEpoch + 3}',
          weekNumber: 1,
          sessionNumber: 4,
          dayOfWeek: 'T6',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T6'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 85, reps: 5, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 95, reps: 5, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'hanging_leg_raise',
              exerciseName: 'Hanging Leg Raise',
              primaryMuscle: 'Bụng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 0, reps: 15, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 0, reps: 12, rpe: '@9'),
              ],
            ),
          ],
        ),
      ],
    ),

    ProgramTemplate(
      id: '6m_powerbuilding',
      title: '6 Tháng: Powerbuilding Pro (Sức Mạnh & Khối Cơ)',
      durationLabel: '6 Tháng',
      durationFilter: '6m',
      totalWeeks: 24,
      sessionsPerWeek: 5,
      badge: '6 THÁNG (24 TUẦN) • Sức mạnh & Thể hình',
      targetGoal: '1RM > 1.75x Thể trọng & Cơ bắp vạm vỡ',
      periodizationSummary: 'Kết hợp Powerlifting (S/B/D) dải 3-5 reps tăng sức mạnh thần kinh và Bodybuilding dải 8-12 reps tạo hình khối cơ bắp sắc nét.',
      description: 'T2: Heavy Squat • T3: Heavy Bench • T4: Heavy Deadlift • T5: Hypertrophy Upper • T6: Hypertrophy Lower.',
      color: const Color(0xFFE040FB),
      icon: Icons.military_tech,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_6mpb_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 75, reps: 5, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 80, reps: 5, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'leg_extension',
              exerciseName: 'Leg Extension',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 40, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 45, reps: 10, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_6mpb_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T3',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T3'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 65, reps: 5, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 70, reps: 5, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'db_incline_bp',
              exerciseName: 'Incline Dumbbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 22, reps: 8, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 24, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_6mpb_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T4'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 95, reps: 5, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 105, reps: 3, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 55, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 60, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
      ],
    ),

    // ==========================================
    // 4. CHU KỲ 12 THÁNG (48 TUẦN / 1 NĂM - KẾ HOẠCH NĂM VIP)
    // ==========================================
    ProgramTemplate(
      id: '12m_annual_athlete',
      title: '12 Tháng: Annual Athlete Periodization (Kế Hoạch Năm VIP)',
      durationLabel: '12 Tháng',
      durationFilter: '12m',
      totalWeeks: 48,
      sessionsPerWeek: 4,
      badge: '12 THÁNG (48 TUẦN) • Masterplan VIP 👑',
      targetGoal: 'Lộ trình 4 Quý đỉnh cao dành cho khách hàng VIP',
      periodizationSummary: 'Q1 (T1-T12) Nền tảng khớp & Thể lực -> Q2 (T13-T24) Tăng cơ cực đại -> Q3 (T25-T36) Sức mạnh tối đa -> Q4 (T37-T48) Đạt đỉnh 1RM & Test sức mạnh cuối năm.',
      description: 'Giáo án trọn năm Block Periodization hiện đại: Đảm bảo tiến độ bền vững, không chấn thương, nâng tầm thể chất toàn diện.',
      color: const Color(0xFFFFD700),
      icon: Icons.emoji_events,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_12m_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 65, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 70, reps: 6, rpe: '@8'),
                WorkoutSet(setNumber: 3, weightKg: 75, reps: 6, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 55, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 60, reps: 6, rpe: '@8'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_12m_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T4'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_z_press',
              exerciseName: 'Barbell Z-Press',
              primaryMuscle: 'Vai',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 30, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 35, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_12m_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T6',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T6'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 85, reps: 5, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 95, reps: 5, rpe: '@8.5'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 55, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 60, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
      ],
    ),

    ProgramTemplate(
      id: '12m_sustainable_life',
      title: '12 Tháng: Biến Đổi Hình Thể & Lối Sống 365 Ngày',
      durationLabel: '12 Tháng',
      durationFilter: '12m',
      totalWeeks: 48,
      sessionsPerWeek: 3,
      badge: '12 THÁNG (48 TUẦN) • Lối sống Bền vững 🌿',
      targetGoal: 'Phong độ đỉnh cao, thể lực dẻo dai & Kháng thoái hoá',
      periodizationSummary: 'Lộ trình cả năm duy trì phong độ, gia tăng mật độ xương, bảo vệ khớp cột sống và tối ưu năng lượng làm việc suốt 365 ngày.',
      description: 'T2: Trục Sức Mạnh • T4: Thể Lực & Dẻo Dai • T6: Chuyển Động Chức Năng & Core. Phù hợp đồng hành bền bỉ không gây kiệt sức.',
      color: const Color(0xFF00E676),
      icon: Icons.spa,
      sessionGenerator: (getDate) => [
        WorkoutSession(
          id: 'session_12ms_s1_${DateTime.now().millisecondsSinceEpoch}',
          weekNumber: 1,
          sessionNumber: 1,
          dayOfWeek: 'T2',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T2'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'hb_atg_squat',
              exerciseName: 'High Bar Deep Squat',
              primaryMuscle: 'Chân',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 60, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 65, reps: 8, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'bb_bench_press',
              exerciseName: 'Barbell Bench Press',
              primaryMuscle: 'Ngực',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 8, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@8'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_12ms_s2_${DateTime.now().millisecondsSinceEpoch + 1}',
          weekNumber: 1,
          sessionNumber: 2,
          dayOfWeek: 'T4',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T4'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'lat_pulldown',
              exerciseName: 'Lat Pulldown',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 45, reps: 10, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 50, reps: 10, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'rdl',
              exerciseName: 'Romanian Deadlift',
              primaryMuscle: 'Chân',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 50, reps: 10, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 55, reps: 8, rpe: '@8.5'),
              ],
            ),
          ],
        ),
        WorkoutSession(
          id: 'session_12ms_s3_${DateTime.now().millisecondsSinceEpoch + 2}',
          weekNumber: 1,
          sessionNumber: 3,
          dayOfWeek: 'T6',
          status: SessionStatus.pending,
          startTime: getDate(1, 'T6'),
          exercises: [
            WorkoutExercise(
              exerciseId: 'deadlift',
              exerciseName: 'Conventional Deadlift',
              primaryMuscle: 'Lưng',
              orderIndex: 1,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 80, reps: 5, rpe: '@7.5'),
                WorkoutSet(setNumber: 2, weightKg: 85, reps: 5, rpe: '@8'),
              ],
            ),
            WorkoutExercise(
              exerciseId: 'hanging_leg_raise',
              exerciseName: 'Hanging Leg Raise',
              primaryMuscle: 'Bụng',
              orderIndex: 2,
              sets: [
                WorkoutSet(setNumber: 1, weightKg: 0, reps: 12, rpe: '@8'),
                WorkoutSet(setNumber: 2, weightKg: 0, reps: 12, rpe: '@8.5'),
              ],
            ),
          ],
        ),
      ],
    ),
  ];
}
