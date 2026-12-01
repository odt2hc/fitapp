import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:fitapp/core/utils/exercise_classifier.dart';
import 'package:fitapp/models/exercise.dart';
import 'package:fitapp/services/excel_export_import_service.dart';

void main() {
  group('Exercise Learning & Classification Engine Tests', () {
    test('Expands abbreviations and fixes PT Excel typos into clean full names', () {
      expect(ExerciseClassifier.cleanExerciseName('  hb atg squat  '), 'High Bar Deep Squat');
      expect(ExerciseClassifier.cleanExerciseName('bss'), 'Bulgarian Split Squat');
      expect(ExerciseClassifier.cleanExerciseName('BBS'), 'Bulgarian Split Squat');
      expect(ExerciseClassifier.cleanExerciseName('rdl'), 'Romanian Deadlift');
      expect(ExerciseClassifier.cleanExerciseName('Romanian Deadlift (RDL)'), 'Romanian Deadlift');
      expect(ExerciseClassifier.cleanExerciseName('dl'), 'Conventional Deadlift');
      expect(ExerciseClassifier.cleanExerciseName('tricept push down'), 'Cable Triceps Pushdown');
      expect(ExerciseClassifier.cleanExerciseName('tricept rope down'), 'Rope Triceps Pushdown');
      expect(ExerciseClassifier.cleanExerciseName('db thurster'), 'Dumbbell Thruster');
      expect(ExerciseClassifier.cleanExerciseName('inc bb bsmith'), 'Incline Smith Machine Bench Press');
      expect(ExerciseClassifier.cleanExerciseName('leg curt'), 'Leg Curl');
      expect(ExerciseClassifier.cleanExerciseName('reverse grip row'), 'Reverse Grip Barbell Row');
      expect(ExerciseClassifier.cleanExerciseName('lat pull down'), 'Lat Pulldown');
      expect(ExerciseClassifier.cleanExerciseName('ohp'), 'Barbell Overhead Press');
      expect(ExerciseClassifier.cleanExerciseName('dec bp'), 'Decline Barbell Bench Press');
      expect(ExerciseClassifier.cleanExerciseName('cg pulldown'), 'Close Grip Lat Pulldown');
      expect(ExerciseClassifier.cleanExerciseName('bw chin up'), 'Chin Up');
      expect(ExerciseClassifier.cleanExerciseName('sl rdl'), 'Single-Leg Romanian Deadlift');
    });

    test('Expands unseen PT token shorthands cleanly via token-level expansion', () {
      expect(ExerciseClassifier.cleanExerciseName('kb swing'), 'Kettlebell Swing');
      expect(ExerciseClassifier.cleanExerciseName('sa cable row'), 'Single-Arm Cable Row');
      expect(ExerciseClassifier.cleanExerciseName('ez bar curl'), 'EZ-Bar Biceps Curl');
      expect(ExerciseClassifier.cleanExerciseName('ez curl'), 'EZ-Bar Biceps Curl');
      expect(ExerciseClassifier.cleanExerciseName('alt db curl'), 'Alternating Dumbbell Curl');
      expect(ExerciseClassifier.cleanExerciseName('conc db curl'), 'Concentration Dumbbell Curl');
    });

    test('Infers accurate muscle groups, equipment and categories for full & abbreviated names', () {
      expect(ExerciseClassifier.inferMuscleGroup('HB ATG Squat'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('High Bar Deep Squat'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('RDL'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('Bulgarian Split Squat (BSS)'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('Hack Squat'), 'Chân');
      expect(ExerciseClassifier.inferMuscleGroup('Leg Curl'), 'Chân');

      expect(ExerciseClassifier.inferMuscleGroup('Bench Press Machine'), 'Ngực');
      expect(ExerciseClassifier.inferMuscleGroup('DB Fly'), 'Ngực');
      expect(ExerciseClassifier.inferMuscleGroup('Incline Smith Machine Bench Press'), 'Ngực');

      expect(ExerciseClassifier.inferMuscleGroup('Lat Pulldown'), 'Lưng');
      expect(ExerciseClassifier.inferMuscleGroup('Pull Up'), 'Lưng');
      expect(ExerciseClassifier.inferMuscleGroup('Reverse Grip Barbell Row'), 'Lưng');
      expect(ExerciseClassifier.inferMuscleGroup('Back Hyperextension'), 'Lưng');

      expect(ExerciseClassifier.inferMuscleGroup('Cable Face Pull'), 'Vai');
      expect(ExerciseClassifier.inferMuscleGroup('Shoulder Press Machine'), 'Vai');
      expect(ExerciseClassifier.inferMuscleGroup('Dumbbell Thruster'), 'Vai');

      expect(ExerciseClassifier.inferMuscleGroup('Cable Triceps Pushdown'), 'Tay');
      expect(ExerciseClassifier.inferMuscleGroup('Dumbbell Hammer Curl'), 'Tay');

      final squat = ExerciseClassifier.classifyExercise('HB ATG Squat');
      expect(squat.name, 'High Bar Deep Squat');
      expect(squat.equipment, 'Barbell');
      expect(squat.category, 'Compound');
      expect(squat.vietnameseName, 'Squat sâu gánh đòn cao');

      final bss = ExerciseClassifier.classifyExercise('bss');
      expect(bss.name, 'Bulgarian Split Squat');
      expect(bss.category, 'Unilateral');

      final curl = ExerciseClassifier.classifyExercise('Hammer Curl');
      expect(curl.name, 'Dumbbell Hammer Curl');
      expect(curl.category, 'Isolation');
      expect(curl.equipment, 'Dumbbell');
    });

    test('canonicalExerciseKey & deduplicateExercises merge abbreviations and duplicates cleanly', () {
      expect(
        ExerciseClassifier.canonicalExerciseKey('RDL'),
        ExerciseClassifier.canonicalExerciseKey('Romanian Deadlift (RDL)'),
      );
      expect(
        ExerciseClassifier.canonicalExerciseKey('bss'),
        ExerciseClassifier.canonicalExerciseKey('Bulgarian Split Squat'),
      );
      expect(
        ExerciseClassifier.canonicalExerciseKey('HB ATG Squat'),
        ExerciseClassifier.canonicalExerciseKey('High Bar Deep Squat'),
      );
      expect(
        ExerciseClassifier.canonicalExerciseKey('tricept push down'),
        ExerciseClassifier.canonicalExerciseKey('Cable Triceps Pushdown'),
      );

      final merged = ExerciseClassifier.deduplicateExercises([
        Exercise(
          id: 'learned_rdl',
          name: 'RDL',
          primaryMuscle: 'Chân',
          secondaryMuscles: ['Đùi sau'],
          equipment: 'Barbell',
          category: 'Compound',
        ),
        Exercise(
          id: 'rdl',
          name: 'Romanian Deadlift (RDL)',
          vietnameseName: 'Deadlift kiểu Romania',
          primaryMuscle: 'Chân',
          secondaryMuscles: ['Mông'],
          equipment: 'Barbell',
          category: 'Compound',
        ),
        Exercise(
          id: 'learned_bss',
          name: 'bss',
          primaryMuscle: 'Chân',
          equipment: 'Dumbbell',
          category: 'Unilateral',
        ),
        Exercise(
          id: 'bss_full',
          name: 'Bulgarian Split Squat',
          primaryMuscle: 'Chân',
          equipment: 'Dumbbell',
          category: 'Unilateral',
        ),
      ]);

      expect(merged.length, 2);
      final rdl = merged.firstWhere((e) => e.name == 'Romanian Deadlift');
      expect(rdl.id, 'rdl');
      expect(rdl.vietnameseName, 'Deadlift kiểu Romania');
      expect(rdl.secondaryMuscles, containsAll(['Đùi sau', 'Mông']));

      final bss = merged.firstWhere((e) => e.name == 'Bulgarian Split Squat');
      expect(bss.id, 'bss_full');
    });

    test('Deleted exercise key normalization and blacklist suppression', () {
      final hiddenSet = <String>{};

      final targetExercise = ExerciseClassifier.classifyExercise('  Bulgarian Split Squat (BSS)  ');
      hiddenSet.add(targetExercise.name.toLowerCase().trim());
      hiddenSet.add(ExerciseClassifier.canonicalExerciseKey(targetExercise.name));

      expect(hiddenSet.contains('bulgarian split squat'), isTrue);
      expect(hiddenSet.contains(ExerciseClassifier.canonicalExerciseKey('bss')), isTrue);
      expect(hiddenSet.contains(ExerciseClassifier.canonicalExerciseKey('Barbell Back Squat')), isFalse);
    });

    test('Excel import automatically expands abbreviations & typos into canonical full names', () {
      final file = File('/Users/odt2hc/Downloads/_Training a Tuấn Akari.xlsx');
      if (!file.existsSync()) return;

      final bytes = file.readAsBytesSync();
      final result = ExcelExportImportService.parseExcelWorkoutFile(
        bytes,
        fileName: '_Training a Tuấn Akari.xlsx',
      );
      expect(result.success, isTrue);

      final allExerciseNames = result.sessions
          .expand((s) => s.exercises)
          .map((e) => e.exerciseName)
          .toSet();

      // Đảm bảo không còn tên viết tắt hoặc sai chính tả thô từ Excel
      expect(allExerciseNames.contains('HB ATG Squat'), isFalse);
      expect(allExerciseNames.contains('RDL'), isFalse);
      expect(allExerciseNames.contains('DL'), isFalse);
      expect(allExerciseNames.contains('bss'), isFalse);
      expect(allExerciseNames.contains('Db thurster'), isFalse);
      expect(allExerciseNames.contains('Tricept push down'), isFalse);
      expect(allExerciseNames.contains('Incline bb bsmith'), isFalse);
      expect(allExerciseNames.contains('Leg curt'), isFalse);

      // Các tên đầy đủ đã được suy luận chính xác
      expect(allExerciseNames.contains('High Bar Deep Squat'), isTrue);
      expect(allExerciseNames.contains('Romanian Deadlift'), isTrue);
      expect(allExerciseNames.contains('Conventional Deadlift'), isTrue);
      expect(allExerciseNames.contains('Bulgarian Split Squat'), isTrue);
      expect(allExerciseNames.contains('Dumbbell Thruster'), isTrue);
      expect(allExerciseNames.contains('Cable Triceps Pushdown'), isTrue);
      expect(allExerciseNames.contains('Incline Smith Machine Bench Press'), isTrue);
      expect(allExerciseNames.contains('Leg Curl'), isTrue);
    });
  });
}
