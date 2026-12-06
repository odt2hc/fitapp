import 'package:fitapp/core/constants/app_theme.dart';
import 'package:fitapp/core/utils/biomechanical_load_standards.dart';
import 'package:fitapp/core/utils/exercise_weight_advisor.dart';
import 'package:fitapp/models/biometrics.dart';
import 'package:fitapp/models/client.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_set.dart';
import 'package:fitapp/widgets/exercise_card_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Client _client({double weight = 70, String gender = 'Nam'}) {
  return Client(
    id: 'c_weight_1',
    ptId: 'pt1',
    fullName: 'Tuấn Weight',
    gender: gender,
    birthYear: 1995,
    height: 172,
    weight: weight,
    primaryGoal: 'Tăng sức mạnh',
    startDate: DateTime(2026, 10, 1),
    endDate: DateTime(2026, 12, 31),
  );
}

WorkoutSession _sess({
  required String id,
  required int week,
  required int num,
  required String exName,
  required String muscle,
  required List<(double kg, int reps, String rpe, bool done)> sets,
}) {
  return WorkoutSession(
    id: id,
    weekNumber: week,
    sessionNumber: num,
    dayOfWeek: 'T2',
    status: SessionStatus.completed,
    exercises: [
      WorkoutExercise(
        exerciseId: 'ex_$id',
        exerciseName: exName,
        primaryMuscle: muscle,
        sets: List.generate(
          sets.length,
          (i) => WorkoutSet(
            setNumber: i + 1,
            weightKg: sets[i].$1,
            reps: sets[i].$2,
            rpe: sets[i].$3,
            isCompleted: sets[i].$4,
          ),
        ),
      ),
    ],
  );
}

void main() {
  group('ExerciseWeightAdvisor Unit Tests', () {
    test('Learns recency-weighted habitual load and ignores light warm-up sets', () {
      final history = [
        _sess(
          id: 'w1',
          week: 1,
          num: 1,
          exName: 'HB ATG Squat',
          muscle: 'Chân',
          sets: [
            (20, 10, '@5', true), // warm-up
            (60, 8, '@8', true),
            (60, 8, '@8', true),
          ],
        ),
        _sess(
          id: 'w2',
          week: 2,
          num: 1,
          exName: 'High Bar Deep Squat',
          muscle: 'Chân',
          sets: [
            (30, 8, '@5', true), // warm-up (< 65% of 65)
            (65, 8, '@8', true),
            (65, 8, '@8', true),
            (65, 8, '@8.5', true),
          ],
        ),
      ];

      final profile = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: history,
        client: _client(),
      );

      expect(profile.hasHistory, isTrue);
      expect(profile.sessionsCount, 2);
      expect(profile.habitualWeightKg, 65.0);
      expect(profile.lastWeightKg, 65.0);
      expect(profile.typicalReps, 8);
      expect(profile.mode, WeightSuggestionMode.maintain);
      expect(profile.suggestedWeightKg, 65.0);
      expect(profile.quickPresetsKg, contains(65.0));
    });

    test('Autoregulates progression (+step when RPE <= 7.5) and deload (RPE 10)', () {
      final easyHistory = [
        _sess(
          id: 'w1',
          week: 1,
          num: 1,
          exName: 'Barbell Bench Press',
          muscle: 'Ngực',
          sets: [
            (60, 8, '@7', true),
            (60, 8, '@7', true),
            (60, 8, '@7', true),
          ],
        ),
      ];

      final prog = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'Barbell Bench Press',
        primaryMuscle: 'Ngực',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: easyHistory,
      );
      expect(prog.mode, WeightSuggestionMode.progression);
      expect(prog.suggestedWeightKg, 62.5);

      final maxRpeHistory = [
        _sess(
          id: 'w2',
          week: 2,
          num: 1,
          exName: 'Barbell Bench Press',
          muscle: 'Ngực',
          sets: [
            (70, 5, '@10', true),
          ],
        ),
      ];
      final deload = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'Barbell Bench Press',
        primaryMuscle: 'Ngực',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: maxRpeHistory,
      );
      expect(deload.mode, WeightSuggestionMode.deload);
      expect(deload.suggestedWeightKg, 67.5);
    });

    test('Estimates bodyweight-proportional starter weights cleanly when no history exists', () {
      final client = _client(weight: 70, gender: 'Nam');

      final squat = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: const [],
        client: client,
      );
      final rearDelt = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'Dumbbell Rear Delt Fly',
        primaryMuscle: 'Vai',
        equipment: 'Dumbbell',
        category: 'Isolation',
        historySessions: const [],
        client: client,
      );
      final plank = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'Plank with Swiss Ball',
        primaryMuscle: 'Bụng',
        equipment: 'Bodyweight',
        category: 'Core',
        historySessions: const [],
        client: client,
      );

      expect(squat.hasHistory, isFalse);
      expect(squat.mode, WeightSuggestionMode.estimated);
      expect(squat.suggestedWeightKg, greaterThan(rearDelt.suggestedWeightKg));
      expect(plank.suggestedWeightKg, 0.0);

      final initialSets = ExerciseWeightAdvisor.buildInitialSets(profile: squat);
      expect(initialSets.length, 3);
      expect(initialSets.first.weightKg, squat.suggestedWeightKg);
    });

    test('Calibrates squat/RDL load from body composition (lean SMM vs high-BF + injury) & enforces safe ceilings', () {
      final leanAthlete = Client(
        id: 'ath1',
        ptId: 'pt1',
        fullName: 'Lean Athlete',
        gender: 'Nam',
        birthYear: 1998,
        height: 178,
        weight: 85,
        cycleNumber: 3,
        primaryGoal: 'Tăng sức mạnh',
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 6, 1),
      );
      final leanBio = Biometrics(
        id: 'b_ath',
        date: DateTime(2026, 12, 1),
        weight: 85,
        bodyFatPct: 12,
        skeletalMuscleMass: 41,
        bmr: 1950,
        tdee: 3000,
      );

      final deconditionedSenior = Client(
        id: 'sen1',
        ptId: 'pt1',
        fullName: 'Deconditioned Back Caution',
        gender: 'Nam',
        birthYear: 1974, // 52 tuổi
        height: 170,
        weight: 85,
        cycleNumber: 1,
        notes: 'Tiền sử đau lưng nhẹ vùng thắt lưng',
        primaryGoal: 'Giảm mỡ',
        startDate: DateTime(2026, 1, 1),
        endDate: DateTime(2026, 6, 1),
      );
      final highBfBio = Biometrics(
        id: 'b_sen',
        date: DateTime(2026, 12, 1),
        weight: 85,
        bodyFatPct: 33,
        skeletalMuscleMass: 29,
        bmr: 1680,
        tdee: 2450,
      );

      final athRdl = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: 'Romanian Deadlift',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        client: leanAthlete,
        latestBiometrics: leanBio,
      );
      final senRdl = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: 'Romanian Deadlift',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        client: deconditionedSenior,
        latestBiometrics: highBfBio,
      );

      expect(athRdl.role, ExerciseOverloadRole.primaryCompound);
      expect(athRdl.starterWorkingKg, greaterThan(senRdl.starterWorkingKg + 15));
      expect(athRdl.injuryRiskCeilingKg, greaterThan(senRdl.injuryRiskCeilingKg + 40));

      // 1) Over-ceiling history -> injuryGuard reduces suggestedWeightKg below ceiling
      final unsafeSquatHistory = [
        _sess(
          id: 'over1',
          week: 1,
          num: 1,
          exName: 'High Bar Deep Squat',
          muscle: 'Chân',
          sets: [
            (senRdl.injuryRiskCeilingKg + 35, 6, '@9', true),
          ],
        ),
      ];
      final guarded = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: unsafeSquatHistory,
        client: deconditionedSenior,
        latestBiometrics: highBfBio,
      );
      expect(guarded.mode, WeightSuggestionMode.injuryGuard);
      expect(guarded.exceedsSafeCeiling, isTrue);
      expect(guarded.suggestedWeightKg, lessThanOrEqualTo(guarded.safeMaxWeightKg));
      expect(guarded.quickPresetsKg.every((w) => w <= guarded.safeMaxWeightKg), isTrue);

      // 2) Optimal ceiling zone -> holds weight and progresses reps instead of chasing +kg
      final standardClient = _client(weight: 70, gender: 'Nam');
      final optSquat = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        client: standardClient,
      );
      final optimalHistory = [
        _sess(
          id: 'opt1',
          week: 1,
          num: 1,
          exName: 'High Bar Deep Squat',
          muscle: 'Chân',
          sets: [
            (optSquat.optimalWorkingMaxKg, 6, '@8', true),
          ],
        ),
      ];
      final optProfile = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: optimalHistory,
        client: standardClient,
      );
      expect(optProfile.mode, WeightSuggestionMode.optimalCeiling);
      expect(optProfile.suggestedWeightKg, optSquat.optimalWorkingMaxKg);
      expect(optProfile.suggestedReps, 7);

      // 3) Isolation accessory -> holds weight and progresses reps when below ceiling rep cap
      final isoHistory = [
        _sess(
          id: 'iso1',
          week: 1,
          num: 1,
          exName: 'Dumbbell Lateral Raise',
          muscle: 'Vai',
          sets: [
            (8, 12, '@7', true),
          ],
        ),
      ];
      final isoProfile = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'Dumbbell Lateral Raise',
        primaryMuscle: 'Vai',
        equipment: 'Dumbbell',
        category: 'Isolation',
        historySessions: isoHistory,
        client: standardClient,
      );
      expect(isoProfile.overloadRole, ExerciseOverloadRole.isolationAccessory);
      expect(isoProfile.mode, WeightSuggestionMode.maintain);
      expect(isoProfile.suggestedWeightKg, 8.0);
      expect(isoProfile.suggestedReps, 13);
    });

    test('Allometrically adjusts & regulates recommended weights from weight change history', () {
      // Case A: Client lost significant weight (82kg -> 71kg rapidly over 4 weeks)
      final cutClient = _client(weight: 71, gender: 'Nam');
      final bio82 = Biometrics(
        id: 'bw_82',
        date: DateTime(2026, 11, 1),
        weight: 82.0,
        bodyFatPct: 22.0,
        skeletalMuscleMass: 33.5,
        bmr: 1760,
        tdee: 2700,
      );
      final bio71 = Biometrics(
        id: 'bw_71',
        date: DateTime(2026, 12, 1),
        weight: 71.0,
        bmr: 1640,
        tdee: 2540,
      );

      final squatAt82 = WorkoutSession(
        id: 's_at_82',
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        startTime: DateTime(2026, 11, 2),
        exercises: [
          WorkoutExercise(
            exerciseId: 'sq1',
            exerciseName: 'High Bar Deep Squat',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(
                setNumber: 1,
                weightKg: 90.0,
                reps: 8,
                rpe: '@7.5',
                isCompleted: true,
              ),
            ],
          ),
        ],
      );

      final cutProfile = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: [squatAt82],
        client: cutClient,
        biometricsHistory: [bio71, bio82],
      );
      // With 82 -> 71kg rapid drop (-11kg, -2.5kg/wk): allometric scales down (< 90kg) & progression is restrained
      expect(cutProfile.currentBodyWeightKg, 71.0);
      expect(cutProfile.weightDeltaSinceLastSessionKg, -11.0);
      expect(cutProfile.suggestedWeightKg, lessThan(90.0));

      // Case B: Client gained lean weight (60kg -> 67kg) after initial InBody scan
      final gainClient = _client(weight: 67, gender: 'Nam');
      final bio60 = Biometrics(
        id: 'bw_60',
        date: DateTime(2026, 10, 15),
        weight: 60.0,
        bodyFatPct: 14.0,
        skeletalMuscleMass: 27.5,
        bmr: 1520,
        tdee: 2350,
      );
      final bio67 = Biometrics(
        id: 'bw_67',
        date: DateTime(2026, 12, 1),
        weight: 67.0,
        bmr: 1620,
        tdee: 2510,
      );

      final squatAt60 = WorkoutSession(
        id: 's_at_60',
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        startTime: DateTime(2026, 10, 16),
        exercises: [
          WorkoutExercise(
            exerciseId: 'sq2',
            exerciseName: 'High Bar Deep Squat',
            primaryMuscle: 'Chân',
            sets: [
              WorkoutSet(
                setNumber: 1,
                weightKg: 60.0,
                reps: 8,
                rpe: '@8',
                isCompleted: true,
              ),
            ],
          ),
        ],
      );

      final gainProfile = ExerciseWeightAdvisor.suggestForExercise(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        equipment: 'Barbell',
        category: 'Compound',
        historySessions: [squatAt60],
        client: gainClient,
        biometricsHistory: [bio67, bio60],
      );
      expect(gainProfile.currentBodyWeightKg, 67.0);
      expect(gainProfile.weightDeltaSinceLastSessionKg, 7.0);
      expect(gainProfile.suggestedWeightKg, greaterThan(60.0));
    });
  });

  group('ExerciseCardWidget Smart Weight UI Tests (360x800)', () {
    testWidgets('Renders habitual & suggested weight bar overflow-free and triggers callback on chip tap', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      double? appliedKg;
      const profile = ExerciseWeightProfile(
        canonicalKey: 'high_bar_deep_squat',
        hasHistory: true,
        habitualWeightKg: 60.0,
        lastWeightKg: 60.0,
        lastReps: 8,
        lastRpe: '@7',
        typicalReps: 8,
        typicalSetCount: 3,
        bestWeightKg: 65.0,
        bestE1RmKg: 82.0,
        suggestedWeightKg: 62.5,
        suggestedReps: 8,
        mode: WeightSuggestionMode.progression,
        reasonLabel: 'Buổi trước nhẹ (@7 • 60kg×8) → gợi ý tăng +2.5kg',
        quickPresetsKg: [60.0, 62.5, 65.0],
        loggedSetsCount: 6,
        sessionsCount: 2,
      );

      final ex = WorkoutExercise(
        exerciseId: 'sq',
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        sets: [
          WorkoutSet(
            setNumber: 1,
            weightKg: 60,
            reps: 8,
            rpe: '@8',
            previousWeight: 60,
            previousReps: 8,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: ExerciseCardWidget(
                exercise: ex,
                weightProfile: profile,
                onApplySuggestedWeight: (kg) => appliedKg = kg,
                onAddSet: () {},
                onRemoveSet: (_) {},
                onToggleComplete: (_, __) {},
                onRemoveExercise: () {},
                onAdjustWeight: (_, __) {},
                onAdjustReps: (_, __) {},
                onSelectRpe: (_, __) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Quen: 60kg'), findsOneWidget);
      expect(find.text('62.5kg ★'), findsOneWidget);

      await tester.tap(find.text('62.5kg ★'));
      await tester.pump();

      expect(appliedKg, 62.5);
    });

    testWidgets('Displays injuryGuard & over-ceiling red warning overflow-free at 360x800', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const guardedProfile = ExerciseWeightProfile(
        canonicalKey: 'high_bar_deep_squat',
        hasHistory: true,
        habitualWeightKg: 145.0,
        lastWeightKg: 145.0,
        lastReps: 5,
        lastRpe: '@9.5',
        typicalReps: 6,
        typicalSetCount: 3,
        bestWeightKg: 145.0,
        bestE1RmKg: 170.0,
        suggestedWeightKg: 105.0,
        suggestedReps: 6,
        mode: WeightSuggestionMode.injuryGuard,
        reasonLabel: '⚠️ Buổi trước (145kg) vượt trần an toàn cơ thể (122.5kg) → hạ về 105 kg phòng chấn thương',
        quickPresetsKg: [102.5, 105.0, 122.5],
        loggedSetsCount: 6,
        sessionsCount: 2,
        overloadRole: ExerciseOverloadRole.primaryCompound,
        safeMaxWeightKg: 122.5,
        optimalMaxWeightKg: 105.0,
        relativeBwRatio: 2.07,
        exceedsSafeCeiling: true,
      );

      final ex = WorkoutExercise(
        exerciseId: 'sq_over',
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        sets: [
          WorkoutSet(
            setNumber: 1,
            weightKg: 145,
            reps: 5,
            rpe: '@9',
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: ExerciseCardWidget(
                exercise: ex,
                weightProfile: guardedProfile,
                onApplySuggestedWeight: (_) {},
                onAddSet: () {},
                onRemoveSet: (_) {},
                onToggleComplete: (_, __) {},
                onRemoveExercise: () {},
                onAdjustWeight: (_, __) {},
                onAdjustReps: (_, __) {},
                onSelectRpe: (_, __) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Cảnh báo vượt trần'), findsOneWidget);
      expect(find.text('Trần ≤ 122.5kg'), findsOneWidget);
    });
  });
}
