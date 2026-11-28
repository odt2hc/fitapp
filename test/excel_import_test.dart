import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:excel/excel.dart';
import 'package:fitapp/services/excel_export_import_service.dart';
import 'package:fitapp/core/utils/fitness_calculators.dart';

void main() {
  test('Test parse real-world PT coaching Excel: _Training a Tuấn Akari.xlsx', () {
    final file = File('/Users/odt2hc/Downloads/_Training a Tuấn Akari.xlsx');
    expect(file.existsSync(), isTrue);

    final bytes = file.readAsBytesSync();
    final excel = Excel.decodeBytes(bytes);
    for (final name in excel.tables.keys) {
      final s = excel.tables[name]!;
      print('Sheet: $name, rows: ${s.rows.length}');
      for (int r = 0; r < (s.rows.length < 5 ? s.rows.length : 5); r++) {
        final row = s.rows[r].map((c) => c?.value?.toString() ?? '').toList();
        if (row.any((x) => x.isNotEmpty)) print('  R$r: $row');
      }
    }

    final result = ExcelExportImportService.parseExcelWorkoutFile(
      bytes,
      fileName: '_Training a Tuấn Akari.xlsx',
    );

    expect(result.success, isTrue);
    expect(result.sessions.isNotEmpty, isTrue);
    expect(result.initialBiometrics, isNotNull);
    expect(result.initialBiometrics!.weight, equals(55.0));
    expect(result.initialBiometrics!.bmr, equals(1445.0));
    expect(result.initialBiometrics!.visceralFatLevel, equals(6));
    expect(result.clientMetadata?['Cân nặng'], equals(55.0));
    print('Import message: ${result.message}');
    print('Extracted InBody: weight=${result.initialBiometrics!.weight}kg, bmr=${result.initialBiometrics!.bmr}, visceral=${result.initialBiometrics!.visceralFatLevel}');
    print('Total Weeks: ${result.totalWeeks}');
    print('Total Sessions: ${result.totalSessions}');
    print('Total Exercises: ${result.totalExercises}');
    print('Total Sets: ${result.totalSets}');

    for (final s in result.sessions.take(6)) {
      print('Session W${s.weekNumber} S${s.sessionNumber} (${s.dayOfWeek}): status=${s.status}, date=${s.startTime}, exercises=${s.exercises.length}');
      for (final ex in s.exercises) {
        final allCompleted = ex.sets.every((st) => st.isCompleted);
        print('   - ${ex.exerciseName}: sets=${ex.sets.length}, allCompleted=$allCompleted');
        for (final st in ex.sets) {
          if (!st.isCompleted) {
            print('       INCOMPLETE SET: ${st.setNumber}: weight=${st.weightKg}, reps=${st.reps}, isCompleted=${st.isCompleted}');
          }
        }
      }
    }
  });

  test('Test evaluate1RmProgression for Thang log', () {
    final file = File("/Users/odt2hc/Downloads/Thắng's Training log.xlsx");
    if (!file.existsSync()) return;

    final bytes = file.readAsBytesSync();
    final result = ExcelExportImportService.parseExcelWorkoutFile(
      bytes,
      fileName: "Thắng's Training log.xlsx",
    );

    expect(result.success, isTrue);
    print('Thang imported sessions: ${result.sessions.length}');

    final eval = FitnessCalculators.evaluate1RmProgression(
      exerciseName: 'HB ATG Squat',
      sessions: result.sessions,
      clientWeight: 68.0,
    );

    print('Thang HB ATG Squat current1Rm: ${eval.current1Rm}');
    print('Thang session history count: ${eval.sessionHistory.length}');
    for (final pt in eval.sessionHistory) {
      print('History point: ${pt.label} -> ${pt.oneRm} kg');
    }
  });
}
