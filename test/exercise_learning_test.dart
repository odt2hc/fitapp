import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/core/utils/exercise_classifier.dart';

void main() {
  group('Exercise Learning & Classification Engine Tests', () {
    test('Cleans and standardizes raw Excel exercise names with typos', () {
      expect(ExerciseClassifier.cleanExerciseName('  hb atg squat  '), 'High Bar ATG Squat');
      expect(ExerciseClassifier.cleanExerciseName('bss'), 'Bulgarian Split Squat (BSS)');
      expect(ExerciseClassifier.cleanExerciseName('rdl'), 'Romanian Deadlift (RDL)');
      expect(ExerciseClassifier.cleanExerciseName('dl'), 'Deadlift');
      expect(ExerciseClassifier.cleanExerciseName('tricept push down'), 'Triceps Pushdown');
      expect(ExerciseClassifier.cleanExerciseName('tricept rope down'), 'Triceps Rope Down');
      expect(ExerciseClassifier.cleanExerciseName('db thurster'), 'Dumbbell Thruster');
      expect(ExerciseClassifier.cleanExerciseName('inc bb bsmith'), 'Incline Barbell Smith Machine');
      expect(ExerciseClassifier.cleanExerciseName('leg curt'), 'Leg Curl');
      expect(ExerciseClassifier.cleanExerciseName('reverse grip row'), 'Reverse Grip Row');
      expect(ExerciseClassifier.cleanExerciseName('lat pull down'), 'Lat Pulldown');
    });

    test('Infers accurate muscle groups for Excel exercises', () {
      expect(ExerciseClassifier.inferMuscleGroup('HB ATG Squat'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('RDL'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('Bulgarian Split Squat (BSS)'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('Hack Squat'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('Leg Curl'), 'Chân');
      
      expect(ExerciseClassifier.inferMuscleGroup('Bench Press Machine'), 'Ngực');
      expect(ExerciseClassifier.inferMuscleGroup('DB Fly'), 'Ngực');
      expect(ExerciseClassifier.inferMuscleGroup('Incline Barbell Smith Machine'), 'Ngực');
      
      expect(ExerciseClassifier.inferMuscleGroup('Lat Pulldown'), 'Lưng');
      expect(ExerciseClassifier.inferMuscleGroup('Pull Up'), 'Lưng');
      expect(ExerciseClassifier.inferMuscleGroup('Reverse Grip Row'), 'Lưng');
      expect(ExerciseClassifier.inferMuscleGroup('Hyperextension'), 'Lưng');

      expect(ExerciseClassifier.inferMuscleGroup('Facepull'), 'Vai');
      expect(ExerciseClassifier.inferMuscleGroup('Shoulder Press Machine'), 'Vai');
      expect(ExerciseClassifier.inferMuscleGroup('Dumbbell Thruster'), 'Vai');

      expect(ExerciseClassifier.inferMuscleGroup('Triceps Pushdown'), 'Tay');
      expect(ExerciseClassifier.inferMuscleGroup('Hammer Curl'), 'Tay');
    });

    test('Infers equipment and categories properly', () {
      final squat = ExerciseClassifier.classifyExercise('HB ATG Squat');
      expect(squat.equipment, 'Barbell');
      expect(squat.category, 'Compound');
      expect(squat.vietnameseName, 'Squat sâu chuẩn High-Bar ATG');

      final bss = ExerciseClassifier.classifyExercise('bss');
      expect(bss.category, 'Unilateral');

      final curl = ExerciseClassifier.classifyExercise('Hammer Curl');
      expect(curl.category, 'Isolation');
      expect(curl.equipment, 'Khác'); // or Dumbbell if specified
    });

    test('Deleted exercise key normalization and blacklist suppression', () {
      final hiddenSet = <String>{};
      
      // Simulate deleting an exercise
      final targetExercise = ExerciseClassifier.classifyExercise('  Bulgarian Split Squat (BSS)  ');
      final normalizedKey = targetExercise.name.toLowerCase().trim();
      hiddenSet.add(normalizedKey);

      expect(hiddenSet.contains('bulgarian split squat (bss)'), isTrue);

      // Verify that dynamic recreation from a session is properly suppressed
      const rawSessionExerciseName = 'Bulgarian Split Squat (BSS)';
      final checkKey = rawSessionExerciseName.toLowerCase().trim();
      final shouldSkip = hiddenSet.contains(checkKey);
      expect(shouldSkip, isTrue);

      // Verify another exercise is not suppressed
      expect(hiddenSet.contains('barbell squat'), isFalse);
    });
  });
}
