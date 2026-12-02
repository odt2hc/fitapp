import 'package:fitapp/core/utils/workout_recommendation_engine.dart';
import 'package:fitapp/models/exercise.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_set.dart';
import 'package:flutter_test/flutter_test.dart';

List<Exercise> _buildSampleLibrary() {
  return [
    Exercise(id: 'sq', name: 'High Bar Deep Squat', primaryMuscle: 'Chân', equipment: 'Barbell', category: 'Compound'),
    Exercise(id: 'fsq', name: 'Front Squat', primaryMuscle: 'Chân', equipment: 'Barbell', category: 'Compound'),
    Exercise(id: 'lp', name: 'Leg Press 45°', primaryMuscle: 'Chân', equipment: 'Machine', category: 'Compound'),
    Exercise(id: 'bss', name: 'Bulgarian Split Squat', primaryMuscle: 'Chân', equipment: 'Dumbbell', category: 'Unilateral'),
    Exercise(id: 'lext', name: 'Leg Extension', primaryMuscle: 'Chân', equipment: 'Machine', category: 'Isolation'),
    Exercise(id: 'rdl', name: 'Romanian Deadlift', primaryMuscle: 'Chân', equipment: 'Barbell', category: 'Compound'),
    Exercise(id: 'ht', name: 'Barbell Hip Thrust', primaryMuscle: 'Chân', equipment: 'Barbell', category: 'Compound'),
    Exercise(id: 'lcurl', name: 'Leg Curl', primaryMuscle: 'Chân', equipment: 'Machine', category: 'Isolation'),
    Exercise(id: 'habd', name: 'Hip Abduction', primaryMuscle: 'Chân', equipment: 'Machine', category: 'Isolation'),
    Exercise(id: 'bp', name: 'Barbell Bench Press', primaryMuscle: 'Ngực', equipment: 'Barbell', category: 'Compound'),
    Exercise(id: 'idb', name: 'Incline Dumbbell Bench Press', primaryMuscle: 'Ngực', equipment: 'Dumbbell', category: 'Compound'),
    Exercise(id: 'fly', name: 'High Cable Fly', primaryMuscle: 'Ngực', equipment: 'Cable', category: 'Isolation'),
    Exercise(id: 'csr', name: 'Chest Supported Row', primaryMuscle: 'Lưng', equipment: 'Machine', category: 'Compound'),
    Exercise(id: 'wsr', name: 'Wide Grip Seated Row', primaryMuscle: 'Lưng', equipment: 'Cable', category: 'Compound'),
    Exercise(id: 'lat', name: 'Lat Pulldown', primaryMuscle: 'Lưng', equipment: 'Cable', category: 'Compound'),
    Exercise(id: 'pr', name: 'Pendlay Row', primaryMuscle: 'Lưng', equipment: 'Barbell', category: 'Compound'),
    Exercise(id: 'ohp', name: 'Shoulder Press Machine', primaryMuscle: 'Vai', equipment: 'Machine', category: 'Compound'),
    Exercise(id: 'fp', name: 'Cable Face Pull', primaryMuscle: 'Vai', equipment: 'Cable', category: 'Isolation'),
    Exercise(id: 'rdf', name: 'Dumbbell Rear Delt Fly', primaryMuscle: 'Vai', equipment: 'Dumbbell', category: 'Isolation'),
    Exercise(id: 'curl', name: 'Barbell Biceps Curl', primaryMuscle: 'Tay', equipment: 'Barbell', category: 'Isolation'),
    Exercise(id: 'tri', name: 'Cable Triceps Pushdown', primaryMuscle: 'Tay', equipment: 'Cable', category: 'Isolation'),
    Exercise(id: 'ohte', name: 'Cable Overhead Triceps Extension', primaryMuscle: 'Tay', equipment: 'Cable', category: 'Isolation'),
    Exercise(id: 'plank', name: 'Plank with Swiss Ball', primaryMuscle: 'Bụng', equipment: 'Bodyweight', category: 'Core'),
  ];
}

WorkoutExercise _makeSessionEx(
  String id,
  String name,
  String muscle, {
  int sets = 3,
  bool completed = false,
}) {
  return WorkoutExercise(
    exerciseId: id,
    exerciseName: name,
    primaryMuscle: muscle,
    sets: List.generate(
      sets,
      (i) => WorkoutSet(
        setNumber: i + 1,
        weightKg: 40,
        reps: 10,
        rpe: '@8',
        isCompleted: completed,
      ),
    ),
  );
}

void main() {
  group('WorkoutRecommendationEngine Tests', () {
    test('Classifies Upper/Lower and Anterior/Posterior biomechanics accurately', () {
      final squat = WorkoutRecommendationEngine.classify(
        exerciseName: 'High Bar Deep Squat',
        primaryMuscle: 'Chân',
        category: 'Compound',
        equipment: 'Barbell',
      );
      expect(squat.region, BodyRegion.lower);
      expect(squat.plane, BodyPlane.anterior);
      expect(squat.specificMuscle, 'Đùi trước');
      expect(squat.isHighCnsCompound, isTrue);

      final rdl = WorkoutRecommendationEngine.classify(
        exerciseName: 'Romanian Deadlift',
        primaryMuscle: 'Chân',
        category: 'Compound',
        equipment: 'Barbell',
      );
      expect(rdl.region, BodyRegion.lower);
      expect(rdl.plane, BodyPlane.posterior);
      expect(rdl.specificMuscle, 'Đùi sau & Mông');

      final facePull = WorkoutRecommendationEngine.classify(
        exerciseName: 'Cable Face Pull',
        primaryMuscle: 'Vai',
      );
      expect(facePull.region, BodyRegion.upper);
      expect(facePull.plane, BodyPlane.posterior);
      expect(facePull.specificMuscle, 'Vai sau');

      final bench = WorkoutRecommendationEngine.classify(
        exerciseName: 'Barbell Bench Press',
        primaryMuscle: 'Ngực',
      );
      expect(bench.region, BodyRegion.upper);
      expect(bench.plane, BodyPlane.anterior);
      expect(bench.specificMuscle, 'Ngực');
    });

    test('Never recommends exercises already present in current session', () {
      final lib = _buildSampleLibrary();
      final current = [
        _makeSessionEx('bp', 'Barbell Bench Press', 'Ngực'),
        _makeSessionEx('csr', 'Chest Supported Row', 'Lưng'),
      ];

      final recs = WorkoutRecommendationEngine.recommendNextExercises(
        library: lib,
        currentExercises: current,
        limit: 25,
      );

      final recNames = recs.map((r) => r.exercise.name).toSet();
      expect(recNames.contains('Barbell Bench Press'), isFalse);
      expect(recNames.contains('Chest Supported Row'), isFalse);
    });

    test('Flags fatigued muscle in current session and recent session to prevent overload', () {
      final lib = _buildSampleLibrary();
      final current = [
        _makeSessionEx('bp', 'Barbell Bench Press', 'Ngực', sets: 4),
        _makeSessionEx('idb', 'Incline Dumbbell Bench Press', 'Ngực', sets: 4),
      ];
      final prevLegSession = WorkoutSession(
        id: 'w1_s1',
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        exercises: [
          _makeSessionEx('sq', 'High Bar Deep Squat', 'Chân', sets: 5, completed: true),
        ],
      );
      final currentSess = WorkoutSession(
        id: 'w1_s2',
        weekNumber: 1,
        sessionNumber: 2,
        dayOfWeek: 'T4',
        exercises: current,
      );

      final balance = WorkoutRecommendationEngine.analyzeBalance(
        currentExercises: current,
        currentSession: currentSess,
        recentProgramSessions: [prevLegSession, currentSess],
      );

      expect(balance.muscleFatigue['Ngực']?.level, MuscleFatigueLevel.fatigued);
      expect(balance.muscleFatigue['Đùi trước']?.level, MuscleFatigueLevel.fatigued);

      final recs = WorkoutRecommendationEngine.recommendNextExercises(
        library: lib,
        currentExercises: current,
        currentSession: currentSess,
        recentProgramSessions: [prevLegSession, currentSess],
        limit: 25,
      );

      final chestFly = recs.firstWhere((r) => r.exercise.name == 'High Cable Fly');
      expect(chestFly.hasFatigueWarning, isTrue);

      // Top recommendations should be fresh Posterior Upper (Lưng / Vai sau) — NOT fatigued Ngực
      expect(recs.first.hasFatigueWarning, isFalse);
      expect(recs.first.biomechanics.plane, BodyPlane.posterior);
    });

    test('Balances Anterior -> Posterior within Upper and Lower sessions', () {
      final lib = _buildSampleLibrary();

      // Upper Anterior-heavy -> should prioritize Posterior Upper (Lưng / Vai sau)
      final upperAnt = [
        _makeSessionEx('bp', 'Barbell Bench Press', 'Ngực', sets: 4),
      ];
      final upperRecs = WorkoutRecommendationEngine.recommendNextExercises(
        library: lib,
        currentExercises: upperAnt,
        focus: RecommendationFocus.upper,
      );
      expect(upperRecs.first.biomechanics.plane, BodyPlane.posterior);
      expect(upperRecs.any((r) => r.isSupersetWithLast), isTrue);

      // Lower Anterior (Squat) -> top Lower recommendation should be Posterior (RDL / Hip Thrust / Leg Curl)
      final lowerAnt = [
        _makeSessionEx('sq', 'High Bar Deep Squat', 'Chân', sets: 4),
      ];
      final lowerRecs = WorkoutRecommendationEngine.recommendNextExercises(
        library: lib,
        currentExercises: lowerAnt,
        focus: RecommendationFocus.lower,
      );
      expect(lowerRecs.first.biomechanics.plane, BodyPlane.posterior);
      expect(lowerRecs.first.isSupersetWithLast, isTrue);
    });

    test('Balances Upper <-> Lower across weekly sessions automatically', () {
      final lib = _buildSampleLibrary();
      final s1 = WorkoutSession(
        id: 's1',
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        exercises: [
          _makeSessionEx('bp', 'Barbell Bench Press', 'Ngực', sets: 4),
          _makeSessionEx('csr', 'Chest Supported Row', 'Lưng', sets: 4),
        ],
      );
      final s2 = WorkoutSession(
        id: 's2',
        weekNumber: 1,
        sessionNumber: 2,
        dayOfWeek: 'T4',
        exercises: [
          _makeSessionEx('ohp', 'Shoulder Press Machine', 'Vai', sets: 4),
        ],
      );

      final balance = WorkoutRecommendationEngine.analyzeBalance(
        currentExercises: s2.exercises,
        currentSession: s2,
        recentProgramSessions: [s1, s2],
      );
      expect(balance.upperPct, 100);
      expect(balance.lowerPct, 0);
      expect(balance.upperLowerStatus, 'Thiên Thân trên');

      final autoRecs = WorkoutRecommendationEngine.recommendNextExercises(
        library: lib,
        currentExercises: s2.exercises,
        currentSession: s2,
        recentProgramSessions: [s1, s2],
        focus: RecommendationFocus.auto,
      );
      expect(autoRecs.first.biomechanics.region, BodyRegion.lower);
    });

    test('Builds Upper, Lower, Superset, and Full-Body combos with live counts & fatigue awareness', () {
      final lib = _buildSampleLibrary();

      final upperCombos = WorkoutRecommendationEngine.buildSuggestedCombos(
        library: lib,
        currentExercises: const [],
        filter: ComboCategory.upper,
      );
      expect(upperCombos.length, greaterThanOrEqualTo(3));
      expect(upperCombos.first.upperPct, 100);

      final lowerCombos = WorkoutRecommendationEngine.buildSuggestedCombos(
        library: lib,
        currentExercises: const [],
        filter: ComboCategory.lower,
      );
      expect(lowerCombos.length, greaterThanOrEqualTo(2));
      expect(lowerCombos.first.lowerPct, 100);

      final supersets = WorkoutRecommendationEngine.buildSuggestedCombos(
        library: lib,
        currentExercises: const [],
        filter: ComboCategory.superset,
      );
      expect(supersets.length, greaterThanOrEqualTo(3));
      expect(supersets.every((c) => c.isSuperset), isTrue);

      // When Bench Press + Bench Fly already in session, combo detects partial overlap & fatigue warning
      final current = [
        _makeSessionEx('bp', 'Barbell Bench Press', 'Ngực', sets: 4),
        _makeSessionEx('idb', 'Incline Dumbbell Bench Press', 'Ngực', sets: 4),
      ];
      final allCombosWithOverlap = WorkoutRecommendationEngine.buildSuggestedCombos(
        library: lib,
        currentExercises: current,
        filter: ComboCategory.upper,
      );
      final pushPull = allCombosWithOverlap.firstWhere((c) => c.id == 'upper_balanced_push_pull');
      expect(pushPull.alreadyInSessionNames, contains('Barbell Bench Press'));
      expect(pushPull.newExercisesCount, pushPull.exercises.length - 1);
      expect(pushPull.fatiguedWarnings, contains('Ngực'));
    });
  });
}
