import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/core/utils/muscle_development_analyzer.dart';
import 'package:fitapp/models/workout_exercise.dart';
import 'package:fitapp/models/workout_session.dart';
import 'package:fitapp/models/workout_set.dart';

void main() {
  group('MuscleDevelopmentAnalyzer Tests', () {
    test('Returns resting baseline, 0% upper/lower, and unique colors when empty', () {
      final report = MuscleDevelopmentAnalyzer.evaluate(sessions: []);
      expect(report.hasRealTrainingData, isFalse);
      expect(report.upperBodyPct, equals(0.0));
      expect(report.lowerBodyPct, equals(0.0));
      expect(report.muscles.length, equals(8));

      final uniqueColors =
          report.muscles.values.map((m) => m.signatureColor.value).toSet();
      expect(uniqueColors.length, equals(8));
    });

    test('Computes Upper vs Lower Body % and Max Set Weight + Week accurately', () {
      WorkoutSet doneSet(int idx, double kg, int reps) => WorkoutSet(
            setNumber: idx,
            weightKg: kg,
            reps: reps,
            rpe: '@8',
            isCompleted: true,
          );

      final w1s1 = WorkoutSession(
        id: 'w1s1',
        weekNumber: 1,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        exercises: [
          WorkoutExercise(
            exerciseId: 'sq',
            exerciseName: 'HB ATG Squat',
            primaryMuscle: 'Chân',
            sets: List.generate(4, (i) => doneSet(i + 1, 100, 8)),
          ),
          WorkoutExercise(
            exerciseId: 'bp',
            exerciseName: 'Barbell Bench Press',
            primaryMuscle: 'Ngực',
            sets: List.generate(4, (i) => doneSet(i + 1, 80, 6)),
          ),
        ],
      );

      final w3s1 = WorkoutSession(
        id: 'w3s1',
        weekNumber: 3,
        sessionNumber: 1,
        dayOfWeek: 'T2',
        status: SessionStatus.completed,
        exercises: [
          WorkoutExercise(
            exerciseId: 'sq',
            exerciseName: 'HB ATG Squat',
            primaryMuscle: 'Chân',
            sets: [
              doneSet(1, 110, 6),
              doneSet(2, 125, 5), // Top Set = 125kg x 5 in Week 3
            ],
          ),
          WorkoutExercise(
            exerciseId: 'pull',
            exerciseName: 'Lat Pulldown',
            primaryMuscle: 'Lưng',
            sets: List.generate(4, (i) => doneSet(i + 1, 70, 10)),
          ),
        ],
      );

      final report = MuscleDevelopmentAnalyzer.evaluate(sessions: [w1s1, w3s1]);
      expect(report.hasRealTrainingData, isTrue);
      expect(report.upperBodyPct + report.lowerBodyPct, closeTo(100.0, 0.01));
      expect(report.upperBodyPct, greaterThan(20.0));
      expect(report.lowerBodyPct, greaterThan(20.0));

      final thighs = report.muscles[BodyMuscleId.thighs]!;
      expect(thighs.maxSetWeightKg, equals(125.0));
      expect(thighs.maxSetReps, equals(5));
      expect(thighs.maxSetWeek, equals(3));

      final chest = report.muscles[BodyMuscleId.chest]!;
      expect(chest.maxSetWeightKg, equals(80.0));
      expect(chest.maxSetReps, equals(6));
      expect(chest.maxSetWeek, equals(1));
    });
  });
}
