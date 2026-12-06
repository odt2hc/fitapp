import 'package:fitapp/core/constants/app_version.dart';
import 'package:fitapp/core/utils/biomechanical_load_standards.dart';
import 'package:fitapp/core/utils/fitness_calculators.dart';
import 'package:fitapp/core/utils/training_intelligence_analyzer.dart';
import 'package:fitapp/models/biometrics.dart';
import 'package:fitapp/models/client.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_set.dart';
import 'package:fitapp/widgets/about_app_modal.dart';
import 'package:fitapp/widgets/training_intelligence_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Client _makeClient({String goal = 'Tăng cơ sạch'}) {
  return Client(
    id: 'c1',
    ptId: 'pt1',
    fullName: 'Tuấn Test',
    gender: 'Nam',
    birthYear: 1995,
    height: 172,
    weight: 70,
    primaryGoal: goal,
    startDate: DateTime(2026, 1, 1),
    endDate: DateTime(2026, 4, 1),
  );
}

Biometrics _makeBio({
  required String id,
  required double weight,
  double? smm,
  double? bodyFat,
  int? score,
  double tdee = 2400,
}) {
  return Biometrics(
    id: id,
    date: DateTime(2026, 2, 1),
    weight: weight,
    skeletalMuscleMass: smm,
    bodyFatPct: bodyFat,
    inBodyScore: score,
    bmr: 1550,
    tdee: tdee,
  );
}

WorkoutSession _makeSession({
  required String id,
  required int week,
  required int sessionNum,
  required List<WorkoutExercise> exercises,
  SessionStatus status = SessionStatus.completed,
  String coachNotes = '',
}) {
  return WorkoutSession(
    id: id,
    weekNumber: week,
    sessionNumber: sessionNum,
    dayOfWeek: 'T2',
    status: status,
    coachNotes: coachNotes,
    exercises: exercises,
  );
}

WorkoutExercise _makeExercise({
  required String name,
  required String muscle,
  required List<WorkoutSet> sets,
}) {
  return WorkoutExercise(
    exerciseId: name.toLowerCase().replaceAll(' ', '_'),
    exerciseName: name,
    primaryMuscle: muscle,
    sets: sets,
  );
}

WorkoutSet _makeSet({
  int setNum = 1,
  required double weight,
  required int reps,
  String rpe = '@8',
  bool done = true,
}) {
  return WorkoutSet(
    setNumber: setNum,
    weightKg: weight,
    reps: reps,
    rpe: rpe,
    isCompleted: done,
  );
}

void main() {
  group('TrainingIntelligenceAnalyzer', () {
    test('handles empty sessions safely without NaN or division by zero', () {
      final report = TrainingIntelligenceAnalyzer.evaluate(sessions: []);

      expect(report.hasTrainingData, isFalse);
      expect(report.activeWeeksCount, 0);
      expect(report.overload.trackedExercises, isEmpty);
      expect(report.overload.overloadScorePct, 0.0);
      expect(report.compensation.balanceScore, 100);
      expect(report.fatigue.acwr, 1.0);
      expect(report.fatigue.deloadRecommended, isFalse);
    });

    test('Progressive Overload detects progression, plateau and high-RPE autoregulation', () {
      final sessions = [
        _makeSession(
          id: 'w1s1',
          week: 1,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: [
                _makeSet(setNum: 1, weight: 80, reps: 8, rpe: '@8'),
                _makeSet(setNum: 2, weight: 80, reps: 8, rpe: '@8'),
              ],
            ),
            _makeExercise(
              name: 'Lateral Raise',
              muscle: 'Vai',
              sets: [
                _makeSet(setNum: 1, weight: 10, reps: 12, rpe: '@8'),
              ],
            ),
            _makeExercise(
              name: 'Barbell Row',
              muscle: 'Lưng',
              sets: [
                _makeSet(setNum: 1, weight: 70, reps: 8, rpe: '@10'),
              ],
            ),
            _makeExercise(
              name: 'Romanian Deadlift',
              muscle: 'Chân',
              sets: [
                _makeSet(setNum: 1, weight: 55, reps: 8, rpe: '@7.5'),
              ],
            ),
          ],
        ),
        _makeSession(
          id: 'w2s1',
          week: 2,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: [
                _makeSet(setNum: 1, weight: 82.5, reps: 8, rpe: '@8'),
                _makeSet(setNum: 2, weight: 82.5, reps: 8, rpe: '@8'),
              ],
            ),
            _makeExercise(
              name: 'Lateral Raise',
              muscle: 'Vai',
              sets: [
                _makeSet(setNum: 1, weight: 10, reps: 12, rpe: '@8'),
              ],
            ),
            _makeExercise(
              name: 'Barbell Row',
              muscle: 'Lưng',
              sets: [
                _makeSet(setNum: 1, weight: 70, reps: 8, rpe: '@10'),
              ],
            ),
            _makeExercise(
              name: 'Romanian Deadlift',
              muscle: 'Chân',
              sets: [
                _makeSet(setNum: 1, weight: 55, reps: 8, rpe: '@7.5'),
              ],
            ),
          ],
        ),
        _makeSession(
          id: 'w3s1',
          week: 3,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: [
                _makeSet(setNum: 1, weight: 85, reps: 8, rpe: '@8'),
              ],
            ),
            _makeExercise(
              name: 'Lateral Raise',
              muscle: 'Vai',
              sets: [
                _makeSet(setNum: 1, weight: 10, reps: 12, rpe: '@8'),
              ],
            ),
            _makeExercise(
              name: 'Barbell Row',
              muscle: 'Lưng',
              sets: [
                _makeSet(setNum: 1, weight: 72.5, reps: 8, rpe: '@9.5'),
              ],
            ),
            _makeExercise(
              name: 'Romanian Deadlift',
              muscle: 'Chân',
              sets: [
                _makeSet(setNum: 1, weight: 55, reps: 8, rpe: '@7.5'),
              ],
            ),
          ],
        ),
      ];

      final report = TrainingIntelligenceAnalyzer.evaluate(sessions: sessions);
      expect(report.hasTrainingData, isTrue);

      final bench = report.overload.trackedExercises
          .firstWhere((e) => e.exerciseName == 'Barbell Bench Press');
      expect(bench.status, OverloadStatus.progressing);
      expect(bench.e1RmDeltaPct, greaterThan(0));
      expect(bench.nextTargetLabel, '+2.5 kg');

      // Isolation steady load must NOT be penalized as plateau!
      final lateral = report.overload.trackedExercises
          .firstWhere((e) => e.exerciseName == 'Lateral Raise');
      expect(lateral.role, ExerciseOverloadRole.isolationAccessory);
      expect(lateral.status, OverloadStatus.maintaining);

      // Compound below optimal ceiling flat for 3 weeks IS flagged plateau!
      final rdl = report.overload.trackedExercises
          .firstWhere((e) => e.exerciseName == 'Romanian Deadlift');
      expect(rdl.role, ExerciseOverloadRole.primaryCompound);
      expect(rdl.status, OverloadStatus.plateau);

      final row = report.overload.trackedExercises
          .firstWhere((e) => e.exerciseName == 'Barbell Row');
      expect(row.nextTargetLabel, 'Giữ tạ • Siết form');
    });

    test('Body-anchored Overload detects optimalCeiling, overloadedRisk alerts & caps 1RM projection', () {
      final client = _makeClient(); // 70kg Nam
      final bio = _makeBio(id: 'b_cap', weight: 70, smm: 31, bodyFat: 16);
      final squatStandards = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        client: client,
        latestBiometrics: bio,
      );
      final benchStandards = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: 'Barbell Bench Press',
        primaryMuscle: 'Ngực',
        client: client,
        latestBiometrics: bio,
      );

      final sessions = [
        _makeSession(
          id: 'c1',
          week: 1,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'High Bar Deep Squat',
              muscle: 'Chân',
              sets: [_makeSet(weight: squatStandards.optimalWorkingMaxKg, reps: 6, rpe: '@8')],
            ),
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: [_makeSet(weight: benchStandards.injuryRiskCeilingKg + 20, reps: 5, rpe: '@9')],
            ),
          ],
        ),
        _makeSession(
          id: 'c2',
          week: 2,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'High Bar Deep Squat',
              muscle: 'Chân',
              sets: [_makeSet(weight: squatStandards.optimalWorkingMaxKg, reps: 6, rpe: '@8')],
            ),
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: [_makeSet(weight: benchStandards.injuryRiskCeilingKg + 20, reps: 5, rpe: '@9.5')],
            ),
          ],
        ),
      ];

      final report = TrainingIntelligenceAnalyzer.evaluate(
        sessions: sessions,
        client: client,
        latestBiometrics: bio,
      );

      expect(report.overload.optimalCeilingCount, 1);
      expect(report.overload.overloadedRiskCount, 1);

      final squatInsight = report.overload.trackedExercises
          .firstWhere((e) => e.exerciseName == 'High Bar Deep Squat');
      expect(squatInsight.status, OverloadStatus.optimalCeiling);

      final benchInsight = report.overload.trackedExercises
          .firstWhere((e) => e.exerciseName == 'Barbell Bench Press');
      expect(benchInsight.status, OverloadStatus.overloadedRisk);

      expect(
        report.compensation.alerts.any((a) => a.type == 'biomech_ceiling'),
        isTrue,
      );

      final evalSquat = FitnessCalculators.evaluate1RmProgression(
        exerciseName: 'High Bar Deep Squat',
        sessions: sessions,
        latestBiometrics: bio,
        client: client,
      );
      expect(
        evalSquat.projected3Month1Rm,
        lessThanOrEqualTo(squatStandards.structural1RmCeilingKg + 0.1),
      );
    });

    test('Compensation Tracking flags Push/Pull imbalance, load-grind ego-lift & coach notes', () {
      final sessions = [
        _makeSession(
          id: 'w1s1',
          week: 1,
          sessionNum: 1,
          coachNotes: 'Khách cảm thấy lệch vai phải, hơi võng lưng cuối buổi.',
          exercises: [
            _makeExercise(
              name: 'Incline Dumbbell Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 25, reps: 10, rpe: '@8'),
              ),
            ),
            _makeExercise(
              name: 'Overhead Shoulder Press',
              muscle: 'Vai',
              sets: List.generate(
                4,
                (i) => _makeSet(setNum: i + 1, weight: 40, reps: 10, rpe: '@8'),
              ),
            ),
            _makeExercise(
              name: 'Lat Pulldown',
              muscle: 'Lưng',
              sets: [
                _makeSet(setNum: 1, weight: 50, reps: 10, rpe: '@8'),
              ],
            ),
          ],
        ),
        _makeSession(
          id: 'w2s1',
          week: 2,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Incline Dumbbell Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 35, reps: 5, rpe: '@10'),
              ),
            ),
            _makeExercise(
              name: 'Overhead Shoulder Press',
              muscle: 'Vai',
              sets: List.generate(
                4,
                (i) => _makeSet(setNum: i + 1, weight: 42.5, reps: 10, rpe: '@8'),
              ),
            ),
          ],
        ),
      ];

      final report = TrainingIntelligenceAnalyzer.evaluate(sessions: sessions);

      expect(report.compensation.balanceScore, lessThan(70));
      expect(
        report.compensation.ratios.any((r) => r.title.contains('Đẩy / Kéo')),
        isTrue,
      );
      expect(
        report.compensation.alerts.any((a) => a.type == 'load_grind'),
        isTrue,
      );
      expect(
        report.compensation.alerts.any((a) => a.type == 'coach_note'),
        isTrue,
      );
    });

    test('Fatigue Management triggers deload on 4+ hard weeks + ACWR spike & high RPE', () {
      List<WorkoutExercise> makeHeavyBlock(double weight, String rpe, int setCount) {
        return [
          _makeExercise(
            name: 'Back Squat',
            muscle: 'Chân',
            sets: List.generate(
              setCount,
              (i) => _makeSet(setNum: i + 1, weight: weight, reps: 8, rpe: rpe),
            ),
          ),
          _makeExercise(
            name: 'Bench Press',
            muscle: 'Ngực',
            sets: List.generate(
              setCount,
              (i) => _makeSet(setNum: i + 1, weight: 70, reps: 8, rpe: rpe),
            ),
          ),
          _makeExercise(
            name: 'Barbell Row',
            muscle: 'Lưng',
            sets: List.generate(
              setCount,
              (i) => _makeSet(setNum: i + 1, weight: 65, reps: 8, rpe: rpe),
            ),
          ),
        ];
      }

      final heavySessions = [
        _makeSession(id: 'w1', week: 1, sessionNum: 1, exercises: makeHeavyBlock(80, '@8.5', 4)),
        _makeSession(id: 'w2', week: 2, sessionNum: 1, exercises: makeHeavyBlock(82.5, '@8.5', 4)),
        _makeSession(id: 'w3', week: 3, sessionNum: 1, exercises: makeHeavyBlock(85, '@9', 4)),
        // Week 4 huge volume spike + near-max RPE -> ACWR > 1.5 + high CNS RPE%
        _makeSession(id: 'w4', week: 4, sessionNum: 1, exercises: makeHeavyBlock(95, '@10', 9)),
      ];

      final fatigued = TrainingIntelligenceAnalyzer.evaluate(sessions: heavySessions);
      expect(fatigued.fatigue.consecutiveHardWeeks, greaterThanOrEqualTo(4));
      expect(fatigued.fatigue.acwr, greaterThan(1.5));
      expect(fatigued.fatigue.latestHighRpePct, greaterThanOrEqualTo(50));
      expect(fatigued.fatigue.deloadRecommended, isTrue);
      expect(fatigued.fatigue.status, FatigueStatus.deloadRecommended);
      expect(fatigued.fatigue.readinessScore, lessThan(60));

      // Balanced 3-week program
      final balancedSessions = [
        _makeSession(id: 'b1', week: 1, sessionNum: 1, exercises: makeHeavyBlock(80, '@7.5', 3)),
        _makeSession(id: 'b2', week: 2, sessionNum: 1, exercises: makeHeavyBlock(82.5, '@7.5', 3)),
        _makeSession(id: 'b3', week: 3, sessionNum: 1, exercises: makeHeavyBlock(85, '@8', 3)),
      ];

      final balanced = TrainingIntelligenceAnalyzer.evaluate(sessions: balancedSessions);
      expect(balanced.fatigue.deloadRecommended, isFalse);
      expect(balanced.fatigue.status, FatigueStatus.optimal);
      expect(balanced.fatigue.readinessScore, greaterThanOrEqualTo(82));
    });
  });

  group('TrainingIntelligenceDashboardView UI (360x800 overflow-free)', () {
    testWidgets('renders empty state cleanly at 360x800 with zero overflows', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final emptyReport = TrainingIntelligenceAnalyzer.evaluate(sessions: []);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: TrainingIntelligenceDashboardView(report: emptyReport),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('Chưa có dữ liệu Khoa học Tập luyện'), findsOneWidget);
    });

    testWidgets('renders full analytics, alerts, deload banner & handles tap at 360x800',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sessions = [
        _makeSession(
          id: 'w1',
          week: 1,
          sessionNum: 1,
          coachNotes: 'Hơi lệch vai khi đẩy set cuối',
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 70, reps: 10, rpe: '@8.5'),
              ),
            ),
            _makeExercise(
              name: 'Back Squat',
              muscle: 'Chân',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 90, reps: 8, rpe: '@8.5'),
              ),
            ),
          ],
        ),
        _makeSession(
          id: 'w2',
          week: 2,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 75, reps: 10, rpe: '@9'),
              ),
            ),
            _makeExercise(
              name: 'Back Squat',
              muscle: 'Chân',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 95, reps: 8, rpe: '@9'),
              ),
            ),
          ],
        ),
        _makeSession(
          id: 'w3',
          week: 3,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 77.5, reps: 10, rpe: '@9'),
              ),
            ),
            _makeExercise(
              name: 'Back Squat',
              muscle: 'Chân',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 97.5, reps: 8, rpe: '@9'),
              ),
            ),
          ],
        ),
        _makeSession(
          id: 'w4',
          week: 4,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                10,
                (i) => _makeSet(setNum: i + 1, weight: 85, reps: 5, rpe: '@10'),
              ),
            ),
            _makeExercise(
              name: 'Back Squat',
              muscle: 'Chân',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 105, reps: 5, rpe: '@10'),
              ),
            ),
          ],
        ),
      ];

      final report = TrainingIntelligenceAnalyzer.evaluate(sessions: sessions);
      String? tappedExercise;

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: TrainingIntelligenceDashboardView(
                report: report,
                onInspectExercise1Rm: (ex) => tappedExercise = ex,
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('PROGRESSIVE OVERLOAD'), findsOneWidget);
      expect(find.text('COMPENSATION TRACKING'), findsOneWidget);
      expect(find.text('FATIGUE MANAGEMENT & DELOAD'), findsOneWidget);
      expect(find.text('Khuyến nghị Deload ngay'), findsOneWidget);

      await tester.ensureVisible(find.text('Barbell Bench Press').first);
      await tester.tap(find.text('Barbell Bench Press').first);
      await tester.pump();
      expect(tappedExercise, 'Barbell Bench Press');
    });

    testWidgets('renders optimalCeiling, overloadedRisk & role chips overflow-free at 360x800',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final client = _makeClient();
      final bio = _makeBio(id: 'b_ui', weight: 70, smm: 31, bodyFat: 16);
      final squatStandards = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        client: client,
        latestBiometrics: bio,
      );
      final benchStandards = BiomechanicalLoadStandards.assessExerciseLoad(
        exerciseName: 'Barbell Bench Press',
        primaryMuscle: 'Ngực',
        client: client,
        latestBiometrics: bio,
      );

      final report = TrainingIntelligenceAnalyzer.evaluate(
        sessions: [
          _makeSession(
            id: 'u1',
            week: 1,
            sessionNum: 1,
            exercises: [
              _makeExercise(
                name: 'High Bar Deep Squat',
                muscle: 'Chân',
                sets: [_makeSet(weight: squatStandards.optimalWorkingMaxKg, reps: 6)],
              ),
              _makeExercise(
                name: 'Barbell Bench Press',
                muscle: 'Ngực',
                sets: [_makeSet(weight: benchStandards.injuryRiskCeilingKg + 25, reps: 5, rpe: '@9.5')],
              ),
              _makeExercise(
                name: 'Dumbbell Lateral Raise',
                muscle: 'Vai',
                sets: [_makeSet(weight: 8, reps: 12)],
              ),
            ],
          ),
          _makeSession(
            id: 'u2',
            week: 2,
            sessionNum: 1,
            exercises: [
              _makeExercise(
                name: 'High Bar Deep Squat',
                muscle: 'Chân',
                sets: [_makeSet(weight: squatStandards.optimalWorkingMaxKg, reps: 6)],
              ),
              _makeExercise(
                name: 'Barbell Bench Press',
                muscle: 'Ngực',
                sets: [_makeSet(weight: benchStandards.injuryRiskCeilingKg + 25, reps: 5, rpe: '@9.5')],
              ),
              _makeExercise(
                name: 'Dumbbell Lateral Raise',
                muscle: 'Vai',
                sets: [_makeSet(weight: 8, reps: 12)],
              ),
            ],
          ),
        ],
        client: client,
        latestBiometrics: bio,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: TrainingIntelligenceDashboardView(report: report),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('1 Vượt trần'), findsOneWidget);
      expect(find.text('1 Ngưỡng tối ưu'), findsOneWidget);
      expect(find.text('Vượt trần • Rủi ro'), findsOneWidget);
      expect(find.text('Đạt ngưỡng an toàn'), findsOneWidget);
      expect(find.text('Cô lập • Kiểm soát'), findsOneWidget);
    });
  });

  group('InBody x Training Synergy & Cross-Screen Bridges', () {
    test('evaluateInBodySynergy classifies cleanHypertrophy, neuralAdaptation, caloricExcessLowStimulus, catabolicOverload & lagging muscle', () {
      final progressingSessions = [
        _makeSession(
          id: 'w1',
          week: 1,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 80, reps: 8, rpe: '@8'),
              ),
            ),
          ],
        ),
        _makeSession(
          id: 'w2',
          week: 2,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 85, reps: 8, rpe: '@8'),
              ),
            ),
          ],
        ),
      ];
      final progressingReport =
          TrainingIntelligenceAnalyzer.evaluate(sessions: progressingSessions);

      // 1. Clean hypertrophy + push-heavy lagging muscle = Back/Pull
      final clean = TrainingIntelligenceAnalyzer.evaluateInBodySynergy(
        training: progressingReport,
        latest: _makeBio(id: 'b2', weight: 71, smm: 33.2, bodyFat: 15.0, score: 80),
        previous: _makeBio(id: 'b1', weight: 70.5, smm: 32.6, bodyFat: 15.4, score: 78),
        client: _makeClient(goal: 'Tăng cân & cơ'),
      );
      expect(clean.verdict, SynergyVerdict.cleanHypertrophy);
      expect(clean.laggingFocusMuscle, 'Lưng / Xô (Kéo)');
      expect(clean.recommendedDailyKcal, 2650);

      // 2. Neural adaptation (Overload up, SMM flat)
      final neural = TrainingIntelligenceAnalyzer.evaluateInBodySynergy(
        training: progressingReport,
        latest: _makeBio(id: 'b2', weight: 70, smm: 32.5, bodyFat: 15.2),
        previous: _makeBio(id: 'b1', weight: 70, smm: 32.5, bodyFat: 15.3),
        client: _makeClient(),
      );
      expect(neural.verdict, SynergyVerdict.neuralAdaptation);

      // 3. Caloric excess + low overload stimulus
      final plateauSessions = [
        _makeSession(
          id: 'p1',
          week: 1,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Lat Pulldown',
              muscle: 'Lưng',
              sets: [_makeSet(weight: 50, reps: 10, rpe: '@8')],
            ),
          ],
        ),
        _makeSession(
          id: 'p2',
          week: 2,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Lat Pulldown',
              muscle: 'Lưng',
              sets: [_makeSet(weight: 50, reps: 10, rpe: '@8')],
            ),
          ],
        ),
      ];
      final plateauReport =
          TrainingIntelligenceAnalyzer.evaluate(sessions: plateauSessions);
      final excess = TrainingIntelligenceAnalyzer.evaluateInBodySynergy(
        training: plateauReport,
        latest: _makeBio(id: 'b2', weight: 72, smm: 32.5, bodyFat: 17.0),
        previous: _makeBio(id: 'b1', weight: 70.5, smm: 32.5, bodyFat: 15.8),
        client: _makeClient(),
      );
      expect(excess.verdict, SynergyVerdict.caloricExcessLowStimulus);

      // 4. Catabolic overload (deload + SMM drop -> holds maintenance TDEE kcal)
      List<WorkoutExercise> makeHardBlock(int count, String rpe) => [
            _makeExercise(
              name: 'Back Squat',
              muscle: 'Chân',
              sets: List.generate(
                count,
                (i) => _makeSet(setNum: i + 1, weight: 100, reps: 8, rpe: rpe),
              ),
            ),
            _makeExercise(
              name: 'Barbell Row',
              muscle: 'Lưng',
              sets: List.generate(
                count,
                (i) => _makeSet(setNum: i + 1, weight: 70, reps: 8, rpe: rpe),
              ),
            ),
          ];
      final overloadReport = TrainingIntelligenceAnalyzer.evaluate(sessions: [
        _makeSession(id: 'd1', week: 1, sessionNum: 1, exercises: makeHardBlock(5, '@9')),
        _makeSession(id: 'd2', week: 2, sessionNum: 1, exercises: makeHardBlock(5, '@9')),
        _makeSession(id: 'd3', week: 3, sessionNum: 1, exercises: makeHardBlock(5, '@9')),
        _makeSession(id: 'd4', week: 4, sessionNum: 1, exercises: makeHardBlock(12, '@10')),
      ]);
      final catabolic = TrainingIntelligenceAnalyzer.evaluateInBodySynergy(
        training: overloadReport,
        latest: _makeBio(id: 'b2', weight: 69, smm: 31.8, bodyFat: 15.0, score: 74, tdee: 2450),
        previous: _makeBio(id: 'b1', weight: 70, smm: 32.3, bodyFat: 15.0, score: 77, tdee: 2450),
        client: _makeClient(goal: 'Giảm mỡ'),
      );
      expect(catabolic.verdict, SynergyVerdict.catabolicOverload);
      expect(catabolic.recommendedDailyKcal, 2450);
    });

    testWidgets('all cross-screen bridge cards render overflow-free at 360x800',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final sessions = [
        _makeSession(
          id: 's1',
          week: 1,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 80, reps: 8, rpe: '@8.5'),
              ),
            ),
            _makeExercise(
              name: 'Back Squat',
              muscle: 'Chân',
              sets: List.generate(
                5,
                (i) => _makeSet(setNum: i + 1, weight: 100, reps: 8, rpe: '@8.5'),
              ),
            ),
          ],
        ),
        _makeSession(
          id: 's2',
          week: 2,
          sessionNum: 1,
          exercises: [
            _makeExercise(
              name: 'Barbell Bench Press',
              muscle: 'Ngực',
              sets: List.generate(
                10,
                (i) => _makeSet(setNum: i + 1, weight: 90, reps: 8, rpe: '@10'),
              ),
            ),
            _makeExercise(
              name: 'Back Squat',
              muscle: 'Chân',
              sets: List.generate(
                10,
                (i) => _makeSet(setNum: i + 1, weight: 120, reps: 8, rpe: '@10'),
              ),
            ),
          ],
        ),
      ];

      final report = TrainingIntelligenceAnalyzer.evaluate(sessions: sessions);
      final synergy = TrainingIntelligenceAnalyzer.evaluateInBodySynergy(
        training: report,
        latest: _makeBio(id: 'b2', weight: 71, smm: 33.0, bodyFat: 15.0, score: 80),
        previous: _makeBio(id: 'b1', weight: 70, smm: 32.4, bodyFat: 15.4, score: 78),
        client: _makeClient(goal: 'Tăng cân'),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  InBodyTrainingSynergyCard(synergy: synergy),
                  const SizedBox(height: 12),
                  ProgressCompensationBridgeCard(
                    report: report,
                    onOpenPerformanceTab: () {},
                  ),
                  const SizedBox(height: 12),
                  OneRmScienceBridgeCard(
                    exerciseName: 'Barbell Bench Press',
                    report: report,
                    inBodySynergy: synergy,
                    onOpenPerformanceTab: () {},
                  ),
                  const SizedBox(height: 12),
                  WeeklyAcwrLoadStrip(
                    fatigue: report.fatigue,
                    onOpenPerformanceTab: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text('TƯƠNG QUAN TẬP × INBODY'), findsOneWidget);
      expect(find.text('BÙ TRỪ CƠ & CÂN BẰNG TẢI'), findsOneWidget);
      expect(find.text('KHOA HỌC TĂNG TẢI & PHỤC HỒI'), findsOneWidget);
      expect(find.text('NHỊP TẢI TUẦN (ACWR & RPE)'), findsOneWidget);
    });

    testWidgets('AboutAppModal showcases new features overflow-free across both tabs at 360x800',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: const Scaffold(
            body: AboutAppModal(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Khoa học Tập luyện 3 Trụ Cột'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Tương quan Chéo Tập luyện × InBody AI 3D'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Tương quan Chéo Tập luyện × InBody AI 3D'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Chuẩn hóa Tên Bài Tập & Import Excel Thông Minh'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Chuẩn hóa Tên Bài Tập & Import Excel Thông Minh'),
        findsOneWidget,
      );

      await tester.tap(find.text('Điểm mới v${AppVersion.versionName}'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.text('Lưu Toàn Bộ Thay Đổi Cân Nặng & InBody Vào Lịch Sử'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Cập nhật Cân nặng InBody, Lịch sử Biến động & Gợi ý Tạ theo Cân nặng'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Cập nhật Cân nặng InBody, Lịch sử Biến động & Gợi ý Tạ theo Cân nặng'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Tự động Cập nhật Phiên bản Web (Không cần kiểm tra thủ công)'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Tự động Cập nhật Phiên bản Web (Không cần kiểm tra thủ công)'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Nắm bắt Mức Tạ & Chuẩn Trần An Toàn Theo Cơ Thể'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Nắm bắt Mức Tạ & Chuẩn Trần An Toàn Theo Cơ Thể'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Chia sẻ Hồ sơ (Profile) Chế độ Chỉ Xem — Không thể chỉnh sửa'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Chia sẻ Hồ sơ (Profile) Chế độ Chỉ Xem — Không thể chỉnh sửa'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Gợi ý Bài Tiếp Theo, Combo Thân Trên/Dưới & Chuỗi Superset'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Gợi ý Bài Tiếp Theo, Combo Thân Trên/Dưới & Chuỗi Superset'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Cập nhật Online 24/7 qua Cloud HTTPS (Không cần máy local)'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Cập nhật Online 24/7 qua Cloud HTTPS (Không cần máy local)'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Tab Hiệu suất: Progressive Overload & Mục tiêu buổi tới'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Tab Hiệu suất: Progressive Overload & Mục tiêu buổi tới'),
        findsOneWidget,
      );
      await tester.scrollUntilVisible(
        find.text('Compensation Tracking: Cân bằng Đẩy/Kéo & Cảnh báo Ego-lift'),
        150,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.text('Compensation Tracking: Cân bằng Đẩy/Kéo & Cảnh báo Ego-lift'),
        findsOneWidget,
      );
    });
  });
}
